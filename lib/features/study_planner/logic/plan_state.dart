import 'package:brainly_life/core/errors/failure.dart';
import 'package:brainly_life/features/study_planner/data/models/study_plan_model.dart';
import 'package:brainly_life/features/study_planner/data/models/study_session_model.dart';
import 'package:brainly_life/features/study_planner/data/models/subject_model.dart';
import 'package:brainly_life/features/study_planner/data/models/topic_model.dart';
import 'package:brainly_life/features/study_planner/logic/plan_validator.dart';
import 'package:equatable/equatable.dart';

enum PlanViewStatus {
  loading,

  /// There is no active plan. The screen offers "Create my plan".
  noPlan,

  /// The week is shown.
  loaded,

  /// Loading failed. The screen shows the error with a retry button.
  error,
}

/// The weekly study plan (design 13).
class PlanState extends Equatable {
  const PlanState({
    required this.status,
    this.todayKey = '',
    this.weekDays = const [],
    this.selectedDateKey = '',
    this.plan,
    this.sessions = const [],
    this.subjects = const {},
    this.topics = const {},
    this.failure,
    this.actionFailure,
    this.rescheduleProblems = const {},
  });

  final PlanViewStatus status;
  final String todayKey;

  /// The 7 days shown in the week strip, first day first (the user's
  /// `weekStartDay`, from WeekUtils).
  final List<String> weekDays;

  final String selectedDateKey;

  /// The active plan. Null when there is none.
  final StudyPlan? plan;

  /// The sessions of [weekDays], sorted by start time. Done, skipped and
  /// missed sessions of older plans are included: they are history.
  final List<StudySession> sessions;

  /// By id, to show names and colours.
  final Map<String, Subject> subjects;
  final Map<String, Topic> topics;

  /// Loading failed (status [PlanViewStatus.error]).
  final Failure? failure;

  /// Complete, skip or reschedule failed. The week stays as it was; the
  /// screen shows a snackbar.
  final Failure? actionFailure;

  /// Why the last reschedule was refused (empty when it worked).
  final Set<PlanViolationType> rescheduleProblems;

  List<StudySession> sessionsOn(String dateKey) => [
    for (final s in sessions)
      if (s.dateKey == dateKey) s,
  ];

  List<StudySession> get selectedSessions => sessionsOn(selectedDateKey);

  int get selectedMinutes =>
      selectedSessions.fold(0, (sum, s) => sum + s.plannedMinutes);

  /// The colours of the subjects studied on [dateKey], for the dots in the
  /// week strip (at most 3, no repeats).
  List<int> subjectColorsOn(String dateKey) {
    final colors = <int>[];
    for (final s in sessionsOn(dateKey)) {
      final color = subjects[s.subjectId]?.colorValue;
      if (color != null && !colors.contains(color)) colors.add(color);
      if (colors.length == 3) break;
    }
    return colors;
  }

  PlanState copyWith({
    PlanViewStatus? status,
    String? todayKey,
    List<String>? weekDays,
    String? selectedDateKey,
    StudyPlan? plan,
    List<StudySession>? sessions,
    Map<String, Subject>? subjects,
    Map<String, Topic>? topics,
    Failure? failure,
    Failure? actionFailure,
    Set<PlanViolationType>? rescheduleProblems,
  }) {
    return PlanState(
      status: status ?? this.status,
      todayKey: todayKey ?? this.todayKey,
      weekDays: weekDays ?? this.weekDays,
      selectedDateKey: selectedDateKey ?? this.selectedDateKey,
      plan: plan ?? this.plan,
      sessions: sessions ?? this.sessions,
      subjects: subjects ?? this.subjects,
      topics: topics ?? this.topics,
      // These two are one-time messages: they are cleared by any change
      // that does not set them again.
      failure: failure,
      actionFailure: actionFailure,
      rescheduleProblems: rescheduleProblems ?? const {},
    );
  }

  @override
  List<Object?> get props => [
    status,
    todayKey,
    weekDays,
    selectedDateKey,
    plan,
    sessions,
    subjects,
    topics,
    failure,
    actionFailure,
    rescheduleProblems,
  ];
}
