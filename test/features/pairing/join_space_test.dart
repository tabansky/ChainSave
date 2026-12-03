import 'package:chainsave/core/i18n/en.dart';
import 'package:chainsave/core/pairing/pairing_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'pairing_test_support.dart';

void main() {
  testWidgets('target shows a generated code and waits', (tester) async {
    await pumpPairing(tester, PairingRole.target);
    expect(find.byKey(const Key('pairing-code-display')), findsOneWidget);
    expect(find.text('ABCDE-FGHJK'), findsOneWidget);
    expect(find.text(const EnStrings().pairingWaitingForPeer), findsOneWidget);
  });

  testWidgets('warns that local data will be replaced', (tester) async {
    await pumpPairing(tester, PairingRole.target);
    expect(find.text(const EnStrings().joinSpaceWarning), findsOneWidget);
  });

  testWidgets('shows the SAS and confirms it', (tester) async {
    final controller = await pumpPairing(tester, PairingRole.target);
    controller.emit(PairingPhase.waitingForSas, sas: '123 456');
    await tester.pumpAndSettle();
    expect(find.text('123 456'), findsOneWidget);
    await tester.tap(find.byKey(const Key('pairing-confirm')));
    await tester.pump();
    expect(controller.confirmCalls, 1);
  });

  testWidgets('download progress shows sent and total', (tester) async {
    final controller = await pumpPairing(tester, PairingRole.target);
    controller.emit(PairingPhase.downloading, sent: 3, total: 4);
    await tester.pumpAndSettle();
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.textContaining('3 of 4'), findsOneWidget);
  });

  testWidgets('applying and completion states render', (tester) async {
    final controller = await pumpPairing(tester, PairingRole.target);
    controller.emit(PairingPhase.applying);
    await tester.pump();
    await tester.pump();
    expect(find.text(const EnStrings().pairingApplying), findsOneWidget);

    controller.emit(PairingPhase.complete);
    await tester.pumpAndSettle();
    expect(find.text(const EnStrings().pairingCompleteTitle), findsOneWidget);
    expect(find.text(const EnStrings().pairingClose), findsOneWidget);
  });

  testWidgets('asks for a server URL when none is configured', (tester) async {
    await pumpPairing(tester, PairingRole.target, relayUrl: null);
    final button = find.widgetWithText(
      FilledButton,
      const EnStrings().joinSpaceConfirm,
    );
    expect(button, findsOneWidget);
    await tester.enterText(find.byType(TextField), 'http://example.com');
    await tester.tap(button);
    await tester.pump();
    expect(find.text(const EnStrings().relayUrlInvalid), findsOneWidget);
  });

  testWidgets('failure shows an error and Retry', (tester) async {
    final controller = await pumpPairing(tester, PairingRole.target);
    controller.emit(PairingPhase.failed);
    await tester.pumpAndSettle();
    expect(find.text(const EnStrings().pairingFailed), findsOneWidget);
    expect(find.byKey(const Key('pairing-retry')), findsOneWidget);
  });
}
