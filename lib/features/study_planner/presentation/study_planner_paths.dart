import 'package:brainly_life/core/routes/app_routes.dart';

/// Paths of the study planner screens inside the Plan tab.
/// (They can move to AppRoutes when M1 adds them there.)
abstract final class StudyPlannerPaths {
  /// The Session detail screen of one study session.
  static String session(String sessionId) =>
      '${AppRoutes.plan}/sessions/$sessionId';

  /// The subjects list. The Plan tab itself shows the weekly plan.
  static const String subjects = '${AppRoutes.plan}/subjects';

  static const String newSubject = '${AppRoutes.plan}/subjects/new';

  static String subjectDetail(String subjectId) =>
      '${AppRoutes.plan}/subjects/$subjectId';

  static String editSubject(String subjectId) =>
      '${AppRoutes.plan}/subjects/$subjectId/edit';

  static String newTopic(String subjectId) =>
      '${AppRoutes.plan}/subjects/$subjectId/topics/new';

  static String editTopic(String subjectId, String topicId) =>
      '${AppRoutes.plan}/subjects/$subjectId/topics/$topicId/edit';

  /// The plan wizard. With [subjectId], only that subject starts selected.
  static String newPlan({String? subjectId}) => Uri(
    path: '${AppRoutes.plan}/new-plan',
    queryParameters: subjectId == null ? null : {'subjectId': subjectId},
  ).toString();

  /// The preview of a generated plan. Open it with
  /// `context.push(planPreview, extra: generatedPlan)`.
  static const String planPreview = '${AppRoutes.plan}/new-plan/preview';
}
