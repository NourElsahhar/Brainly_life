import 'package:brainly_life/core/theme/theme.dart';
import 'package:brainly_life/core/widgets/widgets.dart';
import 'package:brainly_life/features/study_planner/data/models/topic_model.dart';
import 'package:brainly_life/features/study_planner/logic/subject_detail_cubit.dart';
import 'package:brainly_life/features/study_planner/logic/subject_detail_state.dart';
import 'package:brainly_life/features/study_planner/presentation/study_planner_paths.dart';
import 'package:brainly_life/features/study_planner/presentation/widgets/subject_header_card.dart';
import 'package:brainly_life/features/study_planner/presentation/widgets/topic_tile.dart';
import 'package:brainly_life/injection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:brainly_life/features/study_planner/logic/topic_form_state.dart';
import 'package:brainly_life/core/constants/app_strings.dart';
import 'package:go_router/go_router.dart';

/// The page of one subject. Closes with the subject name when the subject
/// was deleted, so the list can say so.
class SubjectDetailScreen extends StatelessWidget {
  const SubjectDetailScreen({super.key, required this.subjectId});

  final String subjectId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<SubjectDetailCubit>()..load(subjectId),
      child: const SubjectDetailView(),
    );
  }
}

class SubjectDetailView extends StatelessWidget {
  const SubjectDetailView({super.key});

  Future<void> _editSubject(BuildContext context, String subjectId) async {
    final cubit = context.read<SubjectDetailCubit>();
    final saved = await context.push<bool>(
      StudyPlannerPaths.editSubject(subjectId),
    );
    if (saved != true || !context.mounted) return;
    AppSnackBar.success(context, AppStrings.studySubjectSaved);
    await cubit.reload();
  }

  Future<void> _confirmDeleteSubject(
    BuildContext context,
    SubjectDetailLoaded state,
  ) async {
    final cubit = context.read<SubjectDetailCubit>();
    final ok = await ConfirmDialog.show(
      context,
      title: AppStrings.studyDeleteSubjectTitle(state.overview.subject.name),
      message: AppStrings.studyDeleteSubjectMessage(state.overview.topicCount),
      confirmLabel: AppStrings.studyDelete,
      isDestructive: true,
    );
    if (ok) await cubit.deleteSubject();
  }

  Future<void> _deleteTopic(BuildContext context, Topic topic) async {
    final cubit = context.read<SubjectDetailCubit>();
    final ok = await ConfirmDialog.show(
      context,
      title: AppStrings.studyDeleteTopicTitle(topic.title),
      message: AppStrings.studyDeleteTopicMessage,
      confirmLabel: AppStrings.studyDelete,
      isDestructive: true,
    );
    if (ok) await cubit.deleteTopic(topic);
  }

  /// Opens the topic form (new when [topic] is null), then refreshes the
  /// page if the topic was saved or deleted there.
  Future<void> _openTopicForm(
    BuildContext context,
    String subjectId, {
    Topic? topic,
  }) async {
    final cubit = context.read<SubjectDetailCubit>();
    final path = topic == null
        ? StudyPlannerPaths.newTopic(subjectId)
        : StudyPlannerPaths.editTopic(subjectId, topic.id);
    final result = await context.push<TopicFormResult>(path);
    if (result == null || !context.mounted) return;
    switch (result) {
      case TopicFormResult.saved:
        AppSnackBar.success(context, AppStrings.studyTopicSaved);
      case TopicFormResult.deleted:
        AppSnackBar.success(
          context,
          AppStrings.studyDeleted(topic?.title ?? ''),
        );
    }
    await cubit.reload();
  }

  void _generatePlan(BuildContext context, String subjectId) {
    context.push(StudyPlannerPaths.newPlan(subjectId: subjectId));
  }

