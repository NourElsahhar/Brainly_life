// Tests for ChatReplyParser: session lines become session cards, the rest
// stays text, and nothing is lost.

import 'package:brainly_life/features/ai_assistant/presentation/widgets/chat_reply_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a plan reply: text, two sessions, text', () {
    final blocks = ChatReplyParser.parse(
      "Here's your plan for today:\n"
      '- 17:00 Operating Systems (Deadlocks) - 60 min\n'
      '- 18:10: Databases (Normalization) — 45 minutes\n'
      '\n'
      'Good luck on your Physics exam!',
    );

    expect(blocks, hasLength(3));
    expect((blocks[0] as ChatTextBlock).text, "Here's your plan for today:");
    final sessions = (blocks[1] as ChatSessionsBlock).sessions;
    expect(sessions.map((s) => s.time), ['17:00', '18:10']);
    expect(sessions.first.subject, 'Operating Systems');
    expect(sessions.first.topic, 'Deadlocks');
    expect(sessions.last.minutes, 45);
    expect(
      (blocks[2] as ChatTextBlock).text,
      'Good luck on your Physics exam!',
    );
  });

  test('other formats: no topic, Arabic minutes, one-digit hour', () {
    final a = ChatReplyParser.parseSession('18:10 Physics - 30 دقيقة')!;
    expect(a.subject, 'Physics');
    expect(a.topic, isNull);
    expect(a.minutes, 30);

    final b = ChatReplyParser.parseSession('• 9:30 Math, 45 min')!;
    expect(b.time, '09:30');
  });

  test('normal sentences stay text', () {
    expect(
      ChatReplyParser.parseSession('You have 2 sessions - 60 min total'),
      isNull,
    );
    final blocks = ChatReplyParser.parse(
      'Try a 25-minute block.\nYou got this!',
    );
    expect(blocks, hasLength(1));
    expect(
      (blocks.single as ChatTextBlock).text,
      'Try a 25-minute block.\nYou got this!',
    );
  });
}
