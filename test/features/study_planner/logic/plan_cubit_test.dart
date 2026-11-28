import 'package:brainly_life/core/errors/failure.dart';
import 'package:brainly_life/core/errors/result.dart';
import 'package:brainly_life/core/utils/date_key_utils.dart';
import 'package:brainly_life/features/study_planner/data/models/plan_constraints_model.dart';
import 'package:brainly_life/features/study_planner/data/models/study_enums.dart';
import 'package:brainly_life/features/study_planner/data/models/study_plan_model.dart';
import 'package:brainly_life/features/study_planner/data/models/study_session_model.dart';
import 'package:brainly_life/features/study_planner/data/models/subject_model.dart';
import 'package:brainly_life/features/study_planner/data/models/topic_model.dart';
import 'package:brainly_life/features/study_planner/data/repositories/mock_study_repository.dart';
import 'package:brainly_life/features/study_planner/data/repositories/study_repository.dart';
import 'package:brainly_life/features/study_planner/logic/local_time.dart';
import 'package:brainly_life/features/study_planner/logic/plan_cubit.dart';
import 'package:brainly_life/features/study_planner/logic/plan_state.dart';
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

// Thursday 2026-11-19, 12:00 in Cairo. With Saturday as the first day,
// the week is Sat 14 – Fri 20 (like design 13).
final _clock = Clock.fixed(DateTime.utc(2026, 11, 19, 10));
const _cairo = 'Africa/Cairo';

class _FailingRepository extends Mock implements StudyRepository {}

const _constraints = PlanConstraints(
  minutesPerWeekday: {1: 120, 2: 120, 3: 120, 4: 120, 5: 120, 6: 120, 7: 120},
  daysOff: {},
  maxSessionMinutes: 60,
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

/// Lets the session stream deliver what it has.
Future<void> _settle() async {
  for (var i = 0; i < 3; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  late MockStudyRepository repository;
  late PlanCubit cubit;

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
        estimatedMinutes: 180,
        status: TopicStatus.notStarted,
        completedMinutes: 0,
      ),
    )).dataOrNull!;
    StudySession fix(StudySession s) =>
        s.copyWith(subjectId: subject.id, topicId: topic.id);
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
        fix(_session('yesterday', '2026-11-18', 17 * 60)),
        fix(_session('today', '2026-11-19', 17 * 60)),
        fix(_session('tomorrow', '2026-11-20', 17 * 60)),
        fix(_session('next-week', '2026-11-22', 17 * 60)),
      ],
    );
  }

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

  StudySession sessionById(String id) =>
      cubit.state.sessions.firstWhere((s) => s.id == id);

  test(
    'shows the week of today, Saturday first, with today selected',
    () async {
      await addPlan();

      await cubit.load();
      await _settle();

      final state = cubit.state;
      expect(state.status, PlanViewStatus.loaded);
      expect(state.weekDays.first, '2026-11-14');
      expect(state.weekDays.last, '2026-11-20');
      expect(state.todayKey, '2026-11-19');
      expect(state.selectedDateKey, '2026-11-19');
      expect(state.sessions.map((s) => s.id), [
        'yesterday',
        'today',
        'tomorrow',
      ]);
      expect(state.selectedSessions.map((s) => s.id), ['today']);
      expect(state.selectedMinutes, 45);
      expect(state.subjectColorsOn('2026-11-19'), [0xFF3F51B5]);
    },
  );

  test('without an active plan the state is noPlan', () async {
    await cubit.load();

    expect(cubit.state.status, PlanViewStatus.noPlan);
  });

  test('a failed load shows the error', () async {
    final failing = _FailingRepository();
    when(() => failing.getActivePlan())
        .thenAnswer((_) async => const Result.failure(NetworkFailure()));
    when(() => failing.getSubjects())
        .thenAnswer((_) async => const Result.success(<Subject>[]));
    when(() => failing.getTopics(subjectId: any(named: 'subjectId')))
        .thenAnswer((_) async => const Result.success(<Topic>[]));
    final failingCubit = PlanCubit(failing, timezone: _cairo, clock: _clock);

    await failingCubit.load();

    expect(failingCubit.state.status, PlanViewStatus.error);
    expect(failingCubit.state.failure, const NetworkFailure());
    await failingCubit.close();
  });

  test('next week and selecting a day of another week', () async {
    await addPlan();
    await cubit.load();
    await _settle();

    cubit.nextWeek();
    await _settle();
    expect(cubit.state.weekDays.first, '2026-11-21');
    expect(cubit.state.selectedDateKey, '2026-11-26');
    expect(cubit.state.sessions.map((s) => s.id), ['next-week']);

    cubit.selectDay('2026-11-18');
    await _settle();
    expect(cubit.state.weekDays.first, '2026-11-14');
    expect(cubit.state.selectedSessions.map((s) => s.id), ['yesterday']);

    cubit.selectDay('2026-11-20');
    expect(cubit.state.selectedSessions.map((s) => s.id), ['tomorrow']);
  });

  test('a session is done by itself when focus reaches its minutes', () async {
    await addPlan();
    await cubit.load();
    await _settle();

    await repository.addActualMinutes(studySessionId: 'today', minutes: 25);
    await repository.addActualMinutes(studySessionId: 'today', minutes: 20);
    await _settle();

    expect(sessionById('today').status, SessionStatus.done);
    expect(sessionById('today').actualMinutes, 45);
  });
}
