import 'package:brainly_life/core/utils/date_key_utils.dart';
import 'package:brainly_life/features/study_planner/data/models/plan_constraints_model.dart';
import 'package:brainly_life/features/study_planner/data/models/study_enums.dart';
import 'package:brainly_life/features/study_planner/data/models/study_plan_model.dart';
import 'package:brainly_life/features/study_planner/data/models/subject_model.dart';
import 'package:brainly_life/features/study_planner/data/models/topic_model.dart';
import 'package:brainly_life/features/study_planner/logic/local_time.dart';
import 'package:brainly_life/features/study_planner/logic/plan_adjuster.dart';
import 'package:brainly_life/features/study_planner/logic/planner_types.dart';
import 'package:clock/clock.dart';

/// The `studyPlan` AI payload for a new plan or an adjustment, plus what
/// the validator and the preview need afterwards.
class StudyPlanRequest {
  const StudyPlanRequest({
    required this.payload,
    required this.days,
    required this.subjects,
    required this.topics,
    required this.constraints,
    this.basePlan,
    this.adjustment,
  });

  /// Goes to `AiRequest.payload` unchanged.
  final Map<String, Object?> payload;

  /// The days the AI may use, from today to the day before the last exam.
  final List<PlannerDay> days;

  /// The subjects and topics that were sent, to check the answer against.
  final List<Subject> subjects;
  final List<Topic> topics;

  /// The user's time limits, as sent in the payload.
  final PlanConstraints constraints;

  /// Adjustments only: the active plan that is being adjusted. The new
  /// sessions belong to it.
  final StudyPlan? basePlan;

  /// Adjustments only: missed sessions to mark, planned sessions to remove,
  /// and kept sessions the new ones must not overlap.
  final PlanAdjustment? adjustment;

  bool get isAdjustment => adjustment != null;
}

/// Builds the payload described by `payloadSchema` in
/// `functions/src/ai/features/studyPlan.ts` (modes "new" and "adjust").
///
/// Privacy (Master Document C.6): only ids, subject names, topic titles,
/// dates and numbers. No uid, name, email or photo.
///
/// Pure Dart: "now" comes from the injected [clock], days from
/// `DateKeyUtils` in the user's [timezone].
class StudyPlanPayloadBuilder {
  const StudyPlanPayloadBuilder({required this.clock, required this.timezone});

  /// Must match `promptVersion` in studyPlan.ts. Saved with the plan.
  static const int promptVersion = 1;

  /// Limits of studyPlan.ts (MAX_PLAN_DAYS, MAX_SUBJECTS, MAX_TOPICS).
  static const int maxPlanDays = 60;
  static const int maxSubjects = 20;
  static const int maxTopics = 150;
  static const int maxTopicMinutes = 200 * 60;
  static const int maxSubjectNameLength = 60;

  /// Sessions start at least this long after "now". The AI takes a while to
  /// answer, so a session at exactly "now" would already be in the past
  /// when `PlanValidator` checks it, and the whole plan would be rejected.
  static const int startBufferMinutes = 15;

  /// The earliest start is rounded up to a multiple of this (12:03 + 15
  /// -> 12:20), so the plan gets tidy times.
  static const int startRoundingMinutes = 5;

  final Clock clock;
  final String timezone;

  String get todayKey =>
      DateKeyUtils.toDateKey(clock.now(), timezone: timezone);

  /// The exam day of [subject] in the user's timezone.
  String examDateKey(Subject subject) =>
      DateKeyUtils.toDateKey(subject.examDate, timezone: timezone);

  /// A plan needs at least one day before the exam, so the exam must be
  /// tomorrow or later.
  bool canPlan(Subject subject) =>
      DateKeyUtils.daysBetween(todayKey, examDateKey(subject)) >= 1;

  /// Minutes still to study for [topic]. 0 when it is done.
  static int remainingMinutes(Topic topic) {
    if (topic.status == TopicStatus.done) return 0;
    final left = topic.estimatedMinutes - topic.completedMinutes;
    return left.clamp(0, maxTopicMinutes);
  }

  /// Builds the request for [subjects] and their [topics].
  ///
  /// Subjects whose exam is today or over, finished topics and topics of
  /// other subjects are left out. Throws an [ArgumentError] when nothing
  /// is left to plan; the wizard checks that before.
  StudyPlanRequest buildNew({
    required List<Subject> subjects,
    required List<Topic> topics,
    required PlanConstraints constraints,
    double? previousCompletionRatio,
  }) {
    final today = todayKey;
    final plannable = subjects.where(canPlan).take(maxSubjects).toList();
    final subjectIds = {for (final s in plannable) s.id};
    final openTopics = topics
        .where((t) => subjectIds.contains(t.subjectId))
        .where((t) => remainingMinutes(t) > 0)
        .take(maxTopics)
        .toList();
    if (openTopics.isEmpty) {
      throw ArgumentError('No topics left to plan.');
    }
    // Only subjects that still have work.
    final usedSubjectIds = {for (final t in openTopics) t.subjectId};
    final usedSubjects = plannable
        .where((s) => usedSubjectIds.contains(s.id))
        .toList();

    // The plan ends the day before the last exam, at most 60 days.
    final endDate = _endDate(today, usedSubjects);

    final currentTime = LocalTime.formatTime(
      earliestStartMinute(
        LocalTime.minuteOfDay(clock.now(), timezone: timezone),
      ),
    );

    final payload = <String, Object?>{
      'mode': 'new',
      'today': today,
      'currentTime': currentTime,
      'startDate': today,
      'endDate': endDate,
      'constraints': constraints.toFirestore(),
      'subjects': [for (final subject in usedSubjects) _subjectJson(subject)],
      'topics': [
        for (final topic in openTopics)
          _topicJson(topic, remainingMinutes(topic)),
      ],
      if (previousCompletionRatio != null)
        'completionRatio': previousCompletionRatio.clamp(0.0, 1.0),
    };

    return StudyPlanRequest(
      payload: payload,
      days: PlannerDay.range(today, endDate),
      subjects: usedSubjects,
      topics: openTopics,
      constraints: constraints,
    );
  }

