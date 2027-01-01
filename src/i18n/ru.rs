//! Русские подписи и сообщения Hoshira Core и CLI.

pub(crate) const ACTIVITY_INVALID_TIMEZONE: &str = "Недопустимый часовой пояс";
pub(crate) const ACTIVITY_LAST_MONTH: &str = "Активность приложений за 30 дней";
pub(crate) const ACTIVITY_MISSING_DIRECTORY: &str = "Нет каталога статистики";
pub(crate) const ACTIVITY_READ_FAILED: &str = "Не удалось прочитать статистику";
pub(crate) const ACTIVITY_SAVE_FAILED: &str = "Ошибка сохранения статистики";

pub(crate) const AI_INVALID_ENDPOINT: &str =
    "Проверьте адрес API. Укажите HTTP или HTTPS без пароля и параметров";
pub(crate) const AI_INVALID_PARAMETERS: &str =
    "Проверьте модель, таймаут и параметры генерации. Ответ должен быть короче контекста";

pub(crate) const ANIMATION_COLUMN_SCROLL: &str = "Прокрутка колонок";
pub(crate) const ANIMATION_CONFIG_NOTIFICATION: &str = "Уведомление настройки";
pub(crate) const ANIMATION_FOCUS_OUTLINE: &str = "Контур фокуса";
pub(crate) const ANIMATION_OVERVIEW: &str = "Обзор";
pub(crate) const ANIMATION_RECENT_WINDOWS: &str = "Недавние окна";
pub(crate) const ANIMATION_RESIZE: &str = "Изменение размера";
pub(crate) const ANIMATION_SCREENSHOT_PANEL: &str = "Панель снимка";
pub(crate) const ANIMATION_WINDOW_CLOSE: &str = "Закрытие окна";
pub(crate) const ANIMATION_WINDOW_MOVE: &str = "Перемещение окна";
pub(crate) const ANIMATION_WINDOW_OPEN: &str = "Открытие окна";
pub(crate) const ANIMATION_WORKSPACE_SWITCH: &str = "Смена рабочего стола";

pub(crate) const APPLICATION: &str = "Приложение";
pub(crate) const APPLICATION_MISSING: &str = "Приложение не найдено";

pub(crate) const ASSISTANT_ABSOLUTE_PATH_REQUIRED: &str =
    "Нужен абсолютный путь к существующему каталогу";
pub(crate) const ASSISTANT_ACCESS_DENIED: &str =
    "Доступ запрещён. Проверьте права на проект и выбранную модель";
pub(crate) const ASSISTANT_ALLOW_ACTION: &str = "Разрешить действие?";
pub(crate) const ASSISTANT_BUSY: &str = "Дождитесь ответа OpenCode";
pub(crate) const ASSISTANT_COMMAND_UNAVAILABLE: &str = "Команда недоступна";
pub(crate) const ASSISTANT_CONVERSATION: &str = "Диалог";
pub(crate) const ASSISTANT_DELETE_FILE: &str = "Удаление";
pub(crate) const ASSISTANT_EDIT_FILE: &str = "Изменение файла";
pub(crate) const ASSISTANT_EXECUTE: &str = "Выполнение команды";
pub(crate) const ASSISTANT_FETCH: &str = "Загрузка данных";
pub(crate) const ASSISTANT_INCOMPATIBLE_ACP: &str = "Несовместимая версия ACP";
pub(crate) const ASSISTANT_INVALID_ACP_RESPONSE: &str = "Некорректный ответ ACP";
pub(crate) const ASSISTANT_INVALID_FRAME: &str = "Превышен размер кадра или пропущен LF";
pub(crate) const ASSISTANT_INVALID_RESUME: &str = "Некорректные данные восстановления диалога";
pub(crate) const ASSISTANT_LOAD_UNAVAILABLE: &str = "Загрузка сессии недоступна";
pub(crate) const ASSISTANT_LOGIN_REQUIRED: &str =
    "Проверьте авторизацию провайдера через opencode auth login";
pub(crate) const ASSISTANT_MISSING_SESSION_ID: &str = "Не получен идентификатор сессии";
pub(crate) const ASSISTANT_MODEL_UNAVAILABLE: &str =
    "Модель недоступна. Выберите другую через /models";
pub(crate) const ASSISTANT_MOVE_FILE: &str = "Перемещение";
pub(crate) const ASSISTANT_PROCESS_EXITED: &str = "Процесс OpenCode завершился";
pub(crate) const ASSISTANT_PROVIDER_TIMEOUT: &str =
    "Нет ответа от провайдера. Проверьте соединение и повторите запрос";
pub(crate) const ASSISTANT_RATE_LIMIT: &str =
    "Лимит провайдера исчерпан. Повторите позже или выберите другую модель";
pub(crate) const ASSISTANT_READ_FILE: &str = "Чтение файла";
pub(crate) const ASSISTANT_REQUEST_FAILED: &str =
    "OpenCode не выполнил запрос. Проверьте проект и выбранную модель";
pub(crate) const ASSISTANT_SEARCH: &str = "Поиск";
pub(crate) const ASSISTANT_SESSION_REQUIRED: &str = "Сначала откройте сессию";
pub(crate) const ASSISTANT_STALE_REQUEST: &str = "Запрос устарел или ответ недоступен";
pub(crate) const ASSISTANT_SWITCH_MODE: &str = "Смена режима";
pub(crate) const ASSISTANT_TOOL_ACTION: &str = "Действие";
pub(crate) const ASSISTANT_UNKNOWN_OPTION: &str = "Нет такого варианта";

pub(crate) const AUDIO_BUSY: &str = "Уже применяется другая настройка звука";
pub(crate) const AUDIO_CHECK_WIREPLUMBER: &str =
    "Правила восстановлены. Проверьте службу WirePlumber.";
pub(crate) const AUDIO_CONFIG_IS_SYMLINK: &str = "Файл настроек звука является ссылкой";
pub(crate) const AUDIO_DEVICE_QUERY_FAILED: &str = "Не удалось получить устройства PipeWire";
pub(crate) const AUDIO_DEVICE_UNAVAILABLE: &str = "Устройство недоступно. Обновите список.";
pub(crate) const AUDIO_DEVICES: &str = "Звуковые устройства";
pub(crate) const AUDIO_FILE_MODIFIED: &str =
    "Файл 90-hoshira-audio.conf изменён вручную. Проверьте его перед сохранением.";
pub(crate) const AUDIO_INPUT: &str = "Вход";
pub(crate) const AUDIO_INVALID_RULES: &str =
    "Нужен JSON-объект с именами устройств и логическими значениями";
pub(crate) const AUDIO_OUTPUT: &str = "Выход";
pub(crate) const AUDIO_PIPEWIRE_UNAVAILABLE: &str = "PipeWire недоступен";
pub(crate) const AUDIO_ROLLED_BACK: &str =
    "Не удалось применить настройки. Возвращены прежние правила.";
pub(crate) const AUDIO_WIREPLUMBER_STOPPED: &str = "Служба WirePlumber не запущена";

pub(crate) const BRIGHTNESS_NO_CONTROLS: &str = "Нет доступных регуляторов яркости";
pub(crate) const BRIGHTNESS_TITLE: &str = "Яркость";

pub(crate) const CAPTURE_COMPRESSED: &str = "Создана сжатая копия записи";
pub(crate) const CAPTURE_FOLDER_MISSING: &str = "Не найдена папка для сохранения";
pub(crate) const CAPTURE_FRAME_FAILED: &str = "Umbriel не смог передать кадр выбранного экрана";
pub(crate) const CAPTURE_FRAME_TOO_LARGE: &str = "Слишком большой кадр";
pub(crate) const CAPTURE_GSTREAMER_FAILED: &str = "Не удалось запустить GStreamer через setpriv";
pub(crate) const CAPTURE_INVALID_AUDIO_MODE: &str =
    "Аудиорежим должен быть silent, mic, system или both";
pub(crate) const CAPTURE_INVALID_RECORDING: &str = "Не удалось проверить запись и её длительность.";
pub(crate) const CAPTURE_INVALID_REGION: &str =
    "Проверьте границы области и размеры выбранного монитора";
pub(crate) const CAPTURE_INVALID_TRACKS: &str =
    "Не удалось проверить видео и звуковую дорожку записи";
pub(crate) const CAPTURE_MICROPHONE_MISSING: &str = "Не найден микрофон по умолчанию";
pub(crate) const CAPTURE_MISSING_STREAM: &str =
    "Нет потока от Niri. Проверьте PipeWire и источник записи.";
pub(crate) const CAPTURE_NIRI_DISCONNECTED: &str = "Нет подключения к Niri";
pub(crate) const CAPTURE_NO_ACTIVE_OUTPUT: &str = "Нет активного экрана";
pub(crate) const CAPTURE_OUTPUT_CHANGED: &str =
    "Экран отключён или изменился. Выберите область заново.";
pub(crate) const CAPTURE_OUTPUT_MISSING: &str = "Монитор не найден в Wayland";
pub(crate) const CAPTURE_OUTPUT_SIZE_MISSING: &str = "Нет размеров экрана";
pub(crate) const CAPTURE_PIPEWIRE_NODE_MISSING: &str = "Нет узла PipeWire";
pub(crate) const CAPTURE_PNG_FAILED: &str =
    "Не удалось получить PNG. Проверьте источник и GStreamer.";
pub(crate) const CAPTURE_PNG_MISSING: &str = "Редактор не создал PNG";
pub(crate) const CAPTURE_PREFERENCES_FAILED: &str = "Не удалось получить настройки записи у ядра";
pub(crate) const CAPTURE_PULSE_UNAVAILABLE: &str =
    "Нет подключения к PulseAudio или PipeWire Pulse";
pub(crate) const CAPTURE_REGION: &str = "области";
pub(crate) const CAPTURE_RESOLUTION_MISMATCH: &str =
    "Размер потока не совпадает с разрешением монитора";
pub(crate) const CAPTURE_SAVED: &str = "Снимок сохранён";
pub(crate) const CAPTURE_SCREEN: &str = "экрана";
pub(crate) const CAPTURE_SCREENCAST_INVALID_RESPONSE: &str = "Неизвестный ответ ScreenCast";
pub(crate) const CAPTURE_SCREENCAST_NO_OWNER: &str = "Нет владельца ScreenCast";
pub(crate) const CAPTURE_SCREENCAST_NO_PROCESS: &str = "Нет процесса ScreenCast";
pub(crate) const CAPTURE_SCREENCAST_SESSION_MISMATCH: &str =
    "ScreenCast и сокет Niri принадлежат разным сессиям";
pub(crate) const CAPTURE_SCREENCAST_UNAVAILABLE: &str = "В этой сессии Niri недоступен ScreenCast";
pub(crate) const CAPTURE_SELECT_WINDOW: &str = "Выберите окно перед записью";
pub(crate) const CAPTURE_SOURCE_CHANGED: &str = "Источник захвата изменился";
pub(crate) const CAPTURE_SOURCE_UNVERIFIED: &str = "Не удалось проверить источник захвата";
pub(crate) const CAPTURE_SYSTEM_AUDIO_MISSING: &str = "Нет источника звука системы";
pub(crate) const CAPTURE_TITLE: &str = "Захват экрана";
pub(crate) const CAPTURE_UMBRIEL_DENIED: &str = "Нет доступа к захвату экрана Umbriel";
pub(crate) const CAPTURE_UMBRIEL_SELECT_OUTPUT: &str =
    "В Umbriel выберите экран или область для захвата";
pub(crate) const CAPTURE_UNKNOWN_MODE: &str = "Неизвестный режим снимка";
pub(crate) const CAPTURE_WAYLAND_ERROR: &str = "Ошибка протокола Wayland";
pub(crate) const CAPTURE_WINDOW_DENIED: &str = "Окно закрыто или Umbriel запретил снимок";
pub(crate) const CAPTURE_WINDOW: &str = "окна";
pub(crate) const CAPTURE_WITHIN_LIMIT: &str = "Запись уже укладывается в лимит";

pub(crate) const CATEGORY_APPEARANCE: &str = "Оформление и движение";
pub(crate) const CATEGORY_CAPTURE: &str = "Снимки и буфер обмена";
pub(crate) const CATEGORY_GAMES: &str = "Игры";
pub(crate) const CATEGORY_PANELS: &str = "Панели и приложения";
pub(crate) const CATEGORY_SYSTEM: &str = "Система";

pub(crate) const CLI_ARGUMENTS_UTF8: &str = "Аргументы должны быть в UTF-8.";
pub(crate) const CLI_INVALID_ARGUMENTS: &str =
    "Проверьте аргументы команды. Справка — hoshira help";
pub(crate) const CLI_KDL_UNSUPPORTED: &str = "Настройки KDL доступны только в Niri/Biri";
pub(crate) const CLI_LANGUAGE_MODULE_FAILED: &str = "Не удалось получить ответ языкового модуля.";
pub(crate) const CLI_UPDATE_CORE_REQUIRED: &str = "Обновите ядро Hoshira";

pub(crate) const CLIPBOARD_BUSY: &str = "Буфер уже занят другим приложением";
pub(crate) const CLIPBOARD_CONTROL_UNAVAILABLE: &str =
    "Композитор не предоставляет data-control или устройство ввода";
