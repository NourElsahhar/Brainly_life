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
import 'package:get_it/get_it.dart';

String studyPlannerTimezone(GetIt getIt) => _settings(getIt).timezone;

/// The signed-in user's settings, or the defaults when nobody is signed in.
UserSettings _settings(GetIt getIt) {
  if (getIt.isRegistered<AuthCubit>()) {
    final state = getIt<AuthCubit>().state;
    if (state is Authenticated) return state.user.settings;
  }
  return UserSettings.defaults();
}

void registerStudyPlannerFeature(GetIt getIt, {required bool useMocks}) {
  // FirestoreStudyRepository is not ready yet, so both modes use the
  // in-memory repository. When it is ready, this becomes:
  //   useMocks ? MockStudyRepository(...) : FirestoreStudyRepository(...)
  getIt.registerLazySingleton<MockStudyRepository>(
    () => MockStudyRepository(timezone: studyPlannerTimezone(getIt)),
  );
  getIt.registerLazySingleton<StudyRepository>(
    () => getIt<MockStudyRepository>(),
  );

  // Contracts other features use (Master Document Part C).
  // M4: a finished focus session adds its minutes to the study session.
  getIt.registerLazySingleton<StudySessionCompletionPort>(
    () => getIt<MockStudyRepository>(),
  );
  // M3: the "Next study session" card on Home.
  getIt.registerLazySingleton<StudySummaryProvider>(
    () => DefaultStudySummaryProvider(repository: getIt<StudyRepository>()),
  );

  // Cubits: a new one for every screen, with the timezone of that moment.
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

  // AI plans: M5's AiClient (registered by the ai_assistant feature; mock
  // or Cloud Functions depending on useMocks) through M1's gateway.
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

  // The preview gets the plan the wizard made:
  //   getIt<PlanPreviewCubit>(param1: generatedPlan)
  getIt.registerFactoryParam<PlanPreviewCubit, GeneratedPlan, void>(
    (generated, _) => PlanPreviewCubit(
      getIt<StudyRepository>(),
      generated: generated,
      timezone: studyPlannerTimezone(getIt),
    ),
  );
}
