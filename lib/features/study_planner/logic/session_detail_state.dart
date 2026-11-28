import 'package:brainly_life/core/errors/failure.dart';
import 'package:brainly_life/features/study_planner/data/models/study_plan_model.dart';
import 'package:brainly_life/features/study_planner/data/models/study_session_model.dart';
import 'package:brainly_life/features/study_planner/data/models/subject_model.dart';
import 'package:brainly_life/features/study_planner/data/models/topic_model.dart';
import 'package:brainly_life/features/study_planner/logic/plan_validator.dart';
import 'package:equatable/equatable.dart';

enum SessionDetailStatus {
  loading,

  /// The session was deleted (or never existed). The screen says so.
  notFound,

  loaded,

  /// Loading failed. The screen shows the error with a retry button.
  error,
}

/// The Session detail screen (design 17).
class SessionDetailState extends Equatable {
  const SessionDetailState({
    required this.status,
    this.session,
    this.subject,
    this.topic,
    this.plan,
    this.todayKey = '',
    this.busy = false,
    this.failure,
    this.actionFailure,
    this.rescheduleProblems = const {},
  });

  final SessionDetailStatus status;
  final StudySession? session;
  final Subject? subject;
  final Topic? topic;

  /// The active plan, for the days a session can move to. Null when the
  /// session belongs to an older plan (it can no longer be moved).
  final StudyPlan? plan;

  final String todayKey;

  /// A finish, skip or reschedule is being saved. Buttons are disabled.
  final bool busy;

  /// Loading failed (status [SessionDetailStatus.error]).
  final Failure? failure;

  /// One-time messages: an action failed, or a reschedule broke a rule.
  final Failure? actionFailure;
  final Set<PlanViolationType> rescheduleProblems;

  SessionDetailState copyWith({
    SessionDetailStatus? status,
    StudySession? session,
    Subject? subject,
    Topic? topic,
    StudyPlan? plan,
    String? todayKey,
    bool? busy,
    Failure? failure,
    Failure? actionFailure,
    Set<PlanViolationType>? rescheduleProblems,
  }) {
    return SessionDetailState(
      status: status ?? this.status,
      session: session ?? this.session,
      subject: subject ?? this.subject,
      topic: topic ?? this.topic,
      plan: plan ?? this.plan,
      todayKey: todayKey ?? this.todayKey,
      busy: busy ?? this.busy,
      // One-time messages are cleared by any change that does not set them.
      failure: failure,
      actionFailure: actionFailure,
      rescheduleProblems: rescheduleProblems ?? const {},
    );
  }

  @override
  List<Object?> get props => [
    status,
    session,
    subject,
    topic,
    plan,
    todayKey,
    busy,
    failure,
    actionFailure,
    rescheduleProblems,
  ];
}