pub(crate) const CLIPBOARD_ENTRY_DELETED: &str = "Запись уже удалена";
pub(crate) const CLIPBOARD_ENTRY_UNAVAILABLE: &str = "Запись больше недоступна";
pub(crate) const CLIPBOARD_HISTORY_FULL: &str = "Неподдерживаемые данные или журнал заполнен";
pub(crate) const CLIPBOARD_IMAGE_TOO_LARGE: &str = "Изображение больше 8 МиБ";
pub(crate) const CLIPBOARD_INCOMPLETE_PNG: &str = "Нужен завершённый снимок PNG";
pub(crate) const CLIPBOARD_OVERSIZED_ENTRY: &str = "Слишком большой объект пропущен";
pub(crate) const CLIPBOARD_OWNER_TIMEOUT: &str = "Нет ответа от владельца буфера";
pub(crate) const CLIPBOARD_PNG_REQUIRED: &str = "Нужен файл PNG до 128 МиБ";
pub(crate) const CLIPBOARD_SEAT_DISCONNECTED: &str = "Устройство ввода отключено";
pub(crate) const CLIPBOARD_UNKNOWN_COMMAND: &str = "Неизвестная команда буфера";
pub(crate) const CLIPBOARD_WAYLAND_DISCONNECTED: &str = "Связь с Wayland потеряна";
pub(crate) const CLIPBOARD_WAYLAND_TIMEOUT: &str = "Нет ответа от Wayland";

pub(crate) const COMPOSITOR_INVALID_UMBRIEL_SOCKET: &str = "Нужен абсолютный путь UMBRIEL_SOCKET";
pub(crate) const COMPOSITOR_UMBRIEL_REQUIRED: &str = "Для этой команды нужен Umbriel";
pub(crate) const COMPOSITOR_UNEXPECTED_RESPONSE: &str = "Неожиданный ответ IPC композитора";
pub(crate) const COMPOSITOR_WAYLAND_DISPLAY_REQUIRED: &str = "Нет имени WAYLAND_DISPLAY";

pub(crate) const COMPRESS_COPY_FAILED: &str = "Копия не прошла проверку. Оригинал сохранён.";
pub(crate) const COMPRESS_COPY_NAME_UNAVAILABLE: &str = "Нет свободного имени для копии.";
pub(crate) const COMPRESS_FFMPEG_ERROR: &str =
    "Проверьте место на диске и поддержку libx264, AAC и fd в FFmpeg.";
pub(crate) const COMPRESS_INVALID_LIMIT: &str = "Выберите лимит от 1 до 2000 МБ.";
pub(crate) const COMPRESS_INVALID_PATH: &str = "Укажите полный путь к записи MKV, MP4 или WebM.";
pub(crate) const COMPRESS_RAISE_LIMIT: &str = "Увеличьте лимит вложения для этой записи.";

pub(crate) const CONTEXT_ATTACHMENT_LIMIT: &str = "Допускается до 12 вложений";
pub(crate) const CONTEXT_ATTACHMENT_UNAVAILABLE: &str =
    "Вложение недоступно или ссылается на другой путь";
pub(crate) const CONTEXT_DIRECTORY: &str = "Папка";
pub(crate) const CONTEXT_DIRECTORY_UNAVAILABLE: &str = "Папка проекта недоступна";
pub(crate) const CONTEXT_IMAGES_TOO_LARGE: &str = "Общий размер изображений больше 8 МиБ";
pub(crate) const CONTEXT_INVALID_IMAGE: &str = "Некорректное изображение";
pub(crate) const CONTEXT_PROMPT_REQUIRED: &str = "Введите запрос";
pub(crate) const CONTEXT_QUERY_REQUIRED: &str = "Нужны каталог проекта и строка поиска";
pub(crate) const CONTEXT_RELATIVE_PATH_REQUIRED: &str = "Нужен относительный путь в проекте";
pub(crate) const CONTEXT_UNKNOWN_ATTACHMENT: &str = "Неизвестный тип вложения";
pub(crate) const CONTEXT_UNSUPPORTED_IMAGE: &str = "Неподдерживаемое изображение";

pub(crate) const CORE_STOPPING: &str = "Ядро завершается";

pub(crate) const DATE_NUMERIC: &str = "числовая";
pub(crate) const DATE_SHORT: &str = "короткая";
pub(crate) const DATE_WEEKDAY: &str = "с днём недели";

pub(crate) const DEFAULT: &str = "По умолчанию";
pub(crate) const DEFAULT_LABEL: &str = "по умолчанию";

pub(crate) const DESKTOP_ACTIVE: &str = "активен";
pub(crate) const DESKTOP_CLIPBOARD_REQUESTED: &str = "Запрошена панель буфера обмена";
pub(crate) const DESKTOP_FOCUS_SUFFIX: &str = " · в фокусе";
pub(crate) const DESKTOP_FOCUSED: &str = "в фокусе";
pub(crate) const DESKTOP_HISTORY_CLEARED: &str = "История запусков очищена";
pub(crate) const DESKTOP_KEYBOARD_LAYOUT: &str = "Раскладка";
pub(crate) const DESKTOP_LOGIN_SKIPPED: &str =
    "Синхронизация пропущена · нет каталога экрана входа";
pub(crate) const DESKTOP_LOGIN_UPDATED: &str = "Оформление экрана входа обновлено";
pub(crate) const DESKTOP_MAGNIFIER_DISABLED: &str = "Лупа выключена";
pub(crate) const DESKTOP_MENU_REQUESTED: &str = "Запрошено меню рабочего стола";
pub(crate) const DESKTOP_NO_WINDOWS: &str = "\n\nНет открытых окон";
pub(crate) const DESKTOP_NOTIFICATIONS_CLEARED: &str = "Уведомления очищены";
pub(crate) const DESKTOP_OVERVIEW: &str = "Открыт обзор";
pub(crate) const DESKTOP_PNG_TRANSFERRED: &str = "Передача PNG в буфер обмена завершена";
pub(crate) const DESKTOP_RAWLINE_KEY_SAVED: &str = "Ключ API Rawline сохранён";
pub(crate) const DESKTOP_RECORDING_REQUESTED: &str = "Команда записи экрана передана оболочке";
pub(crate) const DESKTOP_SCREENCASTS: &str = "Активных трансляций";
pub(crate) const DESKTOP_SCREENSHOT_REQUESTED: &str = "Запрошен выбор области снимка";
pub(crate) const DESKTOP_THUMBNAIL_READY: &str = "Подготовлена миниатюра изображения";
pub(crate) const DESKTOP_UNAVAILABLE: &str =
    "Нет данных рабочего стола · проверьте подключение к композитору";
pub(crate) const DESKTOP_VIDEO_FRAME_READY: &str = "Подготовлен кадр видео";
pub(crate) const DESKTOP_WIDGETS_REQUESTED: &str = "Запрошен редактор виджетов";
pub(crate) const DESKTOP_WORKSPACE_LAUNCH: &str = "Приложение запущено на выбранном рабочем столе";

pub(crate) const DIAGNOSTICS_AVAILABLE: &str = "интерфейс доступен";
pub(crate) const DIAGNOSTICS_COMPATIBLE: &str = "совместимы";
pub(crate) const DIAGNOSTICS_COMPOSITOR: &str = "Композитор";
pub(crate) const DIAGNOSTICS_CORE: &str = "Ядро";
pub(crate) const DIAGNOSTICS_CORE_API: &str = "API ядра";
pub(crate) const DIAGNOSTICS_CREATED: &str = "созданы";
pub(crate) const DIAGNOSTICS_DBUS: &str = "Службы D-Bus";
pub(crate) const DIAGNOSTICS_DESKTOP: &str = "Данные рабочего стола";
pub(crate) const DIAGNOSTICS_DISCONNECTED: &str = "нет связи · проверьте hoshira status core";
pub(crate) const DIAGNOSTICS_LOADED: &str = "загружены";
pub(crate) const DIAGNOSTICS_MATCHES: &str = "совпадают";
pub(crate) const DIAGNOSTICS_MISSING: &str = "не найден";
pub(crate) const DIAGNOSTICS_NIRI: &str = "Подключение к Niri";
pub(crate) const DIAGNOSTICS_NIRI_PORTAL_MISSING: &str =
    "нет интерфейса · в Niri/Biri проверьте xdg-desktop-portal-gnome";
pub(crate) const DIAGNOSTICS_REBUILD_REQUIRED: &str = "требуется пересборка";
pub(crate) const DIAGNOSTICS_RESTORED: &str = "восстановлены из копии";
pub(crate) const DIAGNOSTICS_SCREENCAST: &str = "Портал ScreenCast";
pub(crate) const DIAGNOSTICS_SETTINGS: &str = "Настройки";
pub(crate) const DIAGNOSTICS_SOCKET: &str = "Сокет";
pub(crate) const DIAGNOSTICS_TITLE: &str = "Диагностика Hoshira";
pub(crate) const DIAGNOSTICS_TOOLS: &str = "Утилиты";
pub(crate) const DIAGNOSTICS_UMBRIEL_PORTAL_MISSING: &str =
    "нет интерфейса · проверьте xdg-desktop-portal-umbriel";
pub(crate) const DIAGNOSTICS_UPDATE_REQUIRED: &str = "обновите ядро или CLI";

pub(crate) const DISABLED: &str = "отключён";

pub(crate) const DISPLAYS_BUSY: &str = "Другое изменение Niri ещё не завершено";
pub(crate) const DISPLAYS_DAMAGED_BLOCK: &str = "Повреждён блок экрана";
pub(crate) const DISPLAYS_DISCONNECTED: &str = "Экран отсоединён";
pub(crate) const DISPLAYS_EMPTY: &str = "Мониторы не обнаружены";
pub(crate) const DISPLAYS_ENABLE_FAILED: &str =
    "Экран не включился. Прежние выходы оставлены включёнными.";
pub(crate) const DISPLAYS_ENABLED_OUTPUT_REQUIRED: &str = "Нужен хотя бы один работающий экран.";
pub(crate) const DISPLAYS_LAYOUT_FILE_REQUIRED: &str =
    "Для записи необходим обычный файл cfg/layout.kdl";
pub(crate) const DISPLAYS_MANUAL_CHANGES: &str =
    "Блок экрана изменён вручную. Проверьте cfg/layout.kdl.";
pub(crate) const DISPLAYS_MODES_CHANGED: &str = "Список режимов изменился";
pub(crate) const DISPLAYS_NO_OUTPUT: &str = "Нет рабочего экрана для переключения";
pub(crate) const DISPLAYS_OUTPUTS_CHANGED: &str =
    "Подключённые экраны изменились. Обновите список.";
pub(crate) const DISPLAYS_OVERLAP: &str =
    "Экраны перекрываются. Раздвиньте их или нажмите «В ряд».";
pub(crate) const DISPLAYS_PARTIAL_RESTORE: &str = "Восстановлены только подключённые экраны";
pub(crate) const DISPLAYS_PROFILES: &str = "Профили мониторов";
pub(crate) const DISPLAYS_PROFILES_EMPTY: &str = "Нет сохранённых профилей мониторов";
pub(crate) const DISPLAYS_RECONNECT_ORIGINAL: &str = "Подключите прежние экраны и проверьте режимы";
pub(crate) const DISPLAYS_SETTINGS_CHANGED: &str = "Настройки изменились. Обновите список экранов.";
pub(crate) const DISPLAYS_SWITCH_UNCONFIRMED: &str =
    "Композитор не подтвердил расположение или режим экрана";
pub(crate) const DISPLAYS_UMBRIEL_READ_ONLY: &str = "В Umbriel доступен только просмотр экранов";
pub(crate) const DISPLAYS_VRR_OFF: &str = " · VRR выкл.";
pub(crate) const DISPLAYS_VRR_ON: &str = " · VRR вкл.";

pub(crate) const EFFECTS_ANIMATIONS: &str = "Анимации";
pub(crate) const EFFECTS_ATTRACTION: &str = "Притяжение";
pub(crate) const EFFECTS_BIRI: &str = "Эффекты Biri";
pub(crate) const EFFECTS_BIRI_DETECTED: &str = "Обнаружен Biri";
pub(crate) const EFFECTS_BIRI_MISSING: &str = "Biri не обнаружен";
pub(crate) const EFFECTS_BLUR: &str = "Размытие";
pub(crate) const EFFECTS_COUPLING: &str = "Связь";
pub(crate) const EFFECTS_DAMPING: &str = "Затухание";
pub(crate) const EFFECTS_ELASTICITY: &str = "Упругость окон";
pub(crate) const EFFECTS_FALLOFF: &str = "Спад";
pub(crate) const EFFECTS_FILTERS_MODIFIED: &str =
    "Блок фильтров изменён вручную. Сохранение отменено.";
pub(crate) const EFFECTS_INVALID_FILTER: &str =
    "Укажите идентификатор приложения и температуру 2500–6500 К";
pub(crate) const EFFECTS_INVALID_MOTION: &str = "Неизвестная анимация или недопустимое значение";
pub(crate) const EFFECTS_INVALID_PARAMETER: &str = "Недопустимый параметр эффекта";
pub(crate) const EFFECTS_MOTION_RANGE: &str = "Значение вне диапазона анимации";
pub(crate) const EFFECTS_NIRI: &str = "Эффекты Niri";
pub(crate) const EFFECTS_OFF: &str = "выкл.";
pub(crate) const EFFECTS_POINTER_RESPONSE: &str = "Отклик указателя";
pub(crate) const EFFECTS_REVISION: &str = "Ревизия";
pub(crate) const EFFECTS_SAVED: &str = "Настройки эффектов сохранены";
pub(crate) const EFFECTS_SCREEN_FILTER: &str = "Фильтр экрана";
pub(crate) const EFFECTS_SHADER_EXISTS: &str = "В файле уже есть свой глобальный шейдер";
pub(crate) const EFFECTS_SLOWDOWN: &str = "Замедление";
pub(crate) const EFFECTS_STIFFNESS: &str = "Жёсткость";
pub(crate) const EFFECTS_TEMPERATURE: &str = "Температура, К";
pub(crate) const EFFECTS_WINDOW_FILTER: &str = "Фильтр окон";

