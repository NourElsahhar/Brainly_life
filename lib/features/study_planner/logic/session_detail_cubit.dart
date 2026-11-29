import 'dart:async';

import 'package:brainly_life/core/errors/result.dart';
import 'package:brainly_life/features/study_planner/data/models/study_session_model.dart';
import 'package:brainly_life/features/study_planner/data/models/subject_model.dart';
import 'package:brainly_life/features/study_planner/data/models/topic_model.dart';
import 'package:brainly_life/features/study_planner/data/repositories/study_repository.dart';
import 'package:brainly_life/features/study_planner/logic/session_actions.dart';
import 'package:brainly_life/features/study_planner/logic/session_detail_state.dart';
import 'package:clock/clock.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class SessionDetailCubit extends Cubit<SessionDetailState> {
  SessionDetailCubit(
    this._repository, {
    required this._timezone,
    this._clock = const Clock(),
  }) : super(const SessionDetailState(status: SessionDetailStatus.loading));

  final StudyRepository _repository;
  final String _timezone;
  final Clock _clock;

  late final SessionActions _actions = SessionActions(
    _repository,
    timezone: _timezone,
    clock: _clock,
  );

  StreamSubscription<Result<StudySession?>>? _subscription;
  String? _sessionId;
  Map<String, Subject> _subjects = const {};
  Map<String, Topic> _topics = const {};

  Future<void> load(String sessionId) async {
    _sessionId = sessionId;
    await _subscription?.cancel();
    emit(const SessionDetailState(status: SessionDetailStatus.loading));

    final planResult = await _repository.getActivePlan();
    final subjectsResult = await _repository.getSubjects();
    final topicsResult = await _repository.getTopics();
    if (isClosed) return;

    final failure =
        planResult.failureOrNull ??
        subjectsResult.failureOrNull ??
        topicsResult.failureOrNull;
    if (failure != null) {
      emit(
        SessionDetailState(status: SessionDetailStatus.error, failure: failure),
      );
      return;
    }

    _subjects = {for (final s in subjectsResult.dataOrNull!) s.id: s};
    _topics = {for (final t in topicsResult.dataOrNull!) t.id: t};
    final plan = planResult.dataOrNull;

    _subscription = _repository.watchSession(sessionId).listen((result) {
      switch (result) {
        case Success(data: null):
          emit(const SessionDetailState(status: SessionDetailStatus.notFound));
        case Success(:final data?):
          emit(
            SessionDetailState(
              status: SessionDetailStatus.loaded,
              session: data,
              subject: _subjects[data.subjectId],
              topic: _topics[data.topicId],
              plan: plan?.id == data.planId ? plan : null,
              todayKey: _actions.todayKey,
              busy: state.busy,
            ),
          );
        case Failed(:final failure):
          if (state.status == SessionDetailStatus.loaded) {
            emit(state.copyWith(actionFailure: failure));
          } else {
            emit(
              SessionDetailState(
                status: SessionDetailStatus.error,
                failure: failure,
              ),
            );
          }
      }
    });
  }

  Future<void> retry() async {
    final id = _sessionId;
    if (id != null) await load(id);
  }

  List<String> get rescheduleDays {
    final plan = state.plan;
    return plan == null ? const [] : _actions.rescheduleDays(plan);
  }

  int startMinuteOf(StudySession session) => _actions.startMinuteOf(session);

  Future<void> finish() => _run(_actions.finish);

  Future<void> skip() => _run(_actions.skip);

  Future<void> saveNotes(String notes) =>
      _run((session) => _actions.saveNotes(session, notes));

  Future<void> reschedule({
    required String dateKey,
    required int startMinute,
  }) => _run(
    (session) => _actions.reschedule(
      session,
      dateKey: dateKey,
      startMinute: startMinute,
    ),
  );

  Future<void> _run(
    Future<SessionActionOutcome> Function(StudySession) action,
  ) async {
    final session = state.session;
    if (session == null || state.busy) return;

    emit(state.copyWith(busy: true));
    final outcome = await action(session);
    if (isClosed) return;

    emit(switch (outcome) {
      ActionRefused(:final problems) => state.copyWith(
        busy: false,
        rescheduleProblems: problems,
      ),
      ActionFailed(:final failure) => state.copyWith(
        busy: false,
        actionFailure: failure,
      ),
      ActionSaved() || ActionNotAllowed() => state.copyWith(busy: false),
    });
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    return super.close();
  }
}
