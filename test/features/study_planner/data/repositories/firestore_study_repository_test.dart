import 'dart:async';

import 'package:brainly_life/core/errors/failure.dart';
import 'package:brainly_life/core/errors/result.dart';
import 'package:brainly_life/features/study_planner/data/datasources/study_remote_data_source.dart';
import 'package:brainly_life/features/study_planner/data/models/plan_constraints_model.dart';
import 'package:brainly_life/features/study_planner/data/models/study_enums.dart';
import 'package:brainly_life/features/study_planner/data/models/study_plan_model.dart';
import 'package:brainly_life/features/study_planner/data/models/study_session_model.dart';
import 'package:brainly_life/features/study_planner/data/models/subject_model.dart';
import 'package:brainly_life/features/study_planner/data/models/topic_model.dart';
import 'package:brainly_life/features/study_planner/data/repositories/firestore_study_repository.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockDataSource extends Mock implements StudyRemoteDataSource {}

typedef _Change = SessionAndTopic Function(StudySession session, Topic? topic);

final _now = DateTime.utc(2026, 11, 16, 8);

Subject _subject(String id, {required int examDay}) => Subject(
  id: id,
  name: id,
  colorValue: 0xFF123456,
  examDate: DateTime.utc(2026, 12, examDay),
  priority: 2,
);

Topic _topic({int estimated = 90, int completed = 0}) => Topic(
  id: 't1',
  subjectId: 's1',
  title: 'TCP',
  difficulty: 3,
  estimatedMinutes: estimated,
  status: TopicStatus.notStarted,
  completedMinutes: completed,
);

StudyPlan _plan(String id, {int startDay = 16}) => StudyPlan(
  id: id,
  title: 'Plan',
  startDate: DateTime.utc(2026, 11, startDay),
  endDate: DateTime.utc(2026, 11, 30),
  generatedBy: PlanGenerator.ai,
  promptVersion: 1,
  constraints: PlanConstraints(
    minutesPerWeekday: {for (var d = 1; d <= 7; d++) d: 120},
    daysOff: const {},
    maxSessionMinutes: 60,
    breakMinutes: 10,
  ),
);

StudySession _session(
  String id, {
  String planId = 'p1',
  int hour = 9,
  SessionStatus status = SessionStatus.planned,
  int planned = 60,
  int actual = 0,
}) => StudySession(
  id: id,
  planId: planId,
  subjectId: 's1',
  topicId: 't1',
  dateKey: '2026-11-17',
  startAt: DateTime.utc(2026, 11, 17, hour),
  plannedMinutes: planned,
  actualMinutes: actual,
  status: status,
);

FirebaseException _firebase(String code) =>
    FirebaseException(plugin: 'cloud_firestore', code: code);

