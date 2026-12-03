import 'dart:async';

import 'package:chainsave/core/i18n/app_strings.dart';
import 'package:chainsave/core/pairing/pairing_controller.dart';
import 'package:chainsave/core/pairing/pairing_state.dart';
import 'package:chainsave/core/store/providers.dart';
import 'package:chainsave/core/sync/sync_controller.dart';
import 'package:chainsave/features/pairing/add_device_page.dart';
import 'package:chainsave/features/pairing/join_space_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Test double that exposes the controller surface the pairing pages use.
class FakePairingController implements PairingController {
  FakePairingController(this.role)
    : _state = PairingState(role: role, phase: PairingPhase.idle);

  @override
  final PairingRole role;

  final _states = StreamController<PairingState>.broadcast();
  PairingState _state;

  final startedCodes = <String>[];
  int confirmCalls = 0;
  int cancelCalls = 0;

  @override
  PairingState get state => _state;

  @override
  Stream<PairingState> get states => _states.stream;

  void emit(
    PairingPhase phase, {
    String? code,
    String? sas,
    int sent = 0,
    int total = 0,
  }) {
    _state = PairingState(
      role: role,
      phase: phase,
      code: code,
      sas: sas,
      sent: sent,
      total: total,
    );
    _states.add(_state);
  }

  @override
  Future<void> startSource({
    required String serverUrl,
    required String code,
  }) async {
    startedCodes.add(code);
    emit(PairingPhase.waitingForPeer);
    emit(PairingPhase.waitingForSas, sas: '123 456');
  }

  @override
  Future<String> startTarget({required String serverUrl}) async {
    emit(PairingPhase.waitingForPeer, code: 'ABCDE-FGHJK');
    return 'ABCDE-FGHJK';
  }

  @override
  Future<PairingState> confirmSas() async {
    confirmCalls++;
    emit(PairingPhase.sasConfirmed, sas: _state.sas);
    return _state;
  }

  @override
  Future<void> cancel() async {
    cancelCalls++;
    emit(PairingPhase.idle);
  }

  @override
  Future<void> dispose() async {
    await _states.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeSyncController extends SyncController {
  _FakeSyncController(this.relayUrl);

  final String? relayUrl;

  @override
  Future<SyncStatus> build() async => SyncStatus(
    kind: relayUrl == null
        ? SyncStatusKind.relayUrlRequired
        : SyncStatusKind.synced,
    relayUrl: relayUrl,
    deviceId: 'device-a',
  );
}

Widget pairingApp({
  required PairingRole role,
  required FakePairingController controller,
  String? relayUrl = 'http://127.0.0.1:8080',
}) => ProviderScope(
  overrides: [
    pairingControllerProvider.overrideWith((ref, arg) async => controller),
    syncStatusProvider.overrideWith(() => _FakeSyncController(relayUrl)),
  ],
  child: MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: const [AppStringsDelegate()],
    supportedLocales: const [Locale('en'), Locale('ru'), Locale('ro')],
    home: role == PairingRole.source
        ? const AddDevicePage()
        : const JoinSpacePage(),
  ),
);

Future<FakePairingController> pumpPairing(
  WidgetTester tester,
  PairingRole role, {
  String? relayUrl = 'http://127.0.0.1:8080',
}) async {
  final controller = FakePairingController(role);
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    pairingApp(role: role, controller: controller, relayUrl: relayUrl),
  );
  await tester.pumpAndSettle();
  return controller;
}