pub(crate) const ENABLED: &str = "включён";

pub(crate) const FILE: &str = "Файл";

pub(crate) const GAME_ACTIVE: &str = "Активен";
pub(crate) const GAME_APP_LIMIT: &str = "Допустимо до 64 разных нормализованных app_id игр";
pub(crate) const GAME_INVALID_ID: &str = "Некорректный app_id игры";
pub(crate) const GAME_MODE: &str = "Режим";
pub(crate) const GAME_RETURN_PENDING: &str = "Ожидается возврат к обычному режиму";

pub(crate) const HEADING_AI: &str = "ИИ и языки";
pub(crate) const HEADING_APPEARANCE: &str = "Оформление";
pub(crate) const HEADING_AUDIO: &str = "Звук";
pub(crate) const HEADING_CAPTURE_CLIPBOARD: &str = "Захват и буфер";
pub(crate) const HEADING_DESKTOP: &str = "Рабочий стол";
pub(crate) const HEADING_DIAGNOSTICS: &str = "Диагностика и нагрузка";
pub(crate) const HEADING_DISPLAYS: &str = "Мониторы";
pub(crate) const HEADING_GENERAL: &str = "Общее";
pub(crate) const HEADING_HISTORY: &str = "История";
pub(crate) const HEADING_INTERNAL: &str = "Служебное";
pub(crate) const HEADING_INTERNAL_COMMANDS: &str = "Служебные команды";
pub(crate) const HEADING_LAUNCHES: &str = "История запусков";
pub(crate) const HEADING_NETWORK: &str = "Сеть";
pub(crate) const HEADING_NIRI_BIRI: &str = "Niri и Biri";
pub(crate) const HEADING_NOTIFICATIONS: &str = "История и уведомления";
pub(crate) const HEADING_RULES: &str = "Правила окон";
pub(crate) const HEADING_SERVICES: &str = "Службы";
pub(crate) const HEADING_SETTINGS: &str = "Настройки и оформление";
pub(crate) const HEADING_SHORTCUTS: &str = "Горячие клавиши";
pub(crate) const HEADING_UPDATES: &str = "Обновления";

pub(crate) const HEIGHT: &str = "Высота";

pub(crate) const HELP_ACTIVITY_CLEAR: &str = "Очистить статистику активности";
pub(crate) const HELP_AI_USAGE: &str = "Лимиты ChatGPT и расходы ключа OpenRouter";
pub(crate) const HELP_AI_USAGE_CODEX_ONLY: &str = "Проверить только лимиты ChatGPT";
pub(crate) const HELP_AI_USAGE_OPENROUTER_ONLY: &str = "Проверить только расходы ключа OpenRouter";
pub(crate) const HELP_ALL_COMMANDS: &str = "Все команды. Также -h и --help";
pub(crate) const HELP_ASSISTANT: &str = "Поток JSONL для OpenCode через ACP";
pub(crate) const HELP_ASSISTANT_CONTEXT_DIR_QUERY: &str = "Поиск файлов проекта";
pub(crate) const HELP_ASSISTANT_CONTEXT_PASTE: &str = "Изображение из буфера обмена";
pub(crate) const HELP_ASSISTANT_RESUME: &str = "Возобновление диалога OpenCode через JSONL";
pub(crate) const HELP_ASSISTANT_SHELL_GUARD: &str = "Выполнение команды помощника из stdin";
pub(crate) const HELP_ASSISTANT_TOGGLE: &str = "Открыть или скрыть OpenCode в острове";
pub(crate) const HELP_AUDIO_APPLY_JSON: &str =
    "Включить или отключить устройства по имени узла, перезапустив WirePlumber";
pub(crate) const HELP_AUDIO_LIST: &str = "Физические аудиовходы и выходы";
pub(crate) const HELP_BRIGHTNESS: &str = "Список устройств и яркость";
pub(crate) const HELP_BRIGHTNESS_ID_LEVEL: &str = "Установить яркость в процентах";
pub(crate) const HELP_BRIGHTNESS_UP_DOWN: &str = "Изменить на один шаг";
pub(crate) const HELP_CAPTURE_COMPRESS: &str =
    "Создать копию записи в пределах лимита от 1 до 2000 МБ";
pub(crate) const HELP_CAPTURE_FREEZE: &str = "Кадр редактора до команды save или закрытия ввода";
pub(crate) const HELP_CAPTURE_RECORD: &str = "Запись экрана или окна";
pub(crate) const HELP_CAPTURE_RECORD_REGION: &str = "Запись области";
pub(crate) const HELP_CAPTURE_SHOT: &str = "Снимок через Niri. POINTER равен true или false";
pub(crate) const HELP_CAPTURE_SHOT_REGION: &str = "Снимок области";
pub(crate) const HELP_CHECK_ENVIRONMENT: &str = "Проверить окружение";
pub(crate) const HELP_CLIPBOARD_IMAGE_PATH: &str = "Передать PNG в буфер обмена";
pub(crate) const HELP_CLIPBOARD_WATCH: &str = "Следить за буфером обмена";
pub(crate) const HELP_CONFIG_GET: &str = "Прочитать настройки";
pub(crate) const HELP_CONFIG_SET_KEY_JSON: &str = "Изменить настройку, например show_seconds true";
pub(crate) const HELP_CORE: &str = "Запустить ядро в текущем терминале";
pub(crate) const HELP_DESKTOP_CAPTURE: &str = "Выделить область для снимка";
pub(crate) const HELP_DESKTOP_CLIPBOARD: &str = "Панель буфера обмена";
pub(crate) const HELP_DESKTOP_GET: &str = "Мониторы, рабочие столы и окна";
pub(crate) const HELP_DESKTOP_OPEN: &str = "Меню рабочего стола";
pub(crate) const HELP_DESKTOP_RECORD: &str = "Выбор области записи или остановка активной записи";
pub(crate) const HELP_DESKTOP_SCREENSHOT: &str = "Выбор области снимка";
pub(crate) const HELP_DESKTOP_WIDGETS: &str = "Редактор виджетов";
pub(crate) const HELP_DIAGNOSTICS: &str =
    "Службы Hoshira, модули и интеграции, загрузка CPU и память";
pub(crate) const HELP_DISPLAYS_GUARD_JSON: &str = "Внутренний процесс отката для displays preview";
pub(crate) const HELP_DISPLAYS_LIST: &str = "Выходы и режимы";
pub(crate) const HELP_DISPLAYS_PREVIEW_JSON: &str = "Примерить раскладку, подтвердить через stdin";
pub(crate) const HELP_DISPLAYS_PROFILES: &str = "Список профилей";
pub(crate) const HELP_DOCTOR: &str = "Диагностика ядра и окружения";
pub(crate) const HELP_EFFECTS_DETECT: &str = "Определить Biri";
pub(crate) const HELP_EFFECTS_GET: &str = "Параметры эффектов";
pub(crate) const HELP_EFFECTS_SET: &str = "Изменить эффект";
pub(crate) const HELP_FOCUS_WORKSPACE_WINDOW_ID: &str = "Перейти на рабочий стол или к окну";
pub(crate) const HELP_GAME_OFF_AUTO_ON: &str = "Проверить или изменить игровой режим";
pub(crate) const HELP_INTEGRATIONS: &str = "Интеграции, план файлов и синхронизация";
pub(crate) const HELP_LAUNCHER_CLEAR: &str = "Очистить историю запусков";
pub(crate) const HELP_LAUNCHER_FORGET_ID: &str = "Забыть приложение";
pub(crate) const HELP_LOCK: &str = "Запросить блокировку сеанса Hoshira";
pub(crate) const HELP_LOGIN_SYNC_PATH_ACCENT_TINT: &str =
    "Обновить обои и цвета установленной темы SDDM";
pub(crate) const HELP_LOGS_CORE_UI: &str = "Последние строки журнала";
pub(crate) const HELP_MAGNIFIER: &str = "Лупа Umbriel. Два вызова tap за 350 мс переключают лупу";
pub(crate) const HELP_MODELS_INSTALL_REMOVE_ID: &str = "Управление моделями rus, eng, ru_en, en_ru";
pub(crate) const HELP_MODELS_LIST: &str = "Модели распознавания и перевода";
pub(crate) const HELP_NGATE: &str = "Управление графическим клиентом NGate через трей";
pub(crate) const HELP_NOTIFICATIONS_CLEAR: &str = "Очистить уведомления";
pub(crate) const HELP_NOTIFICATIONS_LIST: &str = "Список уведомлений";
pub(crate) const HELP_OPEN_APP: &str = "Открыть приложение или перейти к его окну";
pub(crate) const HELP_OPEN_SETTINGS: &str = "Открыть настройки";
pub(crate) const HELP_OUTPUT_FORMAT: &str =
    "В терминале — текст. В файле и канале — JSON. Потоки сохраняют свой формат.";
pub(crate) const HELP_PERFORMANCE: &str = "CPU, RAM и VRAM за последнюю минуту";
pub(crate) const HELP_PERFORMANCE_TOP_CPU_RAM: &str = "Пять самых ресурсоёмких групп процессов";
pub(crate) const HELP_PRESET: &str =
    "Прочитать или изменить shortcuts, geometry, input, autostart, workspaces или rules";
pub(crate) const HELP_PRESET_MIGRATE_RULES: &str = "Перенести правила окон в cfg/window-rules.kdl";
pub(crate) const HELP_PROFILE_DELETE: &str = "Удалить профиль";
pub(crate) const HELP_PROFILE_SAVE: &str = "Сохранить профиль";
pub(crate) const HELP_PROGRESS_FINISH: &str = "Показать итог на 5 секунд";
pub(crate) const HELP_PROGRESS_LIST: &str = "Текущие операции скриптов";
pub(crate) const HELP_PROGRESS_REMOVE: &str = "Убрать операцию из острова";
pub(crate) const HELP_PROGRESS_SET: &str =
    "Показать операцию в острове. Обновляйте её чаще раза в 5 минут";
pub(crate) const HELP_PROGRESS_UPDATE: &str =
    "Изменить прогресс или продлить показ. busy скрывает процент";
pub(crate) const HELP_RAWLINE_KEY: &str = "Сохранить ключ API Rawline из стандартного ввода";
pub(crate) const HELP_READ_UPDATES: &str = "Показать кэш обновлений";
pub(crate) const HELP_REBUILD: &str = "Обновить ядро и интерфейс из одного коммита";
pub(crate) const HELP_RELOAD_UI: &str = "Перечитать QML";
pub(crate) const HELP_RESTART_CORE_UI: &str = "Перезапустить без сборки";
pub(crate) const HELP_SHELF_PREVIEW_PATH: &str = "Предпросмотр локального файла";
pub(crate) const HELP_SPECTRUM_SINK: &str = "Поток спектра или аудиоданных PipeWire";
pub(crate) const HELP_START_CORE_UI: &str = "Запустить";
pub(crate) const HELP_STARTUP_JSON: &str =
    "Однократный запуск приложения из настроек автозапуска Niri";
pub(crate) const HELP_STATUS_CORE_UI: &str = "Состояние служб";
pub(crate) const HELP_STOP_CORE_UI: &str = "Остановить";
pub(crate) const HELP_TRANSLATE_EN_RU_RU_EN: &str = "Локально перевести текст из stdin";
pub(crate) const HELP_UMBRIEL_APPLY_REV: &str =
    "Проверить и сохранить изменения Umbriel из строки JSON на stdin";
pub(crate) const HELP_UMBRIEL_GET: &str = "Прочитать настройки Umbriel и версию файлов";
pub(crate) const HELP_UPDATES_CHECK: &str =
    "Без аргумента Hoshira и pacman. aur и all отправляют названия сторонних пакетов в AUR";
pub(crate) const HELP_UPDATES_DUE: &str =
    "С учётом кэша. 0 отключает, all также передаёт имена сторонних пакетов в AUR";
pub(crate) const HELP_UPDATES_STATUS: &str = "Локальный кэш обновлений";
pub(crate) const HELP_UPGRADE_AUR_GUI: &str =
    "Полное обновление через paru с разрешением сборки AUR без просмотра PKGBUILD";
pub(crate) const HELP_UPGRADE_HOSHIRA_SYSTEM_ALL: &str =
    "В терминале обновить Hoshira, систему или систему вместе с AUR";
pub(crate) const HELP_UPGRADE_HOSHIRA_SYSTEM_GUI: &str =
    "После подтверждения в настройках. Для системных пакетов используется polkit";
pub(crate) const HELP_USAGE: &str = "hoshira [--human | --json] КОМАНДА [АРГУМЕНТЫ]";
pub(crate) const HELP_WALLPAPER_LIST_PATH: &str = "Изображения в папке галереи и её подпапках";
pub(crate) const HELP_WALLPAPER_THUMBNAILS_PATH: &str = "Миниатюры до восьми локальных изображений";

