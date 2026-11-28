import 'package:brainly_life/features/study_planner/data/models/study_enums.dart';
import 'package:brainly_life/features/study_planner/data/models/study_session_model.dart';
import 'package:brainly_life/features/study_planner/data/models/topic_model.dart';
import 'package:brainly_life/features/study_planner/logic/session_completion.dart';
import 'package:flutter_test/flutter_test.dart';

StudySession _session({
  int actual = 0,
  SessionStatus status = SessionStatus.planned,
}) => StudySession(
  id: 's1',
  planId: 'p1',
  subjectId: 'physics',
  topicId: 'waves',
  dateKey: '2026-11-21',
  startAt: DateTime.utc(2026, 11, 21, 15),
  plannedMinutes: 45,
  actualMinutes: actual,
  status: status,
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
  group('addFocusMinutes', () {
    test('adds the minutes to the session and the topic', () {
      final result = SessionCompletion.addFocusMinutes(
        _session(),
        _topic(),
        25,
      );

      expect(result.session.actualMinutes, 25);
      expect(result.session.status, SessionStatus.planned);
      expect(result.topic.completedMinutes, 25);
      expect(result.topic.status, TopicStatus.inProgress);
    });

    test('the session is done when it reaches its planned minutes', () {
      final result = SessionCompletion.addFocusMinutes(
        _session(actual: 25),
        _topic(completed: 25),
        20,
      );

      expect(result.session.actualMinutes, 45);
      expect(result.session.status, SessionStatus.done);
      expect(result.topic.completedMinutes, 45);
    });

    test('the topic stops at its estimate and is then done', () {
      final result = SessionCompletion.addFocusMinutes(
        _session(),
        _topic(completed: 100),
        45,
      );

      expect(result.topic.completedMinutes, 120);
      expect(result.topic.status, TopicStatus.done);
    });
  });

  group('canFinish', () {
    test('needs at least half of the planned minutes', () {
      // Half of 45 is 22.5, so 23 minutes.
      expect(SessionCompletion.minutesToFinish(_session()), 23);
      expect(SessionCompletion.canFinish(_session()), isFalse);
      expect(SessionCompletion.canFinish(_session(actual: 22)), isFalse);
      expect(SessionCompletion.canFinish(_session(actual: 23)), isTrue);
    });

    test('a missed session with enough minutes can be finished', () {
      final missed = _session(actual: 30, status: SessionStatus.missed);

      expect(SessionCompletion.canFinish(missed), isTrue);
      expect(SessionCompletion.finish(missed).status, SessionStatus.done);
      expect(SessionCompletion.finish(missed).actualMinutes, 30);
    });

    test('a done session cannot be finished again', () {
      expect(
        SessionCompletion.canFinish(
          _session(actual: 45, status: SessionStatus.done),
        ),
        isFalse,
      );
    });
  });
}
