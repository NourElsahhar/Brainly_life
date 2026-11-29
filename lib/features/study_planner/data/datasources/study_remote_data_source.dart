// StudyRemoteDataSource = talks to Firestore for the Study Planner (owner:
// M2). It only does the calls and THROWS exceptions; FirestoreStudyRepository
// catches them and returns a Result. Do not use it from a Cubit.
//
// Collections (Master Document, Part D), all under users/{uid}/:
//   subjects, topics, studyPlans, studySessions
//
// Every write adds updatedAt (and createdAt on create) with
// FieldValue.serverTimestamp(): the server's clock, not the phone's. The
// security rules check every document (firestore.rules, "Study Planner").

// ignore_for_file: prefer_initializing_formals

import 'package:brainly_life/core/constants/firestore_paths.dart';
import 'package:brainly_life/features/study_planner/data/models/study_enums.dart';
import 'package:brainly_life/features/study_planner/data/models/study_plan_model.dart';
import 'package:brainly_life/features/study_planner/data/models/study_session_model.dart';
import 'package:brainly_life/features/study_planner/data/models/subject_model.dart';
import 'package:brainly_life/features/study_planner/data/models/topic_model.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// What [StudyRemoteDataSource.changeSessionAndTopic] writes back.
typedef SessionAndTopic = ({StudySession session, Topic? topic});

class StudyRemoteDataSource {
  StudyRemoteDataSource({
    required FirebaseAuth auth,
    required FirebaseFirestore firestore,
  }) : _auth = auth,
       _firestore = firestore;

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  /// The longest we wait for Firestore. After this: TimeoutException, which
  /// FirebaseErrorMapper turns into a clear message.
  static const Duration timeout = Duration(seconds: 15);

  /// Firestore allows at most 500 writes in one batch.
  static const int maxBatchWrites = 500;

  /// The uid is read on EVERY call: the user can sign out and in again.
  /// Never taken from the caller (Master Document C.6).
  String get _uid {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw FirebaseAuthException(code: 'no-current-user');
    return uid;
  }

  CollectionReference<Map<String, dynamic>> _collection(String name) =>
      _firestore.collection(FirestorePaths.userCollection(_uid, name));

  CollectionReference<Map<String, dynamic>> get _subjects =>
      _collection(FirestorePaths.subjects);
  CollectionReference<Map<String, dynamic>> get _topics =>
      _collection(FirestorePaths.topics);
  CollectionReference<Map<String, dynamic>> get _plans =>
      _collection(FirestorePaths.studyPlans);
  CollectionReference<Map<String, dynamic>> get _sessions =>
      _collection(FirestorePaths.studySessions);

  static Map<String, dynamic> _created(Map<String, dynamic> data) => {
    ...data,
    'createdAt': FieldValue.serverTimestamp(),
    'updatedAt': FieldValue.serverTimestamp(),
  };

  static Map<String, dynamic> _updated(Map<String, dynamic> data) => {
    ...data,
    'updatedAt': FieldValue.serverTimestamp(),
  };

  static FirebaseException _notFound() =>
      FirebaseException(plugin: 'cloud_firestore', code: 'not-found');

  // --------------------------------------------------------------------- ids

  /// A new document id, made on the device (works offline).
  String newPlanId() => _plans.doc().id;
  String newSessionId() => _sessions.doc().id;

  // ---------------------------------------------------------------- subjects

  Future<List<Subject>> getSubjects() async {
    final snapshot = await _subjects.get().timeout(timeout);
    return [
      for (final doc in snapshot.docs)
        Subject.fromFirestore(doc.id, doc.data()),
    ];
  }

  /// Saves [subject] with a new id and returns that id.
  Future<String> createSubject(Subject subject) async {
    final ref = _subjects.doc();
    await ref.set(_created(subject.toFirestore())).timeout(timeout);
    return ref.id;
  }

  /// Throws 'not-found' when the subject does not exist.
  Future<void> updateSubject(Subject subject) => _subjects
      .doc(subject.id)
      .update(_updated(subject.toFirestore()))
      .timeout(timeout);

