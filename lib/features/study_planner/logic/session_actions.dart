import 'package:brainly_life/core/constants/app_strings.dart';
import 'package:brainly_life/core/errors/failure.dart';
import 'package:brainly_life/core/errors/result.dart';
import 'package:brainly_life/core/utils/date_key_utils.dart';
import 'package:brainly_life/features/study_planner/data/models/study_enums.dart';
import 'package:brainly_life/features/study_planner/data/models/study_plan_model.dart';
import 'package:brainly_life/features/study_planner/data/models/study_session_model.dart';
import 'package:brainly_life/features/study_planner/data/repositories/study_repository.dart';
import 'package:brainly_life/features/study_planner/logic/local_time.dart';
import 'package:brainly_life/features/study_planner/logic/plan_validator.dart';
import 'package:brainly_life/features/study_planner/logic/planner_types.dart';
import 'package:brainly_life/features/study_planner/logic/session_completion.dart';
import 'package:clock/clock.dart';

/// What happened to a finish, skip or reschedule.
sealed class SessionActionOutcome {
  const SessionActionOutcome();
}

/// Saved. Live streams bring the new session to the screens.
final class ActionSaved extends SessionActionOutcome {
  const ActionSaved();
}

/// Nothing to do: the session's status does not allow it.
final class ActionNotAllowed extends SessionActionOutcome {
  const ActionNotAllowed();
}

/// A reschedule broke a plan rule. Nothing was saved.
final class ActionRefused extends SessionActionOutcome {
  const ActionRefused(this.problems);

  final Set<PlanViolationType> problems;
}

/// Reading or saving failed. Nothing was saved.
final class ActionFailed extends SessionActionOutcome {
  const ActionFailed(this.failure);

  final Failure failure;
}

/// Finish, skip and reschedule for one study session. Shared by the weekly
/// plan and the Session detail screen, so both follow the same rules.
class SessionActions {
  SessionActions(
    this._repository, {
    required this._timezone,
    this._clock = const Clock(),
  });

  final StudyRepository _repository;
  final String _timezone;
  final Clock _clock;

  String get todayKey =>
      DateKeyUtils.toDateKey(_clock.now(), timezone: _timezone);

  /// The local start minute of [session] (0 = midnight).
  int startMinuteOf(StudySession session) =>
      LocalTime.minuteOfDay(session.startAt, timezone: _timezone);

  /// The days a session of [plan] can move to: today to the plan's last day.
  List<String> rescheduleDays(StudyPlan plan) {
    final endKey = DateKeyUtils.toDateKey(plan.endDate, timezone: _timezone);
    return [for (final day in PlannerDay.range(todayKey, endKey)) day.dateKey];
  }

  /// See [SessionCompletion.canFinish].
  Future<SessionActionOutcome> finish(StudySession session) {
    if (!SessionCompletion.canFinish(session)) {
      return Future.value(const ActionNotAllowed());
    }
    return _save(SessionCompletion.finish(session));
  }

  Future<SessionActionOutcome> skip(StudySession session) {
    if (session.status != SessionStatus.planned) {
      return Future.value(const ActionNotAllowed());
    }
    return _save(session.copyWith(status: SessionStatus.skipped));
  }

  /// Moves [session] to [dateKey] at [startMinute] (minutes after local
  /// midnight). It becomes `planned` again, so a missed or skipped session
  /// can be studied later.
  ///
  /// Only sessions of the active plan move. The move is checked with
  /// [PlanValidator] against the plan's other sessions, its constraints and
  /// the exam dates; when it breaks a rule nothing is saved.
  Future<SessionActionOutcome> reschedule(
    StudySession session, {
    required String dateKey,
    required int startMinute,
  }) async {
    if (session.status == SessionStatus.done) return const ActionNotAllowed();

    final planResult = await _repository.getActivePlan();
    final subjectsResult = await _repository.getSubjects();
    final topicsResult = await _repository.getTopics();
    final failure =
        planResult.failureOrNull ??
        subjectsResult.failureOrNull ??
        topicsResult.failureOrNull;
    if (failure != null) return ActionFailed(failure);

    final plan = planResult.dataOrNull;
    if (plan == null || plan.id != session.planId) {
      return const ActionNotAllowed();
    }
    final planSessions = await _repository.getSessionsForPlan(plan.id);
    if (planSessions case Failed(:final failure)) return ActionFailed(failure);

    final subjects = subjectsResult.dataOrNull!;
    final moved = session.copyWith(
      dateKey: dateKey,
      startAt: LocalTime.toUtc(dateKey, startMinute, timezone: _timezone),
      status: SessionStatus.planned,
    );
    final endKey = DateKeyUtils.toDateKey(plan.endDate, timezone: _timezone);
    final validation = PlanValidator(clock: _clock).validate(
      sessions: [moved],
      subjectIds: {for (final s in subjects) s.id},
      topics: topicsResult.dataOrNull!,
      examDateKeys: {
        for (final s in subjects)
          s.id: DateKeyUtils.toDateKey(s.examDate, timezone: _timezone),
      },
      constraints: plan.constraints,
      days: PlannerDay.range(todayKey, endKey),
      existingSessions: [
        for (final s in planSessions.dataOrNull!)
          if (s.id != session.id) s,
      ],
    );
    if (!validation.isValid) return ActionRefused(validation.types);

    return _save(moved);
  }

  /// Saves [notes] on [session], trimmed. Allowed in any status: a done
  /// session can keep what the user wants to remember.
  Future<SessionActionOutcome> saveNotes(StudySession session, String notes) {
    final text = notes.trim();
    if (text.length > StudySession.maxNotesLength) {
      return Future.value(
        ActionFailed(
          ValidationFailure(
            userMessage: AppStrings.studyNotesTooLong(
              StudySession.maxNotesLength,
            ),
          ),
        ),
      );
    }
    if (text == session.notes) return Future.value(const ActionNotAllowed());
    return _save(session.copyWith(notes: text));
  }

  Future<SessionActionOutcome> _save(StudySession session) async {
    final result = await _repository.updateSession(session);
    return switch (result) {
      Success() => const ActionSaved(),
      Failed(:final failure) => ActionFailed(failure),
    };
  }
}
