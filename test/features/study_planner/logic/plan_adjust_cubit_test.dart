import 'package:brainly_life/core/ai/ai_failures.dart';
import 'package:brainly_life/core/errors/result.dart';
import 'package:brainly_life/core/utils/date_key_utils.dart';
import 'package:brainly_life/features/study_planner/data/models/plan_constraints_model.dart';
import 'package:brainly_life/features/study_planner/data/models/study_enums.dart';
import 'package:brainly_life/features/study_planner/data/models/study_plan_model.dart';
import 'package:brainly_life/features/study_planner/data/models/study_session_model.dart';
import 'package:brainly_life/features/study_planner/data/models/subject_model.dart';
import 'package:brainly_life/features/study_planner/data/models/topic_model.dart';
import 'package:brainly_life/features/study_planner/data/repositories/mock_study_repository.dart';
import 'package:brainly_life/features/study_planner/logic/local_time.dart';
import 'package:brainly_life/features/study_planner/logic/plan_adjust_cubit.dart';
import 'package:brainly_life/features/study_planner/logic/plan_adjust_state.dart';
import 'package:brainly_life/features/study_planner/logic/plan_generation_service.dart';
import 'package:brainly_life/features/study_planner/logic/study_plan_payload.dart';
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';

// Thursday 2026-11-19, 12:00 in Cairo.
final _clock = Clock.fixed(DateTime.utc(2026, 11, 19, 10));
const _cairo = 'Africa/Cairo';

const _constraints = PlanConstraints(
  minutesPerWeekday: {1: 120, 2: 120, 3: 120, 4: 120, 5: 120, 6: 120, 7: 120},
  daysOff: {5},
  maxSessionMinutes: 45,
  breakMinutes: 10,
);

/// Remembers the request and answers with [answer].
class _FakeGenerationService implements PlanGenerationService {
  _FakeGenerationService(this.answer);

  Result<GeneratedPlan> Function(StudyPlanRequest request) answer;
  StudyPlanRequest? last;
  int calls = 0;

  @override
  Future<Result<GeneratedPlan>> generate(StudyPlanRequest request) async {
    last = request;
    calls++;
    return answer(request);
  }
}

void main() {
  late MockStudyRepository repository;
  late _FakeGenerationService service;
  late PlanAdjustCubit cubit;
  late Subject physics;
  late Topic waves;

  StudySession session(
    String id,
    String dateKey,
    int hour, {
    SessionStatus status = SessionStatus.planned,
  }) => StudySession(
    id: id,
    planId: 'plan-1',
    subjectId: physics.id,
    topicId: waves.id,
    dateKey: dateKey,
    startAt: LocalTime.toUtc(dateKey, hour * 60, timezone: _cairo),
    plannedMinutes: 45,
    status: status,
  );

  final plan = StudyPlan(
    id: 'plan-1',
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
        estimatedMinutes: 300,
        status: TopicStatus.inProgress,
        completedMinutes: 60,
      ),
    )).dataOrNull!;
    service = _FakeGenerationService(
      (request) => Result.success(
        GeneratedPlan(
          plan: request.basePlan!,
          sessions: const [],
          request: request,
        ),
      ),
    );
    cubit = PlanAdjustCubit(
      repository,
      generationService: service,
      payloadBuilder: StudyPlanPayloadBuilder(clock: _clock, timezone: _cairo),
    );
  });

  tearDown(() => cubit.close());

  Future<void> savePlan() => repository.savePlan(plan, [
    session('done', '2026-11-16', 17, status: SessionStatus.done),
    session('missed', '2026-11-17', 17, status: SessionStatus.missed),
    session('over', '2026-11-18', 17),
    session('later', '2026-11-20', 17),
  ]);

  test('counts missed sessions and starts from the plan hours', () async {
    await savePlan();

    await cubit.load();

    final state = cubit.state;
    expect(state.status, PlanAdjustStatus.editing);
    // One already missed, one planned session that is over.
    expect(state.missedCount, 2);
    expect(state.remainingMinutes, 240);
    expect(state.option, AdjustOption.spreadMissed);
    // Friday (5) is a day off in the plan.
    expect(state.minutesPerWeekday[5], 0);
    expect(state.minutesPerWeekday[1], 120);
    expect(state.availableFrom, '2026-11-19');
    expect(state.lastDay, '2026-11-25');
  });

  test('without an active plan there is nothing to adjust', () async {
    await cubit.load();

    expect(cubit.state.status, PlanAdjustStatus.noPlan);
  });

  test('a plan whose topics are done has nothing to adjust', () async {
    await savePlan();
    await repository.updateTopic(
      waves.copyWith(completedMinutes: 300, status: TopicStatus.done),
    );

    await cubit.load();

    expect(cubit.state.status, PlanAdjustStatus.nothingToAdjust);
  });

  test('"spread" sends the plan hours in adjust mode', () async {
    await savePlan();
    await cubit.load();

    await cubit.generate();

    final request = service.last!;
    expect(request.payload['mode'], 'adjust');
    expect(request.constraints, _constraints);
    expect(request.adjustment!.removedSessionIds, ['later']);
    expect(cubit.state.status, PlanAdjustStatus.generated);
    expect(cubit.state.result?.plan.id, 'plan-1');
  });

  test('"change hours" sends the new hours; 0 becomes a day off', () async {
    await savePlan();
    await cubit.load();

    cubit
      ..selectOption(AdjustOption.changeHours)
      ..setDayMinutes(5, 90)
      ..setDayMinutes(6, 0)
      ..setAvailableFrom('2026-11-21');
    await cubit.generate();

    final constraints = service.last!.constraints;
    expect(constraints.minutesPerWeekday[5], 90);
    expect(constraints.daysOff, {6});
    expect(service.last!.payload['startDate'], '2026-11-21');
  });

  test('"available from" stays inside today and the plan end', () async {
    await savePlan();
    await cubit.load();

    cubit
      ..setAvailableFrom('2026-11-10')
      ..setAvailableFrom('2026-12-30');

    expect(cubit.state.availableFrom, '2026-11-19');
  });

  test('an AI failure changes nothing and allows a retry', () async {
    await savePlan();
    service.answer = (_) =>
        Result.failure(AiGatewayFailure(AiErrorCode.providerUnavailable));
    await cubit.load();

    await cubit.generate();

    expect(cubit.state.status, PlanAdjustStatus.generateFailed);
    expect(cubit.state.failure, isA<AiGatewayFailure>());
    expect(cubit.state.canGenerate, isTrue);
    final sessions = (await repository.getSessionsForPlan('plan-1'))
        .dataOrNull!;
    expect(sessions.map((s) => s.id), containsAll(['over', 'later']));
    expect(
      sessions.firstWhere((s) => s.id == 'over').status,
      SessionStatus.planned,
    );
  });

  test('closing the preview goes back to the options', () async {
    await savePlan();
    await cubit.load();
    await cubit.generate();

    cubit.previewClosed();

    expect(cubit.state.status, PlanAdjustStatus.editing);
    expect(cubit.state.result, isNull);
  });
}
