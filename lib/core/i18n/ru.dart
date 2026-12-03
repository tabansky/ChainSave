import 'app_strings.dart';

class RuStrings extends AppStrings {
  const RuStrings();

  @override
  String get appTitle => 'ChainSave';
  @override
  String get localOnly => 'Только локально · приватно на этом устройстве';
  @override
  String get searchChats => 'Поиск чатов';
  @override
  String get newChat => 'Новый чат';
  @override
  String get createChatTitle => 'Новый чат';
  @override
  String get create => 'Создать';
  @override
  String get chatNameHint => 'Название чата';
  @override
  String get save => 'Сохранить';
  @override
  String get cancel => 'Отмена';
  @override
  String get delete => 'Удалить';
  @override
  String get rename => 'Переименовать';
  @override
  String get settings => 'Настройки';
  @override
  String get back => 'Назад';
  @override
  String get searchInChat => 'Поиск в чате';
  @override
  String get searchInThisChat => 'Поиск в этом чате';
  @override
  String get clearSearch => 'Очистить поиск';
  @override
  String get chatActions => 'Действия с чатом';
  @override
  String get pickChat => 'Выберите чат';
  @override
  String get pickChatMessage =>
      'Ваши сохранённые элементы остаются на этом устройстве.';
  @override
  String get noChatsYet => 'Чатов пока нет';
  @override
  String get noChatsFound => 'Чаты не найдены';
  @override
  String get createChatToStart => 'Создайте чат, чтобы начать сохранять.';
  @override
  String get tryDifferentName => 'Попробуйте другое название.';
  @override
  String get noSavedItems => 'Нет сохранённых элементов';
  @override
  String get nothingSavedYet => 'Пока ничего не сохранено';
  @override
  String get pasteLinkOrNote => 'Вставьте ссылку или напишите заметку ниже.';
  @override
  String get noMatches => 'Нет совпадений';
  @override
  String get tryAnotherWordOrTag => 'Попробуйте другое слово или тег.';
  @override
  String get composerHint => 'Напишите, вставьте ссылку или прикрепите файл…';
  @override
  String get tagsHint => 'Добавьте теги через пробел';
  @override
  String get attachFile => 'Прикрепить файл';
  @override
  String get removeAttachment => 'Удалить вложение';
  @override
  String get deleteItem => 'Удалить элемент';
  @override
  String get deleteItemTitle => 'Удалить элемент?';
  @override
  String get deleteItemMessage => 'Этот сохранённый элемент будет удалён.';
  @override
  String get renameChat => 'Переименовать чат';
  @override
  String get deleteChatTitle => 'Удалить чат?';
  @override
  String get dbOpenError => 'Не удалось открыть локальную базу данных.';
  @override
  String get dbOpenHint => 'Проверьте, что связка ключей ОС разблокирована.';
  @override
  String get attachmentCorrupted => 'Вложение повреждено';
  @override
  String get attachmentMissing => 'Файл вложения отсутствует';
  @override
  String get couldNotOpenAttachment => 'Не удалось открыть вложение';
  @override
  String get couldNotSaveItem => 'Не удалось сохранить элемент';
  @override
  String get copied => 'Скопировано';
  @override
  String get couldNotCopy => 'Не удалось скопировать';
  @override
  String get openLink => 'Открыть ссылку';
  @override
  String get copyLink => 'Скопировать ссылку';
  @override
  String get copyText => 'Скопировать текст';
  @override
  String get refreshPreview => 'Обновить предпросмотр';
  @override
  String get couldNotLoadPreview => 'Не удалось загрузить предпросмотр';
  @override
  String get openLinkFailed => 'Не удалось открыть ссылку';
  @override
  String get settingsTitle => 'Настройки';
  @override
  String get appearance => 'Оформление';
  @override
  String get themeSystem => 'Системная';
  @override
  String get themeLight => 'Светлая';
  @override
  String get themeDark => 'Тёмная';
  @override
  String get language => 'Язык';
  @override
  String get languageSystem => 'Системный';
  @override
  String get privacy => 'Приватность';
  @override
  String get linkPreviews => 'Предпросмотр ссылок';
  @override
  String get linkPreviewsExplain =>
      'Сайты увидят IP-адрес этого устройства при загрузке предпросмотра.';
  @override
  String get storage => 'Хранилище';
  @override
  String get attachments => 'Вложения';
  @override
  String get maxFileSize => 'Макс. размер файла';
  @override
  String get yesterday => 'Вчера';
  @override
  String get couldNotSaveSettings => 'Не удалось сохранить настройки';
  @override
  String get sync => 'Синхронизация';
  @override
  String get syncExperimental =>
      'Экспериментально: требуется собственный релей. Резервное копирование и восстановление пока недоступны.';
  @override
  String get syncEnable => 'Включить синхронизацию';
  @override
  String get syncEnableExplain =>
      'Синхронизация хранит ваши сохранённые элементы и чаты на вашем релее. При включении вы получите секрет восстановления, который показывается только один раз. Резервное копирование и восстановление пока недоступны.';
  @override
  String get recoverySecretTitle => 'Секрет восстановления';
  @override
  String get recoverySecretExplain =>
      'Запишите этот секрет сейчас. Он показывается только один раз, и восстановить его нельзя. Без него не получится восстановить это устройство на новой установке.';
  @override
  String get recoverySecretCopy => 'Копировать секрет';
  @override
  String get recoverySecretCopied => 'Секрет скопирован';
  @override
  String get recoverySecretSaved => 'Я сохранил секрет восстановления';
  @override
  String get syncEnabled => 'Синхронизация включена';
  @override
  String get relayUrl => 'URL сервера';
  @override
  String get relayUrlHint => 'https://relay.example.com';
  @override
  String get relayUrlInvalid =>
      'Введите URL http или https; обычный http разрешён только для localhost.';
  @override
  String get saveRelayUrl => 'Сохранить URL сервера';
  @override
  String get deviceId => 'ID устройства';
  @override
  String get lastSync => 'Последняя синхронизация';
  @override
  String get never => 'Никогда';
  @override
  String get syncStatusLocalOnly => 'Только на этом устройстве';
  @override
  String get syncStatusRelayUrlRequired => 'Нужен URL релея';
  @override
  String get syncStatusSyncing => 'Синхронизация…';
  @override
  String get syncStatusSynced => 'Синхронизировано';
  @override
  String get syncStatusOffline => 'Не в сети';
  @override
  String get syncStatusError => 'Ошибка синхронизации';
  @override
  String get syncStatusRelayFull => 'Релей заполнен';
  @override
  String get syncStatusUpdateRequired => 'Требуется обновление';
  @override
  String get syncStatusClockSkew => 'Расхождение часов';
  @override
  String get syncStatusRepairNeeded => 'Требуется восстановление';
  @override
  String get devices => 'Устройства';
  @override
  String get addDevice => 'Добавить устройство';
  @override
  String get addDeviceExplain =>
      'Отправить это пространство на другое устройство.';
  @override
  String get joinSpace => 'Присоединиться к пространству';
  @override
  String get joinSpaceExplain =>
      'Заменить данные этого устройства пространством другого устройства.';
  @override
  String get joinSpaceWarning =>
      'Локальные данные на этом устройстве будут заменены пространством, к которому вы присоединитесь. Это нельзя отменить.';
  @override
  String get joinSpaceConfirm => 'Присоединиться';
  @override
  String get pairingCodeLabel => 'Код сопряжения';
  @override
  String get pairingCodeHint => 'ABCDE-FGHJK';
  @override
  String get pairingConnect => 'Подключиться';
  @override
  String get pairingWaitingForPeer => 'Ожидание другого устройства…';
  @override
  String get pairingGeneratingCode => 'Создание кода сопряжения…';
  @override
  String get pairingSasTitle => 'Сравните коды';
  @override
  String get pairingSasExplain =>
      'На обоих устройствах должен быть одинаковый код. Подтверждайте, только если они совпадают.';
  @override
  String get pairingConfirm => 'Подтвердить';
  @override
  String get pairingSasConfirmed => 'Подтверждено. Подготовка данных…';
  @override
  String get pairingUploading => 'Отправка данных';
  @override
  String get pairingDownloading => 'Получение данных';
  @override
  String get pairingApplying => 'Применение данных…';
  @override
  String get pairingWaitingForApply =>
      'Ожидание завершения на другом устройстве…';
  @override
  String get pairingCompleteTitle => 'Сопряжение завершено';
  @override
  String get pairingCompleteSource =>
      'Это устройство отправило своё пространство на другое устройство.';
  @override
  String get pairingCompleteTarget =>
      'Это устройство присоединилось к пространству.';
  @override
  String get pairingFailed =>
      'Не удалось выполнить сопряжение. Проверьте код и повторите попытку.';
  @override
  String get pairingRetry => 'Повторить';
  @override
  String get pairingClose => 'Закрыть';
  @override
  String get pairingServerUrlMissing =>
      'Укажите URL сервера в настройках перед сопряжением.';

  @override
  String itemsSaved(int count) {
    final lastTwo = count % 100;
    final last = count % 10;
    if (last == 1 && lastTwo != 11) return '$count сохранённый элемент';
    if (last >= 2 && last <= 4 && (lastTwo < 12 || lastTwo > 14)) {
      return '$count сохранённых элемента';
    }
    return '$count сохранённых элементов';
  }

  @override
  String deleteChatMessage(String name) =>
      'Все элементы в «$name» будут удалены.';

  @override
  String pairingProgress(int sent, int total) => '$sent из $total';

  @override
  String fileTooLarge(String size, String limit) =>
      'Размер файла — $size; лимит — $limit';

  @override
  String storageFull(String limit) => 'Хранилище заполнено; лимит — $limit';

  @override
  String storageUsage(String used, String limit) => '$used из $limit';

  @override
  String weekdayShort(int weekday) =>
      const ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'][weekday - 1];
}
