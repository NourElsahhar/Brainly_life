// ChatReplyParser = splits an AI reply into blocks for the chat UI:
//   - text paragraphs
//   - study sessions, shown as cards (time chip + subject + topic + minutes)
//
// A line is a session when it looks like (the chat prompt asks the AI to
// write sessions this way, but small differences are accepted):
//   - 17:00 Operating Systems (Deadlocks) - 60 min
//   • 17:00: Databases (Normalization) — 45 minutes
//   18:10 Physics - 30 دقيقة
// Everything else stays text, so a reply is never lost.
//
// Pure Dart, tested in chat_reply_parser_test.dart.

/// One study session found in a reply.
class ChatSession {
  const ChatSession({
    required this.time,
    required this.subject,
    this.topic,
    required this.minutes,
  });

  final String time;
  final String subject;
  final String? topic;
  final int minutes;
}

/// A part of a reply: text, or a group of sessions in a row.
sealed class ChatBlock {
  const ChatBlock();
}

class ChatTextBlock extends ChatBlock {
  const ChatTextBlock(this.text);
  final String text;
}

class ChatSessionsBlock extends ChatBlock {
  const ChatSessionsBlock(this.sessions);
  final List<ChatSession> sessions;
}

abstract final class ChatReplyParser {
  static final RegExp _session = RegExp(
    r'^\s*(?:[-•*·]\s*)?(\d{1,2}:\d{2})\s*[:\-–—·]?\s*'
    r'(.+?)\s*(?:\(([^)]+)\))?\s*[-–—·,|]\s*'
    r'(\d{1,3})\s*(?:minutes|minute|mins|min|m|دقيقة|دقايق|دقائق)\.?\s*$',
    caseSensitive: false,
  );

  static List<ChatBlock> parse(String reply) {
    final blocks = <ChatBlock>[];
    final text = <String>[];
    final sessions = <ChatSession>[];

    void flushText() {
      final value = text.join('\n').trim();
      if (value.isNotEmpty) blocks.add(ChatTextBlock(value));
      text.clear();
    }

    void flushSessions() {
      if (sessions.isNotEmpty) {
        blocks.add(ChatSessionsBlock(List.unmodifiable(sessions)));
      }
      sessions.clear();
    }

    for (final line in reply.split('\n')) {
      final session = parseSession(line);
      if (session != null) {
        flushText();
        sessions.add(session);
      } else {
        // Blank lines between sessions do not split the group.
        if (line.trim().isEmpty && sessions.isNotEmpty) continue;
        flushSessions();
        text.add(line);
      }
    }
    flushSessions();
    flushText();
    return blocks;
  }

  static ChatSession? parseSession(String line) {
    final match = _session.firstMatch(line);
    if (match == null) return null;
    final minutes = int.tryParse(match.group(4)!);
    final subject = match.group(2)!.trim();
    if (minutes == null || minutes <= 0 || subject.isEmpty) return null;
    final time = match.group(1)!;
    return ChatSession(
      time: time.length == 4 ? '0$time' : time,
      subject: subject,
      topic: match.group(3)?.trim(),
      minutes: minutes,
    );
  }
}
