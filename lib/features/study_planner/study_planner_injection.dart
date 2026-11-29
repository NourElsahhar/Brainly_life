// Dependency injection for the study_planner feature (owner: M2).
// injection.dart calls this function once when the app starts.
//
//   - Repositories and providers: registerLazySingleton (one for the app)
//   - Cubits: registerFactory (a new one for every screen)

import 'package:brainly_life/core/ai/ai_client.dart';
import 'package:brainly_life/features/study_planner/logic/ai_plan_generation_service.dart';
import 'package:brainly_life/features/study_planner/logic/plan_generation_service.dart';
import 'package:brainly_life/features/study_planner/logic/plan_wizard_cubit.dart';
import 'package:brainly_life/features/study_planner/logic/study_plan_payload.dart';
import 'package:clock/clock.dart';
import 'package:brainly_life/features/auth/data/models/user_settings_model.dart';
import 'package:brainly_life/features/auth/logic/auth_cubit.dart';
import 'package:brainly_life/features/auth/logic/auth_state.dart';
import 'package:brainly_life/features/home/data/repositories/home_summary_port.dart';
import 'package:brainly_life/features/study_planner/data/repositories/mock_study_repository.dart';
import 'package:brainly_life/features/study_planner/data/repositories/study_repository.dart';
import 'package:brainly_life/features/study_planner/data/repositories/study_session_completion_port.dart';
import 'package:brainly_life/features/study_planner/data/repositories/study_summary_provider.dart';
import 'package:brainly_life/features/study_planner/logic/subject_detail_cubit.dart';
import 'package:brainly_life/features/study_planner/logic/subject_form_cubit.dart';
import 'package:brainly_life/features/study_planner/logic/subjects_cubit.dart';
import 'package:brainly_life/features/study_planner/logic/topic_form_cubit.dart';
import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:brainly_life/features/study_planner/logic/plan_preview_cubit.dart';
import 'package:brainly_life/features/study_planner/logic/plan_cubit.dart';
import 'package:brainly_life/features/study_planner/logic/session_detail_cubit.dart';
import 'package:brainly_life/features/study_planner/logic/plan_adjust_cubit.dart';
import 'package:brainly_life/features/study_planner/data/datasources/study_remote_data_source.dart';
import 'package:brainly_life/features/study_planner/data/repositories/firestore_study_repository.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get_it/get_it.dart';

String studyPlannerTimezone(GetIt getIt) => _settings(getIt).timezone;

UserSettings _settings(GetIt getIt) {
  if (getIt.isRegistered<AuthCubit>()) {
    final state = getIt<AuthCubit>().state;
    if (state is Authenticated) return state.user.settings;
  }
  return UserSettings.defaults();
}

void registerStudyPlannerFeature(GetIt getIt, {required bool useMocks}) {
  // Mock mode: sample data in memory. Real mode: users/{uid}/subjects,
  // topics, studyPlans and studySessions in Firestore.
  getIt.registerLazySingleton<StudyRepository>(
    () => useMocks
        ? MockStudyRepository(timezone: studyPlannerTimezone(getIt))
        : FirestoreStudyRepository(
            dataSource: StudyRemoteDataSource(
              auth: getIt<FirebaseAuth>(),
              firestore: getIt<FirebaseFirestore>(),
            ),
          ),
  );

  // The same object as StudyRepository: both implementations also
  // implement the port, so Focus and the Plan screens see the same data.
  getIt.registerLazySingleton<StudySessionCompletionPort>(
    () => getIt<StudyRepository>() as StudySessionCompletionPort,
  );

  getIt.registerLazySingleton<StudySummaryProvider>(
    () => DefaultStudySummaryProvider(repository: getIt<StudyRepository>()),
  );

  getIt.registerFactory(
    () => SubjectsCubit(getIt(), timezone: studyPlannerTimezone(getIt)),
  );
  getIt.registerFactory(
    () => SubjectFormCubit(getIt(), timezone: studyPlannerTimezone(getIt)),
  );
  getIt.registerFactory(
    () => SubjectDetailCubit(getIt(), timezone: studyPlannerTimezone(getIt)),
  );
  getIt.registerFactory(() => TopicFormCubit(getIt()));

  getIt.registerFactory(
    () => SessionDetailCubit(
      getIt<StudyRepository>(),
      timezone: studyPlannerTimezone(getIt),
    ),
  );

  getIt.registerFactory(() {
    final settings = _settings(getIt);
    return PlanCubit(
      getIt<StudyRepository>(),
      timezone: settings.timezone,
      weekStartDay: settings.weekStartDay,
    );
  });

  getIt.registerFactory<PlanGenerationService>(
    () => AiPlanGenerationService(
      aiClient: getIt<AiClient>(),
      repository: getIt<StudyRepository>(),
      timezone: studyPlannerTimezone(getIt),
      debugLog: kDebugMode ? debugPrint : null,
    ),
  );
  getIt.registerFactory(
    () => PlanWizardCubit(
      getIt<StudyRepository>(),
      getIt<PlanGenerationService>(),
      payloadBuilder: StudyPlanPayloadBuilder(
        clock: const Clock(),
        timezone: studyPlannerTimezone(getIt),
      ),
    ),
  );

  getIt.registerFactory(
    () => PlanAdjustCubit(
      getIt<StudyRepository>(),
      generationService: getIt<PlanGenerationService>(),
      payloadBuilder: StudyPlanPayloadBuilder(
        clock: const Clock(),
        timezone: studyPlannerTimezone(getIt),
      ),
    ),
  );

  getIt.registerFactoryParam<PlanPreviewCubit, GeneratedPlan, void>(
    (generated, _) => PlanPreviewCubit(
      getIt<StudyRepository>(),
      generated: generated,
      timezone: studyPlannerTimezone(getIt),
    ),
  );
}
