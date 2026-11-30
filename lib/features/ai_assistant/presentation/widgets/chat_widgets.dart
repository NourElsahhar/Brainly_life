// The pieces of the Baseet AI chat screen (design: baseet_ai_chat.html).
//
//   ChatTopBar          logo + "Baseet AI" + analytics + new chat
//   BaseetMark          our "B" symbol in a rounded box / circle
//   ChatEmptyHero       glowing logo, "Hi! I'm Baseet AI", 4 suggestion cards
//   ChatDaySeparator    "Today" pill
//   UserBubble          purple bubble on the right + time
//   AssistantMessage    avatar + card (text and session cards) + actions
//   ThinkingBubble      animated dots "Baseet AI is thinking…"
//   ChatErrorCard       friendly error + "Try again"
//   DailyLimitBanner    "You've reached today's AI limit"
//   ChatComposer        quick chips + rounded input + round send button
//
// Colors come from context.palette, so dark and light mode both work.

import 'package:brainly_life/core/constants/app_strings.dart';
import 'package:brainly_life/core/theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/models/chat_message.dart';
import 'chat_reply_parser.dart';

/// Our logo symbol (the "B").
const String baseetSymbolAsset =
    'assets/branding/baseet_symbol_transparent.png';

bool _isDark(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark;

/// "16:42" in the phone's local time.
String chatTime(DateTime time) {
  final local = time.toLocal();
  return '${local.hour.toString().padLeft(2, '0')}:'
      '${local.minute.toString().padLeft(2, '0')}';
}

// ---------------------------------------------------------------------------
// Logo
// ---------------------------------------------------------------------------

/// The Baseet symbol on a soft background, with a purple glow.
class BaseetMark extends StatelessWidget {
  const BaseetMark({super.key, this.size = 32, this.circle = false});

  final double size;
  final bool circle;

  @override
  Widget build(BuildContext context) {
    final dark = _isDark(context);
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.14),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF242238) : Colors.white,
        shape: circle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circle ? null : BorderRadius.circular(size * 0.31),
        border: Border.all(
          color: const Color(0xFFA29BFE).withValues(alpha: dark ? 0.28 : 0.35),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF6C5CE7)
                .withValues(alpha: dark ? 0.40 : 0.22),
            blurRadius: size * 0.45,
            offset: Offset(0, size * 0.12),
          ),
        ],
      ),
      child: Image.asset(
        baseetSymbolAsset,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => Icon(
          Icons.auto_awesome_rounded,
          size: size * 0.6,
          color: const Color(0xFF6C5CE7),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Top bar
// ---------------------------------------------------------------------------

class ChatTopBar extends StatelessWidget implements PreferredSizeWidget {
  const ChatTopBar({
    super.key,
    required this.onAnalytics,
    required this.onNewChat,
  });

  final VoidCallback onAnalytics;

  /// null = disabled (no messages or busy).
  final VoidCallback? onNewChat;

  @override
  Size get preferredSize => const Size.fromHeight(56);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SafeArea(
      bottom: false,
      child: SizedBox(
        height: 56,
        child: Padding(
          padding: const EdgeInsetsDirectional.only(start: 20, end: 12),
          child: Row(
            children: [
              const BaseetMark(size: 32),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  AppStrings.brainlyAi,
                  style: context.text.titleLarge?.copyWith(
                    fontFamily: AppTextStyles.headingFont,
                    fontSize: 18,
                    height: 24 / 18,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                    color: p.textPrimary,
                  ),
                ),
              ),
              IconButton(
                tooltip: AppStrings.analytics,
                icon: const Icon(Icons.insights_rounded, size: 22),
                color: p.textSecondary,
                onPressed: onAnalytics,
              ),
              IconButton(
                tooltip: AppStrings.chatNewChat,
                icon: const Icon(Icons.edit_square, size: 22),
                color: p.textSecondary,
                onPressed: onNewChat,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Empty state
// ---------------------------------------------------------------------------

class ChatEmptyHero extends StatelessWidget {
  const ChatEmptyHero({super.key, required this.onSuggestion});

  final ValueChanged<String> onSuggestion;

  static const _suggestions = [
    (Icons.today_rounded, AppStrings.chatSuggestToday, _Tone.purple),
    (Icons.event_available_rounded, AppStrings.chatSuggestExam, _Tone.teal),
    (Icons.checklist_rounded, AppStrings.chatSuggestPriorities, _Tone.yellow),
    (
      Icons.local_fire_department_rounded,
      AppStrings.chatSuggestMotivate,
      _Tone.red,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final dark = _isDark(context);
    return Container(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(0, -0.75),
          radius: 0.9,
          colors: [
            const Color(0xFF6C5CE7).withValues(alpha: dark ? 0.22 : 0.10),
            const Color(0x006C5CE7),
          ],
        ),
      ),
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 12),
      child: Column(
        children: [
          const _GlowingOrb(),
          const SizedBox(height: 12),
          Text(
            AppStrings.chatHello,
            textAlign: TextAlign.center,
            style: context.text.headlineSmall?.copyWith(
              fontFamily: AppTextStyles.headingFont,
              fontSize: 24,
              height: 32 / 24,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 290),
            child: Text(
              AppStrings.chatHelloSubtitle,
              textAlign: TextAlign.center,
              style: context.text.bodyLarge?.copyWith(
                fontSize: 15,
                height: 22 / 15,
                color: p.textSecondary,
              ),
            ),
          ),
          const SizedBox(height: 32),
                    // Two rows of two cards. Each row is as tall as its tallest card,
          // so long text never overflows (any font size).
          for (var row = 0; row < _suggestions.length; row += 2) ...[
            if (row > 0) const SizedBox(height: 12),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = row; i < row + 2; i++) ...[
                    if (i > row) const SizedBox(width: 12),
                    Expanded(
                      child: _SuggestionCard(
                        icon: _suggestions[i].$1,
                        text: _suggestions[i].$2,
                        tone: _suggestions[i].$3,
                        onTap: () => onSuggestion(_suggestions[i].$2),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _GlowingOrb extends StatefulWidget {
  const _GlowingOrb();

  @override
  State<_GlowingOrb> createState() => _GlowingOrbState();
}

class _GlowingOrbState extends State<_GlowingOrb>
    with SingleTickerProviderStateMixin {
  /// A few slow "breaths" when the screen opens, then it rests. (A
  /// never-ending animation would also keep widget tests from settling.)
  static const int _breaths = 3;

  late final AnimationController _breathe = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );
  int _halfCycles = 0;

  @override
  void initState() {
    super.initState();
    _breathe.addStatusListener((status) {
      if (_halfCycles >= _breaths * 2 - 1) return;
      _halfCycles++;
      if (status == AnimationStatus.completed) _breathe.reverse();
      if (status == AnimationStatus.dismissed) _breathe.forward();
    });
    _breathe.forward();
  }

  @override
  void dispose() {
    _breathe.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = _isDark(context);
    return SizedBox(
      width: 120,
      height: 120,
      child: AnimatedBuilder(
        animation: _breathe,
        builder: (context, child) {
          final t = Curves.easeInOut.transform(_breathe.value);
          return Stack(
            alignment: Alignment.center,
            children: [
              // Soft glow.
              Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      const Color(0xFF6C5CE7)
                          .withValues(alpha: 0.28 + 0.10 * t),
                      const Color(0x006C5CE7),
                    ],
                  ),
                ),
              ),
              // Thin ring.
              Container(
                margin: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: const Color(0xFFA29BFE).withValues(alpha: 0.28),
                  ),
                ),
              ),
              Transform.scale(scale: 1 + 0.03 * t, child: child),
              const Positioned(
                top: 12,
                right: 14,
                child: Icon(
                  Icons.star_rounded,
                  size: 16,
                  color: Color(0xFFC9C4FF),
                ),
              ),
              const Positioned(
                bottom: 18,
                left: 12,
                child: _Dot(size: 10, color: Color(0xFF00CEC9)),
              ),
            ],
          );
        },
        child: Container(
          width: 76,
          height: 76,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: dark ? const Color(0xFF242238) : Colors.white,
            border: Border.all(
              color: const Color(0xFFA29BFE).withValues(alpha: 0.45),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF6C5CE7).withValues(alpha: 0.55),
                blurRadius: 40,
              ),
            ],
          ),
          child: Image.asset(
            baseetSymbolAsset,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => const Icon(
              Icons.auto_awesome_rounded,
              size: 36,
              color: Color(0xFF6C5CE7),
            ),
          ),
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}

enum _Tone { purple, teal, yellow, red }

class _SuggestionCard extends StatelessWidget {
  const _SuggestionCard({
    required this.icon,
    required this.text,
    required this.tone,
    required this.onTap,
  });

  final IconData icon;
  final String text;
  final _Tone tone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (Color bg, Color fg) = switch (tone) {
      _Tone.purple => (p.primarySoft, p.primary),
      _Tone.teal => (p.tealSoft, p.teal),
      _Tone.yellow => (p.warningSoft, p.warning),
      _Tone.red => (p.errorSoft, p.error),
    };
    return Material(
      color: p.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: p.borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 20, color: fg),
              ),
              const SizedBox(height: 12),
              Text(
                text,
                style: context.text.bodyMedium?.copyWith(
                  fontSize: 14,
                  height: 20 / 14,
                  fontWeight: FontWeight.w500,
                  color: p.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Messages
// ---------------------------------------------------------------------------

class ChatDaySeparator extends StatelessWidget {
  const ChatDaySeparator({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        decoration: BoxDecoration(
          color: p.surfaceMuted,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: context.text.labelSmall?.copyWith(
            fontSize: 11,
            height: 16 / 11,
            color: p.textTertiary,
            letterSpacing: 0.2,
          ),
        ),
      ),
    );
  }
}

/// Slides a new message up a little and fades it in.
class ChatAppear extends StatelessWidget {
  const ChatAppear({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 260),
    curve: Curves.easeOutCubic,
    builder: (context, t, child) => Opacity(
      opacity: t,
      child: Transform.translate(offset: Offset(0, 12 * (1 - t)), child: child),
    ),
    child: child,
  );
}

bool _hasArabic(String text) => RegExp(r'[؀-ۿ]').hasMatch(text);

class UserBubble extends StatelessWidget {
  const UserBubble({super.key, required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final arabic = _hasArabic(message.text);
    return Align(
      alignment: AlignmentDirectional.centerEnd,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 280),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: p.primaryCTA,
                borderRadius: const BorderRadiusDirectional.only(
                  topStart: Radius.circular(20),
                  topEnd: Radius.circular(20),
                  bottomStart: Radius.circular(20),
                  bottomEnd: Radius.circular(6),
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF6C5CE7).withValues(alpha: 0.25),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: SelectableText(
                message.text,
                textDirection: arabic ? TextDirection.rtl : null,
                style: context.text.bodyLarge?.copyWith(
                  fontSize: 15,
                  height: arabic ? 24 / 15 : 22 / 15,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(chatTime(message.createdAt), style: _metaStyle(context)),
                const SizedBox(width: 4),
                Icon(Icons.done_all_rounded, size: 14, color: p.primary),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

TextStyle? _metaStyle(BuildContext context) =>
    context.text.labelSmall?.copyWith(
      fontSize: 11,
      height: 14 / 11,
      color: context.palette.textTertiary,
    );

/// The small round AI avatar next to every AI message.
class AiAvatar extends StatelessWidget {
  const AiAvatar({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.only(top: 2),
    child: BaseetMark(size: 28, circle: true),
  );
}

/// The card an AI message (or the thinking / error state) sits in.
class _AiCard extends StatelessWidget {
  const _AiCard({required this.child, this.borderColor, this.padding});

  final Widget child;
  final Color? borderColor;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final dark = _isDark(context);
    return Container(
      padding:
          padding ?? const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: const BorderRadiusDirectional.only(
          topStart: Radius.circular(6),
          topEnd: Radius.circular(20),
          bottomStart: Radius.circular(20),
          bottomEnd: Radius.circular(20),
        ),
        border: Border.all(color: borderColor ?? p.borderSubtle),
        boxShadow: dark
            ? null
            : const [
                BoxShadow(
                  color: Color(0x0F2D3436),
                  blurRadius: 10,
                  offset: Offset(0, 2),
                ),
              ],
      ),
      child: child,
    );
  }
}

/// Avatar on the left, the content on the right.
class _AiRow extends StatelessWidget {
  const _AiRow({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const AiAvatar(),
      const SizedBox(width: 8),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: children,
        ),
      ),
    ],
  );
}

class AssistantMessage extends StatelessWidget {
  const AssistantMessage({
    super.key,
    required this.message,
    required this.actionLabel,
    required this.isActionDone,
    required this.onAction,
    required this.showDisclaimer,
  });

  final ChatMessage message;
  final String Function(AiActionType) actionLabel;
  final bool Function(int index) isActionDone;

  /// null = actions are disabled (another one is running).
  final void Function(int index)? onAction;
  final bool showDisclaimer;

  static IconData actionIcon(AiActionType type) => switch (type) {
    AiActionType.openPlan => Icons.calendar_month_rounded,
    AiActionType.startFocus => Icons.timer_outlined,
    AiActionType.createTask => Icons.add_task_rounded,
    AiActionType.createHabit => Icons.repeat_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final blocks = ChatReplyParser.parse(message.text);
    final arabic = _hasArabic(message.text);
    final textStyle = context.text.bodyLarge?.copyWith(
      fontSize: 15,
      height: arabic ? 24 / 15 : 22 / 15,
      color: p.textPrimary,
    );

    return _AiRow(
      children: [
        _AiCard(
          child: SelectionArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < blocks.length; i++) ...[
                  if (i > 0) const SizedBox(height: 10),
                  switch (blocks[i]) {
                    ChatTextBlock(:final text) => Text(
                      text,
                      textDirection: arabic ? TextDirection.rtl : null,
                      style: textStyle,
                    ),
                    ChatSessionsBlock(:final sessions) => Column(
                      children: [
                        for (var j = 0; j < sessions.length; j++) ...[
                          if (j > 0) const SizedBox(height: 8),
                          SessionTile(session: sessions[j]),
                        ],
                      ],
                    ),
                  },
                ],
              ],
            ),
          ),
        ),
        if (message.actions.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var index = 0; index < message.actions.length; index++)
                _ActionPill(
                  icon: isActionDone(index)
                      ? Icons.check_rounded
                      : actionIcon(message.actions[index].type),
                  label: actionLabel(message.actions[index].type),
                  onTap: isActionDone(index) || onAction == null
                      ? null
                      : () => onAction!(index),
                ),
            ],
          ),
        ],
        const SizedBox(height: 4),
        Row(
          children: [
            Transform.translate(
              offset: const Offset(-6, 0),
              child: IconButton(
                tooltip: AppStrings.copyMessage,
                visualDensity: VisualDensity.compact,
                iconSize: 18,
                color: p.textTertiary,
                icon: const Icon(Icons.content_copy_rounded),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: message.text));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text(AppStrings.copiedMessage)),
                    );
                  }
                },
              ),
            ),
            Text(chatTime(message.createdAt), style: _metaStyle(context)),
            const Spacer(),
            if (showDisclaimer)
              Text(AppStrings.aiDisclaimer, style: _metaStyle(context)),
          ],
        ),
      ],
    );
  }
}

