import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/capture/attachment_picker.dart';
import '../../../core/capture/url_detector.dart';
import '../../../core/i18n/app_strings.dart';
import '../../../core/models/chat.dart';
import '../../../core/settings/storage_limits.dart';
import '../../../core/store/app_store.dart';
import '../../../core/text/tags.dart';

const _maxContentWidth = 760.0;

class Composer extends ConsumerStatefulWidget {
  const Composer({super.key, required this.chat});

  final Chat chat;

  @override
  ConsumerState<Composer> createState() => _ComposerState();
}

class _ComposerState extends ConsumerState<Composer> {
  final _text = TextEditingController();
  final _tags = TextEditingController();
  final List<PickedAttachment> _pending = [];
  bool _canSave = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _text.addListener(_updateCanSave);
    _tags.addListener(_updateCanSave);
  }

  @override
  void dispose() {
    _text.dispose();
    _tags.dispose();
    super.dispose();
  }

  void _updateCanSave() {
    final tags = parseTags(_tags.text);
    final canSave =
        _text.text.trim().isNotEmpty || tags.isNotEmpty || _pending.isNotEmpty;
    if (canSave != _canSave) setState(() => _canSave = canSave);
  }

  Future<void> _pickFiles() async {
    final picked = await ref.read(attachmentPickerProvider).pickFiles();
    if (!mounted || picked.isEmpty) return;
    setState(() {
      _pending.addAll(picked);
      _canSave = true;
    });
  }

  void _removePending(int index) {
    setState(() {
      _pending.removeAt(index);
      _updateCanSave();
    });
  }

  Future<void> _save() async {
    final raw = _text.text.trim();
    final uri = detectUrl(raw);
    final tags = parseTags(_tags.text);
    if (raw.isEmpty && tags.isEmpty && _pending.isEmpty) return;

    setState(() => _saving = true);
    try {
      await ref.read(appStoreProvider.notifier).addItem(
        chatId: widget.chat.id,
        text: uri == null ? raw : null,
        url: uri,
        tags: tags,
        attachments: _pending,
      );
    } catch (error) {
      if (mounted) {
        final s = AppStrings.of(context);
        final message = switch (error) {
          BlobTooLargeException(:final sizeBytes, :final maxBytes) =>
            s.fileTooLarge(_formatBytes(sizeBytes), _formatBytes(maxBytes)),
          StorageLimitException(:final maxBytes) =>
            s.storageFull(_formatBytes(maxBytes)),
          _ => s.couldNotSaveItem,
        };
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message)),
        );
      }
      return;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
    if (!mounted) return;

    _text.clear();
    _tags.clear();
    setState(() {
      _pending.clear();
      _canSave = false;
    });
    FocusScope.of(context).unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Align(
        alignment: Alignment.centerRight,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _maxContentWidth),
          child: Column(
            children: [
              if (_pending.isNotEmpty) ...[
                Align(
                  alignment: Alignment.centerLeft,
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (var i = 0; i < _pending.length; i++)
                        _PendingChip(
                          fileName: _pending[i].fileName,
                          onRemove: () => _removePending(i),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],
              TextField(
                key: const Key('composer-input'),
                controller: _text,
                minLines: 1,
                maxLines: 5,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: s.composerHint,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _tags,
                      decoration: InputDecoration(
                        hintText: s.tagsHint,
                        prefixText: '# ',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    onPressed: _pickFiles,
                    tooltip: s.attachFile,
                    icon: const Icon(Icons.attach_file, size: 20),
                  ),
                  const SizedBox(width: 4),
                  FilledButton.icon(
                    key: const Key('composer-save'),
                    onPressed: _canSave && !_saving ? _save : null,
                    icon: const Icon(Icons.arrow_upward, size: 18),
                    label: Text(s.save),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _formatBytes(int bytes) {
  const units = ['B', 'KB', 'MB', 'GB'];
  var value = bytes.toDouble();
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  final text = value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(1);
  return '$text ${units[unit]}';
}

class _PendingChip extends StatelessWidget {
  const _PendingChip({required this.fileName, required this.onRemove});

  final String fileName;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.only(left: 9, right: 2),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.insert_drive_file_outlined,
            size: 14,
            color: scheme.onSurfaceVariant,
          ),
          const SizedBox(width: 6),
          Text(fileName, style: theme.textTheme.bodySmall),
          IconButton(
            onPressed: onRemove,
            tooltip: s.removeAttachment,
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.close, size: 14),
          ),
        ],
      ),
    );
  }
}
