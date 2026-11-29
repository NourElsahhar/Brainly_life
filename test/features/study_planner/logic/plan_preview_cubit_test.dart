import 'package:brainly_life/core/errors/failure.dart';
import 'package:brainly_life/core/errors/result.dart';
import 'package:brainly_life/features/study_planner/data/models/plan_constraints_model.dart';
import 'package:brainly_life/features/study_planner/data/models/study_enums.dart';
import 'package:brainly_life/features/study_planner/data/models/study_plan_model.dart';
import 'package:brainly_life/features/study_planner/data/models/study_session_model.dart';
import 'package:brainly_life/features/study_planner/data/models/subject_model.dart';
import 'package:brainly_life/features/study_planner/data/models/topic_model.dart';
import 'package:brainly_life/features/study_planner/data/repositories/mock_study_repository.dart';
import 'package:brainly_life/features/study_planner/data/repositories/study_repository.dart';
import 'package:brainly_life/features/study_planner/logic/local_time.dart';
import 'package:brainly_life/features/study_planner/logic/plan_generation_service.dart';
import 'package:brainly_life/features/study_planner/logic/plan_preview_cubit.dart';
import 'package:brainly_life/features/study_planner/logic/plan_preview_state.dart';
import 'package:brainly_life/features/study_planner/logic/plan_validator.dart';
import 'package:brainly_life/features/study_planner/logic/study_plan_payload.dart';
import 'package:clock/clock.dart';
import 'package:brainly_life/features/study_planner/logic/plan_adjuster.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

// Friday 2026-11-20, 10:00 UTC = 12:00 in Cairo.
final _clock = Clock.fixed(DateTime.utc(2026, 11, 20, 10));
const _cairo = 'Africa/Cairo';

class _FakeRepository extends Mock implements StudyRepository {}

final _physics = Subject(
  id: 'physics',
  name: 'Physics',
  colorValue: 0xFF3F51B5,
  examDate: DateTime.utc(2026, 11, 26, 7),
  priority: 3,
);

const _waves = Topic(
  id: 'waves',
  subjectId: 'physics',
  title: 'Waves',
  difficulty: 3,
  estimatedMinutes: 120,
  status: TopicStatus.notStarted,
  completedMinutes: 0,
);

const _constraints = PlanConstraints(
  minutesPerWeekday: {1: 90, 2: 90, 3: 90, 4: 90, 5: 90, 6: 90, 7: 90},
  daysOff: {},
  maxSessionMinutes: 45,
  breakMinutes: 10,
);

StudySession _session(String id, String dateKey, int startMinute) =>
    StudySession(
      id: id,
      planId: 'plan-1',
      subjectId: 'physics',
      topicId: 'waves',
      dateKey: dateKey,
      startAt: LocalTime.toUtc(dateKey, startMinute, timezone: _cairo),
      plannedMinutes: 45,
    );

GeneratedPlan _generated(List<StudySession> sessions) {
  final request = StudyPlanPayloadBuilder(clock: _clock, timezone: _cairo)
      .buildNew(
        subjects: [_physics],
        topics: const [_waves],
        constraints: _constraints,
      );
  return GeneratedPlan(
    plan: StudyPlan(
      id: 'plan-1',
      title: 'Study plan',
      startDate: DateTime.utc(2026, 11, 19, 22),
      endDate: DateTime.utc(2026, 11, 24, 22),
      generatedBy: PlanGenerator.ai,
      promptVersion: 1,
      constraints: _constraints,
    ),
    sessions: sessions,
    request: request,
  );
}

