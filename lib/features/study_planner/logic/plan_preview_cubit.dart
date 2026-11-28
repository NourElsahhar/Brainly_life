import 'package:brainly_life/core/errors/failure.dart';
import 'package:brainly_life/core/errors/result.dart';
import 'package:brainly_life/core/utils/date_key_utils.dart';
import 'package:brainly_life/features/study_planner/data/models/study_session_model.dart';
import 'package:brainly_life/features/study_planner/data/models/subject_model.dart';
import 'package:brainly_life/features/study_planner/data/models/topic_model.dart';
import 'package:brainly_life/features/study_planner/data/repositories/study_repository.dart';
import 'package:brainly_life/features/study_planner/logic/local_time.dart';
import 'package:brainly_life/features/study_planner/logic/plan_generation_service.dart';
import 'package:brainly_life/features/study_planner/logic/plan_preview_state.dart';
import 'package:brainly_life/features/study_planner/logic/plan_validator.dart';
import 'package:clock/clock.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Drives the "Your plan" preview (Master Document B.2): the user sees the
/// AI plan grouped by day, can change a session's start time and length or
/// remove it, then saves.
///
/// Every change is checked again with [PlanValidator], with the same rules
/// as the AI answer. "Save plan" works only when the plan is valid, so an
/// invalid plan is never saved. Saving replaces the active plan
/// (`StudyRepository.savePlan` archives the old one).
class PlanPreviewCubit extends Cubit<PlanPreviewState> {
  PlanPreviewCubit(
    this._repository, {
    required this._generated,
    required this._timezone,
    this._clock = const Clock(),
  }) : super(
         const PlanPreviewState(
           status: PlanPreviewStatus.editing,
           sessions: [],
           subjects: {},
           topics: {},
         ),
       ) {
    _emitWith(_sorted(_generated.sessions));
  }

  final StudyRepository _repository;
  final GeneratedPlan _generated;
  final String _timezone;
  final Clock _clock;

  late final Map<String, Subject> _subjects = {
    for (final s in _generated.request.subjects) s.id: s,
  };
  late final Map<String, Topic> _topics = {
    for (final t in _generated.request.topics) t.id: t,
  };

  /// The longest session the user may pick (the wizard's session length).
  int get maxSessionMinutes => _generated.request.constraints.maxSessionMinutes;

  void removeSession(String sessionId) {
    if (state.status != PlanPreviewStatus.editing) return;
    _emitWith([
      for (final s in state.sessions)
        if (s.id != sessionId) s,
    ]);
  }

  /// Moves a session to [startMinute] (minutes after local midnight, same
  /// day) and/or changes its length.
  void updateSession(
    String sessionId, {
    int? startMinute,
    int? plannedMinutes,
  }) {
    if (state.status != PlanPreviewStatus.editing) return;
    _emitWith(
      _sorted([
        for (final s in state.sessions)
          if (s.id != sessionId)
            s
          else
            s.copyWith(
              startAt: startMinute == null
                  ? s.startAt
                  : LocalTime.toUtc(
                      s.dateKey,
                      startMinute,
                      timezone: _timezone,
                    ),
              plannedMinutes: plannedMinutes ?? s.plannedMinutes,
            ),
      ]),
    );
  }

  /// Saves the plan and its sessions. Only when [PlanPreviewState.canSave]:
  /// the plan is checked once more first, in case time passed.
  Future<void> save() async {
    if (!state.canSave) return;
    final sessions = state.sessions;
    final violations = _validate(sessions);
    if (violations.isNotEmpty) {
      _emitWith(sessions);
      return;
    }

    emit(_copy(status: PlanPreviewStatus.saving));
    final result = await _repository.savePlan(_generated.plan, sessions);
    if (isClosed) return;

    switch (result) {
      case Success():
        emit(_copy(status: PlanPreviewStatus.saved));
      case Failed(:final failure):
        emit(_copy(status: PlanPreviewStatus.editing, failure: failure));
    }
  }

  /// The local start minute of [session], for the edit sheet.
  int startMinuteOf(StudySession session) =>
      LocalTime.minuteOfDay(session.startAt, timezone: _timezone);

  /// Today's day key, so the screen can say "Today".
  String get todayKey =>
      DateKeyUtils.toDateKey(_clock.now(), timezone: _timezone);

  void _emitWith(List<StudySession> sessions) {
    emit(
      PlanPreviewState(
        status: PlanPreviewStatus.editing,
        sessions: sessions,
        subjects: _subjects,
        topics: _topics,
        violations: _validate(sessions),
      ),
    );
  }

  PlanPreviewState _copy({
    required PlanPreviewStatus status,
    Failure? failure,
  }) => PlanPreviewState(
    status: status,
    sessions: state.sessions,
    subjects: state.subjects,
    topics: state.topics,
    violations: state.violations,
    failure: failure,
  );

  List<PlanViolation> _validate(List<StudySession> sessions) {
    final request = _generated.request;
    return PlanValidator(clock: _clock)
        .validate(
          sessions: sessions,
          subjectIds: {for (final s in request.subjects) s.id},
          topics: request.topics,
          examDateKeys: {
            for (final s in request.subjects)
              s.id: DateKeyUtils.toDateKey(s.examDate, timezone: _timezone),
          },
          constraints: request.constraints,
          days: request.days,
        )
        .violations;
  }

  static List<StudySession> _sorted(List<StudySession> sessions) =>
      [...sessions]..sort((a, b) => a.startAt.compareTo(b.startAt));
}
