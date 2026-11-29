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
import 'package:brainly_life/features/study_planner/logic/session_detail_cubit.dart';
import 'package:brainly_life/features/study_planner/presentation/screens/session_detail_screen.dart';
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
  maxSessionMinutes: 60,
  breakMinutes: 10,
);

void main() {
  late MockStudyRepository repository;
  late SessionDetailCubit cubit;

  setUp(() {
    repository = MockStudyRepository(clock: _clock, withSampleData: false);
    cubit = SessionDetailCubit(repository, timezone: _cairo, clock: _clock);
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
        title: 'Chapter 3 - Motion',
        difficulty: 3,
        estimatedMinutes: 180,
        status: TopicStatus.notStarted,
        completedMinutes: 0,
      ),
    )).dataOrNull!;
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
      [
        StudySession(
          id: 'today',
          planId: 'plan-1',
          subjectId: subject.id,
          topicId: topic.id,
          dateKey: '2026-11-19',
          startAt: LocalTime.toUtc('2026-11-19', 17 * 60, timezone: _cairo),
          plannedMinutes: 45,
        ),
      ],
    );
  }

  Future<void> pumpScreen(WidgetTester tester, String sessionId) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: BlocProvider.value(
          value: cubit,
          child: const SessionDetailView(),
        ),
      ),
    );
    // The mock repository answers with microtasks, which pump runs.
    cubit.load(sessionId);
    await tester.pumpAndSettle();
  }

  testWidgets('shows the session like design 17', (tester) async {
    await addPlan();
    await pumpScreen(tester, 'today');

    expect(find.text('Physics'), findsOneWidget);
    expect(find.text('Chapter 3 - Motion'), findsOneWidget);
    expect(find.text('Today · Thu, 19 Nov'), findsOneWidget);
    expect(find.text('5:00 PM – 5:45 PM'), findsOneWidget);
    expect(find.text('Planned: 45 min'), findsOneWidget);
    expect(find.text('Planned'), findsOneWidget);
    expect(find.text('Start focus session'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Skip session'), 100);
    expect(find.text('Skip session'), findsOneWidget);
    expect(find.textContaining('Finish opens after 23 min'), findsOneWidget);
  });

  testWidgets('Finish works after half of the session with focus', (
    tester,
  ) async {
    await addPlan();
    await pumpScreen(tester, 'today');

    // Disabled: nothing studied yet.
    await tester.tap(find.text('Finish'));
    await tester.pumpAndSettle();
    expect(find.text('Planned'), findsOneWidget);

    // The Focus timer (M4) records 25 minutes through the port.
    await repository.addActualMinutes(studySessionId: 'today', minutes: 25);
    await tester.pumpAndSettle();
    expect(find.text('Studied: 25 min'), findsOneWidget);

    await tester.tap(find.text('Finish'));
    await tester.pumpAndSettle();

    expect(find.text('Done'), findsOneWidget);
    expect(find.text('Start focus session'), findsNothing);
    expect(find.text('Finish'), findsNothing);
  });

  testWidgets('Skip asks first', (tester) async {
    await addPlan();
    await pumpScreen(tester, 'today');

    await tester.scrollUntilVisible(find.text('Skip session'), 100);
    await tester.tap(find.text('Skip session'));
    await tester.pumpAndSettle();
    expect(find.text('Skip this session?'), findsOneWidget);

    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();

    expect(find.text('Skipped'), findsOneWidget);
  });

  testWidgets('notes are added from the sheet', (tester) async {
    await addPlan();
    await pumpScreen(tester, 'today');
    expect(find.text('Add what to cover or remember.'), findsOneWidget);

    await tester.tap(find.byTooltip('Edit notes'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Solve 10 problems.');
    await tester.tap(find.text('Save notes'));
    await tester.pumpAndSettle();

    expect(find.text('Solve 10 problems.'), findsOneWidget);
  });

  testWidgets('a removed session says so', (tester) async {
    await pumpScreen(tester, 'nope');

    expect(find.text('Session not found'), findsOneWidget);
  });
}
