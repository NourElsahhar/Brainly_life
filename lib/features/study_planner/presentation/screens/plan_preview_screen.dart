import 'package:brainly_life/core/theme/theme.dart';
import 'package:brainly_life/core/widgets/widgets.dart';
import 'package:brainly_life/features/study_planner/data/models/study_session_model.dart';
import 'package:brainly_life/features/study_planner/logic/plan_generation_service.dart';
import 'package:brainly_life/features/study_planner/logic/plan_preview_cubit.dart';
import 'package:brainly_life/features/study_planner/logic/plan_preview_state.dart';
import 'package:brainly_life/features/study_planner/presentation/widgets/plan_preview_widgets.dart';
import 'package:brainly_life/features/study_planner/presentation/widgets/topic_tile.dart';
import 'package:brainly_life/injection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// What the preview tells the wizard when it closes. Closing with back
/// gives null: the wizard stays on step 2.
enum PlanPreviewResult {
  /// The plan was saved. The wizard closes too.
  saved,

  /// The user wants a new plan with the same choices.
  regenerate,
}

/// "Your plan" (design 21): the AI plan before it is saved.
class PlanPreviewScreen extends StatelessWidget {
  const PlanPreviewScreen({super.key, required this.generated});

  final GeneratedPlan generated;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<PlanPreviewCubit>(param1: generated),
      child: const PlanPreviewView(),
    );
  }
}

class PlanPreviewView extends StatelessWidget {
  const PlanPreviewView({super.key});

  void _onStateChanged(BuildContext context, PlanPreviewState state) {
    if (state.status == PlanPreviewStatus.saved) {
      Navigator.of(context).pop(PlanPreviewResult.saved);
      return;
    }
    final failure = state.failure;
    if (failure != null) AppSnackBar.error(context, failure.userMessage);
  }

  /// Leaving drops the plan, and a new one uses another AI request, so ask
  /// first.
  Future<void> _leave(BuildContext context) async {
    final leave = await ConfirmDialog.show(
      context,
      title: 'Leave without saving?',
      message:
          'This plan is not saved yet. Making a new one uses another of '
          "today's AI plans.",
      confirmLabel: 'Leave',
      cancelLabel: 'Stay',
      isDestructive: true,
    );
    if (leave && context.mounted) Navigator.of(context).pop();
  }

