import 'package:brainly_life/core/utils/date_key_utils.dart';
import 'package:brainly_life/features/study_planner/data/models/plan_constraints_model.dart';
import 'package:brainly_life/features/study_planner/data/models/study_enums.dart';
import 'package:brainly_life/features/study_planner/data/models/study_plan_model.dart';
import 'package:brainly_life/features/study_planner/data/models/study_session_model.dart';
import 'package:brainly_life/features/study_planner/data/models/subject_model.dart';
import 'package:brainly_life/features/study_planner/data/models/topic_model.dart';
import 'package:brainly_life/features/study_planner/data/repositories/mock_study_repository.dart';
import 'package:brainly_life/features/study_planner/logic/local_time.dart';
import 'package:brainly_life/features/study_planner/logic/plan_validator.dart';
import 'package:brainly_life/core/errors/failure.dart';
import 'package:brainly_life/features/study_planner/logic/session_detail_cubit.dart';
import 'package:brainly_life/features/study_planner/logic/session_detail_state.dart';
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';

// Thursday 2026-11-19, 12:00 in Cairo.
final _clock = Clock.fixed(DateTime.utc(2026, 11, 19, 10));
const _cairo = 'Africa/Cairo';

const _constraints = PlanConstraints(
  minutesPerWeekday: {1: 120, 2: 120, 3: 120, 4: 120, 5: 120, 6: 120, 7: 120},
  daysOff: {},
  maxSessionMinutes: 60,
  breakMinutes: 10,
);

/// Lets the session stream deliver what it has.
Future<void> _settle() async {
  for (var i = 0; i < 3; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  late MockStudyRepository repository;
  late SessionDetailCubit cubit;
  late Subject physics;
  late Topic waves;

  StudySession session(String id, String dateKey, {String plan = 'plan-1'}) =>
      StudySession(
        id: id,
        planId: plan,
        subjectId: physics.id,
        topicId: waves.id,
        dateKey: dateKey,
        startAt: LocalTime.toUtc(dateKey, 17 * 60, timezone: _cairo),
        plannedMinutes: 45,
      );

  StudyPlan plan(String id) => StudyPlan(
    id: id,
    title: 'Study plan',
    startDate: DateKeyUtils.dayBounds('2026-11-14', timezone: _cairo).start,
    endDate: DateKeyUtils.dayBounds('2026-11-25', timezone: _cairo).start,
    generatedBy: PlanGenerator.ai,
    promptVersion: 1,
    constraints: _constraints,
  );

  setUp(() async {
    repository = MockStudyRepository(clock: _clock, withSampleData: false);
    physics = (await repository.addSubject(
      Subject(
        id: '',
        name: 'Physics',
        colorValue: 0xFF3F51B5,
        examDate: DateTime.utc(2026, 11, 26, 7),
        priority: 3,
      ),
    )).dataOrNull!;
    waves = (await repository.addTopic(
      Topic(
        id: '',
        subjectId: physics.id,
        title: 'Waves',
        difficulty: 3,
        estimatedMinutes: 180,
        status: TopicStatus.notStarted,
        completedMinutes: 0,
      ),
    )).dataOrNull!;
    await repository.savePlan(plan('plan-1'), [
      session('yesterday', '2026-11-18'),
      session('today', '2026-11-19'),
      session('tomorrow', '2026-11-20'),
    ]);
    cubit = SessionDetailCubit(repository, timezone: _cairo, clock: _clock);
  });

  tearDown(() => cubit.close());

  Future<void> open(String id) async {
    await cubit.load(id);
    await _settle();
  }

  test('shows the session with its subject, topic and plan', () async {
    await open('today');

    final state = cubit.state;
    expect(state.status, SessionDetailStatus.loaded);
    expect(state.session?.id, 'today');
    expect(state.subject?.name, 'Physics');
    expect(state.topic?.title, 'Waves');
    expect(state.plan?.id, 'plan-1');
    expect(state.todayKey, '2026-11-19');
    expect(cubit.startMinuteOf(state.session!), 17 * 60);
    expect(cubit.rescheduleDays.first, '2026-11-19');
    expect(cubit.rescheduleDays.last, '2026-11-25');
  });

  test('an unknown or deleted session is notFound', () async {
    await open('nope');
    expect(cubit.state.status, SessionDetailStatus.notFound);

    await open('today');
    await repository.deleteSession('today');
    await _settle();
    expect(cubit.state.status, SessionDetailStatus.notFound);
  });

  test('focus minutes show up live; finish needs half of them', () async {
    await open('today');

    await cubit.finish();
    await _settle();
    expect(cubit.state.session?.status, SessionStatus.planned);

    // The Focus timer (M4) records 25 of 45 minutes through the port.
    await repository.addActualMinutes(studySessionId: 'today', minutes: 25);
    await _settle();
    expect(cubit.state.session?.actualMinutes, 25);

    await cubit.finish();
    await _settle();
    expect(cubit.state.session?.status, SessionStatus.done);
    expect(cubit.state.busy, isFalse);
  });

  test('skip marks a planned session skipped', () async {
    await open('tomorrow');

    await cubit.skip();
    await _settle();

    expect(cubit.state.session?.status, SessionStatus.skipped);
  });

  test('a missed session moves to a free time and is planned again', () async {
    await repository.updateSession(
      (await repository.getSessionsForPlan('plan-1')).dataOrNull!
          .firstWhere((s) => s.id == 'yesterday')
          .copyWith(status: SessionStatus.missed),
    );
    await open('yesterday');

    await cubit.reschedule(dateKey: '2026-11-20', startMinute: 19 * 60);
    await _settle();

    final moved = cubit.state.session!;
    expect(moved.dateKey, '2026-11-20');
    expect(cubit.startMinuteOf(moved), 19 * 60);
    expect(moved.status, SessionStatus.planned);
    expect(cubit.state.rescheduleProblems, isEmpty);
  });

  test('a move that breaks a rule is refused and nothing is saved', () async {
    await open('today');

    // 17:15 tomorrow overlaps the 17:00 session.
    await cubit.reschedule(dateKey: '2026-11-20', startMinute: 17 * 60 + 15);
    expect(
      cubit.state.rescheduleProblems,
      contains(PlanViolationType.overlappingSessions),
    );

    // 08:00 today has already passed.
    await cubit.reschedule(dateKey: '2026-11-19', startMinute: 8 * 60);
    expect(
      cubit.state.rescheduleProblems,
      contains(PlanViolationType.sessionInPast),
    );

    await _settle();
    expect(cubit.state.session?.dateKey, '2026-11-19');
    expect(cubit.startMinuteOf(cubit.state.session!), 17 * 60);
  });

  test('notes are saved trimmed, in any status', () async {
    await open('today');

    await cubit.saveNotes('  Solve 10 problems.  ');
    await _settle();

    expect(cubit.state.session?.notes, 'Solve 10 problems.');
  });

  test('notes longer than 500 characters are refused', () async {
    await open('today');

    await cubit.saveNotes('a' * 501);
    await _settle();

    expect(cubit.state.actionFailure, isA<ValidationFailure>());
    expect(cubit.state.session?.notes, '');
  });

  test('a session of an older plan cannot move', () async {
    await repository.savePlan(plan('plan-2'), [
      session('new', '2026-11-21', plan: 'plan-2'),
    ]);
    await open('today');

    expect(cubit.state.plan, isNull);
    expect(cubit.rescheduleDays, isEmpty);
  });
}