/// One study session: time chip, subject + topic, minutes chip.
class SessionTile extends StatelessWidget {
  const SessionTile({super.key, required this.session});

  final ChatSession session;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final dark = _isDark(context);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: dark ? p.surfaceMuted : const Color(0xFFF5F6FC),
        borderRadius: BorderRadius.circular(14),
        border: dark ? null : Border.all(color: p.borderSubtle),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              color: dark
                  ? const Color(0xFFA29BFE).withValues(alpha: 0.16)
                  : p.primarySoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              session.time,
              style: context.text.labelLarge?.copyWith(
                fontSize: 13,
                height: 16 / 13,
                fontWeight: FontWeight.w600,
                color: dark ? const Color(0xFFC9C4FF) : p.primaryPressed,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  session.subject,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodyMedium?.copyWith(
                    fontSize: 14,
                    height: 18 / 14,
                    fontWeight: FontWeight.w600,
                    color: p.textPrimary,
                  ),
                ),
                if (session.topic != null)
                  Text(
                    session.topic!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.bodySmall?.copyWith(
                      fontSize: 12,
                      height: 16 / 12,
                      color: p.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: p.tealSoft,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              '${session.minutes} ${AppStrings.minutes}',
              style: context.text.labelMedium?.copyWith(
                fontSize: 12,
                height: 16 / 12,
                fontWeight: FontWeight.w500,
                color: dark ? p.teal : p.tealStrong,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionPill extends StatelessWidget {
  const _ActionPill({required this.icon, required this.label, this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Opacity(
      opacity: onTap == null ? 0.55 : 1,
      child: Material(
        color: p.surface,
        shape: StadiumBorder(side: BorderSide(color: p.border)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(8, 0, 10, 0),
            child: SizedBox(
              height: 32,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 16, color: p.primary),
                  const SizedBox(width: 5),
                  Text(
                    label,
                    style: context.text.labelLarge?.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: p.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Thinking, error, limit
// ---------------------------------------------------------------------------

class ThinkingBubble extends StatefulWidget {
  const ThinkingBubble({super.key});

  @override
  State<ThinkingBubble> createState() => _ThinkingBubbleState();
}

class _ThinkingBubbleState extends State<ThinkingBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _dots = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat();

  @override
  void dispose() {
    _dots.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      label: AppStrings.chatThinking,
      liveRegion: true,
      child: _AiRow(
        children: [
          _AiCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedBuilder(
                  animation: _dots,
                  builder: (context, _) => Row(
                    children: [
                      for (var i = 0; i < 3; i++)
                        Padding(
                          padding: EdgeInsetsDirectional.only(
                            end: i < 2 ? 5 : 0,
                          ),
                          child: _bouncingDot(i),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    AppStrings.chatThinking,
                    style: context.text.bodyMedium?.copyWith(
                      fontSize: 13,
                      height: 18 / 13,
                      fontWeight: FontWeight.w500,
                      color: p.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Each dot rises and brightens a little after the one before it.
  Widget _bouncingDot(int index) {
    final phase = (_dots.value - index * 0.18) % 1.0;
    final wave = phase < 0.5 ? phase * 2 : (1 - phase) * 2; // 0 → 1 → 0
    return Transform.translate(
      offset: Offset(0, -3 * wave),
      child: Opacity(
        opacity: 0.35 + 0.65 * wave,
        child: const _Dot(size: 7, color: Color(0xFFA29BFE)),
      ),
    );
  }
}

class ChatErrorCard extends StatelessWidget {
  const ChatErrorCard({
    super.key,
    required this.title,
    required this.message,
    this.onRetry,
  });

  final String title;
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return _AiRow(
      children: [
        _AiCard(
          borderColor: p.warningAccent.withValues(alpha: 0.30),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: p.warningSoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.cloud_off_rounded,
                      size: 20,
                      color: p.warning,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: context.text.titleSmall?.copyWith(
                            fontSize: 15,
                            height: 20 / 15,
                            fontWeight: FontWeight.w600,
                            color: p.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          message,
                          style: context.text.bodySmall?.copyWith(
                            fontSize: 13,
                            height: 18 / 13,
                            color: p.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (onRetry != null) ...[
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: onRetry,
                  style: FilledButton.styleFrom(
                    backgroundColor: p.primaryCTA,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 16, 0),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text(AppStrings.chatTryAgain),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class DailyLimitBanner extends StatelessWidget {
  const DailyLimitBanner({super.key, required this.limit});

  final int limit;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final dark = _isDark(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: p.primarySoft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFA29BFE).withValues(alpha: dark ? 0.24 : 0.35),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: dark
                  ? const Color(0xFF6C5CE7).withValues(alpha: 0.25)
                  : Colors.white,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.hourglass_bottom_rounded,
              size: 18,
              color: p.primary,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: AppStrings.chatLimitTitle(limit),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const TextSpan(text: ' '),
                  TextSpan(
                    text: AppStrings.chatLimitSubtitle,
                    style: TextStyle(color: p.textSecondary),
                  ),
                ],
              ),
              style: context.text.bodySmall?.copyWith(
                fontSize: 13,
                height: 18 / 13,
                color: p.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Composer
// ---------------------------------------------------------------------------

class ChatComposer extends StatefulWidget {
  const ChatComposer({
    super.key,
    required this.controller,
    required this.onSend,
    required this.onQuickPrompt,
    required this.busy,
    required this.locked,
    required this.showQuickChips,
    required this.maxLength,
    this.errorText,
    this.limitBanner,
  });

  final TextEditingController controller;
  final VoidCallback onSend;
  final ValueChanged<String> onQuickPrompt;

  /// Waiting for an answer: the send button shows a spinner.
  final bool busy;

  /// Daily limit reached: the field is disabled.
  final bool locked;
  final bool showQuickChips;
  final int maxLength;
  final String? errorText;
  final Widget? limitBanner;

  static const quickPrompts = [
    (Icons.wb_sunny_outlined, AppStrings.chatQuickPlanDay),
    (Icons.lightbulb_outline_rounded, AppStrings.chatQuickExplain),
    (Icons.local_fire_department_outlined, AppStrings.chatQuickMotivate),
    (Icons.quiz_outlined, AppStrings.chatQuickQuiz),
  ];

  @override
  State<ChatComposer> createState() => _ChatComposerState();
}

class _ChatComposerState extends State<ChatComposer> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_refresh);
    _focus.addListener(_refresh);
  }

  @override
  void didUpdateWidget(covariant ChatComposer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_refresh);
      widget.controller.addListener(_refresh);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_refresh);
    _focus.dispose();
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final dark = _isDark(context);
    final length = widget.controller.text.runes.length;
    final hasText = widget.controller.text.trim().isNotEmpty;
    final canSend = hasText && !widget.busy && !widget.locked;
    final focused = _focus.hasFocus && !widget.locked;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.limitBanner != null) ...[
            widget.limitBanner!,
            const SizedBox(height: 10),
          ] else if (widget.showQuickChips) ...[
            SizedBox(
              height: 32,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: ChatComposer.quickPrompts.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final (icon, text) = ChatComposer.quickPrompts[index];
                  return _QuickChip(
                    icon: icon,
                    label: text,
                    onTap: widget.busy
                        ? null
                        : () => widget.onQuickPrompt(text),
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
          ],
          AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            constraints: const BoxConstraints(minHeight: 52),
            padding: const EdgeInsetsDirectional.fromSTEB(16, 6, 6, 6),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(
                color: focused
                    ? (dark
                          ? const Color(0xFFA29BFE).withValues(alpha: 0.55)
                          : const Color(0xFFB7ADFF))
                    : p.border,
              ),
              boxShadow: [
                if (focused)
                  BoxShadow(
                    color: const Color(0xFF6C5CE7)
                        .withValues(alpha: dark ? 0.14 : 0.10),
                    spreadRadius: 4,
                  ),
                if (!dark && !focused)
                  const BoxShadow(
                    color: Color(0x0F2D3436),
                    blurRadius: 10,
                    offset: Offset(0, 2),
                  ),
              ],
            ),
            child: Opacity(
              opacity: widget.locked ? 0.55 : 1,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: widget.controller,
                      focusNode: _focus,
                      enabled: !widget.locked,
                      minLines: 1,
                      maxLines: 4,
                      keyboardType: TextInputType.multiline,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) {
                        if (canSend) widget.onSend();
                      },
                      style: context.text.bodyLarge?.copyWith(
                        fontSize: 15,
                        height: 22 / 15,
                        color: p.textPrimary,
                      ),
                      decoration: InputDecoration(
                        isCollapsed: true,
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        disabledBorder: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(vertical: 9),
                        hintText: widget.locked
                            ? AppStrings.chatLimitHint
                            : AppStrings.chatHint,
                        hintStyle: context.text.bodyLarge?.copyWith(
                          fontSize: 15,
                          color: p.textTertiary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _SendButton(
                    enabled: canSend,
                    busy: widget.busy,
                    locked: widget.locked,
                    // Checks the text at tap time (not at the last build).
                    onPressed: () {
                      if (widget.busy || widget.locked) return;
                      if (widget.controller.text.trim().isEmpty) return;
                      widget.onSend();
                    },
                  ),
                ],
              ),
            ),
          ),
          if (widget.errorText != null || length > widget.maxLength - 100)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 16, top: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.errorText ?? '',
                      style: _metaStyle(context)?.copyWith(color: p.error),
                    ),
                  ),
                  if (length > widget.maxLength - 100)
                    Text(
                      '$length/${widget.maxLength}',
                      style: _metaStyle(context)?.copyWith(
                        color: length > widget.maxLength ? p.error : null,
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _QuickChip extends StatelessWidget {
  const _QuickChip({required this.icon, required this.label, this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final dark = _isDark(context);
    return Opacity(
      opacity: onTap == null ? 0.55 : 1,
      child: Material(
        color: p.primarySoft,
        shape: StadiumBorder(
          side: BorderSide(
            color: dark
                ? const Color(0xFFA29BFE).withValues(alpha: 0.18)
                : const Color(0xFFDCD6FF),
          ),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(10, 0, 12, 0),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 16, color: p.primary),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: context.text.labelLarge?.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: dark ? p.textPrimary : p.primaryPressed,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SendButton extends StatelessWidget {
  const _SendButton({
    required this.enabled,
    required this.busy,
    required this.locked,
    required this.onPressed,
  });

  final bool enabled;
  final bool busy;
  final bool locked;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final dark = _isDark(context);
    final active = enabled || busy;
    return Tooltip(
      message: AppStrings.send,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: active ? null : (dark ? p.surfaceSubtle : p.surfaceMuted),
            gradient: active
                ? const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFF7B6CF0),
                      Color(0xFF6C5CE7),
                      Color(0xFF4834D4),
                    ],
                  )
                : null,
            boxShadow: active
                ? [
                    BoxShadow(
                      color: const Color(0xFF6C5CE7).withValues(alpha: 0.45),
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: Center(
            child: busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Icon(
                    locked
                        ? Icons.lock_outline_rounded
                        : Icons.arrow_upward_rounded,
                    size: 22,
                    color: active ? Colors.white : p.iconMuted,
                  ),
          ),
        ),
      ),
    );
  }
}
