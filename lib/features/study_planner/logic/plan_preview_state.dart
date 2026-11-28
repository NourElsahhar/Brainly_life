import 'package:brainly_life/core/errors/failure.dart';
import 'package:brainly_life/features/study_planner/data/models/study_session_model.dart';
import 'package:brainly_life/features/study_planner/data/models/subject_model.dart';
import 'package:brainly_life/features/study_planner/data/models/topic_model.dart';
import 'package:brainly_life/features/study_planner/logic/plan_validator.dart';
import 'package:equatable/equatable.dart';

enum PlanPreviewStatus {
  /// The user looks at the plan, edits or removes sessions.
  editing,

  /// Saving the plan. Block the buttons.
  saving,

  /// Saved. Close the preview and the wizard.
  saved,
}

/// Everything the "Your plan" preview shows.
class PlanPreviewState extends Equatable {
  const PlanPreviewState({
    required this.status,
    required this.sessions,
    required this.subjects,
    required this.topics,
    this.violations = const [],
    this.failure,
  });

  final PlanPreviewStatus status;

  /// The sessions to save, sorted by start time.
  final List<StudySession> sessions;

  /// By id, to show names and colours.
  final Map<String, Subject> subjects;
  final Map<String, Topic> topics;

  /// What is wrong with the plan now (checked after every change).
  final List<PlanViolation> violations;

  /// Saving failed. Show `userMessage` in a snackbar; the plan stays.
  final Failure? failure;

  bool get isValid => violations.isEmpty;

  /// Save needs at least one session and no problems.
  bool get canSave =>
      status == PlanPreviewStatus.editing && sessions.isNotEmpty && isValid;

  int get totalMinutes =>
      sessions.fold(0, (sum, session) => sum + session.plannedMinutes);

  /// The sessions of each day, days in order.
  Map<String, List<StudySession>> get sessionsByDay {
    final result = <String, List<StudySession>>{};
    for (final session in sessions) {
      (result[session.dateKey] ??= []).add(session);
    }
    return result;
  }

  /// The problems of one session (empty when it is fine).
  Set<PlanViolationType> problemsOf(String sessionId) => {
    for (final v in violations)
      if (v.sessionId == sessionId) v.type,
  };

  /// Problems about a whole day, like too many minutes on it.
  Set<PlanViolationType> dayProblemsOf(String dateKey) => {
    for (final v in violations)
      if (v.sessionId == null && v.dateKey == dateKey) v.type,
  };

  @override
  List<Object?> get props => [
    status,
    sessions,
    subjects,
    topics,
    violations,
    failure,
  ];
}
