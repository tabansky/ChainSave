import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/capture/attachment_picker.dart';
import '../../../core/models/chat.dart';
import '../../../core/models/item.dart';
import '../../../core/store/app_store.dart';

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
    final canSave =
        _text.text.trim().isNotEmpty ||
        _tags.text.trim().isNotEmpty ||
        _pending.isNotEmpty;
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

  void _save() {
    final raw = _text.text.trim();
    final tags = _parseTags(_tags.text);
    final uri = _asUrl(raw);
    final attachments = <Attachment>[
      for (var i = 0; i < _pending.length; i++)
        Attachment(
          id: 'att-${DateTime.now().microsecondsSinceEpoch}-$i',
          fileName: _pending[i].fileName,
          kind: _pending[i].kind,
          sizeBytes: _pending[i].sizeBytes,
        ),
    ];

    ref
        .read(appStoreProvider.notifier)
        .addItem(
          chatId: widget.chat.id,
          text: uri == null ? raw : null,
          url: uri?.toString(),
          domain: uri?.host,
          tags: tags,
          attachments: attachments,
        );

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
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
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
            decoration: const InputDecoration(
              hintText: 'Write, paste a link, or attach a file…',
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              IconButton(
                onPressed: _pickFiles,
                tooltip: 'Attach file',
                icon: const Icon(Icons.attach_file, size: 20),
              ),
              Expanded(
                child: TextField(
                  controller: _tags,
                  decoration: const InputDecoration(
                    hintText: 'Add tags, space separated',
                    prefixText: '# ',
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                key: const Key('composer-save'),
                onPressed: _canSave ? _save : null,
                icon: const Icon(Icons.arrow_upward, size: 18),
                label: const Text('Save'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static List<String> _parseTags(String input) {
    final seen = <String>{};
    final tags = <String>[];
    for (final token in input.split(RegExp(r'[\s,]+'))) {
      final tag = token.replaceFirst('#', '').trim().toLowerCase();
      if (tag.isEmpty || !seen.add(tag)) continue;
      tags.add(tag);
    }
    return tags;
  }

  static Uri? _asUrl(String input) {
    if (input.isEmpty || input.contains(RegExp(r'\s'))) return null;
    final uri = Uri.tryParse(input);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) return null;
    if (uri.scheme != 'http' && uri.scheme != 'https') return null;
    return uri;
  }
}

class _PendingChip extends StatelessWidget {
  const _PendingChip({required this.fileName, required this.onRemove});

  final String fileName;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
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
            tooltip: 'Remove attachment',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.close, size: 14),
          ),
        ],
      ),
    );
  }
}
