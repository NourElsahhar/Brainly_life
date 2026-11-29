// FirestoreStudyRepository = the real StudyRepository (owner: M2).
// The rules live here (checks, sorting, which plan to archive); the
// Firestore calls are in StudyRemoteDataSource.
//
// Every exception becomes a Result.failure with a friendly message
// (FirebaseErrorMapper). The Cubits never see a FirebaseException.
//
// It also implements StudySessionCompletionPort (M4's Focus calls it): the
// focus minutes go to the session and its topic in ONE transaction.

// ignore_for_file: prefer_initializing_formals

import 'dart:async';

import 'package:brainly_life/core/errors/failure.dart';
import 'package:brainly_life/core/errors/firebase_error_mapper.dart';
import 'package:brainly_life/core/errors/result.dart';
import 'package:brainly_life/core/utils/app_logger.dart';
import 'package:brainly_life/features/study_planner/data/datasources/study_remote_data_source.dart';
import 'package:brainly_life/features/study_planner/data/models/study_enums.dart';
import 'package:brainly_life/features/study_planner/data/models/study_plan_model.dart';
import 'package:brainly_life/features/study_planner/data/models/study_session_model.dart';
import 'package:brainly_life/features/study_planner/data/models/subject_model.dart';
import 'package:brainly_life/features/study_planner/data/models/topic_model.dart';
import 'package:brainly_life/features/study_planner/data/repositories/study_repository.dart';
import 'package:brainly_life/features/study_planner/data/repositories/study_session_completion_port.dart';
import 'package:brainly_life/features/study_planner/logic/session_completion.dart';
import 'package:clock/clock.dart';