void main() {
  late _MockDataSource dataSource;
  late FirestoreStudyRepository repository;

  setUpAll(() {
    registerFallbackValue(_subject('fallback', examDay: 1));
    registerFallbackValue(_topic());
    registerFallbackValue(_plan('fallback'));
    registerFallbackValue(_session('fallback'));
    registerFallbackValue(<StudySession>[]);

    registerFallbackValue(
      (StudySession session, Topic? topic) => (session: session, topic: topic),
    );
  });

  setUp(() {
    dataSource = _MockDataSource();
    repository = FirestoreStudyRepository(
      dataSource: dataSource,
      now: () => _now,
    );
  });

  group('subjects and topics', () {
    test('subjects are sorted by exam date, then name', () async {
      when(() => dataSource.getSubjects()).thenAnswer(
        (_) async => [
          _subject('b', examDay: 5),
          _subject('c', examDay: 1),
          _subject('a', examDay: 5),
        ],
      );

      final result = await repository.getSubjects();

      expect(result.dataOrNull!.map((s) => s.id), ['c', 'a', 'b']);
    });

    test('addSubject returns the subject with its new id', () async {
      when(() => dataSource.createSubject(any()))
          .thenAnswer((_) async => 'new');

      final result = await repository.addSubject(
        _subject('ignored', examDay: 1),
      );

      expect(result.dataOrNull!.id, 'new');
      expect(result.dataOrNull!.createdAt, _now);
    });

    test('a missing subject becomes a NotFoundFailure', () async {
      when(() => dataSource.updateSubject(any()))
          .thenThrow(_firebase('not-found'));

      final result = await repository.updateSubject(_subject('x', examDay: 1));

      expect(result.failureOrNull, isA<NotFoundFailure>());
    });

    test('a denied delete becomes a Failure, not an exception', () async {
      when(() => dataSource.deleteTopic(any()))
          .thenThrow(_firebase('permission-denied'));

      final result = await repository.deleteTopic('t1');

      expect(result.isFailure, isTrue);
    });

    test('a timeout becomes a NetworkFailure', () async {
      when(() => dataSource.getTopics(subjectId: any(named: 'subjectId')))
          .thenThrow(TimeoutException('slow'));

      final result = await repository.getTopics();

      expect(result.failureOrNull, isA<NetworkFailure>());
    });
  });

  group('savePlan', () {
    void stubSave() {
      when(
        () => dataSource.savePlan(
          any(),
          any(),
          archivePlanIds: any(named: 'archivePlanIds'),
          deleteSessionIds: any(named: 'deleteSessionIds'),
        ),
      ).thenAnswer((_) async {});
    }

    test('a session of another plan is refused and nothing is saved', () async {
      stubSave();

      final result = await repository.savePlan(_plan('p2'), [
        _session('x', planId: 'p1'),
      ]);

      expect(result.failureOrNull, isA<ValidationFailure>());
      verifyNever(
        () => dataSource.savePlan(
          any(),
          any(),
          archivePlanIds: any(named: 'archivePlanIds'),
          deleteSessionIds: any(named: 'deleteSessionIds'),
        ),
      );
    });

    test(
      'archives the old plan and removes only its planned sessions',
      () async {
        stubSave();
        when(() => dataSource.getActivePlans())
            .thenAnswer((_) async => [_plan('old')]);
        when(() => dataSource.getSessionsForPlan('old')).thenAnswer(
          (_) async => [
            _session('planned', planId: 'old'),
            _session('done', planId: 'old', status: SessionStatus.done),
            _session('missed', planId: 'old', status: SessionStatus.missed),
          ],
        );
        final sessions = [_session('n1', planId: 'new')];

        final result = await repository.savePlan(_plan('new'), sessions);

        expect(result.isSuccess, isTrue);
        verify(
          () => dataSource.savePlan(
            _plan('new'),
            sessions,
            archivePlanIds: ['old'],
            deleteSessionIds: ['planned'],
          ),
        ).called(1);
      },
    );

    test('a failed save is a Failure', () async {
      when(() => dataSource.getActivePlans()).thenAnswer((_) async => []);
      when(
        () => dataSource.savePlan(
          any(),
          any(),
          archivePlanIds: any(named: 'archivePlanIds'),
          deleteSessionIds: any(named: 'deleteSessionIds'),
        ),
      ).thenThrow(_firebase('unavailable'));

      final result = await repository.savePlan(_plan('p1'), []);

      expect(result.isFailure, isTrue);
    });
  });

  group('applyAdjustment', () {
    void stubApply() {
      when(
        () => dataSource.applyAdjustment(
          any(),
          missedSessionIds: any(named: 'missedSessionIds'),
          removedSessionIds: any(named: 'removedSessionIds'),
          newSessions: any(named: 'newSessions'),
        ),
      ).thenAnswer((_) async {});
    }

    test('fails with NotFoundFailure when the plan is not active', () async {
      stubApply();
      when(() => dataSource.getActivePlans()).thenAnswer((_) async => []);

      final result = await repository.applyAdjustment(
        _plan('p1'),
        missedSessions: const [],
        removedSessionIds: const [],
        newSessions: const [],
      );

      expect(result.failureOrNull, isA<NotFoundFailure>());
      verifyNever(
        () => dataSource.applyAdjustment(
          any(),
          missedSessionIds: any(named: 'missedSessionIds'),
          removedSessionIds: any(named: 'removedSessionIds'),
          newSessions: any(named: 'newSessions'),
        ),
      );
    });

    test('sends the missed ids, removed ids and new sessions', () async {
      stubApply();
      when(() => dataSource.getActivePlans())
          .thenAnswer((_) async => [_plan('p1')]);
      final added = [_session('n1')];

      final result = await repository.applyAdjustment(
        _plan('p1'),
        missedSessions: [_session('m1')],
        removedSessionIds: const ['r1'],
        newSessions: added,
      );

      expect(result.isSuccess, isTrue);
      verify(
        () => dataSource.applyAdjustment(
          _plan('p1'),
          missedSessionIds: ['m1'],
          removedSessionIds: ['r1'],
          newSessions: added,
        ),
      ).called(1);
    });
  });

  group('plans and sessions', () {
    test('no active plan is a success with null', () async {
      when(() => dataSource.getActivePlans()).thenAnswer((_) async => []);

      final result = await repository.getActivePlan();

      expect(result.isSuccess, isTrue);
      expect(result.dataOrNull, isNull);
    });

    test('two active plans: the newest one is used', () async {
      when(() => dataSource.getActivePlans()).thenAnswer(
        (_) async => [_plan('old', startDay: 1), _plan('new', startDay: 10)],
      );

      final result = await repository.getActivePlan();

      expect(result.dataOrNull!.id, 'new');
    });

    test(
      'watchSessions sorts every list and turns errors into Failures',
      () async {
        final controller = StreamController<List<StudySession>>();
        when(
          () => dataSource.watchSessions(
            fromDateKey: any(named: 'fromDateKey'),
            toDateKey: any(named: 'toDateKey'),
          ),
        ).thenAnswer((_) => controller.stream);

        final results = <Result<List<StudySession>>>[];
        final subscription = repository
            .watchSessions(fromDateKey: '2026-11-16', toDateKey: '2026-11-22')
            .listen(results.add);
        controller
          ..add([_session('late', hour: 15), _session('early', hour: 8)])
          ..addError(_firebase('permission-denied'));
        await Future<void>.delayed(Duration.zero);

        expect(results.first.dataOrNull!.map((s) => s.id), ['early', 'late']);
        expect(results.last.failureOrNull, isA<PermissionFailure>());
        await subscription.cancel();
        await controller.close();
      },
    );

    test('watchSession when signed out emits one Failure', () async {
      when(() => dataSource.watchSession(any()))
          .thenThrow(FirebaseAuthException(code: 'no-current-user'));

      final results = await repository.watchSession('x').toList();

      expect(results, hasLength(1));
      expect(results.single.isFailure, isTrue);
    });
  });

  group('addActualMinutes (Focus)', () {
    SessionAndTopic? written;

    void stubTransaction(StudySession session, Topic? topic) {
      written = null;
      when(() => dataSource.changeSessionAndTopic(any(), any()))
          .thenAnswer((invocation) async {
            final change = invocation.positionalArguments[1] as _Change;
            written = change(session, topic);
          });
    }

    test('zero minutes is a ValidationFailure and nothing is read', () async {
      final result = await repository.addActualMinutes(
        studySessionId: 's',
        minutes: 0,
      );

      expect(result.failureOrNull, isA<ValidationFailure>());
      verifyNever(() => dataSource.changeSessionAndTopic(any(), any()));
    });

    test('minutes go to the session and the topic', () async {
      stubTransaction(_session('s', planned: 60), _topic(estimated: 90));

      final result = await repository.addActualMinutes(
        studySessionId: 's',
        minutes: 25,
      );

      expect(result.isSuccess, isTrue);
      expect(written!.session.actualMinutes, 25);
      expect(written!.session.status, SessionStatus.planned);
      expect(written!.topic!.completedMinutes, 25);
      expect(written!.topic!.status, TopicStatus.inProgress);
    });

    test('reaching the planned minutes makes the session done', () async {
      stubTransaction(
        _session('s', planned: 60, actual: 40),
        _topic(estimated: 50, completed: 40),
      );

      await repository.addActualMinutes(studySessionId: 's', minutes: 20);

      expect(written!.session.status, SessionStatus.done);
      expect(written!.topic!.completedMinutes, 50);
      expect(written!.topic!.status, TopicStatus.done);
    });

    test('a missing topic still counts the session minutes', () async {
      stubTransaction(_session('s'), null);

      await repository.addActualMinutes(studySessionId: 's', minutes: 10);

      expect(written!.session.actualMinutes, 10);
      expect(written!.topic, isNull);
    });

    test('a missing session is a NotFoundFailure', () async {
      when(() => dataSource.changeSessionAndTopic(any(), any()))
          .thenThrow(_firebase('not-found'));

      final result = await repository.addActualMinutes(
        studySessionId: 'gone',
        minutes: 10,
      );

      expect(result.failureOrNull, isA<NotFoundFailure>());
    });
  });
}
