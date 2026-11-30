// The Baseet AI chat screen (design: baseet_ai_chat.html).
//
//   empty       -> glowing logo, "Hi! I'm Baseet AI", 4 suggestion cards
//   messages    -> user bubbles (right) and AI cards (left) with study
//                  sessions as cards, action pills, copy and time
//   sending     -> animated "Baseet AI is thinking…" bubble
//   error       -> friendly card with "Try again"
//   daily limit -> banner above a locked input
//
// The widgets are in ../widgets/chat_widgets.dart. The logic (ChatCubit,
// AiActionHandler) did not change.

import 'package:brainly_life/core/ai/ai.dart';
import 'package:brainly_life/core/routes/app_routes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../core/errors/failure.dart';
import '../../../../core/widgets/widgets.dart';
import '../../data/models/chat_message.dart';
import '../../logic/ai_action_handler.dart';
import '../../logic/chat_cubit.dart';
import '../../logic/chat_state.dart';
import '../widgets/chat_widgets.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({
    super.key,
    required this.actions,
    required this.openAction,
  });

  final AiActionHandler actions;
  final void Function(BuildContext, AiActionType) openAction;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _completed = <(String, int)>{};
  bool _handlingAction = false;
  String? _validation;

  /// Messages already on screen, so only new ones animate in.
  final _shown = <String>{};

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _submit([String? prompt]) {
    final text = (prompt ?? _input.text).trim();
    if (text.isEmpty || text.runes.length > ChatCubit.maxMessageLength) {
      setState(() => _validation = AppStrings.messageLength);
      return;
    }
    if (prompt == null) _input.clear();
    setState(() => _validation = null);
    context.read<ChatCubit>().send(text);
  }

  Future<bool> _confirm(String title, String message) =>
      ConfirmDialog.show(context, title: title, message: message);

  Future<void> _runAction(ChatMessage message, int index) async {
    final action = message.actions[index];
    if (_handlingAction || _completed.contains((message.id, index))) return;
    setState(() => _handlingAction = true);
    try {
      final confirmed = await _confirm(
        _label(action.type),
        action.title ?? _label(action.type),
      );
      if (!mounted || !confirmed) return;
      final result = await widget.actions.execute(action, confirmed: true);
      if (!mounted) return;
      result.fold(
        onSuccess: (type) {
          if (type == null) return;
          if (type == AiActionType.startFocus ||
              type == AiActionType.openPlan) {
            widget.openAction(context, type);
          } else {
            setState(() => _completed.add((message.id, index)));
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text(AppStrings.actionDone)),
            );
          }
        },
        onFailure: (failure) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(failure.userMessage)));
        },
      );
    } finally {
      if (mounted) setState(() => _handlingAction = false);
    }
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    });
  }

  static bool _isKind(Failure failure, AiErrorCode kind) =>
      failure is AiGatewayFailure && failure.kind == kind;

  /// "Today", "Yesterday" or the date, for the separator pill.
  static String _dayLabel(DateTime time) {
    final local = time.toLocal();
    final now = DateTime.now();
    final day = DateTime(local.year, local.month, local.day);
    final today = DateTime(now.year, now.month, now.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return AppStrings.chatToday;
    if (diff == 1) return AppStrings.chatYesterday;
    return '${local.day}/${local.month}/${local.year}';
  }

  @override
  Widget build(BuildContext context) => BlocConsumer<ChatCubit, ChatState>(
    listener: (_, _) => _scrollToEnd(),
    builder: (context, state) {
      final cubit = context.read<ChatCubit>();
      final messages = switch (state) {
        ChatLoaded(:final messages) || ChatError(:final messages) => messages,
        _ => const <ChatMessage>[],
      };
      final sending = state is ChatLoaded && state.isSending;
      final busy =
          state is ChatInitial ||
          state is ChatLoading ||
          state is ChatLoaded && (state.isSending || state.isClearing);
      final limitReached =
          state is ChatError && _isKind(state.failure, AiErrorCode.rateLimited);
      final lastAssistant = messages.lastIndexWhere(
        (m) => m.role == ChatRole.assistant,
      );

      return Scaffold(
        appBar: ChatTopBar(
          onAnalytics: () => context.push(AppRoutes.analytics),
          onNewChat: busy || messages.isEmpty
              ? null
              : () async {
                  final confirmed = await _confirm(
                    AppStrings.clearConversation,
                    AppStrings.clearConversationPrompt,
                  );
                  if (confirmed && mounted) {
                    _shown.clear();
                    await cubit.clear();
                  }
                },
        ),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              Expanded(
                child: switch (state) {
                  ChatInitial() || ChatLoading() => const Center(
                    child: CircularProgressIndicator(),
                  ),
                  ChatEmpty() => SingleChildScrollView(
                    child: ChatEmptyHero(onSuggestion: _submit),
                  ),
                  _ => ListView(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                    children: [
                      for (var i = 0; i < messages.length; i++) ...[
                        if (i == 0 ||
                            _dayLabel(messages[i].createdAt) !=
                                _dayLabel(messages[i - 1].createdAt))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: ChatDaySeparator(
                              label: _dayLabel(messages[i].createdAt),
                            ),
                          ),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: _animated(messages[i], i == lastAssistant),
                        ),
                      ],
                      if (sending)
                        const Padding(
                          padding: EdgeInsets.only(bottom: 16),
                          child: ChatAppear(child: ThinkingBubble()),
                        ),
                      if (state is ChatLoaded && state.isClearing)
                        const LinearProgressIndicator(),
                      if (state is ChatError && !limitReached)
                        ChatAppear(
                          child: ChatErrorCard(
                            title:
                                _isKind(
                                  state.failure,
                                  AiErrorCode.providerUnavailable,
                                )
                                ? AppStrings.chatBusyTitle
                                : AppStrings.chatErrorTitle,
                            message: state.failure.userMessage,
                            onRetry: state.canRetry ? cubit.retry : null,
                          ),
                        ),
                    ],
                  ),
                },
              ),
              ChatComposer(
                controller: _input,
                onSend: _submit,
                onQuickPrompt: _submit,
                busy: busy,
                locked: limitReached,
                showQuickChips: messages.isNotEmpty,
                maxLength: ChatCubit.maxMessageLength,
                errorText: _validation,
                limitBanner: limitReached
                    ? DailyLimitBanner(
                        limit: GeminiAiClient.dailyLimits[AiFeature.chat]!,
                      )
                    : null,
              ),
            ],
          ),
        ),
      );
    },
  );

  Widget _animated(ChatMessage message, bool isLastAssistant) {
    final child = message.role == ChatRole.user
        ? UserBubble(message: message)
        : AssistantMessage(
            message: message,
            actionLabel: _label,
            isActionDone: (index) => _completed.contains((message.id, index)),
            onAction: _handlingAction
                ? null
                : (index) => _runAction(message, index),
            showDisclaimer: isLastAssistant,
          );
    // Only messages that were not on screen before animate in.
    if (_shown.add(message.id)) return ChatAppear(child: child);
    return child;
  }

  String _label(AiActionType kind) => switch (kind) {
    AiActionType.createTask => 'Create task',
    AiActionType.createHabit => 'Create habit',
    AiActionType.startFocus => 'Start focus',
    AiActionType.openPlan => 'Open plan',
  };
}