pub(crate) const INPUT_DISABLE_CORNERS: &str = "Активные углы выкл.";
pub(crate) const INPUT_DISABLE_WHILE_TYPING: &str = "Пауза при наборе";
pub(crate) const INPUT_DISABLE_WITH_MOUSE: &str = "Пауза с мышью";
pub(crate) const INPUT_DRAG_LOCK: &str = "Фиксация переноса";
pub(crate) const INPUT_FOCUS_FOLLOWS_MOUSE: &str = "Фокус за мышью";
pub(crate) const INPUT_GESTURE_ZOOM: &str = "Масштаб жестом";
pub(crate) const INPUT_LAYOUT_SWITCH: &str = "Смена раскладки";
pub(crate) const INPUT_LAYOUTS: &str = "Раскладки";
pub(crate) const INPUT_LEFT_HANDED: &str = "Для левшей";
pub(crate) const INPUT_MOUSE_ACCELERATION: &str = "Ускорение мыши";
pub(crate) const INPUT_MOUSE_SPEED: &str = "Скорость мыши";
pub(crate) const INPUT_NATURAL_SCROLL: &str = "Обратная прокрутка";
pub(crate) const INPUT_REPEAT_DELAY: &str = "Задержка повтора, мс";
pub(crate) const INPUT_REPEAT_RATE: &str = "Повторов в секунду";
pub(crate) const INPUT_SCROLL_DELAY: &str = "Пауза прокрутки, мс";
pub(crate) const INPUT_TAP_TO_CLICK: &str = "Касание для нажатия";
pub(crate) const INPUT_TOUCHPAD_ACCELERATION: &str = "Ускорение тачпада";
pub(crate) const INPUT_TOUCHPAD_CLICK: &str = "Нажатие тачпада";
pub(crate) const INPUT_TOUCHPAD_NATURAL_SCROLL: &str = "Обратный скролл тачпада";
pub(crate) const INPUT_TOUCHPAD_SCROLL: &str = "Прокрутка тачпада";
pub(crate) const INPUT_TOUCHPAD_SPEED: &str = "Скорость тачпада";
pub(crate) const INPUT_VARIANTS: &str = "Варианты";
pub(crate) const INPUT_WORKSPACE_DELAY: &str = "Пауза смены стола, мс";
pub(crate) const INPUT_WORKSPACE_RETURN: &str = "Возврат на стол";
pub(crate) const INPUT_XKB_OPTIONS: &str = "Параметры XKB";

pub(crate) const INTEGRATION_DAMAGED_BACKUP: &str = "Повреждена резервная копия";
pub(crate) const INTEGRATION_DUPLICATE_FRAME: &str = "В layout.kdl уже есть правило рамки Hoshira";
pub(crate) const INTEGRATION_FASTFETCH_PATH_UTF8: &str = "Fastfetch нужен путь в UTF-8";
pub(crate) const INTEGRATION_GSETTINGS_FAILED: &str =
    "Не удалось изменить тему рабочего стола через GSettings";
pub(crate) const INTEGRATION_INVALID_COLORS: &str = "Нужны цвета #rrggbb";
pub(crate) const INTEGRATION_INVALID_CURSOR_SETTINGS: &str =
    "Не удалось распознать параметры курсора";
pub(crate) const INTEGRATION_INVALID_FASTFETCH_JSONC: &str =
    "Проверьте формат JSONC в fastfetch/config.jsonc";
pub(crate) const INTEGRATION_INVALID_KITTY_FONT: &str = "Неверное имя шрифта Kitty";
pub(crate) const INTEGRATION_INVALID_PATH: &str = "Недопустимый путь";
pub(crate) const INTEGRATION_INVALID_SETTINGS: &str = "Проверьте параметры интеграций";
pub(crate) const INTEGRATION_INVALID_STRATA_SETTINGS: &str =
    "Проверьте параметры mode и theme в strata/settings.toml";
pub(crate) const INTEGRATION_INVALID_THEME_NAME: &str = "Недопустимое имя темы курсора или значков";
pub(crate) const INTEGRATION_INVALID_ZED_JSONC: &str = "Проверьте JSONC в zed/settings.json";
pub(crate) const INTEGRATION_LAYOUT_MISSING: &str = "Не найден cfg/layout.kdl";
pub(crate) const INTEGRATION_LAYOUT_PATH_CHANGED: &str = "Изменился путь к макету Niri";
pub(crate) const INTEGRATION_NIRI_DIRECTORY_REQUIRED: &str =
    "Для рамки нужен стандартный каталог niri";
pub(crate) const INTEGRATION_ORIGINAL_MISSING: &str = "Нет исходного макета Niri";
pub(crate) const INTEGRATION_OUTSIDE_CONFIG: &str = "Вне каталога настроек";
pub(crate) const INTEGRATION_SETTINGS_CHANGED: &str = "Настройки изменены во время применения";
pub(crate) const INTEGRATION_STARSHIP_INLINE_PALETTES: &str =
    "В Starship уже есть встроенная таблица palettes. Используйте отдельные секции палитр.";
pub(crate) const INTEGRATION_STARSHIP_PALETTE_CONFLICT: &str =
    "Проверьте конфигурацию Starship и освободите имя palettes.hoshira";
pub(crate) const INTEGRATION_STARSHIP_PALETTE_DUPLICATE: &str =
    "Повторяющаяся настройка palette в Starship";
pub(crate) const INTEGRATION_STRATA_THEME_EXISTS: &str =
    "В Strata уже есть пользовательская тема hoshira.toml";
pub(crate) const INTEGRATION_UMBRIEL_UNSUPPORTED: &str = "Интеграция с KDL недоступна в Umbriel";
pub(crate) const INTEGRATION_UNKNOWN_TERMINAL: &str = "Неизвестная интеграция терминала";

pub(crate) const INTEGRATIONS_APPEARANCE: &str = "Оформление системы";
pub(crate) const INTEGRATIONS_AVAILABILITY: &str = "Доступность интеграций";
pub(crate) const INTEGRATIONS_CURSOR_THEMES: &str = "Темы курсоров";
pub(crate) const INTEGRATIONS_ICON_THEMES: &str = "Темы значков";
pub(crate) const INTEGRATIONS_PORTAL_THEME: &str = "Тема портала";
pub(crate) const INTEGRATIONS_SYNC_ERRORS: &str = "Ошибки синхронизации";
pub(crate) const INTEGRATIONS_SYNCED: &str = "Интеграции синхронизированы";
pub(crate) const INTEGRATIONS_UNCHANGED: &str = "Нет изменений";

pub(crate) const INVALID_APPEARANCE: &str =
    "Проверьте диапазон значений, цвет и путь к папке обоев";
pub(crate) const INVALID_ATTACHMENT_LIMIT: &str = "Лимит вложения должен быть от 1 до 2000 МБ";
pub(crate) const INVALID_CALDAV: &str = "Проверьте HTTPS-адрес CalDAV и логин";
pub(crate) const INVALID_CALENDAR_PREFERENCES: &str =
    "Проверьте время, формат даты и список приложений";
pub(crate) const INVALID_CITY: &str = "Проверьте название города";
pub(crate) const INVALID_DUPLICATE_INDICATOR: &str = "Повтор индикатора";
pub(crate) const INVALID_ICON_ORDER: &str = "Некорректный порядок значков";
pub(crate) const INVALID_IDLE_TIMEOUT: &str = "Интервал бездействия должен быть от 0 до 1440 минут";
pub(crate) const INVALID_INDICATORS: &str = "Проверьте параметры экранных индикаторов";
pub(crate) const INVALID_ISLAND: &str = "Проверьте порядок карточек и интервалы острова";
pub(crate) const INVALID_MAGNIFIER: &str = "Проверьте масштаб и размер лупы";
pub(crate) const INVALID_NAOMI_3D: &str = "Гардероб Наоми 3D должен быть объектом";
pub(crate) const INVALID_NAOMI_3D_ACCENT: &str = "Выберите акцент Наоми 3D из палитры или обоев";
pub(crate) const INVALID_NAOMI_3D_OUTFIT: &str = "Неизвестный комплект Наоми 3D";
pub(crate) const INVALID_NAOMI_OUTFIT: &str =
    "Выберите для Наоми комплект «Карго» (cargo) или «Ирис» (iris)";
pub(crate) const INVALID_NAOMI_OUTPUT: &str = "Проверьте имя монитора Наоми";
pub(crate) const INVALID_NAOMI_SCALE: &str = "Масштаб Наоми должен быть от 60 до 150 %";
pub(crate) const INVALID_NAOMI_TIMEOUT: &str = "Некорректный срок скрытия Наоми";
pub(crate) const INVALID_NAOMI_TOP: &str = "Выберите для Наоми топ (top) или майку (tank)";
pub(crate) const INVALID_NIGHT_LIGHT: &str =
    "Ночной свет требует 2500–6500 К, переход до 60 минут и разное время начала и конца";
pub(crate) const INVALID_OPENCODE_LISTS: &str = "Проверьте список моделей или диалогов OpenCode";
pub(crate) const INVALID_OPENCODE_MODEL: &str = "Проверьте идентификатор модели OpenCode";
pub(crate) const INVALID_RECORDING_FPS: &str = "Выберите частоту записи 24, 30 или 60 кадров/с";
pub(crate) const INVALID_RECORDING_OPTIONS: &str = "Настройки записи должны быть объектом";
pub(crate) const INVALID_SCREENSHOT_OPTIONS: &str =
    "Для разметки снимков выберите толщину 3, 5 или 8 и цвет #RRGGBB или пустую строку";
pub(crate) const INVALID_SWITCHER: &str = "Размер миниатюр Alt+Tab должен быть 75, 100 или 125 %";
pub(crate) const INVALID_UPDATE_INTERVAL: &str =
    "Проверка обновлений доступна вручную или каждые 6, 12, 24 часа";
pub(crate) const INVALID_WIDGET_LAYOUT: &str =
    "Проверьте размеры виджетов и длину заметок (до 32 КиБ на раскладку)";
pub(crate) const INVALID_WIREGUARD_PROFILE: &str = "Проверьте UUID профиля WireGuard";

pub(crate) const LAUNCHER_EMPTY: &str = "История запусков пуста";

pub(crate) const LAYOUT_ACTIVE_BORDER: &str = "Активная рамка";
pub(crate) const LAYOUT_ACTIVE_OUTLINE: &str = "Активный контур";
pub(crate) const LAYOUT_BORDER: &str = "Рамка";
pub(crate) const LAYOUT_BORDER_WIDTH: &str = "Толщина рамки, px";
pub(crate) const LAYOUT_CENTER_SINGLE_COLUMN: &str = "Один столбец по центру";
pub(crate) const LAYOUT_CENTERING: &str = "Центрирование";
pub(crate) const LAYOUT_COLUMN_WIDTHS: &str = "Ширина столбцов";
pub(crate) const LAYOUT_GAP: &str = "Интервал, px";
pub(crate) const LAYOUT_INACTIVE_BORDER: &str = "Неактивная рамка";
pub(crate) const LAYOUT_INACTIVE_OUTLINE: &str = "Неактивный контур";
pub(crate) const LAYOUT_INITIAL_WIDTH: &str = "Начальная ширина";
pub(crate) const LAYOUT_OUTLINE_WIDTH: &str = "Толщина контура, px";
pub(crate) const LAYOUT_SHADOW: &str = "Тень";
pub(crate) const LAYOUT_SHADOW_SOFTNESS: &str = "Мягкость тени";
pub(crate) const LAYOUT_SHADOW_SPREAD: &str = "Размах тени";

pub(crate) const LOGIN_INVALID_COLOR: &str = "Нужен цвет #RRGGBB";
pub(crate) const LOGIN_INVALID_PERMISSIONS: &str = "Проверьте владельца и права каталога SDDM";
pub(crate) const LOGIN_UNSUPPORTED_WALLPAPER: &str = "Нужны обои PNG, JPEG или WebP";
pub(crate) const LOGIN_WALLPAPER_PATH_REQUIRED: &str = "Укажите путь к обоям";
pub(crate) const LOGIN_WALLPAPER_TOO_LARGE: &str = "Обои больше 128 МиБ";

pub(crate) const LOGS_EMPTY: &str = "Записей нет";
pub(crate) const LOGS_TITLE: &str = "Журнал Hoshira";

pub(crate) const MISSING_CONFIG_DIRECTORY: &str = "Не найден каталог настроек";
pub(crate) const MISSING_DATA_HOME: &str = "Не задан HOME или XDG_DATA_HOME";
pub(crate) const MISSING_HOME: &str = "Нет HOME";
pub(crate) const MISSING_RUNTIME_DIR: &str = "Нет XDG_RUNTIME_DIR";

pub(crate) const MODE_AUTOMATIC: &str = "автоматический";
pub(crate) const MODE_OFF: &str = "выключен";

pub(crate) const MODELS_EMPTY: &str = "Список моделей пуст";
pub(crate) const MODELS_LOCAL: &str = "установлена в Hoshira";
pub(crate) const MODELS_SYSTEM: &str = "системная";
pub(crate) const MODELS_TITLE: &str = "Языковые модели";
pub(crate) const MODELS_TRANSLATION: &str = "Перевод";

pub(crate) const NAOMI: &str = "Наоми";
pub(crate) const NAOMI_DEFAULT_USER: &str = "Вы";
pub(crate) const NAOMI_INVALID_SETTINGS: &str = "Проверьте настройки общения с Наоми";

