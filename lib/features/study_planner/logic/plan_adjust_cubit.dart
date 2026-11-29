import 'package:brainly_life/core/errors/result.dart';
import 'package:brainly_life/core/utils/date_key_utils.dart';
import 'package:brainly_life/features/study_planner/data/models/study_enums.dart';
import 'package:brainly_life/features/study_planner/data/models/study_plan_model.dart';
import 'package:brainly_life/features/study_planner/data/models/study_session_model.dart';
import 'package:brainly_life/features/study_planner/data/models/subject_model.dart';
import 'package:brainly_life/features/study_planner/data/models/topic_model.dart';
import 'package:brainly_life/features/study_planner/data/repositories/study_repository.dart';
import 'package:brainly_life/features/study_planner/logic/plan_adjust_state.dart';
import 'package:brainly_life/features/study_planner/logic/plan_adjuster.dart';
import 'package:brainly_life/features/study_planner/logic/plan_generation_service.dart';
import 'package:brainly_life/features/study_planner/logic/study_plan_payload.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// "Adjust your plan" (Master Document B.2, designs 22 and 23).
///
/// [PlanAdjuster] works out what is left: missed sessions, planned
/// sessions to replace, remaining minutes per topic. The AI re-plans it
/// (`studyPlan` feature, `adjust` mode) through [PlanGenerationService],
/// which also validates the answer. The result goes to the preview, and
/// nothing changes until the user saves it there. When the AI fails the
/// current plan stays exactly as it was.
class PlanAdjustCubit extends Cubit<PlanAdjustState> {
  PlanAdjustCubit(
    this._repository, {
    required this._generationService,
    required this._payloadBuilder,
  }) : super(const PlanAdjustState(status: PlanAdjustStatus.loading));

  /// Hours per weekday that can be set (same limit as the wizard).
  static const int maxDayMinutes = 12 * 60;

  final StudyRepository _repository;
  final PlanGenerationService _generationService;
  final StudyPlanPayloadBuilder _payloadBuilder;

  late final PlanAdjuster _adjuster = PlanAdjuster(
    clock: _payloadBuilder.clock,
    timezone: _payloadBuilder.timezone,
  );

  StudyPlan? _plan;
  List<StudySession> _sessions = const [];
  List<Subject> _subjects = const [];
  List<Topic> _topics = const [];

  Future<void> load() async {
    emit(const PlanAdjustState(status: PlanAdjustStatus.loading));

    final planResult = await _repository.getActivePlan();
    final subjectsResult = await _repository.getSubjects();
    final topicsResult = await _repository.getTopics();
    if (isClosed) return;
    final failure =
        planResult.failureOrNull ??
        subjectsResult.failureOrNull ??
        topicsResult.failureOrNull;
    if (failure != null) {
      emit(
        PlanAdjustState(status: PlanAdjustStatus.loadFailed, failure: failure),
      );
      return;
    }

    final plan = planResult.dataOrNull;
    if (plan == null) {
      emit(const PlanAdjustState(status: PlanAdjustStatus.noPlan));
      return;
    }
    final sessionsResult = await _repository.getSessionsForPlan(plan.id);
    if (isClosed) return;
    if (sessionsResult case Failed(:final failure)) {
      emit(
        PlanAdjustState(status: PlanAdjustStatus.loadFailed, failure: failure),
      );
      return;
    }

    _plan = plan;
    _sessions = sessionsResult.dataOrNull!;
    _subjects = subjectsResult.dataOrNull!;
    _topics = topicsResult.dataOrNull!;

    final adjustment = _adjust();
    final today = _payloadBuilder.todayKey;
    final constraints = plan.constraints;
    emit(
      PlanAdjustState(
        status: _canAdjust(adjustment, today)
            ? PlanAdjustStatus.editing
            : PlanAdjustStatus.nothingToAdjust,
        missedCount:
            adjustment.missedSessions.length +
            _sessions.where((s) => s.status == SessionStatus.missed).length,
        remainingMinutes: adjustment.remainingMinutesByTopic.values.fold(
          0,
          (sum, minutes) => sum + minutes,
        ),
        minutesPerWeekday: {
          for (var day = 1; day <= 7; day++)
            day: constraints.daysOff.contains(day)
                ? 0
                : constraints.minutesPerWeekday[day] ?? 0,
        },
        todayKey: today,
        availableFrom: today,
        lastDay: _lastDay(plan, today),
      ),
    );
  }

