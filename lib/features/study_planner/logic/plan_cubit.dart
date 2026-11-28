import 'dart:async';

import 'package:brainly_life/core/errors/failure.dart';
import 'package:brainly_life/core/errors/result.dart';
import 'package:brainly_life/core/utils/date_key_utils.dart';
import 'package:brainly_life/core/utils/week_utils.dart';
import 'package:brainly_life/features/study_planner/data/models/study_enums.dart';
import 'package:brainly_life/features/study_planner/data/models/study_session_model.dart';
import 'package:brainly_life/features/study_planner/data/repositories/study_repository.dart';
import 'package:brainly_life/features/study_planner/logic/local_time.dart';
import 'package:brainly_life/features/study_planner/logic/plan_state.dart';
import 'package:brainly_life/features/study_planner/logic/plan_validator.dart';
import 'package:brainly_life/features/study_planner/logic/planner_types.dart';
import 'package:brainly_life/features/study_planner/logic/session_completion.dart';
import 'package:clock/clock.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// The weekly study plan (Master Document B.2): a week strip, the sessions
/// of the selected day, and "mark done", "skip" and "reschedule".
///
/// The sessions of the shown week come from a live stream
/// (`watchSessions`), so a change anywhere (this screen, the Focus timer,
/// another device) shows up by itself. The subscription is cancelled when
/// the week changes and in [close].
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

  /// "Mark as done": the session and its topic progress, saved together.
  Future<void> completeSession(StudySession session) async {
    if (session.status != SessionStatus.planned &&
        session.status != SessionStatus.missed) {
      return;
    }
    final topic = state.topics[session.topicId];
    if (topic == null) {
      emit(state.copyWith(actionFailure: const NotFoundFailure()));
      return;
    }

    final done = SessionCompletion.complete(session, topic);
    final result = await _repository.completeSession(done.session, done.topic);
    if (isClosed) return;

    if (result case Failed(:final failure)) {
      emit(state.copyWith(actionFailure: failure));
      return;
    }
    // The stream brings the session; the topic is updated here.
    emit(state.copyWith(topics: {...state.topics, topic.id: done.topic}));
  }

  Future<void> skipSession(StudySession session) async {
    if (session.status != SessionStatus.planned) return;
    await _update(session.copyWith(status: SessionStatus.skipped));
  }

  /// Moves a session to [dateKey] at [startMinute] (minutes after local
  /// midnight). It becomes `planned` again, so a missed or skipped session
  /// can be done later.
  ///
  /// The move is checked with [PlanValidator] against the other sessions of
  /// the plan. When it breaks a rule nothing is saved and
  /// [PlanState.rescheduleProblems] says why.
  Future<void> rescheduleSession(
    StudySession session, {
    required String dateKey,
    required int startMinute,
  }) async {
    final plan = state.plan;
    if (plan == null ||
        session.planId != plan.id ||
        session.status == SessionStatus.done) {
      return;
    }

    final moved = session.copyWith(
      dateKey: dateKey,
      startAt: LocalTime.toUtc(dateKey, startMinute, timezone: _timezone),
      status: SessionStatus.planned,
    );

    final planSessions = await _repository.getSessionsForPlan(plan.id);
    if (isClosed) return;
    if (planSessions case Failed(:final failure)) {
      emit(state.copyWith(actionFailure: failure));
      return;
    }

    final endKey = DateKeyUtils.toDateKey(plan.endDate, timezone: _timezone);
    final validation = PlanValidator(clock: _clock).validate(
      sessions: [moved],
      subjectIds: state.subjects.keys.toSet(),
      topics: state.topics.values.toList(),
      examDateKeys: {
        for (final s in state.subjects.values)
          s.id: DateKeyUtils.toDateKey(s.examDate, timezone: _timezone),
      },
      constraints: plan.constraints,
      days: PlannerDay.range(_todayKey, endKey),
      existingSessions: [
        for (final s in planSessions.dataOrNull!)
          if (s.id != session.id) s,
      ],
    );
    if (!validation.isValid) {
      emit(state.copyWith(rescheduleProblems: validation.types));
      return;
    }

    await _update(moved);
  }

  /// The days a session can move to: today to the last day of the plan.
  List<String> get rescheduleDays {
    final plan = state.plan;
    if (plan == null) return const [];
    final endKey = DateKeyUtils.toDateKey(plan.endDate, timezone: _timezone);
    return [for (final day in PlannerDay.range(_todayKey, endKey)) day.dateKey];
  }

  /// The local start minute of [session] (0 = midnight).
  int startMinuteOf(StudySession session) =>
      LocalTime.minuteOfDay(session.startAt, timezone: _timezone);

  Future<void> _update(StudySession session) async {
    final result = await _repository.updateSession(session);
    if (isClosed) return;
    if (result case Failed(:final failure)) {
      emit(state.copyWith(actionFailure: failure));
    }
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    return super.close();
  }
}