  /// Builds the request that re-plans what [adjustment] left (mode
  /// "adjust"): the remaining minutes of each topic, from [availableFrom]
  /// (today when null or earlier) to the day before the last exam.
  ///
  /// Kept sessions ([PlanAdjustment.bookedSessions]) are sent as
  /// `bookedMinutesByDate`, and nothing new may start today before they
  /// end. Throws an [ArgumentError] when no work or no exam day is left;
  /// the adjust screen checks that before.
  StudyPlanRequest buildAdjust({
    required StudyPlan plan,
    required PlanAdjustment adjustment,
    required List<Subject> subjects,
    required List<Topic> topics,
    required PlanConstraints constraints,
    String? availableFrom,
  }) {
    final today = todayKey;
    final startDate =
        availableFrom != null && availableFrom.compareTo(today) > 0
        ? availableFrom
        : today;
    final remaining = adjustment.remainingMinutesByTopic;

    final plannable = subjects
        .where((s) => DateKeyUtils.daysBetween(startDate, examDateKey(s)) >= 1)
        .take(maxSubjects)
        .toList();
    final subjectIds = {for (final s in plannable) s.id};
    final openTopics = topics
        .where((t) => subjectIds.contains(t.subjectId))
        .where((t) => (remaining[t.id] ?? 0) > 0)
        .take(maxTopics)
        .toList();
    if (openTopics.isEmpty) {
      throw ArgumentError('No work left to adjust.');
    }
    final usedSubjectIds = {for (final t in openTopics) t.subjectId};
    final usedSubjects = plannable
        .where((s) => usedSubjectIds.contains(s.id))
        .toList();
    final endDate = _endDate(startDate, usedSubjects);

    // New sessions start after "now" and after anything kept today.
    var earliest = earliestStartMinute(
      LocalTime.minuteOfDay(clock.now(), timezone: timezone),
    );
    for (final kept in adjustment.bookedSessions) {
      if (kept.dateKey != today) continue;
      final end =
          LocalTime.minuteOfDay(kept.startAt, timezone: timezone) +
          kept.plannedMinutes;
      if (end > earliest) earliest = end < 24 * 60 ? end : 24 * 60 - 1;
    }

    final booked = {
      for (final entry in adjustment.bookedMinutesByDate.entries)
        if (entry.key.compareTo(startDate) >= 0 &&
            entry.key.compareTo(endDate) <= 0)
          entry.key: entry.value,
    };

    final payload = <String, Object?>{
      'mode': 'adjust',
      'today': today,
      'currentTime': LocalTime.formatTime(earliest),
      'startDate': startDate,
      'endDate': endDate,
      'constraints': constraints.toFirestore(),
      'subjects': [for (final subject in usedSubjects) _subjectJson(subject)],
      'topics': [
        for (final topic in openTopics)
          _topicJson(topic, remaining[topic.id]!.clamp(1, maxTopicMinutes)),
      ],
      'completionRatio': adjustment.completionRatio.clamp(0.0, 1.0),
      if (booked.isNotEmpty) 'bookedMinutesByDate': booked,
    };

    return StudyPlanRequest(
      payload: payload,
      days: PlannerDay.range(startDate, endDate),
      subjects: usedSubjects,
      topics: openTopics,
      constraints: constraints,
      basePlan: plan,
      adjustment: adjustment,
    );
  }

  /// The day before the last exam of [subjects], at most [maxPlanDays]
  /// days from [startDate].
  String _endDate(String startDate, List<Subject> subjects) {
    final lastExam = subjects
        .map(examDateKey)
        .reduce((a, b) => a.compareTo(b) >= 0 ? a : b);
    final endDate = DateKeyUtils.addDays(lastExam, -1);
    final maxEnd = DateKeyUtils.addDays(startDate, maxPlanDays - 1);
    return endDate.compareTo(maxEnd) > 0 ? maxEnd : endDate;
  }

  Map<String, Object?> _subjectJson(Subject subject) => {
    'id': subject.id,
    'name': _shorten(subject.name.trim(), maxSubjectNameLength),
    'examDate': examDateKey(subject),
    'priority': _priorityName(subject.priority),
  };

  static Map<String, Object?> _topicJson(Topic topic, int minutes) => {
    'id': topic.id,
    'subjectId': topic.subjectId,
    'title': topic.title.trim(),
    'difficulty': topic.difficulty,
    'remainingMinutes': minutes,
  };

  static int earliestStartMinute(int nowMinute) {
    final withBuffer = nowMinute + startBufferMinutes;
    final rounded =
        (withBuffer + startRoundingMinutes - 1) ~/
        startRoundingMinutes *
        startRoundingMinutes;
    return rounded < 24 * 60 ? rounded : 24 * 60 - 1;
  }

  /// Subject.priority is 1, 2 or 3 (open team decision 3 in the README).
  static String _priorityName(int priority) => switch (priority) {
    <= 1 => 'low',
    2 => 'medium',
    _ => 'high',
  };

  static String _shorten(String text, int max) =>
      text.length <= max ? text : text.substring(0, max);
}
