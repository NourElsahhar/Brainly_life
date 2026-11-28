import 'dart:async';

import 'package:brainly_life/core/errors/result.dart';
import 'package:brainly_life/core/utils/date_key_utils.dart';
import 'package:brainly_life/core/utils/week_utils.dart';
import 'package:brainly_life/features/study_planner/data/models/study_session_model.dart';
import 'package:brainly_life/features/study_planner/data/repositories/study_repository.dart';
import 'package:brainly_life/features/study_planner/logic/local_time.dart';
import 'package:brainly_life/features/study_planner/logic/plan_state.dart';
import 'package:clock/clock.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// The weekly study plan (Master Document B.2): a week strip and the
/// sessions of the selected day. Finish, skip and reschedule happen on the
/// Session detail screen (SessionDetailCubit).
///
/// The sessions of the shown week come from a live stream
/// (`watchSessions`), so a change anywhere (the detail screen, the Focus
/// timer, another device) shows up by itself. The subscription is cancelled
/// when the week changes and in [close].
class PlanCubit extends Cubit<PlanState> {
  PlanCubit(
    this._repository, {
    required this._timezone,
    this._weekStartDay = DateTime.monday,
    this._clock = const Clock(),
  }) : super(const PlanState(status: PlanViewStatus.loading));

  final StudyRepository _repository;
  final String _timezone;

  /// The user's `settings.weekStartDay` (1 = Monday ... 7 = Sunday).
  final int _weekStartDay;
  final Clock _clock;

  StreamSubscription<Result<List<StudySession>>>? _subscription;

  String get _todayKey =>
      DateKeyUtils.toDateKey(_clock.now(), timezone: _timezone);

  /// Loads the active plan, the subjects and the topics, then watches the
  /// week of today. Also used by "Try again" and after a new plan is saved.
  Future<void> load() async {
    emit(const PlanState(status: PlanViewStatus.loading));

    final planResult = await _repository.getActivePlan();
    final subjectsResult = await _repository.getSubjects();
    final topicsResult = await _repository.getTopics();
    if (isClosed) return;

    final failure =
        planResult.failureOrNull ??
        subjectsResult.failureOrNull ??
        topicsResult.failureOrNull;
    if (failure != null) {
      emit(PlanState(status: PlanViewStatus.error, failure: failure));
      return;
    }

    final plan = planResult.dataOrNull;
    final today = _todayKey;
    if (plan == null) {
      await _subscription?.cancel();
      emit(PlanState(status: PlanViewStatus.noPlan, todayKey: today));
      return;
    }

    emit(
      PlanState(
        status: PlanViewStatus.loading,
        todayKey: today,
        plan: plan,
        subjects: {for (final s in subjectsResult.dataOrNull!) s.id: s},
        topics: {for (final t in topicsResult.dataOrNull!) t.id: t},
      ),
    );
    _watchWeekOf(today);
  }

  /// Selects a day. A day of another week shows that week.
  void selectDay(String dateKey) {
    if (state.weekDays.contains(dateKey)) {
      emit(state.copyWith(selectedDateKey: dateKey));
    } else {
      _watchWeekOf(dateKey);
    }
  }

  void nextWeek() => _moveWeek(7);

  void previousWeek() => _moveWeek(-7);

  void _moveWeek(int days) {
    if (state.selectedDateKey.isEmpty) return;
    _watchWeekOf(DateKeyUtils.addDays(state.selectedDateKey, days));
  }

  void _watchWeekOf(String dateKey) {
    final week = WeekUtils.weekDateKeys(dateKey, weekStartDay: _weekStartDay);
    emit(state.copyWith(weekDays: week, selectedDateKey: dateKey));

    _subscription?.cancel();
    _subscription = _repository
        .watchSessions(fromDateKey: week.first, toDateKey: week.last)
        .listen((result) {
          switch (result) {
            case Success(:final data):
              emit(
                state.copyWith(
                  status: PlanViewStatus.loaded,
                  sessions: [...data]
                    ..sort((a, b) => a.startAt.compareTo(b.startAt)),
                ),
              );
            case Failed(:final failure):
              // Keep a week that is already shown; fail only the first load.
              if (state.status == PlanViewStatus.loaded) {
                emit(state.copyWith(actionFailure: failure));
              } else {
                emit(
                  state.copyWith(
                    status: PlanViewStatus.error,
                    failure: failure,
                  ),
                );
              }
          }
        });
  }

  /// The local start minute of [session] (0 = midnight).
  int startMinuteOf(StudySession session) =>
      LocalTime.minuteOfDay(session.startAt, timezone: _timezone);

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    return super.close();
  }
}
