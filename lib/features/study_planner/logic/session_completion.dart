import 'dart:math' as math;

import 'package:brainly_life/features/study_planner/data/models/study_enums.dart';
import 'package:brainly_life/features/study_planner/data/models/study_session_model.dart';
import 'package:brainly_life/features/study_planner/data/models/topic_model.dart';

/// The rules for when a study session counts as done. Pure Dart, so the
/// repository (Focus minutes) and the Cubit ("Finish session") share them.
///
/// Study time comes from the Focus timer (M4), never from a button:
/// - [addFocusMinutes]: a focus session linked to this study session
///   finished. Its minutes go to the session and to the topic, and the
///   session is done by itself once it reaches its planned minutes.
/// - [canFinish] / [finish]: the user may close a session early, but only
///   after studying at least [minShareToFinish] of it with the timer. This
///   adds no minutes; they were counted when the timer recorded them.
abstract final class SessionCompletion {
  /// Half of the planned time must be studied before "Finish session".
  static const double minShareToFinish = 0.5;

  /// The focus minutes [session] needs before it can be finished early.
  static int minutesToFinish(StudySession session) =>
      (session.plannedMinutes * minShareToFinish).ceil();

  /// Focus minutes count only for sessions that are still open.
  static bool canFocus(StudySession session) =>
      session.status == SessionStatus.planned ||
      session.status == SessionStatus.missed;

  static bool canFinish(StudySession session) =>
      session.status != SessionStatus.done &&
      session.actualMinutes >= minutesToFinish(session);

  /// The session marked done ("Finish session"). Call only when
  /// [canFinish] is true.
  static StudySession finish(StudySession session) =>
      session.copyWith(status: SessionStatus.done);

  /// [minutes] of focus on [session], which is about [topic].
  ///
  /// The topic's `completedMinutes` grows by the same minutes (never past
  /// its estimate) and it becomes `done` at its estimate, otherwise
  /// `inProgress`. That keeps the remaining work right for new plans and
  /// adjustments. The session becomes `done` when its minutes reach the
  /// planned minutes.
  static ({StudySession session, Topic topic}) addFocusMinutes(
    StudySession session,
    Topic topic,
    int minutes,
  ) {
    final actual = session.actualMinutes + minutes;
    final completed = math.min(
      topic.estimatedMinutes,
      topic.completedMinutes + minutes,
    );
    return (
      session: session.copyWith(
        actualMinutes: actual,
        status: actual >= session.plannedMinutes
            ? SessionStatus.done
            : session.status,
      ),
      topic: topic.copyWith(
        completedMinutes: completed,
        status: completed >= topic.estimatedMinutes
            ? TopicStatus.done
            : TopicStatus.inProgress,
      ),
    );
  }
}
