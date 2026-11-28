import 'package:brainly_life/core/routes/app_routes.dart';
import 'package:brainly_life/core/theme/theme.dart';
import 'package:brainly_life/core/utils/date_key_utils.dart';
import 'package:brainly_life/core/widgets/widgets.dart';
import 'package:brainly_life/features/study_planner/data/models/study_enums.dart';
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

/// The Plan tab: the weekly study plan (design 13), or "No study plan yet"
/// (design 14).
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

enum _SessionAction { focus, finish, reschedule, skip }

class StudyPlanView extends StatelessWidget {
  const StudyPlanView({super.key});

  /// Opens another page, then reloads: subjects, topics or the active plan
  /// may have changed there.
  Future<void> _openAndReload(BuildContext context, String path) async {
    final cubit = context.read<PlanCubit>();
    await context.push<Object?>(path);
    if (!cubit.isClosed) await cubit.load();
  }

  Future<void> _newPlan(BuildContext context) async {
    if (context.read<PlanCubit>().state.plan != null) {
      final ok = await ConfirmDialog.show(
        context,
        title: 'Make a new plan?',
        message:
            'When you save the new plan it replaces this one. Finished '
            'sessions stay in your history.',
        confirmLabel: 'Continue',
      );
      if (!ok || !context.mounted) return;
    }
    await _openAndReload(context, StudyPlannerPaths.newPlan());
  }

  void _showMessages(BuildContext context, PlanState state) {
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

  Future<void> _openSession(BuildContext context, StudySession session) async {
    final cubit = context.read<PlanCubit>();
    final title = _titleOf(cubit.state, session);
    final action = await showModalBottomSheet<_SessionAction>(
      context: context,
      showDragHandle: true,
      builder: (_) => _SessionActionsSheet(session: session, title: title),
    );
    if (action == null || !context.mounted) return;

    switch (action) {
      case _SessionAction.focus:
        await context.push<Object?>(
          AppRoutes.focusPath(studySessionId: session.id),
        );
      case _SessionAction.finish:
        await cubit.finishSession(session);
      case _SessionAction.skip:
        await cubit.skipSession(session);
      case _SessionAction.reschedule:
        final days = cubit.rescheduleDays;
        if (days.isEmpty) return;
        final choice = await showRescheduleSheet(
          context,
          title: title,
          days: days,
          dateKey: session.dateKey,
          startMinute: cubit.startMinuteOf(session),
        );
        if (choice == null) return;
        await cubit.rescheduleSession(
          session,
          dateKey: choice.dateKey,
          startMinute: choice.startMinute,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Study plan'),
        centerTitle: false,
        actions: [
          IconButton(
            tooltip: 'Subjects',
            icon: const Icon(Icons.menu_book_rounded),
            onPressed: () =>
                _openAndReload(context, StudyPlannerPaths.subjects),
          ),
          IconButton(
            tooltip: 'New plan',
            icon: const Icon(Icons.auto_awesome_rounded),
            onPressed: () => _newPlan(context),
          ),
        ],
      ),
      body: BlocConsumer<PlanCubit, PlanState>(
        listenWhen: (previous, current) =>
            current.actionFailure != null ||
            current.rescheduleProblems.isNotEmpty,
        listener: _showMessages,
        builder: (context, state) => switch (state.status) {
          PlanViewStatus.loading => const LoadingView(),
          PlanViewStatus.error => ErrorView(
            failure: state.failure!,
            onRetry: context.read<PlanCubit>().load,
          ),
          PlanViewStatus.noPlan => EmptyView(
            icon: Icons.event_note_rounded,
            title: 'No study plan yet',
            message:
                "Pick your subjects and we'll build a plan around your "
                'exams.',
            actionLabel: 'Create my plan',
            onAction: () => _newPlan(context),
          ),
          PlanViewStatus.loaded => _Week(
            state: state,
            onOpenSession: (session) => _openSession(context, session),
            onStartFocus: (session) => context.push<Object?>(
              AppRoutes.focusPath(studySessionId: session.id),
            ),
          ),
        },
      ),
    );
  }
}

class _Week extends StatelessWidget {
  const _Week({
    required this.state,
    required this.onOpenSession,
    required this.onStartFocus,
  });

