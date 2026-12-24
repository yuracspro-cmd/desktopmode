# Application packages (.dmapp)

Русская версия ниже / Russian version below.

## English

DesktopMode loads applications from packages with the `.dmapp` extension. A package is a regular bundle directory:

```
Hello.dmapp/
    Info.plist
    HelloApp          executable (dylib), name from CFBundleExecutable
    icon.png          optional, square, shown in the dock and Launchpad
```

Search locations (the first one wins on duplicate ids):

1. `/var/mobile/Library/DesktopMode/Apps/` (Store installs here)
2. `/var/mobile/DesktopMode/Apps/` (old location, still read)
3. `/Library/DesktopMode/Apps/`

The list is rescanned at startup and when "Reload assets" is pressed in Settings.

### Info.plist keys

| Key | Required | Meaning |
|---|---|---|
| `DMAppId` | yes | Unique id (lowercase letters, digits). Falls back to `CFBundleIdentifier` |
| `DMAppName` | no | Name shown in the window title, dock and Launchpad |
| `NSPrincipalClass` | yes | A `UIView` subclass implementing `initWithFrame:` |
| `CFBundleExecutable` | yes | Name of the binary inside the package |
| `DMDefaultWidth`, `DMDefaultHeight` | no | Initial size of the window content (default 640 x 400) |
| `DMInDock` | no | `true` to show the app in the dock (it always appears in Launchpad) |
| `DMAppVersion` | no | Version shown in the Store and used for update checks (falls back to `CFBundleVersion`) |
| `DMAppSummary`, `DMAppAuthor` | no | One-line description and author for the Store |
| `DMRequires` | no | Minimum DesktopMode version, for example `0.7.0` |

### The content view

The principal class is created once per window and resized with the window (set `autoresizingMask`). Optional methods:

- `dm_clickAtPoint:(CGPoint)p count:(NSInteger)count` (protocol `DMPointerTarget`): called on a cursor click; the point is in the view's own coordinates
- `dm_wantsKeyInput` (same protocol): return `YES` after a click if the view wants keyboard input (it should then implement `UIKeyInput`)
- `dm_appWillClose`: the window is about to close

Regular `UIButton`, `UISwitch`, `UISegmentedControl`, `UITextField` and `UITextView` work (the host turns a click into their normal events); gesture recognizers do not. See [DEVELOPING.md](DEVELOPING.md) for the full guide.

### Building

See `apps/HelloApp` for a complete Theos example (`make package`). The package is loaded into SpringBoard, so only install packages you trust.

## Русский

DesktopMode загружает приложения из пакетов с расширением `.dmapp`. Пакет это обычный каталог-бандл:

```
Hello.dmapp/
    Info.plist
    HelloApp          исполняемый файл (dylib), имя из CFBundleExecutable
    icon.png          необязательно, квадратная картинка для дока и Launchpad
```

Где ищутся пакеты (при совпадении id побеждает первый):

1. `/var/mobile/Library/DesktopMode/Apps/` (Store installs here)
2. `/var/mobile/DesktopMode/Apps/` (old location, still read)
3. `/Library/DesktopMode/Apps/`

Список перечитывается при запуске и по кнопке перезагрузки ресурсов в Settings.

### Ключи Info.plist

| Ключ | Обязателен | Значение |
|---|---|---|
| `DMAppId` | да | Уникальный идентификатор (строчные буквы и цифры). Если нет, берётся `CFBundleIdentifier` |
| `DMAppName` | нет | Название в заголовке окна, доке и Launchpad |
| `NSPrincipalClass` | да | Подкласс `UIView` с методом `initWithFrame:` |
| `CFBundleExecutable` | да | Имя исполняемого файла внутри пакета |
| `DMDefaultWidth`, `DMDefaultHeight` | нет | Начальный размер содержимого окна (по умолчанию 640 x 400) |
| `DMInDock` | нет | `true`, чтобы показывать приложение в доке (в Launchpad оно есть всегда) |
| `DMAppVersion` | нет | Версия для Store и проверки обновлений (если нет, берётся `CFBundleVersion`) |
| `DMAppSummary`, `DMAppAuthor` | нет | Краткое описание и автор для Store |
| `DMRequires` | нет | Минимальная версия DesktopMode, например `0.7.0` |

### Вью содержимого

Главный класс создаётся по одному на окно и меняет размер вместе с окном (задайте `autoresizingMask`). Необязательные методы:

- `dm_clickAtPoint:(CGPoint)p count:(NSInteger)count` (протокол `DMPointerTarget`): вызывается при клике курсора, точка в координатах самого вью
- `dm_wantsKeyInput` (тот же протокол): верните `YES` после клика, если вью хочет ввод с клавиатуры (тогда оно должно реализовать `UIKeyInput`)
- `dm_appWillClose`: окно сейчас закроется

Обычные `UIButton`, `UISwitch`, `UISegmentedControl`, `UITextField` и `UITextView` работают (хост превращает клик в их обычные события), распознаватели жестов нет. Полное руководство в [DEVELOPING.md](DEVELOPING.md).

### Сборка

Полный пример на Theos лежит в `apps/HelloApp` (`make package`). Пакет загружается в SpringBoard, поэтому ставьте только пакеты, которым доверяете.
