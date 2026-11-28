import 'dart:math' as math;

import 'package:brainly_life/features/study_planner/data/models/study_enums.dart';
import 'package:brainly_life/features/study_planner/data/models/study_session_model.dart';
import 'package:brainly_life/features/study_planner/data/models/topic_model.dart';

/// What "Mark as done" changes. Pure Dart, so it is easy to test.
///
/// The session becomes `done`. Its minutes are the minutes the user really
/// studied (`actualMinutes`, added by the Focus timer), or the planned
/// minutes when nothing was recorded.
///
/// The same minutes are added to the topic's `completedMinutes` (never more
/// than its estimate). The topic is `done` when it reaches its estimate,
/// otherwise `inProgress`. That keeps the remaining work right for the next
/// plan and for adjustments (`PlanAdjuster`, `StudyPlanPayloadBuilder`).
abstract final class SessionCompletion {
  static ({StudySession session, Topic topic}) complete(
    StudySession session,
    Topic topic,
  ) {
    final minutes = session.actualMinutes > 0
        ? session.actualMinutes
        : session.plannedMinutes;
    final completed = math.min(
      topic.estimatedMinutes,
      topic.completedMinutes + minutes,
    );
    return (
      session: session.copyWith(
        status: SessionStatus.done,
        actualMinutes: minutes,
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