  /// Deletes the subject, its topics and their sessions. Throws 'not-found'
  /// when the subject does not exist.
  Future<void> deleteSubject(String subjectId) async {
    final ref = _subjects.doc(subjectId);
    final doc = await ref.get().timeout(timeout);
    if (!doc.exists) throw _notFound();

    final topics = await _topics
        .where('subjectId', isEqualTo: subjectId)
        .get()
        .timeout(timeout);
    final sessions = await _sessions
        .where('subjectId', isEqualTo: subjectId)
        .get()
        .timeout(timeout);
    await _commit([
      for (final session in sessions.docs)
        (WriteBatch b) => b.delete(session.reference),
      for (final topic in topics.docs)
        (WriteBatch b) => b.delete(topic.reference),
      (WriteBatch b) => b.delete(ref),
    ]);
  }

  // ------------------------------------------------------------------ topics

  Future<List<Topic>> getTopics({String? subjectId}) async {
    Query<Map<String, dynamic>> query = _topics;
    if (subjectId != null) {
      query = query.where('subjectId', isEqualTo: subjectId);
    }
    final snapshot = await query.get().timeout(timeout);
    return [
      for (final doc in snapshot.docs) Topic.fromFirestore(doc.id, doc.data()),
    ];
  }

  /// Saves [topic] with a new id and returns that id. Throws 'not-found'
  /// when its subject does not exist.
  Future<String> createTopic(Topic topic) async {
    final subject = await _subjects.doc(topic.subjectId).get().timeout(timeout);
    if (!subject.exists) throw _notFound();
    final ref = _topics.doc();
    await ref.set(_created(topic.toFirestore())).timeout(timeout);
    return ref.id;
  }

  /// Throws 'not-found' when the topic does not exist.
  Future<void> updateTopic(Topic topic) => _topics
      .doc(topic.id)
      .update(_updated(topic.toFirestore()))
      .timeout(timeout);

  /// Deletes the topic and its sessions. Throws 'not-found' when the topic
  /// does not exist.
  Future<void> deleteTopic(String topicId) async {
    final ref = _topics.doc(topicId);
    final doc = await ref.get().timeout(timeout);
    if (!doc.exists) throw _notFound();

    final sessions = await _sessions
        .where('topicId', isEqualTo: topicId)
        .get()
        .timeout(timeout);
    await _commit([
      for (final session in sessions.docs)
        (WriteBatch b) => b.delete(session.reference),
      (WriteBatch b) => b.delete(ref),
    ]);
  }

  // ------------------------------------------------------------------- plans

  /// Every plan with status `active` (normally one).
  Future<List<StudyPlan>> getActivePlans() async {
    final snapshot = await _plans
        .where('status', isEqualTo: PlanStatus.active.name)
        .get()
        .timeout(timeout);
    return [
      for (final doc in snapshot.docs)
        StudyPlan.fromFirestore(doc.id, doc.data()),
    ];
  }

  /// Saves [plan] and [sessions]. When [plan] is active, the plans in
  /// [archivePlanIds] become archived and [deleteSessionIds] are removed.
  ///
  /// Written in batches of at most [maxBatchWrites]: the new sessions and
  /// the plan first, then the old plan is archived, so a failure half way
  /// never leaves the user without a plan.
  Future<void> savePlan(
    StudyPlan plan,
    List<StudySession> sessions, {
    required List<String> archivePlanIds,
    required List<String> deleteSessionIds,
  }) => _commit([
    for (final session in sessions)
      (WriteBatch b) =>
          b.set(_sessions.doc(session.id), _created(session.toFirestore())),
    (WriteBatch b) => b.set(_plans.doc(plan.id), _created(plan.toFirestore())),
    for (final id in archivePlanIds)
      (WriteBatch b) => b.update(
        _plans.doc(id),
        _updated({'status': PlanStatus.archived.name}),
      ),
    for (final id in deleteSessionIds)
      (WriteBatch b) => b.delete(_sessions.doc(id)),
  ]);