  Future<void> _regenerate(BuildContext context) async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Make a new plan?',
      message:
          'The AI makes a new plan with the same choices. Your changes to '
          'this one are lost.',
      // Short labels: both buttons must fit on a small phone.
      confirmLabel: 'New plan',
      cancelLabel: 'Keep',
    );
    if (confirmed && context.mounted) {
      Navigator.of(context).pop(PlanPreviewResult.regenerate);
    }
  }

  Future<void> _edit(BuildContext context, StudySession session) async {
    final cubit = context.read<PlanPreviewCubit>();
    final edit = await showSessionEditSheet(
      context,
      title: _titleOf(cubit.state, session),
      startMinute: cubit.startMinuteOf(session),
      minutes: session.plannedMinutes,
      maxMinutes: cubit.maxSessionMinutes,
    );
    if (edit == null) return;
    cubit.updateSession(
      session.id,
      startMinute: edit.startMinute,
      plannedMinutes: edit.minutes,
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<PlanPreviewCubit, PlanPreviewState>(
      listenWhen: (previous, current) =>
          previous.status != current.status ||
          previous.failure != current.failure,
      listener: _onStateChanged,
      builder: (context, state) {
        final saving = state.status != PlanPreviewStatus.editing;
        return PopScope(
          // Back asks first (see _leave). After saving the screen closes.
          canPop: state.status == PlanPreviewStatus.saved,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && !saving) _leave(context);
          },
          child: Scaffold(
            appBar: AppBar(
              leading: IconButton(
                tooltip: 'Back',
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: saving ? null : () => _leave(context),
              ),
              title: Text(
                context.read<PlanPreviewCubit>().isAdjustment
                    ? 'Your adjusted plan'
                    : 'Your plan',
              ),
            ),
            body: Column(
              children: [
                Expanded(
                  child: _PlanList(state: state, onEdit: _edit),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.screenMargin,
                      AppSpacing.s2,
                      AppSpacing.screenMargin,
                      AppSpacing.s4,
                    ),
                    child: _Buttons(
                      state: state,
                      onRegenerate: saving ? null : () => _regenerate(context),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _PlanList extends StatelessWidget {
  const _PlanList({required this.state, required this.onEdit});

  final PlanPreviewState state;
  final Future<void> Function(BuildContext, StudySession) onEdit;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<PlanPreviewCubit>();
    final p = context.palette;
    final editing = state.status == PlanPreviewStatus.editing;
    final days = state.sessionsByDay;

    if (days.isEmpty) {
      return const EmptyView(
        icon: Icons.event_busy_rounded,
        title: 'No sessions left',
        message:
            'Regenerate to get a new plan, or go back to change your '
            'choices.',
      );
    }

    final todayKey = cubit.todayKey;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screenMargin),
      children: [
        PlanSummaryBanner(text: _summary(state)),
        for (final entry in days.entries) ...[
          const SizedBox(height: AppSpacing.s6),
          Text(
            entry.key == todayKey
                ? 'Today · ${formatDayLabel(entry.key)}'
                : formatDayLabel(entry.key),
            style: context.text.titleLarge,
          ),
          for (final type in state.dayProblemsOf(entry.key))
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.s1),
              child: Text(
                planProblemLabel(type),
                style: context.text.bodySmall?.copyWith(color: p.error),
              ),
            ),
          for (final session in entry.value) ...[
            const SizedBox(height: AppSpacing.s3),
            PreviewSessionTile(
              title: _titleOf(state, session),
              subtitle:
                  '${formatClockTime(cubit.startMinuteOf(session))} · '
                  '${session.plannedMinutes} min',
              color: Color(
                state.subjects[session.subjectId]?.colorValue ??
                    p.iconMuted.toARGB32(),
              ),
              problems: [
                for (final type in state.problemsOf(session.id))
                  planProblemLabel(type),
              ],
              onEdit: editing ? () => onEdit(context, session) : null,
              onRemove: editing ? () => cubit.removeSession(session.id) : null,
            ),
          ],
        ],
      ],
    );
  }

  /// "18 sessions · 14 h · 21 Nov – 2 Dec".
  static String _summary(PlanPreviewState state) {
    final count = state.sessions.length;
    final first = formatShortDate(state.sessions.first.dateKey);
    final last = formatShortDate(state.sessions.last.dateKey);
    return [
      '$count ${count == 1 ? 'session' : 'sessions'}',
      formatStudyMinutes(state.totalMinutes),
      first == last ? first : '$first – $last',
    ].join(' · ');
  }
}

class _Buttons extends StatelessWidget {
  const _Buttons({required this.state, required this.onRegenerate});

  final PlanPreviewState state;
  final VoidCallback? onRegenerate;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (state.sessions.isNotEmpty && !state.isValid) ...[
          Text(
            'Fix the marked sessions to save the plan.',
            style: context.text.bodySmall?.copyWith(color: p.error),
          ),
          const SizedBox(height: AppSpacing.s2),
        ],
        Row(
          children: [
            Expanded(
              child: AppButton(
                label: 'Regenerate',
                type: AppButtonType.secondary,
                onPressed: onRegenerate,
              ),
            ),
            const SizedBox(width: AppSpacing.s3),
            Expanded(
              child: AppButton(
                label: 'Save plan',
                isLoading: state.status == PlanPreviewStatus.saving,
                onPressed: state.canSave
                    ? context.read<PlanPreviewCubit>().save
                    : null,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// "Physics · Forces".
String _titleOf(PlanPreviewState state, StudySession session) {
  final subject = state.subjects[session.subjectId]?.name ?? 'Subject';
  final topic = state.topics[session.topicId]?.title ?? 'Topic';
  return '$subject · $topic';
}