  void _onStateChanged(BuildContext context, SubjectDetailState state) {
    switch (state) {
      case SubjectDetailDeleted(:final subjectName):
        context.pop(subjectName);
      case SubjectDetailLoaded(:final actionFailure?):
        AppSnackBar.error(context, actionFailure.userMessage);
      case SubjectDetailLoaded(:final deletedTopicTitle?):
        AppSnackBar.success(
          context,
          AppStrings.studyDeleted(deletedTopicTitle),
        );
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final loaded = context.select<SubjectDetailCubit, SubjectDetailLoaded?>(
      (cubit) => switch (cubit.state) {
        final SubjectDetailLoaded s => s,
        _ => null,
      },
    );

    return Scaffold(
      appBar: BaseetAppBar.inner(
        title: AppStrings.studySubjectTitle,
        actions: [
          if (loaded != null) ...[
            AppBarIconButton(
              tooltip: AppStrings.studyEditSubject,
              icon: Icons.edit_outlined,
              filled: false,
              onPressed: () =>
                  _editSubject(context, loaded.overview.subject.id),
            ),
            AppBarIconButton(
              tooltip: AppStrings.studyDeleteSubject,
              icon: Icons.delete_outline_rounded,
              filled: false,
              onPressed: () => _confirmDeleteSubject(context, loaded),
            ),
          ],
        ],
      ),
      bottomNavigationBar: loaded == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screenMargin,
                  AppSpacing.s2,
                  AppSpacing.screenMargin,
                  AppSpacing.s4,
                ),
                child: AppButton(
                  label: AppStrings.studyGeneratePlan,
                  icon: Icons.auto_awesome_rounded,
                  onPressed: loaded.topics.isEmpty
                      ? null
                      : () =>
                            _generatePlan(context, loaded.overview.subject.id),
                ),
              ),
            ),
      body: BlocConsumer<SubjectDetailCubit, SubjectDetailState>(
        listener: _onStateChanged,
        builder: (context, state) => switch (state) {
          // Deleted: the page is closing, keep a spinner for that moment.
          SubjectDetailLoading() ||
          SubjectDetailDeleted() => const LoadingView(),
          SubjectDetailNotFound() => EmptyView(
            icon: Icons.search_off_rounded,
            title: AppStrings.studySubjectNotFound,
            message: AppStrings.studyMaybeDeleted,
            actionLabel: AppStrings.studyBackToSubjects,
            onAction: () => context.pop(),
          ),
          SubjectDetailError(:final failure) => ErrorView(
            failure: failure,
            onRetry: context.read<SubjectDetailCubit>().reload,
          ),
          SubjectDetailLoaded() => _LoadedBody(
            state: state,
            onAddTopic: () =>
                _openTopicForm(context, state.overview.subject.id),
            onEditTopic: (topic) => _openTopicForm(
              context,
              state.overview.subject.id,
              topic: topic,
            ),
            onDeleteTopic: (topic) => _deleteTopic(context, topic),
          ),
        },
      ),
    );
  }
}

class _LoadedBody extends StatelessWidget {
  const _LoadedBody({
    required this.state,
    required this.onAddTopic,
    required this.onEditTopic,
    required this.onDeleteTopic,
  });

  final SubjectDetailLoaded state;
  final VoidCallback onAddTopic;
  final ValueChanged<Topic> onEditTopic;
  final ValueChanged<Topic> onDeleteTopic;

  @override
  Widget build(BuildContext context) {
    final topics = state.topics;
    final p = context.palette;

    return RefreshIndicator(
      onRefresh: context.read<SubjectDetailCubit>().reload,
      child: ListView(
        padding: const EdgeInsets.all(AppSpacing.screenMargin),
        children: [
          SubjectHeaderCard(overview: state.overview),
          const SizedBox(height: AppSpacing.s6),
          Row(
            children: [
              Expanded(
                child: Text(
                  AppStrings.studyTopicsTitle,
                  style: context.text.headlineSmall,
                ),
              ),
              TextButton.icon(
                onPressed: onAddTopic,
                icon: const Icon(Icons.add_rounded),
                label: const Text(AppStrings.studyAddTopic),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s2),
          if (topics.isEmpty)
            AppCard(
              child: Text(
                AppStrings.studyNoTopics,
                style: context.text.bodyMedium?.copyWith(
                  color: p.textSecondary,
                ),
              ),
            )
          else
            for (final topic in topics)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.s3),
                child: TopicTile(
                  key: ValueKey(topic.id),
                  topic: topic,
                  onEdit: () => onEditTopic(topic),
                  onDelete: () => onDeleteTopic(topic),
                ),
              ),
        ],
      ),
    );
  }
}