  void selectOption(AdjustOption option) {
    if (!_canEdit) return;
    emit(state.copyWith(status: PlanAdjustStatus.editing, option: option));
  }

  void setDayMinutes(int weekday, int minutes) {
    if (!_canEdit || weekday < 1 || weekday > 7) return;
    emit(
      state.copyWith(
        status: PlanAdjustStatus.editing,
        minutesPerWeekday: {
          ...state.minutesPerWeekday,
          weekday: minutes.clamp(0, maxDayMinutes),
        },
      ),
    );
  }

  /// The first day new sessions may use, from today to [lastDay].
  void setAvailableFrom(String dateKey) {
    if (!_canEdit ||
        dateKey.compareTo(state.todayKey) < 0 ||
        dateKey.compareTo(state.lastDay) > 0) {
      return;
    }
    emit(
      state.copyWith(status: PlanAdjustStatus.editing, availableFrom: dateKey),
    );
  }

  /// "Update remaining sessions". Only on an explicit tap: every call is an
  /// AI request and counts toward the daily limit.
  Future<void> generate() async {
    final plan = _plan;
    if (plan == null || !state.canGenerate) return;

    // Work it out again: time may have passed since the screen opened.
    final adjustment = _adjust();
    final constraints = state.option == AdjustOption.changeHours
        ? plan.constraints.copyWith(
            minutesPerWeekday: state.minutesPerWeekday,
            daysOff: {
              for (final entry in state.minutesPerWeekday.entries)
                if (entry.value == 0) entry.key,
            },
          )
        : plan.constraints;

    final StudyPlanRequest request;
    try {
      request = _payloadBuilder.buildAdjust(
        plan: plan,
        adjustment: adjustment,
        subjects: _subjects,
        topics: _topics,
        constraints: constraints,
        availableFrom: state.availableFrom,
      );
    } on ArgumentError {
      emit(state.copyWith(status: PlanAdjustStatus.nothingToAdjust));
      return;
    }

    emit(state.copyWith(status: PlanAdjustStatus.generating));
    final result = await _generationService.generate(request);
    if (isClosed) return;
    switch (result) {
      case Success(:final data):
        emit(state.copyWith(status: PlanAdjustStatus.generated, result: data));
      case Failed(:final failure):
        emit(
          state.copyWith(
            status: PlanAdjustStatus.generateFailed,
            failure: failure,
          ),
        );
    }
  }

  /// The preview was closed without saving: back to the options.
  void previewClosed() {
    if (state.status != PlanAdjustStatus.generated) return;
    emit(state.copyWith(status: PlanAdjustStatus.editing));
  }

  bool get _canEdit =>
      state.status == PlanAdjustStatus.editing ||
      state.status == PlanAdjustStatus.generateFailed;

  PlanAdjustment _adjust() =>
      _adjuster.adjust(sessions: _sessions, topics: _topics);

  /// Some topic has work left, and some of its subjects has an exam after
  /// today.
  bool _canAdjust(PlanAdjustment adjustment, String today) {
    if (!adjustment.hasRemainingWork) return false;
    final subjectIds = {
      for (final topic in _topics)
        if (adjustment.remainingMinutesByTopic.containsKey(topic.id))
          topic.subjectId,
    };
    return _subjects.any(
      (s) =>
          subjectIds.contains(s.id) &&
          DateKeyUtils.daysBetween(today, _payloadBuilder.examDateKey(s)) >= 1,
    );
  }

  /// The plan's last day, or today when it is already over.
  String _lastDay(StudyPlan plan, String today) {
    final end = DateKeyUtils.toDateKey(
      plan.endDate,
      timezone: _payloadBuilder.timezone,
    );
    return end.compareTo(today) < 0 ? today : end;
  }
}
