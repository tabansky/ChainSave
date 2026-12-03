import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../settings/app_settings.dart';
import 'en.dart';
import 'ro.dart';
import 'ru.dart';

/// User-visible copy for the app, one implementation per supported language.
abstract class AppStrings {
  const AppStrings();

  String get appTitle;
  String get localOnly;
  String get searchChats;
  String get newChat;
  String get createChatTitle;
  String get create;
  String get chatNameHint;
  String get save;
  String get cancel;
  String get delete;
  String get rename;
  String get settings;
  String get back;
  String get searchInChat;
  String get searchInThisChat;
  String get clearSearch;
  String get chatActions;
  String get pickChat;
  String get pickChatMessage;
  String get noChatsYet;
  String get noChatsFound;
  String get createChatToStart;
  String get tryDifferentName;
  String get noSavedItems;
  String get nothingSavedYet;
  String get pasteLinkOrNote;
  String get noMatches;
  String get tryAnotherWordOrTag;
  String get composerHint;
  String get tagsHint;
  String get attachFile;
  String get removeAttachment;
  String get deleteItem;
  String get deleteItemTitle;
  String get deleteItemMessage;
  String get renameChat;
  String get deleteChatTitle;
  String get dbOpenError;
  String get dbOpenHint;
  String get attachmentCorrupted;
  String get attachmentMissing;
  String get couldNotOpenAttachment;
  String get couldNotSaveItem;
  String get copied;
  String get couldNotCopy;
  String get openLink;
  String get copyLink;
  String get copyText;
  String get refreshPreview;
  String get couldNotLoadPreview;
  String get openLinkFailed;
  String get settingsTitle;
  String get appearance;
  String get themeSystem;
  String get themeLight;
  String get themeDark;
  String get language;
  String get languageSystem;
  String get privacy;
  String get linkPreviews;
  String get linkPreviewsExplain;
  String get storage;
  String get attachments;
  String get maxFileSize;
  String get yesterday;
  String get couldNotSaveSettings;
  String get sync;
  String get syncExperimental;
  String get syncEnable;
  String get syncEnableExplain;
  String get recoverySecretTitle;
  String get recoverySecretExplain;
  String get recoverySecretCopy;
  String get recoverySecretCopied;
  String get recoverySecretSaved;
  String get syncEnabled;
  String get relayUrl;
  String get relayUrlHint;
  String get relayUrlInvalid;
  String get saveRelayUrl;
  String get deviceId;
  String get lastSync;
  String get never;
  String get syncStatusLocalOnly;
  String get syncStatusRelayUrlRequired;
  String get syncStatusSyncing;
  String get syncStatusSynced;
  String get syncStatusOffline;
  String get syncStatusError;
  String get syncStatusRelayFull;
  String get syncStatusUpdateRequired;
  String get syncStatusClockSkew;
  String get syncStatusRepairNeeded;
  String get devices;
  String get addDevice;
  String get addDeviceExplain;
  String get joinSpace;
  String get joinSpaceExplain;
  String get joinSpaceWarning;
  String get joinSpaceConfirm;
  String get pairingCodeLabel;
  String get pairingCodeHint;
  String get pairingConnect;
  String get pairingWaitingForPeer;
  String get pairingGeneratingCode;
  String get pairingSasTitle;
  String get pairingSasExplain;
  String get pairingConfirm;
  String get pairingSasConfirmed;
  String get pairingUploading;
  String get pairingDownloading;
  String get pairingApplying;
  String get pairingWaitingForApply;
  String get pairingCompleteTitle;
  String get pairingCompleteSource;
  String get pairingCompleteTarget;
  String get pairingFailed;
  String get pairingRetry;
  String get pairingClose;
  String get pairingServerUrlMissing;

  String itemsSaved(int count);
  String pairingProgress(int sent, int total);
  String deleteChatMessage(String name);
  String fileTooLarge(String size, String limit);
  String storageFull(String limit);
  String storageUsage(String used, String limit);
  String weekdayShort(int weekday);

  // shortcut: a missing delegate silently yields English until the delegate is
  // wired; remove this fallback once wiring is guaranteed.
  static AppStrings of(BuildContext context) =>
      Localizations.of<AppStrings>(context, AppStrings) ?? const EnStrings();
}

AppStrings stringsFor(AppLanguage language) => switch (language) {
  AppLanguage.en => const EnStrings(),
  AppLanguage.ru => const RuStrings(),
  AppLanguage.ro => const RoStrings(),
};

class AppStringsDelegate extends LocalizationsDelegate<AppStrings> {
  const AppStringsDelegate();

  @override
  bool isSupported(Locale locale) => AppLanguage.values.any(
    (language) => language.code == locale.languageCode,
  );

  @override
  Future<AppStrings> load(Locale locale) {
    final language = AppLanguage.values.firstWhere(
      (candidate) => candidate.code == locale.languageCode,
      orElse: () => AppLanguage.en,
    );
    return SynchronousFuture<AppStrings>(stringsFor(language));
  }

  @override
  bool shouldReload(LocalizationsDelegate<AppStrings> old) => false;
}