pub(crate) const NGATE_CLIENT_ERROR: &str = "Проверьте состояние графического клиента NGate";
pub(crate) const NGATE_CONNECT_REQUESTED: &str = "NGate · запрос на подключение принят";
pub(crate) const NGATE_CONNECTED: &str = "подключён";
pub(crate) const NGATE_DISCONNECT_REQUESTED: &str = "NGate · запрос на отключение принят";
pub(crate) const NGATE_INSTALLED: &str = "Клиент установлен";
pub(crate) const NGATE_OPEN_REQUESTED: &str = "NGate · запрошено окно клиента";
pub(crate) const NGATE_RUNNING: &str = "Клиент запущен";
pub(crate) const NGATE_UNKNOWN: &str = "неизвестно";
pub(crate) const NGATE_WAITING: &str = "ожидание клиента";

pub(crate) const NIGHT_LIGHT_COMPOSITOR_TIMEOUT: &str = "Композитор не ответил вовремя";
pub(crate) const NIGHT_LIGHT_EFFECT_CONFLICT: &str = "В Umbriel уже выбран другой экранный эффект";
pub(crate) const NIGHT_LIGHT_GAMMA_BUSY: &str =
    "Монитор не поддерживает управление гаммой или его уже использует другая программа";
pub(crate) const NIGHT_LIGHT_GAMMA_FAILED: &str = "Не удалось изменить гамму через Wayland";
pub(crate) const NIGHT_LIGHT_GAMMA_UNAVAILABLE: &str =
    "Композитор не предоставляет управление гаммой (wlr-gamma-control)";
pub(crate) const NIGHT_LIGHT_GRAYSCALE_UNSUPPORTED: &str =
    "Для оттенков серого нужен Umbriel или Biri с поддержкой аппаратного фильтра CTM";
pub(crate) const NIGHT_LIGHT_SHADER_PATH_UTF8: &str = "Для шейдера нужен путь в UTF-8";
pub(crate) const NIGHT_LIGHT_UMBRIEL_FAILED: &str = "Umbriel не применил ночной свет";
pub(crate) const NIGHT_LIGHT_WAYLAND_READ_FAILED: &str = "Не удалось прочитать события Wayland";

pub(crate) const NIRI_UNAVAILABLE: &str = "Запрос Niri недоступен в Umbriel";

pub(crate) const NO: &str = "нет";
pub(crate) const NOTICES_ARCHIVE_INACCESSIBLE: &str = "Недоступен закрытый каталог уведомлений";
pub(crate) const NOTICES_ARCHIVE_TOO_LARGE: &str = "Архив уведомлений превышает допустимый размер";
pub(crate) const NOTICES_INVALID_FILE: &str = "Некорректный файл уведомлений";
pub(crate) const NOTICES_LOCAL_TIME_FAILED: &str = "Не удалось вычислить местное время";
pub(crate) const NOTICES_UNAVAILABLE: &str = "Уведомление больше недоступно";
pub(crate) const NO_DATA: &str = "нет данных";
pub(crate) const NO_OUTPUTS: &str = "Нет подключённых мониторов";

pub(crate) const NOTIFICATIONS_EMPTY: &str = "Уведомлений нет";
pub(crate) const NOTIFICATIONS_NEW: &str = "новое";
pub(crate) const NOTIFICATIONS_READ: &str = "прочитано";

pub(crate) const OPACITY: &str = "Непрозрачность";

pub(crate) const OPTION_ALL_OUTPUTS: &str = "все экраны";
pub(crate) const OPTION_CALENDAR: &str = "календарь";
pub(crate) const OPTION_CAPSULES: &str = "капсулы";
pub(crate) const OPTION_CIRCLE: &str = "круг";
pub(crate) const OPTION_CLOCK: &str = "часы";
pub(crate) const OPTION_CUSTOM: &str = "задано";
pub(crate) const OPTION_DARK: &str = "тёмная";
pub(crate) const OPTION_DEFAULT: &str = "по умолчанию";
pub(crate) const OPTION_FOCUSED: &str = "по фокусу";
pub(crate) const OPTION_GAME_OUTPUT: &str = "экран игры";
pub(crate) const OPTION_GRAYSCALE: &str = "оттенки серого";
pub(crate) const OPTION_HIDDEN: &str = "скрыт";
pub(crate) const OPTION_LIGHT: &str = "светлая";
pub(crate) const OPTION_MANUAL: &str = "вручную";
pub(crate) const OPTION_NOTE: &str = "заметка";
pub(crate) const OPTION_OFF: &str = "выключено";
pub(crate) const OPTION_QUIET_OFF: &str = "выключена";
pub(crate) const OPTION_SCHEDULE: &str = "по расписанию";
pub(crate) const OPTION_SOLID: &str = "сплошная";
pub(crate) const OPTION_SQUARE: &str = "квадрат";
pub(crate) const OPTION_STARTUP_OUTPUT: &str = "активный при запуске";
pub(crate) const OPTION_SYSTEM: &str = "системный";
pub(crate) const OPTION_SYSTEM_ACCENT: &str = "системный акцент";
pub(crate) const OPTION_VISUALIZER: &str = "визуализатор";
pub(crate) const OPTION_WALLPAPER: &str = "по обоям";
pub(crate) const OPTION_WARM: &str = "тёплый";
pub(crate) const OPTION_WEATHER: &str = "погода";

pub(crate) const OUTFIT_CARGO: &str = "Карго";
pub(crate) const OUTFIT_IRIS: &str = "Ирис";
pub(crate) const OUTFIT_TANK: &str = "Майка";
pub(crate) const OUTFIT_TOP: &str = "Топ";

pub(crate) const OUTPUT_ACTIVITY_CLEARED: &str = "Статистика активности очищена";
pub(crate) const OUTPUT_ASSISTANT_REQUESTED: &str = "Команда передана консоли OpenCode";
pub(crate) const OUTPUT_CLIPBOARD_EMPTY: &str = "В буфере нет изображения";
pub(crate) const OUTPUT_CORE_STOPPED: &str = "Ядро Hoshira остановлено";
pub(crate) const OUTPUT_DISCONNECTED: &str = "Соединение с ядром закрыто. Проверьте hoshira doctor";
pub(crate) const OUTPUT_INVALID_JSON: &str =
    "Введите корректное значение JSON. Например, hoshira config set show_seconds true";
pub(crate) const OUTPUT_INVALID_VALUE: &str = "Проверьте тип и допустимый диапазон значения.";
pub(crate) const OUTPUT_JSON_ONLY: &str = "Ответ доступен через hoshira --json";
pub(crate) const OUTPUT_LOCK_REQUESTED: &str = "Запрошена блокировка сеанса";
pub(crate) const OUTPUT_NO_DATA: &str = "\nПока нет данных";
pub(crate) const OUTPUT_SETTINGS_REQUESTED: &str = "Запрошено окно настроек Hoshira";
pub(crate) const OUTPUT_UNAVAILABLE: &str =
    "Проверьте доступность службы через hoshira diagnostics";
pub(crate) const OUTPUT_UNKNOWN_SETTING: &str =
    "Неизвестный ключ настройки. Проверьте список через hoshira --json config get";

pub(crate) const PERFORMANCE_EMPTY: &str = "Замеров пока нет";
pub(crate) const PERFORMANCE_GPU: &str = "Видеокарта";
pub(crate) const PERFORMANCE_MEMORY: &str = "Память";
pub(crate) const PERFORMANCE_MIB: &str = "МиБ";
pub(crate) const PERFORMANCE_NO_PROCESSES: &str = "Нет данных о процессах";
pub(crate) const PERFORMANCE_PROCESSOR: &str = "Процессор";
pub(crate) const PERFORMANCE_TITLE: &str = "Нагрузка системы";
pub(crate) const PERFORMANCE_TOP_CPU: &str = "Процессы по нагрузке на CPU";
pub(crate) const PERFORMANCE_TOP_RAM: &str = "Процессы по расходу памяти";
pub(crate) const PERFORMANCE_VIDEO_MEMORY: &str = "Видеопамять";

pub(crate) const PREFERENCES_GALLERY_DENIED: &str = "Нет доступа к папке галереи";
pub(crate) const PREFERENCES_WALLPAPER_DENIED: &str = "Нет доступа к папке обоев";

pub(crate) const PRESET_ACTION: &str = "действие";
pub(crate) const PRESET_AMBIGUOUS_KDL: &str =
    "Ожидается однозначный блок KDL в структуре config.kdl и cfg/*.kdl. Изменения не внесены.";
pub(crate) const PRESET_ANY_OUTPUT: &str = "любой экран";
pub(crate) const PRESET_APPLICATION: &str = "приложение";
pub(crate) const PRESET_AUTOSTART: &str = "Автозапуск";
pub(crate) const PRESET_BUSY: &str = "Другая запись Niri ещё не закончена.";
pub(crate) const PRESET_COLLECT_RULES: &str =
    "Соберите пользовательские правила окон в cfg/window-rules.kdl.";
pub(crate) const PRESET_CONFIG_DENIED: &str =
    "Нет доступа к настройкам Niri. Проверьте права на чтение.";
pub(crate) const PRESET_CONFIG_MISSING: &str =
    "Не найден файл настроек Niri. Проверьте конфигурацию и нажмите «Обновить».";
pub(crate) const PRESET_DUPLICATE_WORKSPACE: &str = "Имя рабочего стола уже занято.";
pub(crate) const PRESET_EMPTY: &str = "\n  Записей нет";
pub(crate) const PRESET_FILE_CHANGED: &str =
    "Файл изменился. Обновите страницу и повторите изменение.";
pub(crate) const PRESET_INPUT: &str = "Устройства ввода";
pub(crate) const PRESET_INVALID_PARAMETERS: &str =
    "Проверьте параметры, формат и допустимые значения.";
pub(crate) const PRESET_INVALID_XKB: &str =
    "Не найдена раскладка XKB. Укажите коды без пробелов, например us,ru.";
pub(crate) const PRESET_LAYOUT: &str = "Расположение окон";
pub(crate) const PRESET_MIGRATE_RULES: &str = "Перенос правил окон";
pub(crate) const PRESET_MISSING_ACTION: &str = "Выберите хотя бы одно действие правила.";
pub(crate) const PRESET_MODIFIER: &str = "Модификатор";
pub(crate) const PRESET_ON: &str = "вкл.";
pub(crate) const PRESET_READ_ONLY: &str = "только чтение";
pub(crate) const PRESET_SAVED: &str = " · сохранено";
pub(crate) const PRESET_SCRIPT: &str = "сценарий";
pub(crate) const PRESET_SHORTCUT_CONFLICT: &str = "Это сочетание клавиш уже используется.";
pub(crate) const PRESET_SWITCHER_CONFLICT: &str = "Сочетание занято переключателем окон Hoshira.";
pub(crate) const PRESET_UNCHANGED: &str = " · без изменений";
pub(crate) const PRESET_WORKSPACE_ASSIGNED: &str =
    "Сначала снимите старое назначение стола в разделе «Автозапуск».";
pub(crate) const PRESET_WORKSPACE_MISSING: &str =
    "Рабочий стол не найден. Обновите список рабочих столов.";
pub(crate) const PRESET_WORKSPACES: &str = "Рабочие столы";

pub(crate) const PROFILES_BUSY: &str = "Профили мониторов уже открыты для записи";
pub(crate) const PROFILES_DUPLICATE_NAME: &str = "Имя уже занято. Выберите другое название.";
pub(crate) const PROFILES_INVALID_FORMAT: &str = "Неизвестный формат профилей экранов";
pub(crate) const PROFILES_INVALID_NAME: &str = "Введите название до 48 символов";
pub(crate) const PROFILES_LIMIT: &str = "Доступно до 32 профилей экранов";
pub(crate) const PROFILES_PROFILE_DELETED: &str = "Профиль уже удалён. Обновите список.";

pub(crate) const PROGRESS_ACCEPTED: &str = "Прогресс принят";
pub(crate) const PROGRESS_ALREADY_REMOVED: &str = "Операция уже отсутствует";
pub(crate) const PROGRESS_DONE: &str = "Готово";
pub(crate) const PROGRESS_EMPTY: &str = "Нет операций от скриптов";
pub(crate) const PROGRESS_EXPECTED_PERCENT: &str = "Укажите целое число от 0 до 100 или busy";
pub(crate) const PROGRESS_FINISHED: &str = "Операция завершена";
pub(crate) const PROGRESS_INVALID_ID: &str =
    "ID операции должен содержать от 1 до 64 символов A–Z, a–z, 0–9, . _ : -";
pub(crate) const PROGRESS_INVALID_TEXT: &str = "Нужны однострочные поля без управляющих символов. Заголовок от 1 до 120 знаков, описание до 240";
pub(crate) const PROGRESS_LIMIT: &str = "В острове уже 16 операций от скриптов";
pub(crate) const PROGRESS_NOT_FOUND: &str =
    "Операция не найдена. Создайте её через hoshira progress set";
pub(crate) const PROGRESS_PERCENT_RANGE: &str = "Укажите процент от 0 до 100";
pub(crate) const PROGRESS_REMOVED: &str = "Операция убрана";
pub(crate) const PROGRESS_RUNNING: &str = "в работе";
pub(crate) const PROGRESS_USAGE: &str = "Проверьте аргументы hoshira progress в hoshira help";
pub(crate) const RAWLINE_INVALID_KEY: &str = "Проверьте формат ключа Rawline";

