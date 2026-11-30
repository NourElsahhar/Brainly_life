import 'package:brainly_life/core/ai/ai_failures.dart';
import 'package:brainly_life/core/ai/ai_widgets.dart';
import 'package:brainly_life/core/constants/app_strings.dart';
import 'package:brainly_life/core/theme/theme.dart';
import 'package:brainly_life/core/utils/date_key_utils.dart';
import 'package:brainly_life/core/widgets/widgets.dart';
import 'package:brainly_life/features/study_planner/logic/plan_adjust_cubit.dart';
import 'package:brainly_life/features/study_planner/logic/plan_adjust_state.dart';
import 'package:brainly_life/features/study_planner/logic/plan_generation_service.dart';
import 'package:brainly_life/features/study_planner/presentation/screens/plan_preview_screen.dart';
import 'package:brainly_life/features/study_planner/presentation/study_planner_paths.dart';
import 'package:brainly_life/features/study_planner/presentation/widgets/plan_preview_widgets.dart';
import 'package:brainly_life/features/study_planner/presentation/widgets/plan_wizard_widgets.dart';
import 'package:brainly_life/features/study_planner/presentation/widgets/topic_tile.dart';
import 'package:brainly_life/injection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

/// "Adjust your plan" (designs 22 and 23).
class PlanAdjustScreen extends StatelessWidget {
  const PlanAdjustScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<PlanAdjustCubit>()..load(),
      child: const PlanAdjustView(),
    );
  }
}

class PlanAdjustView extends StatelessWidget {
  const PlanAdjustView({super.key});

  /// The most time one day offers in the hours picker (as in the wizard).
  static const int pickerMaxMinutes = 8 * 60;

  void _onStateChanged(BuildContext context, PlanAdjustState state) {
    final plan = state.result;
    if (state.status != PlanAdjustStatus.generated || plan == null) return;
    _openPreview(context, plan);
  }

  /// Shows the adjusted plan. Saved -> this screen closes too.
  /// Regenerate -> a new answer with the same choices. Back -> the options.
  Future<void> _openPreview(BuildContext context, GeneratedPlan plan) async {
    final cubit = context.read<PlanAdjustCubit>();
    final result = await context.push<PlanPreviewResult>(
      StudyPlannerPaths.planPreview,
      extra: plan,
    );
    if (!context.mounted) return;
    cubit.previewClosed();
    switch (result) {
      case PlanPreviewResult.saved:
        AppSnackBar.success(context, AppStrings.studyPlanUpdated);
        context.pop();
      case PlanPreviewResult.regenerate:
        await cubit.generate();
      case null:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const BaseetAppBar.inner(title: AppStrings.studyAdjustTitle),
      body: BlocConsumer<PlanAdjustCubit, PlanAdjustState>(
        listenWhen: (previous, current) => previous.status != current.status,
        listener: _onStateChanged,
        builder: (context, state) => switch (state.status) {
          PlanAdjustStatus.loading => const LoadingView(),
          PlanAdjustStatus.loadFailed => ErrorView(
            failure: state.failure!,
            onRetry: context.read<PlanAdjustCubit>().load,
          ),
          PlanAdjustStatus.noPlan => EmptyView(
            icon: Icons.event_note_rounded,
            title: AppStrings.studyNoPlanTitle,
            message: AppStrings.studyAdjustNoPlanMessage,
            actionLabel: AppStrings.studyBack,
            onAction: () => context.pop(),
          ),
          PlanAdjustStatus.nothingToAdjust => EmptyView(
            icon: Icons.task_alt_rounded,
            title: AppStrings.studyNothingToAdjustTitle,
            message: AppStrings.studyNothingToAdjustMessage,
            actionLabel: AppStrings.studyBack,
            onAction: () => context.pop(),
          ),
          _ => _Options(state: state),
        },
      ),
    );
  }
}

class _Options extends StatelessWidget {
  const _Options({required this.state});

  final PlanAdjustState state;

  /// Saturday first, as in the wizard.
  static const List<int> _weekOrder = [6, 7, 1, 2, 3, 4, 5];
  static const List<String> _dayNames = AppStrings.studyWeekdaysShort;

  Future<void> _pickHours(BuildContext context, int weekday) async {
    final cubit = context.read<PlanAdjustCubit>();
    final minutes = await showDayHoursPicker(
      context,
      dayName: _dayNames[weekday - 1],
      current: state.minutesPerWeekday[weekday] ?? 0,
      maxMinutes: PlanAdjustView.pickerMaxMinutes,
    );
    if (minutes != null) cubit.setDayMinutes(weekday, minutes);
  }

