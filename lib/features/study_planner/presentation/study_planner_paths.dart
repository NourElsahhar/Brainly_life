import 'package:brainly_life/core/routes/app_routes.dart';

abstract final class StudyPlannerPaths {
  static String session(String sessionId) =>
      '${AppRoutes.plan}/sessions/$sessionId';

  static const String adjustPlan = '${AppRoutes.plan}/adjust';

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

  static String newPlan({String? subjectId}) => Uri(
    path: '${AppRoutes.plan}/new-plan',
    queryParameters: subjectId == null ? null : {'subjectId': subjectId},
  ).toString();

  static const String planPreview = '${AppRoutes.plan}/new-plan/preview';
}