pub(crate) const REBUILD_COMMIT_CHANGED: &str = "Исходный коммит сменился во время сборки";
pub(crate) const REBUILD_COMMIT_MISSING: &str = "Не найден коммит Hoshira";
pub(crate) const REBUILD_EXECUTABLE: &str = "Исполняемый файл";
pub(crate) const REBUILD_INSTALLATION_CHANGED: &str = "Установка изменилась во время сборки";
pub(crate) const REBUILD_MIGRATED: &str = "Состояние перенесено";
pub(crate) const REBUILD_MIGRATION_REQUIRED: &str =
    "Сначала выполните миграцию через tools/install-session";
pub(crate) const REBUILD_PID: &str = "PID ядра";
pub(crate) const REBUILD_UNVERIFIED_RELEASE: &str = "Не подтверждён коммит выпуска";

pub(crate) const RELEASE_BUILD_MISMATCH: &str = "Ядро и интерфейс относятся к разным сборкам";
pub(crate) const RELEASE_CORE_RUNNING: &str = "Запущено другое ядро Hoshira";
pub(crate) const RELEASE_CORE_TIMEOUT: &str = "Ядро не подтвердило подключение к рабочему столу";
pub(crate) const RELEASE_DAMAGED: &str = "Нарушена целостность выпуска Hoshira";
pub(crate) const RELEASE_INCOMPATIBLE_QT: &str = "Версии Qt и Quickshell несовместимы";
pub(crate) const RELEASE_INSTALLER_REQUIRED: &str = "Нужна сборка из tools/install-session";
pub(crate) const RELEASE_INVALID_PATH: &str = "Некорректный путь сеанса";
pub(crate) const RELEASE_IPC_UNAVAILABLE: &str = "Нет ответа IPC текущего композитора";
pub(crate) const RELEASE_MISSING_API: &str = "Не удалось определить API интерфейса";
pub(crate) const RELEASE_SESSION_MISSING: &str = "Сеанс Niri, Biri или Umbriel не обнаружен";
pub(crate) const RELEASE_SESSION_RUNNING: &str = "Уже работает другой сеанс или выпуск Hoshira";
pub(crate) const RELEASE_UI_TIMEOUT: &str = "Интерфейс не подтвердил подключение к новому ядру";
pub(crate) const RELEASE_UNKNOWN_CHECK: &str = "Неизвестная проверка выпуска";
pub(crate) const RELEASE_UPDATE_UI_REQUIRED: &str = "Обновите интерфейс Hoshira";
pub(crate) const RELEASE_WAYLAND_MISSING: &str = "Нет сокета Wayland";

pub(crate) const RULE_CLIP: &str = "Обрезка";
pub(crate) const RULE_CONDITIONS: &str = "Условий";
pub(crate) const RULE_EXCEPTIONS: &str = "Исключений";
pub(crate) const RULE_FLOATING: &str = "Плавающее";
pub(crate) const RULE_FULLSCREEN: &str = "Полный экран";
pub(crate) const RULE_MAXIMIZED: &str = "Развёрнуто";
pub(crate) const RULE_MONITOR: &str = "Монитор";
pub(crate) const RULE_NO_ID_FILTER: &str = "без фильтра ID";
pub(crate) const RULE_RADIUS: &str = "Радиус";
pub(crate) const RULE_WORKSPACE: &str = "Стол";

pub(crate) const RUNTIME_DIR_UNSET: &str = "Не задан XDG_RUNTIME_DIR";

pub(crate) const SERVICE_ACTIVATING: &str = "запускается";
pub(crate) const SERVICE_ACTIVE: &str = "работает";
pub(crate) const SERVICE_AUTOSTART_DISABLED: &str = " · автозапуск выключен";
pub(crate) const SERVICE_AUTOSTART_ENABLED: &str = " · автозапуск включён";
pub(crate) const SERVICE_BLOCKED: &str = " · заблокирована";
pub(crate) const SERVICE_POINTER: &str = "Служба указателя";
pub(crate) const SERVICE_RENDERER: &str = "Наоми 3D";
pub(crate) const SERVICE_CORE: &str = "Ядро Hoshira";
pub(crate) const SERVICE_CORE_CONNECTION: &str = "Связь с ядром";
pub(crate) const SERVICE_DEACTIVATING: &str = "останавливается";
pub(crate) const SERVICE_FAILED: &str = "сбой";
pub(crate) const SERVICE_INACTIVE: &str = "остановлена";
pub(crate) const SERVICE_MISSING: &str = "не установлена";
pub(crate) const SERVICE_MUSIC: &str = "Яндекс Музыка";
pub(crate) const SERVICE_NONE: &str = "Службы не найдены";
pub(crate) const SERVICE_REBUILT: &str = "Ядро и интерфейс обновлены";
pub(crate) const SERVICE_RELOADED: &str = "Интерфейс перезагружен";
pub(crate) const SERVICE_RELOADING: &str = "перезагружается";
pub(crate) const SERVICE_RESTARTED: &str = "Перезапуск выполнен";
pub(crate) const SERVICE_STARTED: &str = "Запуск выполнен";
pub(crate) const SERVICE_STOPPED: &str = "Остановка выполнена";
pub(crate) const SERVICE_SYSTEMD_UNAVAILABLE: &str = "Пользовательский systemd недоступен";
pub(crate) const SERVICE_TITLE: &str = "Службы Hoshira";
pub(crate) const SERVICE_UI: &str = "Интерфейс Hoshira";

pub(crate) const SETTING_ACCENT: &str = "Акцент";
pub(crate) const SETTING_ACTIVITY_TRACKING: &str = "Статистика активности";
pub(crate) const SETTING_AI_CHATGPT: &str = "Лимиты ChatGPT";
pub(crate) const SETTING_AI_OPENROUTER: &str = "Расходы OpenRouter";
pub(crate) const SETTING_AI_USAGE_ENABLED: &str = "Лимиты ИИ";
pub(crate) const SETTING_AI_USAGE_MINUTES: &str = "Обновление лимитов ИИ, мин";
pub(crate) const SETTING_AI_USAGE_PERCENT: &str = "Остаток ChatGPT в панели";
pub(crate) const SETTING_ANGLE: &str = "Наклон";
pub(crate) const SETTING_ATTACHMENT_LIMIT_MB: &str = "Размер вложения";
pub(crate) const SETTING_AUTO_ACCENT: &str = "Акцент из обоев";
pub(crate) const SETTING_AUTO_TINT: &str = "Стекло из обоев";
pub(crate) const SETTING_AUTO_WIDTH: &str = "Автоширина окон";
pub(crate) const SETTING_BANNER: &str = "Баннер";
pub(crate) const SETTING_BANNER_SECONDS: &str = "Показ баннера";
pub(crate) const SETTING_BOTTOM_CENTER: &str = "Снизу по центру";
pub(crate) const SETTING_BOTTOM_LEFT: &str = "Снизу слева";
pub(crate) const SETTING_BOTTOM_RIGHT: &str = "Снизу справа";
pub(crate) const SETTING_CALENDAR: &str = "Календарь";
pub(crate) const SETTING_CLIPBOARD: &str = "Буфер обмена";
pub(crate) const SETTING_CLIPBOARD_HISTORY: &str = "История буфера";
pub(crate) const SETTING_CLIPS: &str = "Заколки";
pub(crate) const SETTING_CLOCK_12H: &str = "12-часовой формат";
pub(crate) const SETTING_COMPACT_PLAYER: &str = "Уменьшать плеер";
pub(crate) const SETTING_CRISP: &str = "Чёткие пиксели";
pub(crate) const SETTING_CURRENT_WORKSPACE_ONLY: &str = "Только текущий стол";
pub(crate) const SETTING_CURSOR: &str = "Курсор";
pub(crate) const SETTING_CURSOR_MOTION_BLUR: &str = "Шлейф курсора";
pub(crate) const SETTING_CURSOR_SIZE: &str = "Размер курсора";
pub(crate) const SETTING_CYCLE_SECONDS: &str = "Смена карточек";
pub(crate) const SETTING_DARK_START: &str = "Тёмная тема с";
pub(crate) const SETTING_DATE_FORMAT: &str = "Формат даты";
pub(crate) const SETTING_DO_NOT_DISTURB: &str = "Не беспокоить";
pub(crate) const SETTING_EARS: &str = "Ушки";
pub(crate) const SETTING_ENABLED: &str = "Включать автоматически";
pub(crate) const SETTING_FONTS: &str = "Шрифты";
pub(crate) const SETTING_FORMAT: &str = "Формат видео";
pub(crate) const SETTING_FOX_TRACKING: &str = "Лиса следит за мышью";
pub(crate) const SETTING_FPS: &str = "Частота кадров";
pub(crate) const SETTING_FRAME: &str = "Рамка окон";
pub(crate) const SETTING_FULL_WIDTH: &str = "На всю ширину";
pub(crate) const SETTING_GALLERY_FOLDER: &str = "Папка галереи";
pub(crate) const SETTING_GAME_APPS: &str = "Правила игр";
pub(crate) const SETTING_GAME_MODE: &str = "Игровой режим";
pub(crate) const SETTING_GAME_PAUSE_MOTION: &str = "Без анимаций";
pub(crate) const SETTING_GAME_PAUSE_NOTIFICATIONS: &str = "Без баннеров";
pub(crate) const SETTING_GAME_PAUSE_SOUND: &str = "Без звука уведомлений";
pub(crate) const SETTING_GAME_PAUSE_VISUALIZERS: &str = "Пауза визуализаторов";
pub(crate) const SETTING_GAME_SCOPE: &str = "Экраны для игр";
pub(crate) const SETTING_GRADIENT: &str = "Градиент";
pub(crate) const SETTING_HEADING: &str = "Заголовки";
pub(crate) const SETTING_HEADPHONES: &str = "Наушники";
pub(crate) const SETTING_HIDDEN: &str = "Скрытые карточки";
pub(crate) const SETTING_HIDDEN_INDICATORS: &str = "Скрытые индикаторы";
pub(crate) const SETTING_HIDDEN_TRAY: &str = "Скрыто в трее";
pub(crate) const SETTING_HOVER_MS: &str = "Задержка наведения";
pub(crate) const SETTING_ICONS: &str = "Значки";
pub(crate) const SETTING_IDLE_LOCK_MINUTES: &str = "Блокировка";
pub(crate) const SETTING_IDLE_SCREEN_MINUTES: &str = "Выключение экрана";
pub(crate) const SETTING_IDLE_SLEEP_MINUTES: &str = "Сон";
pub(crate) const SETTING_IDLE_WAVE: &str = "Волна в покое";
pub(crate) const SETTING_INDICATOR_ORDER: &str = "Порядок индикаторов";
pub(crate) const SETTING_INTEGRATIONS: &str = "Интеграции";
pub(crate) const SETTING_ISLAND: &str = "Динамический остров";
pub(crate) const SETTING_KIND: &str = "Виджет";
pub(crate) const SETTING_PANEL_MODE: &str = "Режим панелей";
pub(crate) const SETTING_LINE_LAYOUTS: &str = "Панель Line по экранам";
pub(crate) const SETTING_LINE_FAVORITES: &str = "Избранное меню «Пуск»";
pub(crate) const SETTING_LAYOUTS: &str = "Панели по экранам";
pub(crate) const SETTING_LIGHT_START: &str = "Светлая тема с";
pub(crate) const SETTING_LOCAL_CONTRAST: &str = "Контраст по фону";
pub(crate) const SETTING_LOCKED: &str = "Закреплён";
pub(crate) const SETTING_LOGO: &str = "Логотип";
pub(crate) const SETTING_LYRICS_LRCLIB: &str = "Тексты из LRCLIB";
pub(crate) const SETTING_MAGNIFIER: &str = "Лупа";
pub(crate) const SETTING_MEETING_MINUTES: &str = "До встречи";
pub(crate) const SETTING_MIC_DUCKING: &str = "Приглушение при работе микрофона";
pub(crate) const SETTING_MONO: &str = "Моноширинный";
pub(crate) const SETTING_MOTION: &str = "Длительность анимаций";
pub(crate) const SETTING_MOTION_DURATIONS: &str = "Отдельные переходы";
pub(crate) const SETTING_NAOMI_3D: &str = "Гардероб Наоми 3D";
pub(crate) const SETTING_NAOMI_BASE: &str = "Базовый образ Наоми";
pub(crate) const SETTING_NAOMI_EARS: &str = "Ушки Наоми";
pub(crate) const SETTING_NAOMI_ENABLED: &str = "Показывать Наоми";
pub(crate) const SETTING_NAOMI_HEADPHONES: &str = "Наушники Наоми";
pub(crate) const SETTING_NAOMI_HIDE_FULLSCREEN: &str = "Скрывать в полном экране";
pub(crate) const SETTING_NAOMI_OUTFIT: &str = "Комплект Наоми";
pub(crate) const SETTING_NAOMI_OUTPUT: &str = "Монитор Наоми";
pub(crate) const SETTING_NAOMI_DOCK_LEFT: &str = "Наоми в левом нижнем углу";
pub(crate) const SETTING_NAOMI_SCALE: &str = "Масштаб Наоми";
pub(crate) const SETTING_NAOMI_UPPER: &str = "Верх Наоми";
pub(crate) const SETTING_NIGHT_END: &str = "Выключение";
pub(crate) const SETTING_NIGHT_FILTER: &str = "Фильтр";
pub(crate) const SETTING_NIGHT_KELVIN: &str = "Температура";
pub(crate) const SETTING_NIGHT_MODE: &str = "Ночной свет";
pub(crate) const SETTING_NIGHT_START: &str = "Включение";
pub(crate) const SETTING_NIGHT_TRANSITION: &str = "Плавный переход";
pub(crate) const SETTING_NOTES: &str = "Заметки";
pub(crate) const SETTING_NOTICE_RULES: &str = "Правила уведомлений";
pub(crate) const SETTING_NOTICE_SOUND: &str = "Звук уведомлений";
pub(crate) const SETTING_NOTIFICATIONS: &str = "Уведомления";
pub(crate) const SETTING_NUMBERS: &str = "Цифры";
pub(crate) const SETTING_OPENCODE_ACTIVITY: &str = "Показывать работу OpenCode в острове";
pub(crate) const SETTING_OPENCODE_MODEL: &str = "Модель по умолчанию";
pub(crate) const SETTING_ORDER: &str = "Порядок карточек";
pub(crate) const SETTING_ORNAMENTS: &str = "Украшения костюма";
pub(crate) const SETTING_OSD: &str = "Экранные индикаторы";
pub(crate) const SETTING_OUTFIT: &str = "Комплект";
pub(crate) const SETTING_OVERVIEW_BLUR: &str = "Размытие в обзоре";
pub(crate) const SETTING_PANEL_STYLE: &str = "Стиль панелей";
pub(crate) const SETTING_PAUSE_SECONDS: &str = "После паузы";
pub(crate) const SETTING_PERSIST_NOTIFICATIONS: &str = "История уведомлений на диске";
pub(crate) const SETTING_PINNED_MODELS: &str = "Закреплённые модели";
pub(crate) const SETTING_PINNED_SESSIONS: &str = "Закреплённые диалоги";
pub(crate) const SETTING_PRIMARY_OUTPUT: &str = "Основной экран";
pub(crate) const SETTING_PRIVACY: &str = "Приватность при демонстрации";
pub(crate) const SETTING_PROGRESS: &str = "Прогресс";
pub(crate) const SETTING_QUIET_END: &str = "Конец тишины";
pub(crate) const SETTING_QUIET_SCHEDULE: &str = "Тишина по расписанию";
pub(crate) const SETTING_QUIET_START: &str = "Начало тишины";
pub(crate) const SETTING_QUIET_UNTIL: &str = "Временная тишина до (Unix, мс)";
pub(crate) const SETTING_RADIUS: &str = "Скругление";
pub(crate) const SETTING_RECENT_FIRST: &str = "Сначала недавние";
pub(crate) const SETTING_RECENT_MODELS: &str = "Недавние модели";
pub(crate) const SETTING_RECORDING: &str = "Запись экрана";
pub(crate) const SETTING_RETENTION_MINUTES: &str = "Хранение уведомлений";
pub(crate) const SETTING_ROTATION_FOLDER: &str = "Папка смены обоев";
pub(crate) const SETTING_ROTATION_MINUTES: &str = "Смена обоев";
pub(crate) const SETTING_SCHEDULED: &str = "По расписанию";
pub(crate) const SETTING_SHAPE: &str = "Форма";
pub(crate) const SETTING_SHELF_MIDDLE: &str = "Открывать полку средней кнопкой";
pub(crate) const SETTING_SHOT_COLOR: &str = "Цвет разметки";
pub(crate) const SETTING_SHOT_WEIGHT: &str = "Толщина линии";
pub(crate) const SETTING_SHOW_DATE: &str = "Дата";
pub(crate) const SETTING_SHOW_SECONDS: &str = "Секунды";
pub(crate) const SETTING_SHOW_WEEKDAY: &str = "День недели";
pub(crate) const SETTING_SMOOTHING: &str = "Сглаживание";
pub(crate) const SETTING_SPACING: &str = "Интервалы";
pub(crate) const SETTING_SWITCHER: &str = "Окна Alt+Tab";
pub(crate) const SETTING_SYSTEM: &str = "Системная тема";
pub(crate) const SETTING_TASK_WIDTH: &str = "Ширина приложения";
pub(crate) const SETTING_TEXT: &str = "Текст";
pub(crate) const SETTING_TEXT_SIZE: &str = "Размер текста";
pub(crate) const SETTING_THEME: &str = "Тема";
pub(crate) const SETTING_THEME_MODE: &str = "Выбор темы";
pub(crate) const SETTING_THUMBNAIL_SCALE: &str = "Размер миниатюр";
pub(crate) const SETTING_TINT: &str = "Оттенок стекла";
pub(crate) const SETTING_TOP_CENTER: &str = "Сверху по центру";
pub(crate) const SETTING_TOP_LEFT: &str = "Сверху слева";
pub(crate) const SETTING_TOP_RIGHT: &str = "Сверху справа";
pub(crate) const SETTING_TRAY_ALL: &str = "Все значки трея";
pub(crate) const SETTING_UI: &str = "Интерфейс";
pub(crate) const SETTING_UPDATE_AUR: &str = "Проверять AUR";
pub(crate) const SETTING_UPDATE_INTERVAL_HOURS: &str = "Проверка обновлений";
pub(crate) const SETTING_URL: &str = "Адрес";
pub(crate) const SETTING_USER: &str = "Пользователь";
pub(crate) const SETTING_VISUALIZER_STYLE: &str = "Стиль визуализатора";
pub(crate) const SETTING_WALLPAPERS: &str = "Обои";
pub(crate) const SETTING_WEATHER_CITY: &str = "Город";
pub(crate) const SETTING_WIDGETS: &str = "Виджеты";
pub(crate) const SETTING_WIREGUARD_UUID: &str = "Профиль WireGuard";
pub(crate) const SETTING_ZOOM: &str = "Увеличение";

