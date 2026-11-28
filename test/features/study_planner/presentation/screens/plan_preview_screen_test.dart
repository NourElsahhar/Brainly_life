import 'package:brainly_life/core/theme/theme.dart';
import 'package:brainly_life/features/study_planner/data/models/plan_constraints_model.dart';
import 'package:brainly_life/features/study_planner/data/models/study_enums.dart';
import 'package:brainly_life/features/study_planner/data/models/study_plan_model.dart';
import 'package:brainly_life/features/study_planner/data/models/study_session_model.dart';
import 'package:brainly_life/features/study_planner/data/models/subject_model.dart';
import 'package:brainly_life/features/study_planner/data/models/topic_model.dart';
import 'package:brainly_life/features/study_planner/data/repositories/mock_study_repository.dart';
import 'package:brainly_life/features/study_planner/logic/local_time.dart';
import 'package:brainly_life/features/study_planner/logic/plan_generation_service.dart';
import 'package:brainly_life/features/study_planner/logic/plan_preview_cubit.dart';
import 'package:brainly_life/features/study_planner/logic/plan_preview_state.dart';
import 'package:brainly_life/features/study_planner/logic/study_plan_payload.dart';
import 'package:brainly_life/features/study_planner/presentation/screens/plan_preview_screen.dart';
import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

// Friday 2026-11-20, 12:00 in Cairo.
final _clock = Clock.fixed(DateTime.utc(2026, 11, 20, 10));
const _cairo = 'Africa/Cairo';

final _physics = Subject(
  id: 'physics',
  name: 'Physics',
  colorValue: 0xFF3F51B5,
  examDate: DateTime.utc(2026, 11, 26, 7),
  priority: 3,
);

const _forces = Topic(
  id: 'forces',
  subjectId: 'physics',
  title: 'Forces',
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
      topicId: 'forces',
      dateKey: dateKey,
      startAt: LocalTime.toUtc(dateKey, startMinute, timezone: _cairo),
      plannedMinutes: 45,
    );

GeneratedPlan _generated(List<StudySession> sessions) => GeneratedPlan(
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
  request: StudyPlanPayloadBuilder(clock: _clock, timezone: _cairo).buildNew(
    subjects: [_physics],
    topics: const [_forces],
    constraints: _constraints,
  ),
);

void main() {
  late MockStudyRepository repository;
  late PlanPreviewCubit cubit;
  PlanPreviewResult? result;
  var closed = false;

  setUp(() {
    repository = MockStudyRepository(clock: _clock, withSampleData: false);
    result = null;
    closed = false;
  });

  tearDown(() => cubit.close());

  Future<void> pumpPreview(
    WidgetTester tester,
    List<StudySession> sessions,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    cubit = PlanPreviewCubit(
      repository,
      generated: _generated(sessions),
      timezone: _cairo,
      clock: _clock,
    );
    // The preview is opened on top of another page, like from the wizard,
    // so closing it returns a result.
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                result = await Navigator.of(context).push<PlanPreviewResult>(
                  MaterialPageRoute(
                    builder: (_) => BlocProvider.value(
                      value: cubit,
                      child: const PlanPreviewView(),
                    ),
                  ),
                );
                closed = true;
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('shows the summary, the days and the sessions', (tester) async {
    await pumpPreview(tester, [
      _session('a', '2026-11-21', 17 * 60),
      _session('b', '2026-11-22', 16 * 60),
    ]);

    expect(find.text('Your plan'), findsOneWidget);
    expect(find.text('2 sessions · 1.5 h · 21 Nov – 22 Nov'), findsOneWidget);
    expect(find.text('Sat, 21 Nov'), findsOneWidget);
    expect(find.text('Sun, 22 Nov'), findsOneWidget);
    expect(find.text('Physics · Forces'), findsNWidgets(2));
    expect(find.text('5:00 PM · 45 min'), findsOneWidget);
    expect(find.text('4:00 PM · 45 min'), findsOneWidget);
  });

  testWidgets('removing every session shows the empty state', (tester) async {
    await pumpPreview(tester, [_session('a', '2026-11-21', 17 * 60)]);

    await tester.tap(find.byTooltip('Remove session'));
    await tester.pump();

    expect(find.text('No sessions left'), findsOneWidget);
    expect(cubit.state.canSave, isFalse);
  });

  testWidgets('a problem is shown under its session', (tester) async {
    await pumpPreview(tester, [
      _session('a', '2026-11-21', 9 * 60),
      _session('b', '2026-11-21', 9 * 60 + 15),
    ]);

    expect(find.text('Overlaps another session'), findsWidgets);
    expect(
      find.text('Fix the marked sessions to save the plan.'),
      findsOneWidget,
    );
  });

  testWidgets('Save plan saves', (tester) async {
    await pumpPreview(tester, [_session('a', '2026-11-21', 17 * 60)]);

    await tester.tap(find.text('Save plan'));
    await tester.pumpAndSettle();

    expect(cubit.state.status, PlanPreviewStatus.saved);
    expect(closed, isTrue);
    expect(result, PlanPreviewResult.saved);
    expect((await repository.getActivePlan()).dataOrNull?.id, 'plan-1');
  });

    testWidgets('Regenerate asks, then returns regenerate', (tester) async {
    await pumpPreview(tester, [_session('a', '2026-11-21', 17 * 60)]);

    await tester.tap(find.text('Regenerate'));
    await tester.pumpAndSettle();
    expect(find.text('Make a new plan?'), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.text('New plan'),
      ),
    );
    await tester.pumpAndSettle();

    expect(closed, isTrue);
    expect(result, PlanPreviewResult.regenerate);
  });
}