void main() {
  late MockStudyRepository repository;

  setUpAll(() {
    registerFallbackValue(_generated(const []).plan);
    registerFallbackValue(<StudySession>[]);
  });

  setUp(() {
    repository = MockStudyRepository(clock: _clock, withSampleData: false);
  });

  PlanPreviewCubit build(
    List<StudySession> sessions, {
    StudyRepository? repo,
  }) => PlanPreviewCubit(
    repo ?? repository,
    generated: _generated(sessions),
    timezone: _cairo,
    clock: _clock,
  );

  test('starts valid, with sessions sorted and grouped by day', () {
    final cubit = build([
      _session('b', '2026-11-21', 17 * 60),
      _session('a', '2026-11-21', 9 * 60),
      _session('c', '2026-11-22', 9 * 60),
    ]);

    final state = cubit.state;
    expect(state.status, PlanPreviewStatus.editing);
    expect(state.sessions.map((s) => s.id), ['a', 'b', 'c']);
    expect(state.sessionsByDay.keys, ['2026-11-21', '2026-11-22']);
    expect(state.sessionsByDay['2026-11-21']!.map((s) => s.id), ['a', 'b']);
    expect(state.totalMinutes, 135);
    expect(state.subjects['physics'], _physics);
    expect(state.topics['waves'], _waves);
    expect(state.isValid, isTrue);
    expect(state.canSave, isTrue);
    cubit.close();
  });

  test('removeSession drops the session; an empty plan cannot be saved', () {
    final cubit = build([_session('a', '2026-11-21', 9 * 60)]);

    cubit.removeSession('a');

    expect(cubit.state.sessions, isEmpty);
    expect(cubit.state.canSave, isFalse);
    cubit.close();
  });

  test('updateSession moves the start on the same day and re-sorts', () {
    final cubit = build([
      _session('a', '2026-11-21', 9 * 60),
      _session('b', '2026-11-21', 11 * 60),
    ]);

    cubit.updateSession('a', startMinute: 18 * 60);

    final moved = cubit.state.sessions.last;
    expect(moved.id, 'a');
    expect(moved.dateKey, '2026-11-21');
    expect(cubit.startMinuteOf(moved), 18 * 60);
    expect(cubit.state.isValid, isTrue);
    cubit.close();
  });

  test('an edit that breaks the rules is reported and blocks saving', () {
    final cubit = build([
      _session('a', '2026-11-21', 9 * 60),
      _session('b', '2026-11-21', 11 * 60),
    ]);

    // Overlaps with "b".
    cubit.updateSession('a', startMinute: 11 * 60 + 15);

    expect(
      cubit.state.problemsOf('a').union(cubit.state.problemsOf('b')),
      contains(PlanViolationType.overlappingSessions),
    );
    expect(cubit.state.canSave, isFalse);
    cubit.close();
  });

  test('a longer session over the daily limit is a day problem', () {
    final cubit = build([
      _session('a', '2026-11-21', 9 * 60),
      _session('b', '2026-11-21', 11 * 60),
    ]);

    // The day limit is 90 min: 45 + 60 = 105 is over it.
    cubit.updateSession('b', plannedMinutes: 60);

    expect(
      cubit.state.dayProblemsOf('2026-11-21'),
      contains(PlanViolationType.dailyLimitExceeded),
    );
    expect(cubit.state.canSave, isFalse);
    cubit.close();
  });

  test('a session moved into the past is reported', () {
    // Today 2026-11-20, now is 12:00 Cairo.
    final cubit = build([_session('a', '2026-11-20', 15 * 60)]);

    cubit.updateSession('a', startMinute: 8 * 60);

    expect(
      cubit.state.problemsOf('a'),
      contains(PlanViolationType.sessionInPast),
    );
    cubit.close();
  });

  test('save stores the plan and its sessions, then says saved', () async {
    final cubit = build([
      _session('a', '2026-11-21', 9 * 60),
      _session('b', '2026-11-22', 9 * 60),
    ]);
    cubit.removeSession('b');

    await cubit.save();

    expect(cubit.state.status, PlanPreviewStatus.saved);
    final active = (await repository.getActivePlan()).dataOrNull;
    expect(active?.id, 'plan-1');
    final saved = (await repository.getSessionsForPlan('plan-1')).dataOrNull!;
    expect(saved.map((s) => s.id), ['a']);
    await cubit.close();
  });

  test('saving an adjustment updates the active plan', () async {
    // The active plan: one session already over, one later today.
    final plan = _generated(const []).plan;
    await repository.savePlan(plan, [
      _session('past', '2026-11-20', 8 * 60),
      _session('later', '2026-11-20', 18 * 60),
    ]);
    final adjustment = PlanAdjuster(clock: _clock, timezone: _cairo).adjust(
      sessions: (await repository.getSessionsForPlan(plan.id)).dataOrNull!,
      topics: const [_waves],
    );
    final request = StudyPlanPayloadBuilder(clock: _clock, timezone: _cairo)
        .buildAdjust(
          plan: plan,
          adjustment: adjustment,
          subjects: [_physics],
          topics: const [_waves],
          constraints: _constraints,
        );
    final cubit = PlanPreviewCubit(
      repository,
      generated: GeneratedPlan(
        plan: plan,
        sessions: [_session('new', '2026-11-21', 9 * 60)],
        request: request,
      ),
      timezone: _cairo,
      clock: _clock,
    );
    expect(cubit.isAdjustment, isTrue);

    await cubit.save();

    expect(cubit.state.status, PlanPreviewStatus.saved);
    final saved = (await repository.getSessionsForPlan(plan.id)).dataOrNull!;
    expect(
      {for (final s in saved) s.id: s.status},
      {'past': SessionStatus.missed, 'new': SessionStatus.planned},
    );
    expect((await repository.getActivePlan()).dataOrNull?.id, plan.id);
    await cubit.close();
  });

  test('save does nothing while the plan is invalid', () async {
    final repo = _FakeRepository();
    final cubit = build([
      _session('a', '2026-11-21', 9 * 60),
      _session('b', '2026-11-21', 9 * 60),
    ], repo: repo);

    await cubit.save();

    verifyNever(() => repo.savePlan(any(), any()));
    expect(cubit.state.status, PlanPreviewStatus.editing);
    await cubit.close();
  });

  test('a failed save keeps the plan and shows the failure', () async {
    final repo = _FakeRepository();
    const failure = NetworkFailure();
    when(() => repo.savePlan(any(), any()))
        .thenAnswer((_) async => const Result.failure(failure));
    final cubit = build([_session('a', '2026-11-21', 9 * 60)], repo: repo);

    final states = <PlanPreviewState>[];
    final sub = cubit.stream.listen(states.add);
    await cubit.save();
    await Future<void>.delayed(
      Duration.zero,
    ); // let the stream deliver the last state
    await sub.cancel();

    expect(states.map((s) => s.status), [
      PlanPreviewStatus.saving,
      PlanPreviewStatus.editing,
    ]);
    expect(cubit.state.failure, failure);
    expect(cubit.state.sessions, hasLength(1));
    expect(cubit.state.canSave, isTrue);
    await cubit.close();
  });

  test('no edits after saving started', () async {
    final cubit = build([_session('a', '2026-11-21', 9 * 60)]);
    await cubit.save();

    cubit.removeSession('a');

    expect(cubit.state.sessions, hasLength(1));
    await cubit.close();
  });
}
