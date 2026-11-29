import 'package:brainly_life/core/constants/app_strings.dart';
import 'package:brainly_life/core/routes/app_routes.dart';
import 'package:brainly_life/core/theme/theme.dart';
import 'package:brainly_life/core/utils/date_key_utils.dart';
import 'package:brainly_life/core/widgets/widgets.dart';
import 'package:brainly_life/features/study_planner/data/models/study_session_model.dart';
import 'package:brainly_life/features/study_planner/logic/plan_cubit.dart';
import 'package:brainly_life/features/study_planner/logic/plan_state.dart';
import 'package:brainly_life/features/study_planner/presentation/study_planner_paths.dart';
import 'package:brainly_life/features/study_planner/presentation/widgets/plan_preview_widgets.dart';
import 'package:brainly_life/features/study_planner/presentation/widgets/study_plan_widgets.dart';
import 'package:brainly_life/features/study_planner/presentation/widgets/topic_tile.dart';
import 'package:brainly_life/features/study_planner/logic/session_completion.dart';
import 'package:brainly_life/injection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

class StudyPlanScreen extends StatelessWidget {
  const StudyPlanScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<PlanCubit>()..load(),
      child: const StudyPlanView(),
    );
  }
}

class StudyPlanView extends StatelessWidget {
  const StudyPlanView({super.key});

  Future<void> _openAndReload(BuildContext context, String path) async {
    final cubit = context.read<PlanCubit>();
    await context.push<Object?>(path);
    if (!cubit.isClosed) await cubit.load();
  }

  Future<void> _newPlan(BuildContext context) async {
    if (context.read<PlanCubit>().state.plan != null) {
      final ok = await ConfirmDialog.show(
        context,
        title: AppStrings.studyNewPlanConfirmTitle,
        message: AppStrings.studyNewPlanConfirmMessage,
        confirmLabel: AppStrings.studyContinue,
      );
      if (!ok || !context.mounted) return;
    }
    await _openAndReload(context, StudyPlannerPaths.newPlan());
  }

  void _showMessages(BuildContext context, PlanState state) {
    final failure = state.actionFailure;
    if (failure != null) AppSnackBar.error(context, failure.userMessage);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const BaseetAppBar.main(),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Header(
            onSubjects: () =>
                _openAndReload(context, StudyPlannerPaths.subjects),
            onNewPlan: () => _newPlan(context),
          ),
          Expanded(child: _body(context)),
        ],
      ),
    );
  }

  Widget _body(BuildContext context) {
    return BlocConsumer<PlanCubit, PlanState>(
      listenWhen: (previous, current) => current.actionFailure != null,
      listener: _showMessages,
      builder: (context, state) => switch (state.status) {
        PlanViewStatus.loading => const LoadingView(),
        PlanViewStatus.error => ErrorView(
          failure: state.failure!,
          onRetry: context.read<PlanCubit>().load,
        ),
        PlanViewStatus.noPlan => EmptyView(
          icon: Icons.event_note_rounded,
          title: AppStrings.studyNoPlanTitle,
          message: AppStrings.studyNoPlanMessage,
          actionLabel: AppStrings.studyCreatePlan,
          onAction: () => _newPlan(context),
        ),
        PlanViewStatus.loaded => _Week(
          state: state,
          onOpenSession: (session) =>
              context.push<Object?>(StudyPlannerPaths.session(session.id)),
          onStartFocus: (session) => context.push<Object?>(
            AppRoutes.focusPath(studySessionId: session.id),
          ),
          onAdjust: () => _openAndReload(context, StudyPlannerPaths.adjustPlan),
        ),
      },
    );
  }
}

/// "Study plan" with the Subjects and New plan buttons (design 13). Shown
/// in every state: Subjects is needed before the first plan.
class _Header extends StatelessWidget {
  const _Header({required this.onSubjects, required this.onNewPlan});

  final VoidCallback onSubjects;
  final VoidCallback onNewPlan;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenMargin,
        AppSpacing.s2,
        AppSpacing.s2,
        0,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              AppStrings.studyPlanTitle,
              style: context.text.headlineMedium,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          _HeaderAction(
            icon: Icons.menu_book_rounded,
            label: AppStrings.studySubjectsTitle,
            onPressed: onSubjects,
          ),
          _HeaderAction(
            icon: Icons.auto_awesome_rounded,
            label: AppStrings.studyNewPlan,
            onPressed: onNewPlan,
          ),
        ],
      ),
    );
  }
}

/// An icon with its label under it, like the design.
class _HeaderAction extends StatelessWidget {
  const _HeaderAction({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s3,
          vertical: AppSpacing.s2,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: p.primary),
            const SizedBox(height: AppSpacing.s1),
            Text(label, style: context.text.labelMedium),
          ],
        ),
      ),
    );
  }
}

class _Week extends StatelessWidget {
  const _Week({
    required this.state,
    required this.onOpenSession,
    required this.onStartFocus,
    required this.onAdjust,
  });

  final PlanState state;
  final ValueChanged<StudySession> onOpenSession;
  final ValueChanged<StudySession> onStartFocus;
  final VoidCallback onAdjust;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<PlanCubit>();
    final p = context.palette;
    final sessions = state.selectedSessions;
    final dayName = DateFormat('EEEE')
        .format(DateKeyUtils.parse(state.selectedDateKey));
    final summary = sessions.isEmpty
        ? AppStrings.studyDayNoSessions(dayName)
        : AppStrings.studyDaySummary(
            dayName,
            sessions.length,
            formatStudyMinutes(state.selectedMinutes),
          );
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screenMargin),
      children: [
        WeekStrip(
          days: state.weekDays,
          selectedDateKey: state.selectedDateKey,
          todayKey: state.todayKey,
          colorsOf: state.subjectColorsOn,
          onSelect: cubit.selectDay,
          onPrevious: cubit.previousWeek,
          onNext: cubit.nextWeek,
        ),
        const SizedBox(height: AppSpacing.s6),
        Text(summary, style: context.text.titleMedium),
        const SizedBox(height: AppSpacing.s3),
        if (sessions.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.s8),
            child: Text(
              AppStrings.studyNothingPlanned,
              textAlign: TextAlign.center,
              style: context.text.bodyMedium?.copyWith(color: p.textSecondary),
            ),
          ),
        for (final session in sessions) ...[
          PlanSessionCard(
            key: ValueKey(session.id),
            subjectName:
                state.subjects[session.subjectId]?.name ??
                AppStrings.studyUnknownSubject,
            topicTitle:
                state.topics[session.topicId]?.title ??
                AppStrings.studyUnknownTopic,
            timeLabel:
                '${formatClockTime(cubit.startMinuteOf(session))} · '
                '${sessionMinutesLabel(session)}',
            color: Color(
              state.subjects[session.subjectId]?.colorValue ??
                  p.iconMuted.toARGB32(),
            ),
            status: session.status,
            onTap: () => onOpenSession(session),
            onStartFocus: SessionCompletion.canFocus(session)
                ? () => onStartFocus(session)
                : null,
          ),
          const SizedBox(height: AppSpacing.s3),
        ],
        Center(
          child: TextButton.icon(
            onPressed: onAdjust,
            icon: const Icon(Icons.tune_rounded),
            label: const Text(AppStrings.studyAdjustPlan),
          ),
        ),
      ],
    );
  }
}