pub(crate) const SETTINGS_DEFAULT_APPEARANCE: &str = "Оформление по умолчанию";
pub(crate) const SETTINGS_SAVED: &str = "Сохранено";
pub(crate) const SETTINGS_TITLE: &str = "Настройки Hoshira";
pub(crate) const SETTINGS_UNCHANGED: &str = "Без изменений";

pub(crate) const SHELF_ACCESS_DENIED: &str = "Нет доступа к файлу. Проверьте права на чтение.";
pub(crate) const SHELF_FILE_MISSING: &str =
    "Файл не найден. Возможно, его переместили или удалили.";
pub(crate) const SHELF_FRAME_FAILED: &str = "Не удалось получить кадр через FFmpeg";
pub(crate) const SHELF_REGULAR_FILE_REQUIRED: &str = "Выберите обычный локальный файл";
pub(crate) const SHELF_TEXT_LIMIT: &str = "Для текста лимит предпросмотра — 64 КиБ";
pub(crate) const SHELF_UNAVAILABLE: &str = "Файл недоступен";
pub(crate) const SHELF_UNSUPPORTED: &str = "Формат не поддерживается";

pub(crate) const SHELL_INCOMPLETE_REQUEST: &str = "Нет полной строки запроса (до 64 КиБ)";
pub(crate) const SHELL_INTERRUPTED: &str = "Процесс прерван";
pub(crate) const SHELL_INVALID_COMMAND: &str = "Проверьте команду и каталог проекта";
pub(crate) const SHELL_OUTPUT_ERROR: &str = "Ошибка чтения вывода";
pub(crate) const SHELL_OUTPUT_TRUNCATED: &str = "\n… Вывод ограничен 32 КиБ";
pub(crate) const SHELL_STOPPED: &str = "Команда остановлена";
pub(crate) const SHELL_SUCCESS: &str = "Выполнено";
pub(crate) const SHELL_TIMEOUT: &str = "Время выполнения превысило 120 с";

pub(crate) const SIZE: &str = "Размер";

pub(crate) const STARTUP_APP_UNAVAILABLE: &str =
    "Проверьте, что приложение установлено и доступно в меню.";
pub(crate) const STARTUP_DESKTOP_MISSING: &str = "Нет данных рабочего стола Umbriel";
pub(crate) const STARTUP_INVALID_ARGUMENTS: &str =
    r#"Для прямого запуска нужен список аргументов JSON, например ["kitty", "-e", "fish"]."#;
pub(crate) const STARTUP_INVALID_WORKSPACE: &str =
    "Для стартового стола укажите имя, не начинающееся с дефиса и не состоящее только из цифр.";
pub(crate) const STARTUP_MISSING_WINDOW: &str =
    "Окно запущенной программы не найдено. Другие окна не перемещены.";
pub(crate) const STARTUP_NIRI_UNAVAILABLE: &str = "Нет соединения с Niri";
pub(crate) const STARTUP_OFFLINE: &str =
    "Нет подключения к сети или недоступен nm-online. Запуск пропущен.";
pub(crate) const STARTUP_UMBRIEL_UNSUPPORTED: &str = "Размещение нового окна недоступно в Umbriel";

pub(crate) const STRENGTH: &str = "Усиление";

pub(crate) const UMBRIEL_GLASS_MISSING: &str = "Для Liquid Glass нужны системный шейдер Umbriel, размытие и поддержка клиентских областей размытия.";
pub(crate) const UMBRIEL_GLASS_RULE: &str = "Не удалось подключить правило Liquid Glass. Проверьте активный config.toml и предустановки Umbriel.";
pub(crate) const UMBRIEL_BUSY: &str = "Предыдущее изменение ещё не завершено.";
pub(crate) const UMBRIEL_CHECK_VALUES: &str = "проверьте значения и подключённые файлы";
pub(crate) const UMBRIEL_CONFIG_CHANGED: &str =
    "Конфигурация изменилась. Обновите страницу перед сохранением.";
pub(crate) const UMBRIEL_CONNECTION_FAILED: &str = "Не удалось подключиться к Umbriel";
pub(crate) const UMBRIEL_CURSOR_EFFECT_BUSY: &str = "Эффект курсора Umbriel занят или изменён";
pub(crate) const UMBRIEL_FILE_COUNT_LIMIT: &str = "Слишком много подключённых файлов Umbriel.";
pub(crate) const UMBRIEL_INCLUDE_ERROR: &str = "Ошибка в пути include.";
pub(crate) const UMBRIEL_INCOMPLETE_RESPONSE: &str = "Неполный или слишком большой ответ Umbriel";
pub(crate) const UMBRIEL_INVALID_CONFIG: &str =
    "Ошибка формата TOML. Проверьте конфигурацию Umbriel.";
pub(crate) const UMBRIEL_INVALID_FILE: &str = "Ожидается обычный файл TOML до 2 МБ.";
pub(crate) const UMBRIEL_INVALID_INCLUDE: &str = "Неверный путь include.";
pub(crate) const UMBRIEL_INVALID_KEY_PATH: &str = "Неверный путь настройки.";
pub(crate) const UMBRIEL_INVALID_PATCH: &str = "Нужен массив изменений JSON.";
pub(crate) const UMBRIEL_INVALID_TOML: &str = "Неверный формат TOML";
pub(crate) const UMBRIEL_MAGNIFIER_FAILED: &str = "Umbriel не применил лупу";
pub(crate) const UMBRIEL_MAGNIFIER_PATH_UTF8: &str = "Для лупы нужен путь в UTF-8";
pub(crate) const UMBRIEL_MISSING_DIRECTORY: &str = "Не найден каталог настроек Umbriel.";
pub(crate) const UMBRIEL_MISSING_RESULT: &str = "Umbriel не вернул результат проверки.";
pub(crate) const UMBRIEL_NEXT_LAYOUT_ONLY: &str = "Доступен только переход к следующей раскладке";
pub(crate) const UMBRIEL_OVERSIZED_FILE: &str = "Слишком большой файл настроек.";
pub(crate) const UMBRIEL_PATCH_SIZE: &str = "Неверный объём изменений.";
pub(crate) const UMBRIEL_SESSION_REQUIRED: &str = "Откройте настройки в сеансе Umbriel.";
pub(crate) const UMBRIEL_SYMLINK: &str =
    "Файл config.toml — символическая ссылка. Сохранение отключено.";
pub(crate) const UMBRIEL_TARGET_MISSING: &str = "Цель отсутствует или изменилась";
pub(crate) const UMBRIEL_TOTAL_SIZE_LIMIT: &str = "Общий размер настроек Umbriel больше 16 МБ.";
pub(crate) const UMBRIEL_UNCONFIRMED: &str = "Нет подтверждения Umbriel";
pub(crate) const UMBRIEL_UNKNOWN_LAYOUT: &str = "Неизвестная раскладка";
pub(crate) const UMBRIEL_UNSUPPORTED_VALUE: &str = "Значение не представимо в TOML.";
pub(crate) const UMBRIEL_VALIDATION_FAILED: &str = "Не удалось запустить проверку Umbriel.";

pub(crate) const UPDATES_AHEAD: &str = "локальная ветка впереди";
pub(crate) const UPDATES_AVAILABLE: &str = "есть обновления";
pub(crate) const UPDATES_BUSY: &str = "Уже идёт проверка обновлений";
pub(crate) const UPDATES_CHECKUPDATES_REQUIRED: &str = "checkupdates из pacman-contrib";
pub(crate) const UPDATES_COMMITS: &str = "  Коммиты";
pub(crate) const UPDATES_CURRENT: &str = "актуально";
pub(crate) const UPDATES_DIVERGED: &str = "ветки разошлись";
pub(crate) const UPDATES_FAILED: &str = "ошибка проверки";
pub(crate) const UPDATES_FOREIGN_PACKAGES_FAILED: &str =
    "Не удалось прочитать список сторонних пакетов";