  Future<void> _pickStart(BuildContext context) async {
    final cubit = context.read<PlanAdjustCubit>();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateKeyUtils.parse(state.availableFrom),
      firstDate: DateKeyUtils.parse(state.todayKey),
      lastDate: DateKeyUtils.parse(state.lastDay),
    );
    if (picked != null) {
      cubit.setAvailableFrom(DateFormat('yyyy-MM-dd').format(picked));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<PlanAdjustCubit>();
    final p = context.palette;
    final busy = state.isBusy;
    final failure = state.failure;

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screenMargin),
      children: [
        _Banner(
          missedCount: state.missedCount,
          remainingMinutes: state.remainingMinutes,
        ),
        const SizedBox(height: AppSpacing.s4),
        if (state.status == PlanAdjustStatus.generateFailed &&
            failure != null) ...[
          AiErrorCard(
            failure: failure,
            onRetry: failure is AiGatewayFailure && !failure.canRetry
                ? null
                : cubit.generate,
          ),
          const SizedBox(height: AppSpacing.s4),
        ],
        _OptionCard(
          label: AppStrings.studySpreadMissed,
          selected: state.option == AdjustOption.spreadMissed,
          onTap: busy
              ? null
              : () => cubit.selectOption(AdjustOption.spreadMissed),
        ),
        const SizedBox(height: AppSpacing.s3),
        _OptionCard(
          label: AppStrings.studyChangeHours,
          selected: state.option == AdjustOption.changeHours,
          onTap: busy
              ? null
              : () => cubit.selectOption(AdjustOption.changeHours),
        ),
        if (state.option == AdjustOption.changeHours) ...[
          const SizedBox(height: AppSpacing.s3),
          WizardSection(
            title: AppStrings.studyHoursPerDay,
            child: Row(
              children: [
                for (final weekday in _weekOrder)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.s1 / 2,
                      ),
                      child: DayHoursTile(
                        dayName: _dayNames[weekday - 1],
                        minutes: state.minutesPerWeekday[weekday] ?? 0,
                        onTap: busy
                            ? () {}
                            : () => _pickHours(context, weekday),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (!state.hasStudyTime) ...[
            const SizedBox(height: AppSpacing.s2),
            Text(
              AppStrings.studyNeedStudyTime,
              style: context.text.bodySmall?.copyWith(color: p.error),
            ),
          ],
        ],
        const SizedBox(height: AppSpacing.s3),
        AppCard(
          compact: true,
          onTap: busy ? null : () => _pickStart(context),
          child: Row(
            children: [
              Icon(Icons.calendar_month_rounded, color: p.primary),
              const SizedBox(width: AppSpacing.s4),
              Expanded(
                child: Text(
                  AppStrings.studyAvailableFrom(
                    formatDayLabel(state.availableFrom),
                  ),
                  style: context.text.bodyLarge,
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: p.iconMuted),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.s6),
        AppButton(
          label: AppStrings.studyUpdateRemaining,
          icon: Icons.auto_awesome_rounded,
          isLoading: busy,
          onPressed: state.canGenerate ? cubit.generate : null,
        ),
        const SizedBox(height: AppSpacing.s2),
        Center(
          child: TextButton(
            onPressed: busy ? null : () => context.pop(),
            child: const Text(AppStrings.studyCancel),
          ),
        ),
      ],
    );
  }
}

/// "You missed 3 sessions." (design 22), or a calm note when none were.
class _Banner extends StatelessWidget {
  const _Banner({required this.missedCount, required this.remainingMinutes});

  final int missedCount;
  final int remainingMinutes;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final missed = missedCount > 0;
    final color = missed ? p.warning : p.primary;
    final title = missed
        ? AppStrings.studyMissedSessions(missedCount)
        : AppStrings.studyOnTrack;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.s5),
      decoration: BoxDecoration(
        color: missed ? p.warningSoft : p.primarySoft,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Row(
        children: [
          Icon(
            missed ? Icons.warning_amber_rounded : Icons.check_circle_outline,
            color: color,
          ),
          const SizedBox(width: AppSpacing.s4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: context.text.titleMedium?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  AppStrings.studyStudyLeft(
                    formatStudyMinutes(remainingMinutes),
                  ),
                  style: context.text.bodyMedium?.copyWith(
                    color: p.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One choice with a radio mark (design 22).
class _OptionCard extends StatelessWidget {
  const _OptionCard({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: AppCard(
        compact: true,
        onTap: onTap,
        child: Row(
          children: [
            Expanded(child: Text(label, style: context.text.titleMedium)),
            Icon(
              selected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              color: selected ? p.primary : p.iconMuted,
            ),
          ],
        ),
      ),
    );
  }
}
