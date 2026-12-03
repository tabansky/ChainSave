import 'app_strings.dart';

class EnStrings extends AppStrings {
  const EnStrings();

  @override
  String get appTitle => 'ChainSave';
  @override
  String get localOnly => 'Local only · private on this device';
  @override
  String get searchChats => 'Search chats';
  @override
  String get newChat => 'New chat';
  @override
  String get createChatTitle => 'New chat';
  @override
  String get create => 'Create';
  @override
  String get chatNameHint => 'Chat name';
  @override
  String get save => 'Save';
  @override
  String get cancel => 'Cancel';
  @override
  String get delete => 'Delete';
  @override
  String get rename => 'Rename';
  @override
  String get settings => 'Settings';
  @override
  String get back => 'Back';
  @override
  String get searchInChat => 'Search in chat';
  @override
  String get searchInThisChat => 'Search in this chat';
  @override
  String get clearSearch => 'Clear search';
  @override
  String get chatActions => 'Chat actions';
  @override
  String get pickChat => 'Pick a chat';
  @override
  String get pickChatMessage => 'Your saved items stay on this device.';
  @override
  String get noChatsYet => 'No chats yet';
  @override
  String get noChatsFound => 'No chats found';
  @override
  String get createChatToStart => 'Create a chat to start saving.';
  @override
  String get tryDifferentName => 'Try a different name.';
  @override
  String get noSavedItems => 'No saved items';
  @override
  String get nothingSavedYet => 'Nothing saved yet';
  @override
  String get pasteLinkOrNote => 'Paste a link or write a note below.';
  @override
  String get noMatches => 'No matches';
  @override
  String get tryAnotherWordOrTag => 'Try another word or tag.';
  @override
  String get composerHint => 'Write, paste a link, or attach a file…';
  @override
  String get tagsHint => 'Add tags, space separated';
  @override
  String get attachFile => 'Attach file';
  @override
  String get removeAttachment => 'Remove attachment';
  @override
  String get deleteItem => 'Delete item';
  @override
  String get deleteItemTitle => 'Delete item?';
  @override
  String get deleteItemMessage => 'This saved item will be removed.';
  @override
  String get renameChat => 'Rename chat';
  @override
  String get deleteChatTitle => 'Delete chat?';
  @override
  String get dbOpenError => 'Cannot open the local database.';
  @override
  String get dbOpenHint => 'Check that the OS keyring is unlocked.';
  @override
  String get attachmentCorrupted => 'Attachment is corrupted';
  @override
  String get attachmentMissing => 'Attachment file is missing';
  @override
  String get couldNotOpenAttachment => 'Could not open attachment';
  @override
  String get couldNotSaveItem => 'Could not save item';
  @override
  String get copied => 'Copied';
  @override
  String get couldNotCopy => 'Could not copy';
  @override
  String get openLink => 'Open link';
  @override
  String get copyLink => 'Copy link';
  @override
  String get copyText => 'Copy text';
  @override
  String get refreshPreview => 'Refresh preview';
  @override
  String get couldNotLoadPreview => 'Could not load preview';
  @override
  String get openLinkFailed => 'Could not open link';
  @override
  String get settingsTitle => 'Settings';
  @override
  String get appearance => 'Appearance';
  @override
  String get themeSystem => 'System';
  @override
  String get themeLight => 'Light';
  @override
  String get themeDark => 'Dark';
  @override
  String get language => 'Language';
  @override
  String get languageSystem => 'System';
  @override
  String get privacy => 'Privacy';
  @override
  String get linkPreviews => 'Link previews';
  @override
  String get linkPreviewsExplain =>
      "Websites will see this device's IP address when a preview is fetched.";
  @override
  String get storage => 'Storage';
  @override
  String get attachments => 'Attachments';
  @override
  String get maxFileSize => 'Max file size';
  @override
  String get yesterday => 'Yesterday';
  @override
  String get couldNotSaveSettings => 'Could not save settings';
  @override
  String get sync => 'Sync';
  @override
  String get syncExperimental =>
      'Experimental: requires a self-hosted relay. Backup and restore are not available yet.';
  @override
  String get syncEnable => 'Enable sync';
  @override
  String get syncEnableExplain =>
      'Sync keeps your saved items and chats on your own relay. When you turn it on, you get a recovery secret that is shown only once. Backup and restore are not available yet.';
  @override
  String get recoverySecretTitle => 'Recovery secret';
  @override
  String get recoverySecretExplain =>
      'Write this secret down now. It is shown only once and cannot be recovered. Without it you cannot restore this device on a new installation.';
  @override
  String get recoverySecretCopy => 'Copy secret';
  @override
  String get recoverySecretCopied => 'Secret copied';
  @override
  String get recoverySecretSaved => 'I saved my recovery secret';
  @override
  String get syncEnabled => 'Sync enabled';
  @override
  String get relayUrl => 'Server URL';
  @override
  String get relayUrlHint => 'https://relay.example.com';
  @override
  String get relayUrlInvalid =>
      'Enter an http or https URL; plain http is only allowed for localhost.';
  @override
  String get saveRelayUrl => 'Save server URL';
  @override
  String get deviceId => 'Device ID';
  @override
  String get lastSync => 'Last sync';
  @override
  String get never => 'Never';
  @override
  String get syncStatusLocalOnly => 'Local only';
  @override
  String get syncStatusRelayUrlRequired => 'Relay URL required';
  @override
  String get syncStatusSyncing => 'Syncing…';
  @override
  String get syncStatusSynced => 'Synced';
  @override
  String get syncStatusOffline => 'Offline';
  @override
  String get syncStatusError => 'Sync error';
  @override
  String get syncStatusRelayFull => 'Relay full';
  @override
  String get syncStatusUpdateRequired => 'Update required';
  @override
  String get syncStatusClockSkew => 'Clock skew';
  @override
  String get syncStatusRepairNeeded => 'Repair needed';
  @override
  String get devices => 'Devices';
  @override
  String get addDevice => 'Add device';
  @override
  String get addDeviceExplain => 'Send this space to another device.';
  @override
  String get joinSpace => 'Join a space';
  @override
  String get joinSpaceExplain =>
      "Replace this device's data with another device's space.";
  @override
  String get joinSpaceWarning =>
      'Local data on this device will be replaced by the space you join. This cannot be undone.';
  @override
  String get joinSpaceConfirm => 'Join';
  @override
  String get pairingCodeLabel => 'Pairing code';
  @override
  String get pairingCodeHint => 'ABCDE-FGHJK';
  @override
  String get pairingConnect => 'Connect';
  @override
  String get pairingWaitingForPeer => 'Waiting for the other device…';
  @override
  String get pairingGeneratingCode => 'Creating a pairing code…';
  @override
  String get pairingSasTitle => 'Compare the codes';
  @override
  String get pairingSasExplain =>
      'Both devices must show the same code. Confirm only if they match.';
  @override
  String get pairingConfirm => 'Confirm';
  @override
  String get pairingSasConfirmed => 'Confirmed. Preparing your data…';
  @override
  String get pairingUploading => 'Sending data';
  @override
  String get pairingDownloading => 'Receiving data';
  @override
  String get pairingApplying => 'Applying data…';
  @override
  String get pairingWaitingForApply =>
      'Waiting for the other device to finish…';
  @override
  String get pairingCompleteTitle => 'Pairing complete';
  @override
  String get pairingCompleteSource =>
      'This device sent its space to the other device.';
  @override
  String get pairingCompleteTarget => 'This device joined the space.';
  @override
  String get pairingFailed => 'Pairing failed. Check the code and try again.';
  @override
  String get pairingRetry => 'Retry';
  @override
  String get pairingClose => 'Close';
  @override
  String get pairingServerUrlMissing =>
      'Set the server URL in Settings before pairing.';

  @override
  String itemsSaved(int count) =>
      count == 1 ? '1 saved item' : '$count saved items';

  @override
  String pairingProgress(int sent, int total) => '$sent of $total';

  @override
  String deleteChatMessage(String name) =>
      'All items in "$name" will be removed.';

  @override
  String fileTooLarge(String size, String limit) =>
      'File is $size; limit is $limit';

  @override
  String storageFull(String limit) => 'Storage is full; limit is $limit';

  @override
  String storageUsage(String used, String limit) => '$used of $limit';

  @override
  String weekdayShort(int weekday) =>
      const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][weekday - 1];
}