class FirestoreStudyRepository
    implements StudyRepository, StudySessionCompletionPort {
  FirestoreStudyRepository({
    required StudyRemoteDataSource dataSource,
    DateTime Function()? now,
  }) : _dataSource = dataSource,
       _now = now ?? (() => clock.now().toUtc());

  final StudyRemoteDataSource _dataSource;

  /// Only used for the createdAt/updatedAt of the objects we RETURN. The
  /// saved documents get the server's time (serverTimestamp).
  final DateTime Function() _now;

  @override
  String newPlanId() => _dataSource.newPlanId();

  @override
  String newSessionId() => _dataSource.newSessionId();

  // ---------------------------------------------------------------- subjects

  @override
  Future<Result<List<Subject>>> getSubjects() =>
      _run('Load subjects', () async {
        final subjects = await _dataSource.getSubjects();
        return subjects..sort((a, b) {
          final byExam = a.examDate.compareTo(b.examDate);
          return byExam != 0 ? byExam : a.name.compareTo(b.name);
        });
      });

  @override
  Future<Result<Subject>> addSubject(Subject subject) =>
      _run('Add subject', () async {
        final id = await _dataSource.createSubject(subject);
        final now = _now();
        return subject.copyWith(id: id, createdAt: now, updatedAt: now);
      });

  @override
  Future<Result<Subject>> updateSubject(Subject subject) =>
      _run('Update subject', () async {
        await _dataSource.updateSubject(subject);
        return subject.copyWith(updatedAt: _now());
      });

  @override
  Future<Result<void>> deleteSubject(String subjectId) =>
      _run('Delete subject', () => _dataSource.deleteSubject(subjectId));

  // ------------------------------------------------------------------ topics

  @override
  Future<Result<List<Topic>>> getTopics({String? subjectId}) =>
      _run('Load topics', () async {
        final topics = await _dataSource.getTopics(subjectId: subjectId);
        return topics..sort((a, b) {
          final byTitle = a.title.compareTo(b.title);
          return byTitle != 0 ? byTitle : a.id.compareTo(b.id);
        });
      });

  @override
  Future<Result<Topic>> addTopic(Topic topic) => _run('Add topic', () async {
    final id = await _dataSource.createTopic(topic);
    final now = _now();
    return topic.copyWith(id: id, createdAt: now, updatedAt: now);
  });

  @override
  Future<Result<Topic>> updateTopic(Topic topic) =>
      _run('Update topic', () async {
        await _dataSource.updateTopic(topic);
        return topic.copyWith(updatedAt: _now());
      });

  @override
  Future<Result<void>> deleteTopic(String topicId) =>
      _run('Delete topic', () => _dataSource.deleteTopic(topicId));

  // ---------------------------------------------------------- plans/sessions

  @override
  Future<Result<void>> savePlan(StudyPlan plan, List<StudySession> sessions) {
    if (sessions.any((session) => session.planId != plan.id)) {
      return Future.value(
        const Result.failure(
          ValidationFailure(
            userMessage: 'Every session must belong to the plan being saved.',
          ),
        ),
      );
    }
    return _run('Save plan', () async {
      final archivePlanIds = <String>[];
      final deleteSessionIds = <String>[];
      if (plan.status == PlanStatus.active) {
        for (final old in await _dataSource.getActivePlans()) {
          if (old.id == plan.id) continue;
          archivePlanIds.add(old.id);
          // Finished, skipped and missed sessions stay as history.
          for (final session in await _dataSource.getSessionsForPlan(old.id)) {
            if (session.status == SessionStatus.planned) {
              deleteSessionIds.add(session.id);
            }
          }
        }
      }
      await _dataSource.savePlan(
        plan,
        sessions,
        archivePlanIds: archivePlanIds,
        deleteSessionIds: deleteSessionIds,
      );
    });
  }

  @override
  Future<Result<void>> applyAdjustment(
    StudyPlan plan, {
    required List<StudySession> missedSessions,
    required List<String> removedSessionIds,
    required List<StudySession> newSessions,
  }) {
    if (newSessions.any((session) => session.planId != plan.id)) {
      return Future.value(
        const Result.failure(
          ValidationFailure(
            userMessage:
                'Every session must belong to the plan being adjusted.',
          ),
        ),
      );
    }
    return _guard('Adjust plan', () async {
      final active = await _dataSource.getActivePlans();
      if (!active.any((old) => old.id == plan.id)) {
        return const Result.failure(NotFoundFailure());
      }
      await _dataSource.applyAdjustment(
        plan,
        missedSessionIds: [for (final session in missedSessions) session.id],
        removedSessionIds: removedSessionIds,
        newSessions: newSessions,
      );
      return const Result<void>.success(null);
    });
  }

  @override
  Future<Result<StudyPlan?>> getActivePlan() =>
      _run('Load active plan', () async {
        final plans = await _dataSource.getActivePlans();
        if (plans.isEmpty) return null;
        // Normally one. If an old save stopped half way, use the newest.
        plans.sort((a, b) => b.startDate.compareTo(a.startDate));
        return plans.first;
      });

  @override
  Future<Result<List<StudySession>>> getSessionsForPlan(String planId) =>
      _run('Load plan sessions', () async {
        final sessions = await _dataSource.getSessionsForPlan(planId);
        return sessions..sort(_byStartThenId);
      });

  @override
  Stream<Result<List<StudySession>>> watchSessions({
    required String fromDateKey,
    required String toDateKey,
  }) => _watch(
    'Watch sessions',
    () => _dataSource
        .watchSessions(fromDateKey: fromDateKey, toDateKey: toDateKey)
        .map((sessions) => sessions..sort(_byStartThenId)),
  );

  @override
  Stream<Result<StudySession?>> watchSession(String sessionId) =>
      _watch('Watch session', () => _dataSource.watchSession(sessionId));

  @override
  Future<Result<StudySession>> updateSession(StudySession session) =>
      _run('Update session', () async {
        await _dataSource.updateSession(session);
        return session.copyWith(updatedAt: _now());
      });

  @override
  Future<Result<void>> deleteSession(String sessionId) =>
      _run('Delete session', () => _dataSource.deleteSession(sessionId));

  // ------------------------------------------------ StudySessionCompletionPort

  @override
  Future<Result<void>> addActualMinutes({
    required String studySessionId,
    required int minutes,
  }) {
    if (minutes <= 0) {
      return Future.value(
        const Result.failure(
          ValidationFailure(userMessage: 'Minutes must be greater than zero.'),
        ),
      );
    }
    return _run(
      'Add focus minutes',
      () => _dataSource.changeSessionAndTopic(studySessionId, (session, topic) {
        if (topic == null) {
          // Cannot happen (deleting a topic deletes its sessions), but the
          // minutes still belong to the session.
          return (
            session: session.copyWith(
              actualMinutes: session.actualMinutes + minutes,
            ),
            topic: null,
          );
        }
        final changed = SessionCompletion.addFocusMinutes(
          session,
          topic,
          minutes,
        );
        return (session: changed.session, topic: changed.topic);
      }),
    );
  }

  // ----------------------------------------------------------------- helpers

  int _byStartThenId(StudySession a, StudySession b) {
    final byStart = a.startAt.compareTo(b.startAt);
    return byStart != 0 ? byStart : a.id.compareTo(b.id);
  }

  Future<Result<T>> _run<T>(String name, Future<T> Function() action) =>
      _guard(name, () async => Result.success(await action()));

  /// Like [_run], for actions that can also return their own Failure.
  Future<Result<T>> _guard<T>(
    String name,
    Future<Result<T>> Function() action,
  ) async {
    try {
      return await action();
    } catch (error) {
      return Result.failure(_failure(name, error));
    }
  }

  /// Every value becomes a success, every error a failure. The stream keeps
  /// going after an error, so the Cubit can show it and keep listening.
  Stream<Result<T>> _watch<T>(String name, Stream<T> Function() open) {
    try {
      // open() throws at once when nobody is signed in.
      return open().transform(
        StreamTransformer<T, Result<T>>.fromHandlers(
          handleData: (data, sink) => sink.add(Result.success(data)),
          handleError: (error, _, sink) =>
              sink.add(Result.failure(_failure(name, error))),
        ),
      );
    } catch (error) {
      return Stream.value(Result.failure(_failure(name, error)));
    }
  }

  /// Only the error code is logged: never the user's data.
  Failure _failure(String name, Object error) {
    final failure = FirebaseErrorMapper.map(error);
    AppLogger.warning(
      '$name failed (${failure.code ?? failure.runtimeType})',
      tag: 'StudyPlanner',
    );
    return failure;
  }
}
