import 'app_strings.dart';

class RoStrings extends AppStrings {
  const RoStrings();

  @override
  String get appTitle => 'Favorite';
  @override
  String get favourites => 'Favorite';
  @override
  String get localOnly => 'Doar local · privat pe acest dispozitiv';
  @override
  String get searchChats => 'Caută conversații';
  @override
  String get newChat => 'Conversație nouă';
  @override
  String get createChatTitle => 'Conversație nouă';
  @override
  String get create => 'Creează';
  @override
  String get chatNameHint => 'Numele conversației';
  @override
  String get save => 'Salvează';
  @override
  String get cancel => 'Anulează';
  @override
  String get delete => 'Șterge';
  @override
  String get rename => 'Redenumește';
  @override
  String get settings => 'Setări';
  @override
  String get back => 'Înapoi';
  @override
  String get searchInChat => 'Caută în conversație';
  @override
  String get searchInThisChat => 'Caută în această conversație';
  @override
  String get clearSearch => 'Șterge căutarea';
  @override
  String get chatActions => 'Acțiuni conversație';
  @override
  String get pickChat => 'Alege o conversație';
  @override
  String get pickChatMessage => 'Elementele salvate rămân pe acest dispozitiv.';
  @override
  String get noChatsYet => 'Nicio conversație încă';
  @override
  String get noChatsFound => 'Nicio conversație găsită';
  @override
  String get createChatToStart =>
      'Creează o conversație pentru a începe să salvezi.';
  @override
  String get tryDifferentName => 'Încearcă un alt nume.';
  @override
  String get noSavedItems => 'Niciun element salvat';
  @override
  String get nothingSavedYet => 'Nimic salvat încă';
  @override
  String get pasteLinkOrNote => 'Lipește un link sau scrie o notă mai jos.';
  @override
  String get noMatches => 'Nicio potrivire';
  @override
  String get tryAnotherWordOrTag => 'Încearcă alt cuvânt sau etichetă.';
  @override
  String get composerHint => 'Scrie, lipește un link sau atașează un fișier…';
  @override
  String get tagsHint => 'Adaugă etichete separate prin spațiu';
  @override
  String get attachFile => 'Atașează fișier';
  @override
  String get removeAttachment => 'Elimină atașamentul';
  @override
  String get deleteItem => 'Șterge elementul';
  @override
  String get deleteItemTitle => 'Ștergi elementul?';
  @override
  String get deleteItemMessage => 'Acest element salvat va fi eliminat.';
  @override
  String get renameChat => 'Redenumește conversația';
  @override
  String get deleteChatTitle => 'Ștergi conversația?';
  @override
  String get dbOpenError => 'Nu se poate deschide baza de date locală.';
  @override
  String get dbOpenHint =>
      'Verifică dacă inelul de chei al sistemului este deblocat.';
  @override
  String get attachmentCorrupted => 'Atașamentul este corupt';
  @override
  String get attachmentMissing => 'Fișierul atașamentului lipsește';
  @override
  String get couldNotOpenAttachment => 'Nu s-a putut deschide atașamentul';
  @override
  String get couldNotSaveItem => 'Nu s-a putut salva elementul';
  @override
  String get copied => 'Copiat';
  @override
  String get couldNotCopy => 'Nu s-a putut copia';
  @override
  String get openLink => 'Deschide linkul';
  @override
  String get copyLink => 'Copiază linkul';
  @override
  String get copyText => 'Copiază textul';
  @override
  String get refreshPreview => 'Reîmprospătează previzualizarea';
  @override
  String get couldNotLoadPreview => 'Nu s-a putut încărca previzualizarea';
  @override
  String get openLinkFailed => 'Nu s-a putut deschide linkul';
  @override
  String get settingsTitle => 'Setări';
  @override
  String get appearance => 'Aspect';
  @override
  String get themeSystem => 'Sistem';
  @override
  String get themeLight => 'Luminoasă';
  @override
  String get themeDark => 'Întunecată';
  @override
  String get language => 'Limbă';
  @override
  String get languageSystem => 'Sistem';
  @override
  String get english => 'Engleză';
  @override
  String get russian => 'Rusă';
  @override
  String get romanian => 'Română';
  @override
  String get privacy => 'Confidențialitate';
  @override
  String get linkPreviews => 'Previzualizări linkuri';
  @override
  String get linkPreviewsExplain =>
      'Site-urile vor vedea adresa IP a acestui dispozitiv când este preluată o previzualizare.';
  @override
  String get storage => 'Stocare';
  @override
  String get attachments => 'Atașamente';
  @override
  String get maxFileSize => 'Dimensiune maximă fișier';
  @override
  String get yesterday => 'Ieri';
  @override
  String get switchToLightTheme => 'Comută la tema luminoasă';
  @override
  String get switchToDarkTheme => 'Comută la tema întunecată';
  @override
  String get couldNotSaveSettings => 'Nu s-a putut salva setările';

  @override
  String itemsSaved(int count) {
    if (count == 1) return '1 element salvat';
    final lastTwo = count % 100;
    if (lastTwo >= 1 && lastTwo <= 19) return '$count elemente salvate';
    return '$count de elemente salvate';
  }

  @override
  String deleteChatMessage(String name) =>
      'Toate elementele din „$name” vor fi eliminate.';

  @override
  String fileTooLarge(String size, String limit) =>
      'Fișierul are $size; limita este $limit';

  @override
  String storageFull(String limit) => 'Stocarea este plină; limita este $limit';

  @override
  String storageUsage(String used, String limit) => '$used din $limit';

  @override
  String weekdayShort(int weekday) =>
      const ['Lu', 'Ma', 'Mi', 'Jo', 'Vi', 'Sâ', 'Du'][weekday - 1];
}
