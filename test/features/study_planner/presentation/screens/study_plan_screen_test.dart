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
import 'package:brainly_life/features/study_planner/logic/plan_cubit.dart';
import 'package:brainly_life/features/study_planner/presentation/screens/study_plan_screen.dart';
import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

// Thursday 2026-11-19, 12:00 in Cairo. The week is Sat 14 – Fri 20.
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
  late PlanCubit cubit;

  setUp(() {
    repository = MockStudyRepository(clock: _clock, withSampleData: false);
    cubit = PlanCubit(
      repository,
      timezone: _cairo,
      weekStartDay: DateTime.saturday,
      clock: _clock,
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
        title: 'Forces',
        difficulty: 3,
        estimatedMinutes: 180,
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
      [session('today', '2026-11-19'), session('tomorrow', '2026-11-20')],
    );
  }

  Future<void> pumpScreen(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: BlocProvider.value(value: cubit, child: const StudyPlanView()),
      ),
    );
    // The mock repository answers with microtasks, which pump runs.
    cubit.load();
    await tester.pumpAndSettle();
  }

  testWidgets('without a plan it offers to create one', (tester) async {
    await pumpScreen(tester);

    expect(find.text('No study plan yet'), findsOneWidget);
    expect(find.text('Create my plan'), findsOneWidget);
  });

  testWidgets('shows the week and the sessions of today', (tester) async {
    await addPlan();
    await pumpScreen(tester);

    expect(find.text('14 – 20 Nov'), findsOneWidget);
    expect(find.text('Thursday · 1 session · 45 min'), findsOneWidget);
    expect(find.text('Physics'), findsOneWidget);
    expect(find.text('Forces'), findsOneWidget);
    expect(find.text('5:00 PM · 45 min'), findsOneWidget);
    expect(find.text('Planned'), findsOneWidget);
  });

  testWidgets('tapping a day shows its sessions', (tester) async {
    await addPlan();
    await pumpScreen(tester);

    await tester.tap(find.text('18'));
    await tester.pumpAndSettle();

    expect(find.text('Wednesday · No sessions'), findsOneWidget);
  });

  testWidgets('Finish appears only after half of the session with focus', (
    tester,
  ) async {
    await addPlan();
    await pumpScreen(tester);

    await tester.tap(find.text('Forces'));
    await tester.pumpAndSettle();
    expect(find.text('Start focus session'), findsOneWidget);
    expect(find.textContaining('Finish session'), findsNothing);
    expect(find.textContaining('Study at least 23 min'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10)); // close the sheet
    await tester.pumpAndSettle();

    // The Focus timer (M4) records 25 minutes through the port.
    await repository.addActualMinutes(studySessionId: 'today', minutes: 25);
    await tester.pumpAndSettle();
    expect(find.text('5:00 PM · 25 of 45 min'), findsOneWidget);

    await tester.tap(find.text('Forces'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Finish session (25 of 45 min)'));
    await tester.pumpAndSettle();

    expect(find.text('Done'), findsOneWidget);
    expect(find.byTooltip('Start focus session'), findsNothing);
  });
}
