import 'package:chainsave/core/i18n/en.dart';
import 'package:chainsave/core/pairing/pairing_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'pairing_test_support.dart';

void main() {
  testWidgets('source shows the code field, then SAS after pairing', (
    tester,
  ) async {
    final controller = await pumpPairing(tester, PairingRole.source);
    await tester.enterText(
      find.byKey(const Key('pairing-code')),
      'ABCDE-FGHJK',
    );
    await tester.tap(find.byKey(const Key('pairing-connect')));
    await tester.pumpAndSettle();
    expect(find.text('123 456'), findsOneWidget);
    expect(find.byKey(const Key('pairing-confirm')), findsOneWidget);
    expect(controller.startedCodes, ['ABCDE-FGHJK']);
  });

  testWidgets('confirm acknowledges the SAS and success shows Close', (
    tester,
  ) async {
    final controller = await pumpPairing(tester, PairingRole.source);
    controller.emit(PairingPhase.waitingForSas, sas: '123 456');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('pairing-confirm')));
    await tester.pump();
    expect(controller.confirmCalls, 1);
    controller.emit(PairingPhase.complete);
    await tester.pumpAndSettle();
    expect(find.text(const EnStrings().pairingCompleteTitle), findsOneWidget);
    expect(find.text(const EnStrings().pairingClose), findsOneWidget);
  });

  testWidgets('upload progress shows sent and total', (tester) async {
    final controller = await pumpPairing(tester, PairingRole.source);
    controller.emit(PairingPhase.uploading, sent: 2, total: 5);
    await tester.pumpAndSettle();
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.textContaining('2 of 5'), findsOneWidget);
  });

  testWidgets('failure shows an error and Retry', (tester) async {
    final controller = await pumpPairing(tester, PairingRole.source);
    controller.emit(PairingPhase.failed);
    await tester.pumpAndSettle();
    expect(find.text(const EnStrings().pairingFailed), findsOneWidget);
    expect(find.byKey(const Key('pairing-retry')), findsOneWidget);
  });

  testWidgets('connect is disabled without a server URL', (tester) async {
    await pumpPairing(tester, PairingRole.source, relayUrl: null);
    final connect = find.byKey(const Key('pairing-connect'));
    expect(tester.widget<FilledButton>(connect).onPressed, isNull);
    expect(
      find.text(const EnStrings().pairingServerUrlMissing),
      findsOneWidget,
    );
  });
}
