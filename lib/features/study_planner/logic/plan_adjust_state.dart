import 'package:brainly_life/core/errors/failure.dart';
import 'package:brainly_life/features/study_planner/logic/plan_generation_service.dart';
import 'package:equatable/equatable.dart';

enum PlanAdjustStatus {
  loading,

  /// Reading the plan failed. The screen shows the error with a retry.
  loadFailed,

  /// There is no active plan to adjust.
  noPlan,

  /// Every topic of the plan is done, or every exam is over.
  nothingToAdjust,

  /// The user picks how to adjust.
  editing,

  /// Waiting for the AI.
  generating,

  /// The AI answered with a valid plan; the screen opens the preview.
  generated,

  /// The AI failed. The screen shows AiErrorCard with "Try again"; the
  /// current plan is unchanged.
  generateFailed,
}

/// What "Adjust your plan" (design 22) offers.
enum AdjustOption {
  /// Keep the hours; spread the missed and remaining work over the next
  /// days.
  spreadMissed,

  /// Set new hours per weekday first.
  changeHours,
}

class PlanAdjustState extends Equatable {
  const PlanAdjustState({
    required this.status,
    this.option = AdjustOption.spreadMissed,
    this.missedCount = 0,
    this.remainingMinutes = 0,
    this.minutesPerWeekday = const {},
    this.todayKey = '',
    this.availableFrom = '',
    this.lastDay = '',
    this.result,
    this.failure,
  });

  final PlanAdjustStatus status;
  final AdjustOption option;

  /// Sessions of the plan that were not done in time ("You missed 3
  /// sessions"): already missed ones plus planned ones that are over.
  final int missedCount;

  /// Study minutes still left in the plan's topics.
  final int remainingMinutes;

  /// Minutes per weekday (1 = Monday ... 7 = Sunday); 0 is a day off.
  /// Starts from the plan; editable with [AdjustOption.changeHours].
  final Map<int, int> minutesPerWeekday;

  final String todayKey;

  /// The first day new sessions may use ("Available from").
  final String availableFrom;

  /// The last day "Available from" may be: the plan's last day.
  final String lastDay;

  /// The adjusted plan, when [status] is [PlanAdjustStatus.generated].
  final GeneratedPlan? result;

  /// Why loading or the AI failed.
  final Failure? failure;

  bool get isBusy => status == PlanAdjustStatus.generating;

  bool get hasStudyTime => minutesPerWeekday.values.any((m) => m > 0);

  bool get canGenerate =>
      (status == PlanAdjustStatus.editing ||
          status == PlanAdjustStatus.generateFailed) &&
      hasStudyTime;

  PlanAdjustState copyWith({
    PlanAdjustStatus? status,
    AdjustOption? option,
    int? missedCount,
    int? remainingMinutes,
    Map<int, int>? minutesPerWeekday,
    String? todayKey,
    String? availableFrom,
    String? lastDay,
    GeneratedPlan? result,
    Failure? failure,
  }) {
    return PlanAdjustState(
      status: status ?? this.status,
      option: option ?? this.option,
      missedCount: missedCount ?? this.missedCount,
      remainingMinutes: remainingMinutes ?? this.remainingMinutes,
      minutesPerWeekday: minutesPerWeekday ?? this.minutesPerWeekday,
      todayKey: todayKey ?? this.todayKey,
      availableFrom: availableFrom ?? this.availableFrom,
      lastDay: lastDay ?? this.lastDay,
      // Set again by every change that needs them.
      result: result,
      failure: failure,
    );
  }

  @override
  List<Object?> get props => [
    status,
    option,
    missedCount,
    remainingMinutes,
    minutesPerWeekday,
    todayKey,
    availableFrom,
    lastDay,
    result,
    failure,
  ];
}
