import 'package:brainly_life/core/constants/app_strings.dart';
import 'package:brainly_life/core/theme/theme.dart';
import 'package:brainly_life/core/utils/date_key_utils.dart';
import 'package:brainly_life/core/widgets/widgets.dart';
import 'package:brainly_life/features/study_planner/data/models/study_enums.dart';
import 'package:flutter/material.dart';
import 'package:brainly_life/features/study_planner/data/models/study_session_model.dart';
import 'package:intl/intl.dart';

/// "Planned", "Done", ...
String sessionStatusLabel(SessionStatus status) => switch (status) {
  SessionStatus.planned => AppStrings.studySessionPlanned,
  SessionStatus.done => AppStrings.studySessionDone,
  SessionStatus.skipped => AppStrings.studySessionSkipped,
  SessionStatus.missed => AppStrings.studySessionMissed,
};

/// "45 min", or "25 of 45 min" while the focus timer has recorded part of
/// an open session.
String sessionMinutesLabel(StudySession session) =>
    session.actualMinutes > 0 && session.status != SessionStatus.done
    ? AppStrings.studyMinutesOf(session.actualMinutes, session.plannedMinutes)
    : AppStrings.studyMinutes(session.plannedMinutes);

/// "14 – 20 Nov", or "28 Nov – 4 Dec" across two months.
String formatWeekRange(String firstDateKey, String lastDateKey) {
  final first = DateKeyUtils.parse(firstDateKey);
  final last = DateKeyUtils.parse(lastDateKey);
  final end = DateFormat('d MMM').format(last);
  return first.month == last.month
      ? '${first.day} – $end'
      : '${DateFormat('d MMM').format(first)} – $end';
}

/// The 7 days of the week, with the subject colours of each day as dots
/// (design 13). [onPrevious] and [onNext] change the week.
class WeekStrip extends StatelessWidget {
  const WeekStrip({
    super.key,
    required this.days,
    required this.selectedDateKey,
    required this.todayKey,
    required this.colorsOf,
    required this.onSelect,
    required this.onPrevious,
    required this.onNext,
  });