pub(crate) const UPDATES_INVALID_CACHE: &str =
    "Нужен отдельный каталог кэша pacman без пробелов и ссылок";
pub(crate) const UPDATES_INVALID_INTERVAL: &str =
    "Допустимые интервалы проверки в часах: 0, 6, 12, 24";
pub(crate) const UPDATES_MIRROR_TIMEOUT: &str = "Истекло время ожидания зеркал pacman";
pub(crate) const UPDATES_MISMATCH: &str = "версии различаются";
pub(crate) const UPDATES_MISSING_CACHE: &str = "Нет каталога кэша";
pub(crate) const UPDATES_MISSING_HEAD: &str = "Не удалось прочитать HEAD локальной копии Hoshira";
pub(crate) const UPDATES_PRIVATE_SOURCE: &str =
    "Источник недоступен или закрыт для публичного доступа";
pub(crate) const UPDATES_RATE_LIMIT: &str =
    "Достигнут лимит запросов или доступ запрещён. Повторите через час.";
pub(crate) const UPDATES_REPOSITORY_CHECK_FAILED: &str =
    "Не удалось проверить репозитории. Проверьте зеркала и fakeroot.";
pub(crate) const UPDATES_REPOSITORY_MISSING: &str =
    "Не найден связанный с установкой Hoshira репозиторий";
pub(crate) const UPDATES_REQUEST_FAILED: &str = "Сервер не выполнил запрос";
pub(crate) const UPDATES_SERVER_UNAVAILABLE: &str = "Не удалось связаться с сервером обновлений";
pub(crate) const UPDATES_STALE: &str = " · устаревшие данные";
pub(crate) const UPDATES_UNEXPECTED_RESPONSE: &str = "Неожиданный ответ источника обновлений";

pub(crate) const UPGRADE_AUR_UPDATED: &str = "Системные пакеты и AUR обновлены";
pub(crate) const UPGRADE_CANCELLED: &str = "Подтверждение прав отменено.";
pub(crate) const UPGRADE_CHECKING: &str = "Проверяю main…";
pub(crate) const UPGRADE_COMMIT: &str = "Коммит";
pub(crate) const UPGRADE_CONFIRM_AUR: &str = "Подтвердите сборку AUR без просмотра PKGBUILD.";
pub(crate) const UPGRADE_CURRENT: &str = "Hoshira уже обновлена до последней версии";
pub(crate) const UPGRADE_DIRTY_TREE: &str =
    "Нужна чистая ветка main. Сохраните изменения и повторите.";
pub(crate) const UPGRADE_DIVERGED: &str =
    "Локальные коммиты сохранены. Согласуйте историю main вручную.";
pub(crate) const UPGRADE_FAILED: &str = "Обновление прервано или завершилось ошибкой.";
pub(crate) const UPGRADE_HELPER_MISSING: &str = "Не найден paru или yay.";
pub(crate) const UPGRADE_INCOMPLETE: &str =
    "Обновление не завершено. Повторите проверку и при необходимости обновите пакеты вручную.";
pub(crate) const UPGRADE_INSTALLATION_CHANGED: &str = "Установка изменилась во время сборки.";
pub(crate) const UPGRADE_INVALID_ORIGIN: &str =
    "Автообновление доступно только для официального origin Hoshira.";
pub(crate) const UPGRADE_PACKAGES_UPDATED: &str = "Системные пакеты обновлены";
pub(crate) const UPGRADE_POLKIT_FAILED: &str = "Не удалось получить права. Проверьте агент polkit.";
pub(crate) const UPGRADE_SCRIPT_REQUIRED: &str =
    "Для отображения прогресса нужен script из util-linux.";
pub(crate) const UPGRADE_TERMINAL_REQUIRED: &str =
    "Запустите обновление в интерактивном терминале.";
pub(crate) const UPGRADE_UNKNOWN_TARGET: &str = "Неизвестная цель обновления";
pub(crate) const UPGRADE_UPDATED: &str = "Hoshira обновлена";

pub(crate) const USAGE_BALANCE: &str = "Баланс аккаунта";
pub(crate) const USAGE_BALANCE_FORBIDDEN: &str = "Ключ без доступа к балансу";
pub(crate) const USAGE_BALANCE_UNAVAILABLE: &str = "Баланс временно недоступен";
pub(crate) const USAGE_CHATGPT_LIMITS_UNAVAILABLE: &str = "ChatGPT не вернул лимиты";
pub(crate) const USAGE_CHATGPT_LOGIN: &str = "Войдите в ChatGPT";
pub(crate) const USAGE_CHATGPT_NOT_FOUND: &str = "ChatGPT не найден";
pub(crate) const USAGE_CHATGPT_TIMEOUT: &str = "Нет ответа ChatGPT";
pub(crate) const USAGE_CHATGPT_UNAUTHORIZED: &str = "Проверьте вход в ChatGPT и доступ к лимитам";
pub(crate) const USAGE_CURL_UNAVAILABLE: &str = "Не удалось запустить curl";
pub(crate) const USAGE_DAILY: &str = "Сегодня";
pub(crate) const USAGE_INVALID_OPENROUTER_KEY: &str = "Проверьте ключ OpenRouter";
pub(crate) const USAGE_LIMIT: &str = "Лимит";
pub(crate) const USAGE_MONTHLY: &str = "За месяц";
pub(crate) const USAGE_OPENROUTER_KEY: &str = "OpenRouter · ключ";
pub(crate) const USAGE_OPENROUTER_KEY_REQUIRED: &str = "Укажите ключ OpenRouter";
pub(crate) const USAGE_OPENROUTER_RETRY_LATER: &str = "OpenRouter просит повторить запрос позже";
pub(crate) const USAGE_OPENROUTER_UNREACHABLE: &str = "Не удалось связаться с OpenRouter";
pub(crate) const USAGE_PRIMARY: &str = "Основной";
pub(crate) const USAGE_REMAINING: &str = "Осталось";
pub(crate) const USAGE_SECONDARY: &str = "Дополнительный";
pub(crate) const USAGE_UNEXPECTED_RESPONSE: &str = "Неожиданный ответ сервиса";
pub(crate) const USAGE_WEEK: &str = "Неделя";
pub(crate) const USAGE_WEEKLY: &str = "За неделю";

pub(crate) const WALLPAPER_ABSOLUTE_PATH_REQUIRED: &str = "Укажите абсолютный путь к папке";
pub(crate) const WALLPAPER_NO_IMAGES: &str = "Изображений не найдено";
pub(crate) const WALLPAPER_TRUNCATED: &str = "\nДостигнут предел поиска · показана часть каталога";
pub(crate) const WALLPAPER_UNAVAILABLE: &str = "недоступно";

pub(crate) const WAYLAND_INVALID_MESSAGE: &str = "Некорректное сообщение Wayland";
pub(crate) const WAYLAND_SESSION_MISSING: &str = "Нет сеанса Wayland";

pub(crate) const WIDTH: &str = "Ширина";

pub(crate) const YES: &str = "да";

// Rust checks placeholders and argument types at each format! / write! call.
// A macro keeps these strings literal without a runtime formatter.
macro_rules! template {
    (assistant_acp_launch_failed) => { "Не удалось запустить opencode acp: {e}" };
    (assistant_change_count) => { "Изменений: {count}" };
    (assistant_exit_code) => { "Код выхода: {code}" };
    (capture_frame_format_changed) => { "Изменился размер или формат кадра Umbriel ({fmt:#x})" };
    (capture_missing_tool) => { "Не найден {name}. Установите FFmpeg." };
    (capture_recording_failed) => { "Ошибка записи. Проверьте PipeWire, GStreamer (pipewiresrc, {video}, {}{sound}) и место на диске." };
    (capture_recovery_path) => { " Файл для восстановления — {}" };
    (capture_requested) => { "Запрошен снимок {}" };
    (capture_size_mib) => { "{:.2} МиБ" };
    (cli_output_failed) => { "Ошибка вывода Hoshira — {e}" };
    (context_attachment_size) => { "{extension} · {} КиБ" };
    (core_close_magnifier_failed) => { "Hoshira: не удалось закрыть лупу — {}" };
    (core_reset_night_light_failed) => { "Hoshira: не удалось снять ночной свет — {}" };
    (desktop_focus_app) => { "Переход к окну · {app}" };
    (desktop_focus_window) => { "Фокус · окно ID {id}" };
    (desktop_focus_workspace) => { "Фокус · рабочий стол ID {id}" };
    (desktop_launch_app) => { "Запуск приложения · {app}" };
    (desktop_launch_forgotten) => { "Приложение удалено из истории · {app}" };
    (desktop_magnifier_enabled) => { "Лупа включена · {} % · {} px" };
    (desktop_profile_deleted) => { "Профиль мониторов удалён · {name}" };
    (desktop_profile_saved) => { "Профиль мониторов сохранён · {name}" };
    (desktop_text_preview) => { "Предпросмотр текста · символов {}" };
    (desktop_window_count) => { "\n\nОкна · {}" };
    (desktop_window_workspace) => { "{} · стол ID {}{focused}" };
    (desktop_workspace_count) => { "\n\nРабочие столы · {}" };
    (diagnostics_build) => { "{} · сборка {} · {}" };
    (diagnostics_core_status) => { "{} · PID {} · подключений {}" };
    (displays_already_configured) => { "{name} уже настроен вручную в cfg/layout.kdl" };
    (displays_disabled) => { "{model} · выключен" };
    (displays_invalid_layout) => { "Недопустимый режим или положение {name}" };
    (displays_mode) => { "{model} · {}×{} · {hz} Гц" };
    (displays_position) => { "позиция ({}, {}) · масштаб ×{}" };
    (displays_transform) => { " · поворот {}" };
    (displays_unknown_transform) => { "Неизвестный поворот {raw}" };
    (effects_milliseconds) => { "{} мс" };
    (effects_spring) => { "жёсткость {}" };
    (help_quick_start) => { "\n\n{heading}Быстрый старт{reset}" };
    (help_sections) => { "\n{heading}Разделы{reset}" };
    (help_title) => { "{heading}Hoshira Shell{reset}  ·  {} команд" };
    (integration_invalid_file) => { "Нужен обычный файл до 8 МиБ: {}" };
    (integration_manual_changes) => { "Файл изменён вручную: {}. Восстановите согласованную версию перед повтором." };
    (integration_symlink) => { "Символическая ссылка: {}" };
    (integrations_plan) => { "План изменений · {}" };
    (launcher_application_count) => { "История запусков · приложений {}" };
    (launcher_launch_count) => { "запусков {}" };
    (models_engine_size) => { "При первой установке перевода движок займёт ещё {:.1} МиБ" };
    (models_installed) => { "Модель {id} установлена" };
    (models_removed) => { "Модель {id} удалена из Hoshira" };
    (models_summary) => { "{} · {:.1} МиБ · {status}" };
    (notifications_summary) => { "Уведомления · всего {} · непрочитанных {unread}" };
    (output_clipboard_image) => { "Изображение из буфера · {name}" };
    (output_context_count) => { "Контекст проекта · найдено {}" };
    (output_error) => { "Ошибка [{code}]" };
    (output_umbriel_settings) => { "Настройки Umbriel · {}\nВерсия файлов · {}" };
    (performance_memory_usage) => { "{:.2} из {:.2} ГиБ · {:.1} %" };
    (performance_peak) => { "пик {peak:.1} %" };
    (performance_samples) => { "Нагрузка системы · замеров {}" };
    (preset_rejected) => { "Niri отклонил изменения. {}" };
    (preset_workspace_in_use) => { "Стол «{}» отсутствует или ещё используется. Проверьте раздел «{}»." };
    (rule_numbered) => { "Правило {index}" };
    (shelf_preview_limit) => { "Лимит предпросмотра — {limit} МиБ" };
    (shell_exit_code) => { "Код завершения {code}" };
    (shell_launch_failed) => { "Ошибка запуска команды: {e}" };
    (umbriel_expected_section) => { "Поле «{key}» не является разделом." };
    (umbriel_rejected) => { "Umbriel отклонил настройки. {}" };
    (unit_every_hours) => { "каждые {n} ч" };
    (unit_fps) => { "{n} кадров/с" };
    (unit_kelvin) => { "{n} К" };
    (unit_megabytes) => { "{n} МБ" };
    (unit_milliseconds) => { "{n} мс" };
    (unit_minutes) => { "{n} мин" };
    (unit_seconds) => { "{n} с" };
    (updates_packages) => { " · пакетов {}" };
    (updates_revisions) => { "локально {:.10} · main {:.10}" };
    (updates_tool_failed) => { "Не удалось запустить {tool}" };
    (upgrade_building) => { "Собираю ядро и интерфейс из {next}…" };
    (upgrade_git_failed) => { "Git не выполнил {}. Проверьте доступ и историю main." };
    (upgrade_rebuild_failed) => { "Исходники обновлены до {next}. {}. После исправления выполните hoshira rebuild." };
    (usage_hours) => { "{} ч" };
    (usage_remaining_percent) => { "\n  {period} · осталось {left}%" };
    (usage_reset_duration) => { " · сброс через {} ч {} мин" };
    (wallpaper_count) => { "Обои · {}" };
    (wallpaper_thumbnails) => { "Миниатюры · готово {count} из {}" };
}
pub(crate) use template;