  final PlanState state;
  final ValueChanged<StudySession> onOpenSession;
  final ValueChanged<StudySession> onStartFocus;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<PlanCubit>();
    final p = context.palette;
    final sessions = state.selectedSessions;
    final dayName = DateFormat('EEEE')
        .format(DateKeyUtils.parse(state.selectedDateKey));
    final summary = sessions.isEmpty
        ? '$dayName · No sessions'
        : '$dayName · ${sessions.length} '
              '${sessions.length == 1 ? 'session' : 'sessions'} · '
              '${formatStudyMinutes(state.selectedMinutes)}';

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
              'Nothing planned for this day.',
              textAlign: TextAlign.center,
              style: context.text.bodyMedium?.copyWith(color: p.textSecondary),
            ),
          ),
        for (final session in sessions) ...[
          PlanSessionCard(
            key: ValueKey(session.id),
            subjectName: state.subjects[session.subjectId]?.name ?? 'Subject',
            topicTitle: state.topics[session.topicId]?.title ?? 'Topic',
            timeLabel:
                '${formatClockTime(cubit.startMinuteOf(session))} · '
                '${_minutesLabel(session)}',
            color: Color(
              state.subjects[session.subjectId]?.colorValue ??
                  p.iconMuted.toARGB32(),
            ),
            status: session.status,
            onTap: () => onOpenSession(session),
            onStartFocus: _canFocus(session)
                ? () => onStartFocus(session)
                : null,
          ),
          const SizedBox(height: AppSpacing.s3),
        ],
      ],
    );
  }
}

/// The actions a session allows, by its status and focus minutes.
class _SessionActionsSheet extends StatelessWidget {
  const _SessionActionsSheet({required this.session, required this.title});

  final StudySession session;
  final String title;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final status = session.status;
    final open =
        status == SessionStatus.planned || status == SessionStatus.missed;
    final canFinish = SessionCompletion.canFinish(session);
    Widget action(IconData icon, String label, _SessionAction value) =>
        ListTile(
          leading: Icon(icon, color: p.primary),
          title: Text(label),
          onTap: () => Navigator.of(context).pop(value),
        );
    Widget note(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenMargin,
        AppSpacing.s1,
        AppSpacing.screenMargin,
        AppSpacing.s2,
      ),
      child: Text(
        text,
        style: context.text.bodyMedium?.copyWith(color: p.textSecondary),
      ),
    );

    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.screenMargin,
            ),
            child: Row(
              children: [
                Expanded(child: Text(title, style: context.text.titleLarge)),
                SessionStatusPill(status: status),
              ],
            ),
          ),
          if (status == SessionStatus.done)
            note('Studied ${formatStudyMinutes(session.actualMinutes)}.')
          else if (session.actualMinutes > 0)
            note('Focus: ${_minutesLabel(session)}.'),
          const SizedBox(height: AppSpacing.s2),
          if (_canFocus(session))
            action(
              Icons.play_arrow_rounded,
              'Start focus session',
              _SessionAction.focus,
            ),
          if (canFinish)
            action(
              Icons.check_circle_outline_rounded,
              'Finish session (${_minutesLabel(session)})',
              _SessionAction.finish,
            ),
          if (status != SessionStatus.done)
            action(
              Icons.event_repeat_rounded,
              'Reschedule',
              _SessionAction.reschedule,
            ),
          if (status == SessionStatus.planned)
            action(Icons.redo_rounded, 'Skip', _SessionAction.skip),
          if (open && !canFinish)
            note(
              'Study at least '
              '${SessionCompletion.minutesToFinish(session)} min with the '
              'focus timer to finish this session. It is done by itself at '
              '${session.plannedMinutes} min.',
            ),
          const SizedBox(height: AppSpacing.s2),
        ],
      ),
    );
  }
}

/// Focus minutes count only for planned and missed sessions.
bool _canFocus(StudySession session) =>
    session.status == SessionStatus.planned ||
    session.status == SessionStatus.missed;

/// "45 min", or "25 of 45 min" while the timer has recorded some of it.
String _minutesLabel(StudySession session) =>
    session.actualMinutes > 0 && session.status != SessionStatus.done
    ? '${session.actualMinutes} of ${session.plannedMinutes} min'
    : '${session.plannedMinutes} min';

/// "Physics · Forces".
String _titleOf(PlanState state, StudySession session) {
  final subject = state.subjects[session.subjectId]?.name ?? 'Subject';
  final topic = state.topics[session.topicId]?.title ?? 'Topic';
  return '$subject · $topic';
}
