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
  String get couldNotSaveSettings => 'Nu s-a putut salva setările';
  @override
  String get sync => 'Sincronizare';
  @override
  String get syncExperimental =>
      'Experimental: necesită un relay propriu. Împerecherea și înregistrarea dispozitivelor nu sunt încă disponibile.';
  @override
  String get syncEnable => 'Activează sincronizarea';
  @override
  String get syncEnableExplain =>
      'Sincronizarea păstrează elementele salvate și conversațiile pe relay-ul tău. La activare primești un secret de recuperare care este afișat o singură dată. Copierea de rezervă și restaurarea nu sunt încă disponibile.';
  @override
  String get recoverySecretTitle => 'Secret de recuperare';
  @override
  String get recoverySecretExplain =>
      'Notează acest secret acum. Este afișat o singură dată și nu poate fi recuperat. Fără el nu poți restaura acest dispozitiv pe o instalare nouă.';
  @override
  String get recoverySecretCopy => 'Copiază secretul';
  @override
  String get recoverySecretCopied => 'Secret copiat';
  @override
  String get recoverySecretSaved => 'Am salvat secretul de recuperare';
  @override
  String get syncEnabled => 'Sincronizarea este activă';
  @override
  String get relayUrl => 'URL relay';
  @override
  String get relayUrlHint => 'https://relay.example.com';
  @override
  String get relayUrlInvalid =>
      'Introdu un URL http sau https; http simplu este permis doar pentru localhost.';
  @override
  String get saveRelayUrl => 'Salvează URL-ul relay-ului';
  @override
  String get deviceId => 'ID dispozitiv';
  @override
  String get lastSync => 'Ultima sincronizare';
  @override
  String get never => 'Niciodată';
  @override
  String get syncStatusLocalOnly => 'Doar pe acest dispozitiv';
  @override
  String get syncStatusRelayUrlRequired => 'URL relay necesar';
  @override
  String get syncStatusSyncing => 'Se sincronizează…';
  @override
  String get syncStatusSynced => 'Sincronizat';
  @override
  String get syncStatusOffline => 'Offline';
  @override
  String get syncStatusError => 'Eroare de sincronizare';
  @override
  String get syncStatusRelayFull => 'Relay plin';
  @override
  String get syncStatusUpdateRequired => 'Actualizare necesară';
  @override
  String get syncStatusClockSkew => 'Decalaj de ceas';
  @override
  String get syncStatusRepairNeeded => 'Reparare necesară';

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
