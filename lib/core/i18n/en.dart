import 'app_strings.dart';

class EnStrings extends AppStrings {
  const EnStrings();

  @override
  String get appTitle => 'Favourites';
  @override
  String get favourites => 'Favourites';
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
  String get english => 'English';
  @override
  String get russian => 'Русский';
  @override
  String get romanian => 'Română';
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
  String get switchToLightTheme => 'Switch to light theme';
  @override
  String get switchToDarkTheme => 'Switch to dark theme';
  @override
  String get couldNotSaveSettings => 'Could not save settings';

  @override
  String itemsSaved(int count) =>
      count == 1 ? '1 saved item' : '$count saved items';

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
