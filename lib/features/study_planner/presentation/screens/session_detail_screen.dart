import 'package:brainly_life/core/routes/app_routes.dart';
import 'package:brainly_life/core/theme/theme.dart';
import 'package:brainly_life/core/widgets/widgets.dart';
import 'package:brainly_life/features/study_planner/data/models/study_enums.dart';
import 'package:brainly_life/features/study_planner/data/models/study_session_model.dart';
import 'package:brainly_life/features/study_planner/logic/session_completion.dart';
import 'package:brainly_life/features/study_planner/logic/session_detail_cubit.dart';
import 'package:brainly_life/features/study_planner/logic/session_detail_state.dart';
import 'package:brainly_life/features/study_planner/presentation/widgets/plan_preview_widgets.dart';
import 'package:brainly_life/features/study_planner/presentation/widgets/study_plan_widgets.dart';
import 'package:brainly_life/features/study_planner/presentation/widgets/topic_tile.dart';
import 'package:brainly_life/injection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

/// Session detail (design 17): one study session, its focus progress and
/// what can be done with it.
class SessionDetailScreen extends StatelessWidget {
  const SessionDetailScreen({super.key, required this.sessionId});

  final String sessionId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<SessionDetailCubit>()..load(sessionId),
      child: const SessionDetailView(),
    );
  }
}

class SessionDetailView extends StatelessWidget {
  const SessionDetailView({super.key});

  void _showMessages(BuildContext context, SessionDetailState state) {
    final failure = state.actionFailure;
    if (failure != null) {
      AppSnackBar.error(context, failure.userMessage);
    } else if (state.rescheduleProblems.isNotEmpty) {
      AppSnackBar.error(
        context,
        "Can't move it there: "
        '${planProblemLabel(state.rescheduleProblems.first).toLowerCase()}.',
      );
    }
  }

  Future<void> _reschedule(BuildContext context, StudySession session) async {
    final cubit = context.read<SessionDetailCubit>();
    final days = cubit.rescheduleDays;
    if (days.isEmpty) return;
    final choice = await showRescheduleSheet(
      context,
      title: _titleOf(cubit.state),
      days: days,
      dateKey: session.dateKey,
      startMinute: cubit.startMinuteOf(session),
    );
    if (choice == null) return;
    await cubit.reschedule(
      dateKey: choice.dateKey,
      startMinute: choice.startMinute,
    );
  }

  Future<void> _skip(BuildContext context) async {
    final ok = await ConfirmDialog.show(
      context,
      title: 'Skip this session?',
      message: 'You can still move it to another time later.',
      confirmLabel: 'Skip',
    );
    if (ok && context.mounted) {
      await context.read<SessionDetailCubit>().skip();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      body: BlocConsumer<SessionDetailCubit, SessionDetailState>(
        listenWhen: (previous, current) =>
            current.actionFailure != null ||
            current.rescheduleProblems.isNotEmpty,
        listener: _showMessages,
        builder: (context, state) => switch (state.status) {
          SessionDetailStatus.loading => const LoadingView(),
          SessionDetailStatus.error => ErrorView(
            failure: state.failure!,
            onRetry: context.read<SessionDetailCubit>().retry,
          ),
          SessionDetailStatus.notFound => EmptyView(
            icon: Icons.event_busy_rounded,
            title: 'Session not found',
            message: 'This session was removed from your plan.',
            actionLabel: 'Back to my plan',
            onAction: () => Navigator.of(context).maybePop(),
          ),
          SessionDetailStatus.loaded => _Details(
            state: state,
            onReschedule: (session) => _reschedule(context, session),
            onSkip: () => _skip(context),
          ),
        },
      ),
    );
  }
}

class _Details extends StatelessWidget {
  const _Details({
    required this.state,
    required this.onReschedule,
    required this.onSkip,
  });