  final List<String> days;
  final String selectedDateKey;
  final String todayKey;
  final List<int> Function(String dateKey) colorsOf;
  final ValueChanged<String> onSelect;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      children: [
        Row(
          children: [
            IconButton(
              tooltip: AppStrings.studyPreviousWeek,
              icon: const Icon(Icons.chevron_left_rounded),
              onPressed: onPrevious,
            ),
            Expanded(
              child: Text(
                formatWeekRange(days.first, days.last),
                textAlign: TextAlign.center,
                style: context.text.titleSmall?.copyWith(
                  color: p.textSecondary,
                ),
              ),
            ),
            IconButton(
              tooltip: AppStrings.studyNextWeek,
              icon: const Icon(Icons.chevron_right_rounded),
              onPressed: onNext,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.s2),
        Row(
          children: [
            for (final day in days)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: _DayCell(
                    dateKey: day,
                    selected: day == selectedDateKey,
                    isToday: day == todayKey,
                    colors: colorsOf(day),
                    onTap: () => onSelect(day),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.dateKey,
    required this.selected,
    required this.isToday,
    required this.colors,
    required this.onTap,
  });

  final String dateKey;
  final bool selected;
  final bool isToday;
  final List<int> colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final date = DateKeyUtils.parse(dateKey);
    final textColor = selected ? p.onPrimary : p.textPrimary;
    final radius = BorderRadius.circular(AppRadius.lg);

    return Semantics(
      selected: selected,
      button: true,
      label: DateFormat('EEEE d MMMM').format(date),
      excludeSemantics: true,
      child: Material(
        color: selected ? p.primaryCTA : p.surface,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.s3),
            decoration: BoxDecoration(
              borderRadius: radius,
              border: isToday && !selected
                  ? Border.all(color: p.primary, width: 1.5)
                  : null,
            ),
            child: Column(
              children: [
                Text(
                  DateFormat('EEE').format(date),
                  style: context.text.bodySmall?.copyWith(color: textColor),
                ),
                const SizedBox(height: AppSpacing.s1),
                Text(
                  '${date.day}',
                  style: context.text.titleMedium?.copyWith(
                    color: textColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.s1),
                SizedBox(
                  height: 6,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (final color in colors)
                        Container(
                          width: 6,
                          height: 6,
                          margin: const EdgeInsets.symmetric(horizontal: 1),
                          decoration: BoxDecoration(
                            color: Color(color),
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One session of the day (design 13): colour bar, subject chip, topic,
/// "5:00 PM · 45 min", status and a Start focus button for planned ones.
class PlanSessionCard extends StatelessWidget {
  const PlanSessionCard({
    super.key,
    required this.subjectName,
    required this.topicTitle,
    required this.timeLabel,
    required this.color,
    required this.status,
    required this.onTap,
    this.onStartFocus,
  });

  final String subjectName;
  final String topicTitle;
  final String timeLabel;
  final Color color;
  final SessionStatus status;
  final VoidCallback onTap;

  /// Null hides the play button.
  final VoidCallback? onStartFocus;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return AppCard(
      compact: true,
      onTap: onTap,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 4,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
            ),
            const SizedBox(width: AppSpacing.s3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Pill(
                    text: subjectName,
                    color: color,
                    background: color.withValues(alpha: 0.14),
                  ),
                  const SizedBox(height: AppSpacing.s1),
                  Text(topicTitle, style: context.text.titleMedium),
                  const SizedBox(height: AppSpacing.s1),
                  Text(
                    timeLabel,
                    style: context.text.bodyMedium?.copyWith(
                      color: p.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Row(
              children: [
                SessionStatusPill(status: status),
                if (onStartFocus != null)
                  IconButton(
                    tooltip: AppStrings.studyStartFocus,
                    icon: Icon(Icons.play_arrow_rounded, color: p.primary),
                    onPressed: onStartFocus,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class SessionStatusPill extends StatelessWidget {
  const SessionStatusPill({super.key, required this.status});

  final SessionStatus status;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (color, background) = switch (status) {
      SessionStatus.planned => (p.primary, p.primarySoft),
      SessionStatus.done => (p.success, p.successSoft),
      SessionStatus.skipped => (p.warning, p.warningSoft),
      SessionStatus.missed => (p.error, p.errorSoft),
    };
    return _Pill(
      text: sessionStatusLabel(status),
      color: color,
      background: background,
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.text,
    required this.color,
    required this.background,
  });

  final String text;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s3,
        vertical: AppSpacing.s1,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        text,
        style: context.text.labelMedium?.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// What the user picked in [showRescheduleSheet].
typedef RescheduleChoice = ({String dateKey, int startMinute});

/// Picks a new day (from [days]) and start time for a session.
Future<RescheduleChoice?> showRescheduleSheet(
  BuildContext context, {
  required String title,
  required List<String> days,
  required String dateKey,
  required int startMinute,
}) {
  return showModalBottomSheet<RescheduleChoice>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _RescheduleSheet(
      title: title,
      days: days,
      dateKey: days.contains(dateKey) ? dateKey : days.first,
      startMinute: startMinute,
    ),
  );
}

class _RescheduleSheet extends StatefulWidget {
  const _RescheduleSheet({
    required this.title,
    required this.days,
    required this.dateKey,
    required this.startMinute,
  });

  final String title;
  final List<String> days;
  final String dateKey;
  final int startMinute;

  @override
  State<_RescheduleSheet> createState() => _RescheduleSheetState();
}

class _RescheduleSheetState extends State<_RescheduleSheet> {
  late String _dateKey = widget.dateKey;
  late int _startMinute = widget.startMinute;

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: _startMinute ~/ 60,
        minute: _startMinute % 60,
      ),
    );
    if (picked != null) {
      setState(() => _startMinute = picked.hour * 60 + picked.minute);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenMargin,
          0,
          AppSpacing.screenMargin,
          AppSpacing.s4,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(AppStrings.studyReschedule, style: context.text.titleLarge),
            Text(
              widget.title,
              style: context.text.bodyMedium?.copyWith(color: p.textSecondary),
            ),
            const SizedBox(height: AppSpacing.s4),
            Text(AppStrings.studyDayLabel, style: context.text.titleSmall),
            const SizedBox(height: AppSpacing.s2),
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: widget.days.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(width: AppSpacing.s2),
                itemBuilder: (context, index) {
                  final day = widget.days[index];
                  return ChoiceChip(
                    label: Text(
                      DateFormat('EEE d').format(DateKeyUtils.parse(day)),
                    ),
                    selected: day == _dateKey,
                    onSelected: (_) => setState(() => _dateKey = day),
                  );
                },
              ),
            ),
            const SizedBox(height: AppSpacing.s2),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.schedule_rounded, color: p.primary),
              title: const Text(AppStrings.studyStartTime),
              trailing: Text(
                DateFormat('h:mm a')
                    .format(DateTime(2000, 1, 1, 0, _startMinute)),
                style: context.text.titleMedium,
              ),
              onTap: _pickTime,
            ),
            const SizedBox(height: AppSpacing.s4),
            AppButton(
              label: AppStrings.studyMoveSession,
              onPressed: () =>
                  Navigator.of(context)
                      .pop((dateKey: _dateKey, startMinute: _startMinute)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Edits the notes of a session. Returns the new text, or null when the
/// sheet is closed without "Save".
Future<String?> showNotesSheet(BuildContext context, {required String notes}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _NotesSheet(notes: notes),
  );
}

class _NotesSheet extends StatefulWidget {
  const _NotesSheet({required this.notes});

  final String notes;

  @override
  State<_NotesSheet> createState() => _NotesSheetState();
}

class _NotesSheetState extends State<_NotesSheet> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.notes,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      // Keeps the field above the keyboard.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenMargin,
            0,
            AppSpacing.screenMargin,
            AppSpacing.s4,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(AppStrings.studyNotes, style: context.text.titleLarge),
              const SizedBox(height: AppSpacing.s4),
              TextField(
                controller: _controller,
                autofocus: true,
                minLines: 3,
                maxLines: 6,
                maxLength: StudySession.maxNotesLength,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  hintText: AppStrings.studyNotesHint,
                ),
              ),
              const SizedBox(height: AppSpacing.s4),
              AppButton(
                label: AppStrings.studySaveNotes,
                onPressed: () => Navigator.of(context).pop(_controller.text),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
