import 'package:brainly_life/core/ai/ai.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../tool/m5_preview.dart';
import 'chat_flow.dart';

void main() {
  testWidgets(
    'Chat requires confirmation before creating a task',
    confirmTaskFromChat,
  );

  testWidgets('Chat displays the gateway error and a retry button', (
    tester,
  ) async {
    await tester.pumpWidget(
      M5Preview(
        aiClient: MockAiClient(
          delay: Duration.zero,
          error: AiErrorCode.providerUnavailable,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Baseet AI'));
    await tester.pumpAndSettle();
        // On the small test screen the card is below the fold: scroll first.
    await tester.ensureVisible(find.text("What do I study today?"));
    await tester.pumpAndSettle();
    await tester.tap(find.text("What do I study today?"));
    await tester.pumpAndSettle();
    expect(find.text(AiErrorCode.providerUnavailable.message), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
  });
}
