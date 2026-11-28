// Routes of the study_planner feature (owner: M2).
// app_router.dart combines the route lists of all features.

import 'package:brainly_life/core/routes/app_routes.dart';
import 'package:brainly_life/features/study_planner/presentation/screens/subject_detail_screen.dart';
import 'package:brainly_life/features/study_planner/presentation/screens/subject_form_screen.dart';
import 'package:brainly_life/features/study_planner/presentation/screens/subjects_screen.dart';
import 'package:brainly_life/features/study_planner/presentation/screens/topic_form_screen.dart';
import 'package:brainly_life/features/study_planner/presentation/screens/plan_wizard_screen.dart';
import 'package:brainly_life/features/study_planner/logic/plan_generation_service.dart';
import 'package:brainly_life/features/study_planner/presentation/screens/plan_preview_screen.dart';
import 'package:brainly_life/features/study_planner/presentation/study_planner_paths.dart';
import 'package:brainly_life/features/study_planner/presentation/screens/study_plan_screen.dart';
import 'package:brainly_life/features/study_planner/presentation/screens/session_detail_screen.dart';
import 'package:go_router/go_router.dart';

final List<RouteBase> studyPlannerRoutes = [
  // The Plan tab: the weekly study plan. Every path here must match
  // StudyPlannerPaths.
  GoRoute(
    path: AppRoutes.plan,
    builder: (context, state) => const StudyPlanScreen(),
    routes: [
      GoRoute(
        path: 'new-plan',
        builder: (context, state) =>
            PlanWizardScreen(subjectId: state.uri.queryParameters['subjectId']),
        routes: [
          // The plan comes in `extra`. Without it (a restart, a typed
          // link) there is nothing to preview, so go back to the wizard.
          GoRoute(
            path: 'preview',
            redirect: (context, state) => state.extra is GeneratedPlan
                ? null
                : StudyPlannerPaths.newPlan(),
            builder: (context, state) =>
                PlanPreviewScreen(generated: state.extra! as GeneratedPlan),
          ),
        ],
      ),
      GoRoute(
        path: 'sessions/:sessionId',
        builder: (context, state) =>
            SessionDetailScreen(sessionId: state.pathParameters['sessionId']!),
      ),
      GoRoute(
        path: 'subjects',
        builder: (context, state) => const SubjectsScreen(),
        routes: [
          // 'new' comes first, so "new" is never read as a subject id.
          GoRoute(
            path: 'new',
            builder: (context, state) => const SubjectFormScreen(),
          ),
          GoRoute(
            path: ':id',
            builder: (context, state) =>
                SubjectDetailScreen(subjectId: state.pathParameters['id']!),
            routes: [
              GoRoute(
                path: 'edit',
                builder: (context, state) =>
                    SubjectFormScreen(subjectId: state.pathParameters['id']),
              ),
              // 'topics/new' comes before 'topics/:topicId/edit' for the
              // same reason as 'new'.
              GoRoute(
                path: 'topics/new',
                builder: (context, state) =>
                    TopicFormScreen(subjectId: state.pathParameters['id']!),
              ),
              GoRoute(
                path: 'topics/:topicId/edit',
                builder: (context, state) => TopicFormScreen(
                  subjectId: state.pathParameters['id']!,
                  topicId: state.pathParameters['topicId'],
                ),
              ),
            ],
          ),
        ],
      ),
    ],
  ),
];