  /// The adjustment of the active plan. One batch when it fits (it almost
  /// always does: a plan has far fewer than 500 sessions).
  Future<void> applyAdjustment(
    StudyPlan plan, {
    required List<String> missedSessionIds,
    required List<String> removedSessionIds,
    required List<StudySession> newSessions,
  }) => _commit([
    (WriteBatch b) =>
        b.update(_plans.doc(plan.id), _updated(plan.toFirestore())),
    for (final id in missedSessionIds)
      (WriteBatch b) => b.update(
        _sessions.doc(id),
        _updated({'status': SessionStatus.missed.name}),
      ),
    for (final id in removedSessionIds)
      (WriteBatch b) => b.delete(_sessions.doc(id)),
    for (final session in newSessions)
      (WriteBatch b) =>
          b.set(_sessions.doc(session.id), _created(session.toFirestore())),
  ]);

  // ---------------------------------------------------------------- sessions

  /// Index: studySessions planId + date.
  Future<List<StudySession>> getSessionsForPlan(String planId) async {
    final snapshot = await _sessions
        .where('planId', isEqualTo: planId)
        .orderBy('date')
        .get()
        .timeout(timeout);
    return [
      for (final doc in snapshot.docs)
        StudySession.fromFirestore(doc.id, doc.data()),
    ];
  }

  /// Live sessions of the days from [fromDateKey] to [toDateKey].
  Stream<List<StudySession>> watchSessions({
    required String fromDateKey,
    required String toDateKey,
  }) => _sessions
      .where('date', isGreaterThanOrEqualTo: fromDateKey)
      .where('date', isLessThanOrEqualTo: toDateKey)
      .snapshots()
      .map(
        (snapshot) => [
          for (final doc in snapshot.docs)
            StudySession.fromFirestore(doc.id, doc.data()),
        ],
      );

  /// One live session; null when it does not exist.
  Stream<StudySession?> watchSession(String sessionId) => _sessions
      .doc(sessionId)
      .snapshots()
      .map(
        (doc) =>
            doc.exists ? StudySession.fromFirestore(doc.id, doc.data()!) : null,
      );

  /// Throws 'not-found' when the session does not exist.
  Future<void> updateSession(StudySession session) => _sessions
      .doc(session.id)
      .update(_updated(session.toFirestore()))
      .timeout(timeout);

  /// Throws 'not-found' when the session does not exist.
  Future<void> deleteSession(String sessionId) async {
    final ref = _sessions.doc(sessionId);
    final doc = await ref.get().timeout(timeout);
    if (!doc.exists) throw _notFound();
    await ref.delete().timeout(timeout);
  }

  /// In ONE transaction: reads the session and its topic, asks [change] for
  /// their new values, and writes both. If another device changes them at
  /// the same time, Firestore runs it again with the fresh values, so focus
  /// minutes are never lost. Throws 'not-found' when the session does not
  /// exist.
  Future<void> changeSessionAndTopic(
    String sessionId,
    SessionAndTopic Function(StudySession session, Topic? topic) change,
  ) async {
    final sessionRef = _sessions.doc(sessionId);
    await _firestore
        .runTransaction((transaction) async {
          final sessionDoc = await transaction.get(sessionRef);
          if (!sessionDoc.exists) throw _notFound();
          final session = StudySession.fromFirestore(
            sessionDoc.id,
            sessionDoc.data()!,
          );
          final topicRef = _topics.doc(session.topicId);
          final topicDoc = await transaction.get(topicRef);
          final topic = topicDoc.exists
              ? Topic.fromFirestore(topicDoc.id, topicDoc.data()!)
              : null;

          final changed = change(session, topic);
          transaction.update(
            sessionRef,
            _updated(changed.session.toFirestore()),
          );
          final newTopic = changed.topic;
          if (newTopic != null && topic != null) {
            transaction.update(topicRef, _updated(newTopic.toFirestore()));
          }
        })
        .timeout(timeout);
  }

  /// Runs [writes] in batches of at most [maxBatchWrites].
  Future<void> _commit(List<void Function(WriteBatch batch)> writes) async {
    for (var start = 0; start < writes.length; start += maxBatchWrites) {
      final batch = _firestore.batch();
      final end = start + maxBatchWrites < writes.length
          ? start + maxBatchWrites
          : writes.length;
      for (final write in writes.sublist(start, end)) {
        write(batch);
      }
      await batch.commit().timeout(timeout);
    }
  }
}