  final SessionDetailState state;
  final ValueChanged<StudySession> onReschedule;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<SessionDetailCubit>();
    final p = context.palette;
    final session = state.session!;
    final color = Color(state.subject?.colorValue ?? p.primary.toARGB32());
    final start = cubit.startMinuteOf(session);
    final day = formatDayLabel(session.dateKey);
    final open = SessionCompletion.canFocus(session);
    final canFinish = SessionCompletion.canFinish(session);
    final canMove = state.plan != null && session.status != SessionStatus.done;
    final enabled = !state.busy;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenMargin,
        0,
        AppSpacing.screenMargin,
        AppSpacing.s8,
      ),
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s4,
              vertical: AppSpacing.s2,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.pill),
              border: Border.all(color: color, width: 1.5),
            ),
            child: Text(
              state.subject?.name ?? 'Subject',
              style: context.text.titleSmall?.copyWith(color: color),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.s3),
        Text(
          state.topic?.title ?? 'Topic',
          style: context.text.headlineMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: AppSpacing.s6),
        AppCard(
          child: Column(
            children: [
              _InfoRow(
                icon: Icons.calendar_month_rounded,
                text: session.dateKey == state.todayKey ? 'Today · $day' : day,
                trailing: SessionStatusPill(status: session.status),
              ),
              const Divider(height: AppSpacing.s6),
              _InfoRow(
                icon: Icons.schedule_rounded,
                text:
                    '${formatClockTime(start)} – '
                    '${formatClockTime(start + session.plannedMinutes)}',
              ),
              const Divider(height: AppSpacing.s6),
              _InfoRow(
                icon: Icons.hourglass_bottom_rounded,
                text: 'Planned: ${session.plannedMinutes} min',
              ),
              if (session.actualMinutes > 0) ...[
                const Divider(height: AppSpacing.s6),
                _InfoRow(
                  icon: Icons.timer_outlined,
                  text: 'Studied: ${formatStudyMinutes(session.actualMinutes)}',
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.s6),
        if (open) ...[
          AppButton(
            label: 'Start focus session',
            icon: Icons.timer_outlined,
            type: AppButtonType.teal,
            onPressed: enabled
                ? () => context.push<Object?>(
                    AppRoutes.focusPath(studySessionId: session.id),
                  )
                : null,
          ),
          const SizedBox(height: AppSpacing.s3),
        ],
        if (session.status != SessionStatus.done)
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: 'Finish',
                  icon: Icons.check_circle_outline_rounded,
                  type: AppButtonType.secondary,
                  isLoading: state.busy,
                  onPressed: canFinish && enabled ? cubit.finish : null,
                ),
              ),
              const SizedBox(width: AppSpacing.s3),
              Expanded(
                child: AppButton(
                  label: 'Reschedule',
                  icon: Icons.event_repeat_rounded,
                  type: AppButtonType.secondary,
                  onPressed: canMove && enabled
                      ? () => onReschedule(session)
                      : null,
                ),
              ),
            ],
          ),
        if (open && !canFinish) ...[
          const SizedBox(height: AppSpacing.s3),
          Text(
            'Finish opens after '
            '${SessionCompletion.minutesToFinish(session)} min of focus. '
            'The session is done by itself at ${session.plannedMinutes} min.',
            textAlign: TextAlign.center,
            style: context.text.bodySmall?.copyWith(color: p.textSecondary),
          ),
        ],
        if (session.status == SessionStatus.planned) ...[
          const SizedBox(height: AppSpacing.s4),
          Center(
            child: TextButton(
              onPressed: enabled ? onSkip : null,
              child: const Text('Skip session'),
            ),
          ),
        ],
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text, this.trailing});

  final IconData icon;
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: context.palette.primary),
        const SizedBox(width: AppSpacing.s4),
        Expanded(child: Text(text, style: context.text.bodyLarge)),
        ?trailing,
      ],
    );
  }
}

/// "Physics · Waves".
String _titleOf(SessionDetailState state) =>
    '${state.subject?.name ?? 'Subject'} · ${state.topic?.title ?? 'Topic'}';
