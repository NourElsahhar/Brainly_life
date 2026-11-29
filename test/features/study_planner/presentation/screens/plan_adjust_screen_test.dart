import 'package:brainly_life/core/ai/ai_failures.dart';
import 'package:brainly_life/core/ai/ai_widgets.dart';
import 'package:brainly_life/core/errors/result.dart';
import 'package:brainly_life/core/theme/theme.dart';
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
import 'package:brainly_life/features/study_planner/logic/plan_generation_service.dart';
import 'package:brainly_life/features/study_planner/logic/study_plan_payload.dart';
import 'package:brainly_life/features/study_planner/presentation/screens/plan_adjust_screen.dart';
import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

// Thursday 2026-11-19, 12:00 in Cairo.
final _clock = Clock.fixed(DateTime.utc(2026, 11, 19, 10));
const _cairo = 'Africa/Cairo';

const _constraints = PlanConstraints(
  minutesPerWeekday: {1: 120, 2: 120, 3: 120, 4: 120, 5: 120, 6: 120, 7: 120},
  daysOff: {},
  maxSessionMinutes: 45,
  breakMinutes: 10,
);

/// The AI is down: every request fails.
class _FailingGenerationService implements PlanGenerationService {
  int calls = 0;

  @override
  Future<Result<GeneratedPlan>> generate(StudyPlanRequest request) async {
    calls++;
    return Result.failure(AiGatewayFailure(AiErrorCode.providerUnavailable));
  }
}

void main() {
  late MockStudyRepository repository;
  late _FailingGenerationService service;
  late PlanAdjustCubit cubit;

  setUp(() {
    repository = MockStudyRepository(clock: _clock, withSampleData: false);
    service = _FailingGenerationService();
    cubit = PlanAdjustCubit(
      repository,
      generationService: service,
      payloadBuilder: StudyPlanPayloadBuilder(clock: _clock, timezone: _cairo),
    );
  });

  tearDown(() => cubit.close());

  Future<void> addPlan() async {
    final subject = (await repository.addSubject(
      Subject(
        id: '',
        name: 'Physics',
        colorValue: 0xFF3F51B5,
        examDate: DateTime.utc(2026, 11, 26, 7),
        priority: 3,
      ),
    )).dataOrNull!;
    final topic = (await repository.addTopic(
      Topic(
        id: '',
        subjectId: subject.id,
        title: 'Waves',
        difficulty: 3,
        estimatedMinutes: 240,
        status: TopicStatus.notStarted,
        completedMinutes: 0,
      ),
    )).dataOrNull!;
    StudySession session(String id, String dateKey) => StudySession(
      id: id,
      planId: 'plan-1',
      subjectId: subject.id,
      topicId: topic.id,
      dateKey: dateKey,
      startAt: LocalTime.toUtc(dateKey, 17 * 60, timezone: _cairo),
      plannedMinutes: 45,
    );
    await repository.savePlan(
      StudyPlan(
        id: 'plan-1',
        title: 'Study plan',
        startDate: DateKeyUtils.dayBounds('2026-11-14', timezone: _cairo).start,
        endDate: DateKeyUtils.dayBounds('2026-11-25', timezone: _cairo).start,
        generatedBy: PlanGenerator.ai,
        promptVersion: 1,
        constraints: _constraints,
      ),
      // Two are over and never done; one is still to come.
      [
        session('a', '2026-11-16'),
        session('b', '2026-11-17'),
        session('c', '2026-11-21'),
      ],
    );
  }

  Future<void> pumpScreen(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: BlocProvider.value(value: cubit, child: const PlanAdjustView()),
      ),
    );
    cubit.load();
    await tester.pumpAndSettle();
  }

  testWidgets('shows the missed sessions and the choices', (tester) async {
    await addPlan();
    await pumpScreen(tester);

    expect(find.text('You missed 2 sessions.'), findsOneWidget);
    expect(find.text('4 h of study left.'), findsOneWidget);
    expect(
      find.text('Spread missed sessions over the next days'),
      findsOneWidget,
    );
    expect(find.text('Change my available hours'), findsOneWidget);
    expect(find.text('Available from: Thu, 19 Nov'), findsOneWidget);
    expect(find.text('Hours per day'), findsNothing);
  });

  testWidgets('"Change my available hours" shows the hours', (tester) async {
    await addPlan();
    await pumpScreen(tester);

    await tester.tap(find.text('Change my available hours'));
    await tester.pumpAndSettle();

    expect(find.text('Hours per day'), findsOneWidget);
    expect(find.text('Sat'), findsOneWidget);
  });

  testWidgets('an AI failure shows the error card with Try again', (
    tester,
  ) async {
    await addPlan();
    await pumpScreen(tester);

    await tester.scrollUntilVisible(
      find.text('Update remaining sessions'),
      100,
    );
    await tester.tap(find.text('Update remaining sessions'));
    await tester.pumpAndSettle();

    expect(service.calls, 1);
    // The card is at the top; scroll back up to it.
    await tester.scrollUntilVisible(find.byType(AiErrorCard), -100);
    expect(find.byType(AiErrorCard), findsOneWidget);
    // The plan was not touched.
    final sessions = (await repository.getSessionsForPlan('plan-1'))
        .dataOrNull!;
    expect(sessions.map((s) => s.id), ['a', 'b', 'c']);
    expect(sessions.every((s) => s.status == SessionStatus.planned), isTrue);
  });

  testWidgets('without a plan it says so', (tester) async {
    await pumpScreen(tester);

    expect(find.text('No study plan yet'), findsOneWidget);
  });
}
