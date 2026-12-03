import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/i18n/app_strings.dart';
import '../../core/settings/app_settings.dart';
import '../../core/settings/settings_controller.dart';
import '../../core/store/providers.dart';
import '../../shared/utils/time.dart';
import 'sync_section.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = AppStrings.of(context);
    final settings = ref.watch(settingsProvider).value ?? const AppSettings();
    final controller = ref.read(settingsProvider.notifier);
    final limits = ref.watch(storageLimitsProvider);
    final used = ref.watch(storageUsageProvider).value ?? 0;

    Future<void> save(Future<void> Function() write) async {
      try {
        await write();
      } catch (_) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppStrings.of(context).couldNotSaveSettings)),
        );
      }
    }

    Widget sectionTitle(String title) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall
            ?.copyWith(color: Theme.of(context).colorScheme.primary),
      ),
    );

    Widget languageTile(String label, AppLanguage? language) => ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label),
      trailing: settings.language == language
          ? Icon(Icons.check, color: Theme.of(context).colorScheme.primary)
          : null,
      onTap: () => save(() => controller.setLanguage(language)),
    );

    return Scaffold(
      appBar: AppBar(title: Text(s.settingsTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  sectionTitle(s.appearance),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: SegmentedButton<ThemeMode>(
                      segments: [
                        ButtonSegment(
                          value: ThemeMode.system,
                          label: Text(s.themeSystem),
                        ),
                        ButtonSegment(
                          value: ThemeMode.light,
                          label: Text(s.themeLight),
                        ),
                        ButtonSegment(
                          value: ThemeMode.dark,
                          label: Text(s.themeDark),
                        ),
                      ],
                      selected: {settings.themeMode},
                      onSelectionChanged: (selection) =>
                          save(() => controller.setThemeMode(selection.first)),
                    ),
                  ),
                  const SizedBox(height: 24),
                  sectionTitle(s.language),
                  languageTile(s.languageSystem, null),
                  languageTile(AppLanguage.en.nativeName, AppLanguage.en),
                  languageTile(AppLanguage.ru.nativeName, AppLanguage.ru),
                  languageTile(AppLanguage.ro.nativeName, AppLanguage.ro),
                  const SizedBox(height: 24),
                  sectionTitle(s.privacy),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(s.linkPreviews),
                    subtitle: Text(s.linkPreviewsExplain),
                    value: settings.linkPreviews,
                    onChanged: (enabled) =>
                        save(() => controller.setLinkPreviews(enabled)),
                  ),
                  const SizedBox(height: 24),
                  const SyncSection(),
                  const SizedBox(height: 24),
                  sectionTitle(s.storage),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(s.attachments),
                    subtitle: Text(
                      s.storageUsage(
                        formatBytes(used),
                        formatBytes(limits.maxStorageBytes),
                      ),
                    ),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(s.maxFileSize),
                    trailing: Text(formatBytes(limits.maxFileBytes)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
