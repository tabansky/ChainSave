import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/i18n/app_strings.dart';
import '../../core/pairing/pairing_controller.dart';
import '../../core/pairing/pairing_state.dart';
import '../../core/store/providers.dart';

/// Source side of pairing: enters a code, confirms the SAS and shares the space.
class AddDevicePage extends ConsumerStatefulWidget {
  const AddDevicePage({super.key});

  @override
  ConsumerState<AddDevicePage> createState() => _AddDevicePageState();
}

class _AddDevicePageState extends ConsumerState<AddDevicePage> {
  static const _role = PairingRole.source;

  final _code = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _connect(PairingController controller, String serverUrl) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await controller.startSource(
        serverUrl: serverUrl,
        code: _code.text.trim(),
      );
    } catch (_) {
      // The controller reports the failure through its state stream.
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirm(PairingController controller) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await controller.confirmSas();
    } catch (_) {
      // The controller reports the failure through its state stream.
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancel(PairingController controller) async {
    await controller.cancel();
    if (mounted) Navigator.of(context).maybePop();
  }

  void _retry() {
    setState(() => _busy = false);
    ref.invalidate(pairingControllerProvider(_role));
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final serverUrl = ref.watch(syncStatusProvider).value?.relayUrl;
    final controllerAsync = ref.watch(pairingControllerProvider(_role));
    return Scaffold(
      appBar: AppBar(title: Text(s.addDevice)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
        children: [
          controllerAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (_, _) => _failure(s),
            data: (controller) => StreamBuilder<PairingState>(
              stream: controller.states,
              initialData: controller.state,
              builder: (context, snapshot) => _content(
                s,
                controller,
                snapshot.data ?? controller.state,
                serverUrl,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _content(
    AppStrings s,
    PairingController controller,
    PairingState state,
    String? serverUrl,
  ) {
    switch (state.phase) {
      case PairingPhase.idle:
        return _codeEntry(s, controller, serverUrl);
      case PairingPhase.waitingForSas:
        return _sas(s, controller, state);
      case PairingPhase.uploading:
        return _progress(
          s,
          label:
              '${s.pairingUploading} ${s.pairingProgress(state.sent, state.total)}',
          sent: state.sent,
          total: state.total,
        );
      case PairingPhase.preparingSnapshot:
        return _progress(s, label: s.pairingSasConfirmed);
      case PairingPhase.waitingForPeer:
        return _progress(s, label: s.pairingWaitingForPeer);
      case PairingPhase.waitingForApply:
        return _progress(s, label: s.pairingWaitingForApply);
      case PairingPhase.complete:
        return _success(s);
      case PairingPhase.failed:
        return _failure(s);
      case PairingPhase.creatingCode:
      case PairingPhase.sasConfirmed:
      case PairingPhase.downloading:
      case PairingPhase.applying:
        return _progress(s, label: s.pairingWaitingForPeer);
    }
  }

  Widget _codeEntry(
    AppStrings s,
    PairingController controller,
    String? serverUrl,
  ) {
    final url = serverUrl;
    final missingUrl = url == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const Key('pairing-code'),
          controller: _code,
          autocorrect: false,
          textCapitalization: TextCapitalization.characters,
          decoration: InputDecoration(
            labelText: s.pairingCodeLabel,
            hintText: s.pairingCodeHint,
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        if (missingUrl)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(s.pairingServerUrlMissing),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton(
            key: const Key('pairing-connect'),
            onPressed: _busy || url == null
                ? null
                : () => _connect(controller, url),
            child: Text(s.pairingConnect),
          ),
        ),
      ],
    );
  }

  Widget _sas(AppStrings s, PairingController controller, PairingState state) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            s.pairingSasTitle,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(
            state.sas ?? '',
            style: Theme.of(context).textTheme.headlineMedium
                ?.copyWith(fontFamily: 'monospace', letterSpacing: 4),
          ),
          const SizedBox(height: 8),
          Text(s.pairingSasExplain),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              OutlinedButton(
                onPressed: _busy ? null : () => _cancel(controller),
                child: Text(s.cancel),
              ),
              FilledButton(
                key: const Key('pairing-confirm'),
                onPressed: _busy ? null : () => _confirm(controller),
                child: Text(s.pairingConfirm),
              ),
            ],
          ),
        ],
      );

  Widget _progress(
    AppStrings s, {
    required String label,
    int sent = 0,
    int total = 0,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 8),
      LinearProgressIndicator(value: total > 0 ? sent / total : null),
      const SizedBox(height: 12),
      Text(label),
    ],
  );

  Widget _success(AppStrings s) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(
        Icons.check_circle,
        color: Theme.of(context).colorScheme.primary,
        size: 40,
      ),
      const SizedBox(height: 12),
      Text(
        s.pairingCompleteTitle,
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const SizedBox(height: 8),
      Text(s.pairingCompleteSource),
      const SizedBox(height: 16),
      Align(
        alignment: Alignment.centerLeft,
        child: FilledButton(
          onPressed: () => Navigator.of(context).maybePop(),
          child: Text(s.pairingClose),
        ),
      ),
    ],
  );

  Widget _failure(AppStrings s) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        s.pairingFailed,
        style: TextStyle(color: Theme.of(context).colorScheme.error),
      ),
      const SizedBox(height: 12),
      Align(
        alignment: Alignment.centerLeft,
        child: FilledButton(
          key: const Key('pairing-retry'),
          onPressed: _retry,
          child: Text(s.pairingRetry),
        ),
      ),
    ],
  );
}
