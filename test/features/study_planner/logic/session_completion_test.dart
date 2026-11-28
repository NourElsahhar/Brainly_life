import 'package:brainly_life/features/study_planner/data/models/study_enums.dart';
import 'package:brainly_life/features/study_planner/data/models/study_session_model.dart';
import 'package:brainly_life/features/study_planner/data/models/topic_model.dart';
import 'package:brainly_life/features/study_planner/logic/session_completion.dart';
import 'package:flutter_test/flutter_test.dart';

StudySession _session({int actual = 0}) => StudySession(
  id: 's1',
  planId: 'p1',
  subjectId: 'physics',
  topicId: 'waves',
  dateKey: '2026-11-21',
  startAt: DateTime.utc(2026, 11, 21, 15),
  plannedMinutes: 45,
  actualMinutes: actual,
);

Topic _topic({int completed = 0, int estimated = 120}) => Topic(
  id: 'waves',
  subjectId: 'physics',
  title: 'Waves',
  difficulty: 3,
  estimatedMinutes: estimated,
  status: completed == 0 ? TopicStatus.notStarted : TopicStatus.inProgress,
  completedMinutes: completed,
);

void main() {
  test('without focus minutes, the planned minutes count', () {
    final result = SessionCompletion.complete(_session(), _topic());

    expect(result.session.status, SessionStatus.done);
    expect(result.session.actualMinutes, 45);
    expect(result.topic.completedMinutes, 45);
    expect(result.topic.status, TopicStatus.inProgress);
  });

  test('minutes from the focus timer are kept', () {
    final result = SessionCompletion.complete(_session(actual: 30), _topic());

    expect(result.session.actualMinutes, 30);
    expect(result.topic.completedMinutes, 30);
  });

  test('reaching the estimate makes the topic done, never more', () {
    final result = SessionCompletion.complete(
      _session(),
      _topic(completed: 100),
    );

    expect(result.topic.completedMinutes, 120);
    expect(result.topic.status, TopicStatus.done);
  });
}
