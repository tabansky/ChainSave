import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/i18n/app_strings.dart';
import '../../core/store/providers.dart';
import '../../core/sync/relay_client.dart';
import '../../core/sync/sync_controller.dart';
import '../../shared/utils/sync_status.dart';
import '../../shared/utils/time.dart';

/// Settings section that enables sync and edits the relay URL.
class SyncSection extends ConsumerStatefulWidget {
  const SyncSection({super.key});

  @override
  ConsumerState<SyncSection> createState() => _SyncSectionState();
}

class _SyncSectionState extends ConsumerState<SyncSection> {
  final _relay = TextEditingController();
  String? _relayError;
  bool _urlSeeded = false;
  bool _enabling = false;

  @override
  void dispose() {
    _relay.dispose();
    super.dispose();
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _enable() async {
    if (_enabling) return;
    final s = AppStrings.of(context);
    setState(() => _enabling = true);
    try {
      final artifacts = await ref
          .read(syncStatusProvider.notifier)
          .beginEnable();
      final secret = artifacts.recoverySecret;
      if (secret == null || !mounted) return;
      if (!await _showRecoverySecret(secret)) return;
      await ref.read(syncStatusProvider.notifier).confirmEnable();
      if (mounted) ref.invalidate(syncStatusProvider);
    } catch (_) {
      _snack(s.couldNotSaveSettings);
    } finally {
      if (mounted) setState(() => _enabling = false);
    }
  }

  /// Returns true when the user confirmed saving the secret.
  Future<bool> _showRecoverySecret(String secret) async {
    final s = AppStrings.of(context);
    var saved = false;
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => PopScope(
          canPop: false,
          child: AlertDialog(
            title: Text(s.recoverySecretTitle),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.recoverySecretExplain),
                  const SizedBox(height: 12),
                  Material(
                    color: Theme.of(context)
                        .colorScheme
                        .surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: SelectableText(
                        secret,
                        style: const TextStyle(fontFamily: 'monospace'),
                      ),
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: secret));
                        if (!dialogContext.mounted) return;
                        ScaffoldMessenger.of(dialogContext).showSnackBar(
                          SnackBar(content: Text(s.recoverySecretCopied)),
                        );
                      },
                      icon: const Icon(Icons.copy, size: 18),
                      label: Text(s.recoverySecretCopy),
                    ),
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: saved,
                    onChanged: (value) =>
                        setDialogState(() => saved = value ?? false),
                    title: Text(s.recoverySecretSaved),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () async {
                  try {
                    await ref.read(syncStatusProvider.notifier).abortEnable();
                  } catch (_) {
                    _snack(s.couldNotSaveSettings);
                  }
                  if (dialogContext.mounted) {
                    Navigator.of(dialogContext).pop(false);
                  }
                },
                child: Text(s.cancel),
              ),
              FilledButton(
                onPressed: saved
                    ? () => Navigator.of(dialogContext).pop(true)
                    : null,
                child: Text(s.recoverySecretSaved),
              ),
            ],
          ),
        ),
      ),
    );
    return confirmed ?? false;
  }

  Future<void> _saveRelayUrl(AppStrings s) async {
    final normalized = normalizeRelayUrl(_relay.text);
    if (normalized == null) {
      setState(() => _relayError = s.relayUrlInvalid);
      return;
    }
    setState(() => _relayError = null);
    try {
      await ref.read(syncStatusProvider.notifier).setRelayUrl(normalized);
      if (mounted) _relay.text = normalized;
    } catch (_) {
      _snack(s.couldNotSaveSettings);
    }
  }

  Widget _experimentalNote(AppStrings s) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Text(
      s.syncExperimental,
      style: Theme.of(context).textTheme.bodySmall
          ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
    ),
  );

  Future<void> _confirmJoin(AppStrings s) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(s.joinSpace),
        content: Text(s.joinSpaceWarning),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(s.joinSpaceConfirm),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    context.push('/settings/pairing/join');
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final statusAsync = ref.watch(syncStatusProvider);
    final status = statusAsync.value;
    final loading = statusAsync.isLoading && !statusAsync.hasValue;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          s.sync,
          style: Theme.of(context).textTheme.titleSmall
              ?.copyWith(color: Theme.of(context).colorScheme.primary),
        ),
        const SizedBox(height: 8),
        if (loading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: LinearProgressIndicator(minHeight: 2),
          )
        else if (status?.deviceId != null)
          _enabledContent(s, status!)
        else ...[
          Text(s.syncEnableExplain),
          _experimentalNote(s),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton(
              onPressed: _enabling ? null : _enable,
              child: Text(s.syncEnable),
            ),
          ),
        ],
        const SizedBox(height: 24),
        Text(
          s.devices,
          style: Theme.of(context).textTheme.titleSmall
              ?.copyWith(color: Theme.of(context).colorScheme.primary),
        ),
        const SizedBox(height: 8),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(s.addDevice),
          subtitle: Text(s.addDeviceExplain),
          enabled: status?.deviceId != null,
          onTap: status?.deviceId == null
              ? null
              : () => context.push('/settings/pairing/add'),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(s.joinSpace),
          subtitle: Text(s.joinSpaceExplain),
          onTap: () => _confirmJoin(s),
        ),
      ],
    );
  }

  Widget _enabledContent(AppStrings s, SyncStatus status) {
    if (!_urlSeeded) {
      _relay.text = status.relayUrl ?? '';
      _urlSeeded = true;
    }
    final deviceId = status.deviceId!;
    final shortId = deviceId.length > 8 ? deviceId.substring(0, 8) : deviceId;
    final lastSync = status.lastSyncedAt == null
        ? s.never
        : formatTimestamp(status.lastSyncedAt!, strings: s);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(s.syncEnabled),
          trailing: Text(syncStatusLabel(s, status.kind)),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(s.lastSync),
          trailing: Text(lastSync),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(s.deviceId),
          trailing: Text(shortId),
        ),
        _experimentalNote(s),
        const SizedBox(height: 12),
        TextField(
          controller: _relay,
          keyboardType: TextInputType.url,
          autocorrect: false,
          decoration: InputDecoration(
            labelText: s.relayUrl,
            hintText: s.relayUrlHint,
            errorText: _relayError,
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton(
            onPressed: () => _saveRelayUrl(s),
            child: Text(s.save),
          ),
        ),
      ],
    );
  }
}
