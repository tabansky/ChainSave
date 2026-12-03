import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/i18n/app_strings.dart';
import '../../core/pairing/pairing_controller.dart';
import '../../core/pairing/pairing_state.dart';
import '../../core/store/providers.dart';
import '../../core/sync/relay_client.dart';

/// Target side of pairing: shows a code, confirms the SAS and imports the space.
class JoinSpacePage extends ConsumerStatefulWidget {
  const JoinSpacePage({super.key});

  @override
  ConsumerState<JoinSpacePage> createState() => _JoinSpacePageState();
}

class _JoinSpacePageState extends ConsumerState<JoinSpacePage> {
  static const _role = PairingRole.target;

  final _server = TextEditingController();
  String? _serverError;
  bool _started = false;
  bool _busy = false;

  @override
  void dispose() {
    _server.dispose();
    super.dispose();
  }

  Future<void> _start(PairingController controller, String serverUrl) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await controller.startTarget(serverUrl: serverUrl);
    } catch (_) {
      // The controller reports the failure through its state stream.
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _startWithEnteredUrl(PairingController controller, AppStrings s) {
    final url = normalizeRelayUrl(_server.text);
    if (url == null) {
      setState(() => _serverError = s.relayUrlInvalid);
      return;
    }
    setState(() {
      _serverError = null;
      _started = true;
    });
    _start(controller, url);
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
    setState(() {
      _started = false;
      _busy = false;
    });
    ref.invalidate(pairingControllerProvider(_role));
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final statusAsync = ref.watch(syncStatusProvider);
    final relayUrl = statusAsync.value?.relayUrl;
    final controllerAsync = ref.watch(pairingControllerProvider(_role));
    final controller = controllerAsync.value;
    if (!_started &&
        !controllerAsync.isLoading &&
        controller != null &&
        relayUrl != null) {
      _started = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _start(controller, relayUrl);
      });
    }
    return Scaffold(
      appBar: AppBar(title: Text(s.joinSpace)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
        children: [
          Text(
            s.joinSpaceWarning,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          if (statusAsync.isLoading && !statusAsync.hasValue)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(child: CircularProgressIndicator()),
            )
          else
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
                  relayUrl,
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
    String? relayUrl,
  ) {
    switch (state.phase) {
      case PairingPhase.idle:
        if (!_started) return _urlEntry(s, controller);
        return _progress(s, label: s.pairingGeneratingCode);
      case PairingPhase.waitingForPeer:
        final code = state.code;
        if (code == null) return _progress(s, label: s.pairingWaitingForPeer);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              s.pairingCodeLabel,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              code,
              key: const Key('pairing-code-display'),
              style: Theme.of(context).textTheme.headlineMedium
                  ?.copyWith(fontFamily: 'monospace', letterSpacing: 4),
            ),
            const SizedBox(height: 12),
            Text(s.pairingWaitingForPeer),
          ],
        );
      case PairingPhase.waitingForSas:
        return _sas(s, controller, state);
      case PairingPhase.downloading:
        return _progress(
          s,
          label:
              '${s.pairingDownloading} ${s.pairingProgress(state.sent, state.total)}',
          sent: state.sent,
          total: state.total,
        );
      case PairingPhase.applying:
        return _progress(s, label: s.pairingApplying);
      case PairingPhase.waitingForApply:
        return _progress(s, label: s.pairingWaitingForApply);
      case PairingPhase.sasConfirmed:
        return _progress(s, label: s.pairingSasConfirmed);
      case PairingPhase.complete:
        return _success(s);
      case PairingPhase.failed:
        return _failure(s);
      case PairingPhase.creatingCode:
      case PairingPhase.preparingSnapshot:
      case PairingPhase.uploading:
        return _progress(s, label: s.pairingGeneratingCode);
    }
  }

  Widget _urlEntry(AppStrings s, PairingController controller) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        controller: _server,
        keyboardType: TextInputType.url,
        autocorrect: false,
        decoration: InputDecoration(
          labelText: s.relayUrl,
          hintText: s.relayUrlHint,
          errorText: _serverError,
          border: const OutlineInputBorder(),
        ),
      ),
      const SizedBox(height: 12),
      Align(
        alignment: Alignment.centerLeft,
        child: FilledButton(
          key: const Key('pairing-start'),
          onPressed: () => _startWithEnteredUrl(controller, s),
          child: Text(s.joinSpaceConfirm),
        ),
      ),
    ],
  );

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
      Text(s.pairingCompleteTarget),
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
