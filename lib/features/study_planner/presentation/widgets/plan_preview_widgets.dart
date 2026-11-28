import 'package:brainly_life/core/theme/theme.dart';
import 'package:brainly_life/core/utils/date_key_utils.dart';
import 'package:brainly_life/core/widgets/widgets.dart';
import 'package:brainly_life/features/study_planner/logic/plan_validator.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// "5:00 PM" for a minute of the day (0 = midnight).
String formatClockTime(int minuteOfDay) =>
    DateFormat('h:mm a').format(DateTime(2000, 1, 1, 0, minuteOfDay));

/// "Sat, 21 Nov".
String formatDayLabel(String dateKey) =>
    DateFormat('EEE, d MMM').format(DateKeyUtils.parse(dateKey));

/// "21 Nov".
String formatShortDate(String dateKey) =>
    DateFormat('d MMM').format(DateKeyUtils.parse(dateKey));

/// A short, friendly text for a problem the validator found.
String planProblemLabel(PlanViolationType type) => switch (type) {
  PlanViolationType.sessionInPast => 'This time has already passed',
  PlanViolationType.overlappingSessions => 'Overlaps another session',
  PlanViolationType.dailyLimitExceeded => 'More than your hours for this day',
  PlanViolationType.durationOutOfRange => 'A session must be 10 to 180 minutes',
  PlanViolationType.exceedsMaxSession => 'Longer than your session length',
  PlanViolationType.onOrAfterExamDay => 'On or after the exam day',
  PlanViolationType.dayOff => 'This is one of your days off',
  PlanViolationType.dateOutsidePlanDays => 'Outside the plan dates',
  PlanViolationType.unknownSubject ||
  PlanViolationType.unknownTopic ||
  PlanViolationType.topicSubjectMismatch => 'Unknown subject or topic',
};

/// The purple banner on top: "18 sessions · 14 h · 21 Nov – 2 Dec".
class PlanSummaryBanner extends StatelessWidget {
  const PlanSummaryBanner({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s5,
        vertical: AppSpacing.s5,
      ),
      decoration: BoxDecoration(
        color: p.primarySoft,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Row(
        children: [
          Icon(Icons.auto_awesome_rounded, color: p.primary),
          const SizedBox(width: AppSpacing.s4),
          Expanded(
            child: Text(
              text,
              style: context.text.titleMedium?.copyWith(
                color: p.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One session in the preview: colour dot, "Physics · Forces",
/// "5:00 PM · 45 min", edit and remove buttons.
class PreviewSessionTile extends StatelessWidget {
  const PreviewSessionTile({
    super.key,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onEdit,
    required this.onRemove,
    this.problems = const [],
  });

  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback? onEdit;
  final VoidCallback? onRemove;

  /// Texts of the problems of this session, shown in red.
  final List<String> problems;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return AppCard(
      compact: true,
      child: Row(
        children: [
          Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: AppSpacing.s4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: context.text.titleMedium),
                const SizedBox(height: AppSpacing.s1),
                Text(
                  subtitle,
                  style: context.text.bodyMedium?.copyWith(
                    color: p.textSecondary,
                  ),
                ),
                for (final problem in problems)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.s1),
                    child: Row(
                      children: [
                        Icon(
                          Icons.error_outline_rounded,
                          size: 16,
                          color: p.error,
                        ),
                        const SizedBox(width: AppSpacing.s1),
                        Expanded(
                          child: Text(
                            problem,
                            style: context.text.bodySmall?.copyWith(
                              color: p.error,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Edit session',
            icon: Icon(Icons.edit_outlined, color: p.iconMuted),
            onPressed: onEdit,
          ),
          IconButton(
            tooltip: 'Remove session',
            icon: Icon(Icons.close_rounded, color: p.iconMuted),
            onPressed: onRemove,
          ),
        ],
      ),
    );
  }
}

/// What the edit sheet returns.
typedef SessionEdit = ({int startMinute, int minutes});

/// Lets the user change a session's start time and length. Returns null
/// when the sheet is closed without "Done".
Future<SessionEdit?> showSessionEditSheet(
  BuildContext context, {
  required String title,
  required int startMinute,
  required int minutes,
  required int maxMinutes,
}) {
  return showModalBottomSheet<SessionEdit>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _SessionEditSheet(
      title: title,
      startMinute: startMinute,
      minutes: minutes,
      maxMinutes: maxMinutes,
    ),
  );
}

class _SessionEditSheet extends StatefulWidget {
  const _SessionEditSheet({
    required this.title,
    required this.startMinute,
    required this.minutes,
    required this.maxMinutes,
  });

  final String title;
  final int startMinute;
  final int minutes;
  final int maxMinutes;

  @override
  State<_SessionEditSheet> createState() => _SessionEditSheetState();
}

class _SessionEditSheetState extends State<_SessionEditSheet> {
  static const List<int> _lengths = [15, 20, 25, 30, 45, 60, 90, 120];

  late int _startMinute = widget.startMinute;
  late int _minutes = widget.minutes;

  /// The lengths the user may pick: up to the session length of the plan,
  /// plus the current one.
  List<int> get _options => ({
    for (final m in _lengths)
      if (m <= widget.maxMinutes) m,
    widget.minutes,
  }.toList()..sort());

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
            Text(widget.title, style: context.text.titleLarge),
            const SizedBox(height: AppSpacing.s4),
            Material(
              type: MaterialType.transparency,
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.schedule_rounded, color: p.primary),
                title: const Text('Start time'),
                trailing: Text(
                  formatClockTime(_startMinute),
                  style: context.text.titleMedium,
                ),
                onTap: _pickTime,
              ),
            ),
            const SizedBox(height: AppSpacing.s2),
            Text('Length', style: context.text.titleSmall),
            const SizedBox(height: AppSpacing.s2),
            Wrap(
              spacing: AppSpacing.s2,
              runSpacing: AppSpacing.s2,
              children: [
                for (final m in _options)
                  ChoiceChip(
                    label: Text('$m min'),
                    selected: m == _minutes,
                    onSelected: (_) => setState(() => _minutes = m),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.s6),
            AppButton(
              label: 'Done',
              onPressed: () =>
                  Navigator.of(context)
                      .pop((startMinute: _startMinute, minutes: _minutes)),
            ),
          ],
        ),
      ),
    );
  }
}
