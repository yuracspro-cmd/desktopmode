# Writing apps for DesktopMode

Русская версия ниже / Russian version below.

## English

This guide is written for people and for AI assistants. Everything an app author needs is here; the full package reference is in [APPS.md](APPS.md), the Store catalog in [STORE.md](STORE.md).

### 1. What an app is

An app is a **`UIView` subclass** shipped in a `.dmapp` bundle (a dylib plus `Info.plist`). DesktopMode creates one instance per window, puts it inside a window on the external display and resizes it with the window. There is no view controller, no `UIApplication` delegate and no sandbox: the code runs **inside the SpringBoard process** as user `mobile`. Consequences:

- A crash in your app restarts SpringBoard. Keep the main thread free and never block it on network or disk.
- The instance is created when the window opens and released when it closes. Keep persistent data on disk (see section 6), not in memory.
- Several windows of the same app can be open at once, so do not keep global singletons for window state.

### 2. Quick start

1. Copy `apps/HelloApp` to `apps/MyApp` and rename: `HelloApp.m`, the `BUNDLE_NAME` and `HelloApp_*` variables in `Makefile`, `CFBundleExecutable`, `NSPrincipalClass` and `DMAppId` in `Resources/Info.plist`, and the package name in `control`.
2. Edit the view class. The class name must equal `NSPrincipalClass`.
3. Build: `cd apps/MyApp && make package`. You need Theos and the iOS 10.3 SDK (target `armv7`, minimum iOS 8).
4. Install: `scp packages/*.deb root@<device>:/var/root/ && ssh root@<device> "dpkg -i /var/root/*.deb && killall -9 SpringBoard"`. The app appears in Launchpad (and in the dock if `DMInDock` is true). A quicker loop: copy the built `MyApp.dmapp` folder to `/var/mobile/Library/DesktopMode/Apps/` and press Reload in Settings, no respring needed for new apps.

### 3. Info.plist keys

| Key | Required | Meaning |
|---|---|---|
| `DMAppId` | yes | Unique id: lowercase letters, digits, `.`, `_`, `-` |
| `DMAppName` | yes | Name in the window title, dock, Launchpad, Store |
| `NSPrincipalClass` | yes | Your `UIView` subclass |
| `CFBundleExecutable` | yes | Binary name inside the bundle |
| `DMDefaultWidth`, `DMDefaultHeight` | no | Initial content size (default 640 x 400) |
| `DMInDock` | no | Show in the dock |
| `DMAppVersion` | no | Version for update checks (falls back to `CFBundleVersion`) |
| `DMAppSummary`, `DMAppAuthor` | no | Store texts |
| `DMAppCategory` | no | Store category, for example `Utilities` |
| `DMFeatured` | no | Show as the big card on the Store "Discover" page |
| `DMRequires` | no | Minimum DesktopMode version |

Optional `icon.png` (square) in the bundle root is the icon.

### 4. Input model

The external display has no touch screen. The host converts the **cursor** (touchpad on the phone, later a mouse) into events:

- **Click.** The host finds the deepest view under the cursor and walks up the superview chain. The first view that implements `dm_clickAtPoint:(CGPoint)p count:(NSInteger)count` receives the click (point in that view's coordinates, `count` is 1 for a click and 2 for a double click). If none does:
  - `UITextField` and `UITextView` get keyboard focus;
  - `UIButton`, `UISwitch`, `UISegmentedControl` and other `UIControl`s receive their normal actions (`UIControlEventTouchUpInside`, value changes), so regular target-action code works.
- **Keyboard.** Text fields get typed text from the on-screen keyboard or a Bluetooth keyboard. A custom view can receive text too: adopt `UIKeyInput` and implement `- (BOOL)dm_wantsKeyInput` returning `YES` after a click. If you also implement `- (void)pressEnter`, the Return key calls it.
- **Scrolling.** Two-finger scrolling moves the deepest `UIScrollView` (`UITableView` included) under the cursor.
- **Secondary click** (two-finger tap) over a text field opens the host's text menu (Cut, Copy, Paste, Select All). Apps cannot add their own menu items yet.
- **Not available:** gesture recognizers, hover, multi-touch.

Declare the protocols you need by writing the methods; there is nothing to import.

### 5. Look and feel

- Light and dark theme: call `DMThemeIsDark()` and observe `DMThemeDidChangeNotification`. Declare both with `__attribute__((weak_import))` and check for `NULL` (see `apps/HelloApp/HelloApp.m`) so the app still loads on hosts without them.
- Reference colors (light / dark): background 0.98 / 0.17 gray, card 1.0 / 0.24, text 0.10 / 0.95, secondary text 0.45 / 0.62, accent `#0A73FA` in both.
- The window title bar and buttons are drawn by the host. Your view gets the area below the title bar.
- Fonts: system font, sizes 11 to 17 for text, 20+ for titles.

### 6. Files

- Store app data in `/var/mobile/Library/DesktopMode/Data/<your DMAppId>/`. It is outside the package, so tweak and app updates do not erase it. Create the folder yourself.
- Never write inside your `.dmapp` bundle: the Store replaces it on update.
- Read the host version with `[NSString stringWithContentsOfFile:@"/var/lib/dpkg/status" ...]` or use `DMRequires`.

### 7. Constraints of the platform

- Objective-C, ARC, `armv7`, iOS 8 SDK APIs only (no Swift, no `UIAlertController` assumptions beyond iOS 8, no `UIVisualEffectView` reliance on weak devices).
- The target devices have 512 MB of RAM: avoid large images, release caches in `dm_appWillClose`.
- Optional lifecycle method: `- (void)dm_appWillClose` (window is closing).

### 8. Publishing to the Store

1. Put the project under `apps/<Name>/` in the DesktopMode repository.
2. Fill the metadata keys above.
3. Release a new DesktopMode version (`v<version>` tag). GitHub Actions builds every project under `apps/`, calculates SHA-256 sums and publishes the catalog; users press Refresh in the Store.

To update an app, raise `DMAppVersion`. The Store shows "Update" when the catalog version is higher than the installed one.

### 9. Debugging

- `NSLog` goes to the system log (`syslog` on the device).
- If a package fails to load, its window shows the error text. Check `/var/mobile/DesktopMode.log` too.
- If SpringBoard crashes in a loop after installing an app, delete `/var/mobile/Library/DesktopMode/Apps/<id>.dmapp` over SSH.

### 10. Notes for AI assistants

When asked to write a DesktopMode app, follow these rules:

1. Output a complete Theos project (`Makefile`, `control`, `Resources/Info.plist`, one `.m` file) modeled on `apps/HelloApp`, not a standalone iOS app.
2. The principal class is a `UIView` subclass created with `initWithFrame:`; set `autoresizingMask` to flexible width and height and lay subviews out in `layoutSubviews`.
3. Use only iOS 8 APIs, ARC, Objective-C, `armv7`. No storyboards, no view controllers, no `UIApplication` calls.
4. Do not use gesture recognizers. Use `UIButton` actions, `dm_clickAtPoint:count:` or `UIScrollView`.
5. Support both themes via `DMThemeIsDark` and `DMThemeDidChangeNotification` (weak import).
6. Keep persistent data in `/var/mobile/Library/DesktopMode/Data/<id>/`.
7. Say plainly that the code was not compiled or run, and ask the user for the compiler output or the log.

Minimal skeleton:

```objc
#import <UIKit/UIKit.h>

@interface MyAppView : UIView
@end

@implementation MyAppView
- (instancetype)initWithFrame:(CGRect)f {
    if ((self = [super initWithFrame:f])) {
        self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        self.backgroundColor = [UIColor colorWithWhite:0.98 alpha:1];
    }
    return self;
}
- (void)dm_clickAtPoint:(CGPoint)p count:(NSInteger)count { /* handle a click */ }
- (void)dm_appWillClose { /* save state */ }
@end
```

## Русский

Руководство для людей и для ИИ-ассистентов. Здесь всё, что нужно автору приложения; полный справочник по пакету в [APPS.md](APPS.md), каталог Store в [STORE.md](STORE.md).

### 1. Что такое приложение

Приложение это **подкласс `UIView`** в пакете `.dmapp` (dylib и `Info.plist`). DesktopMode создаёт по одному экземпляру на окно, помещает его в окно на внешнем экране и меняет его размер вместе с окном. Нет контроллера вью, делегата `UIApplication` и песочницы: код выполняется **внутри процесса SpringBoard** от имени `mobile`. Из этого следует:

- Сбой вашего приложения перезапускает SpringBoard. Не блокируйте главный поток сетью и диском.
- Экземпляр создаётся при открытии окна и освобождается при закрытии. Постоянные данные храните на диске (раздел 6).
- Окон одного приложения может быть несколько, поэтому состояние окна не держите в глобальных объектах.

### 2. Быстрый старт

1. Скопируйте `apps/HelloApp` в `apps/MyApp` и переименуйте: `HelloApp.m`, `BUNDLE_NAME` и переменные `HelloApp_*` в `Makefile`, `CFBundleExecutable`, `NSPrincipalClass` и `DMAppId` в `Resources/Info.plist`, имя пакета в `control`.
2. Правьте класс вью. Его имя должно совпадать с `NSPrincipalClass`.
3. Сборка: `cd apps/MyApp && make package`. Нужны Theos и iOS SDK 10.3 (цель `armv7`, минимум iOS 8).
4. Установка: `scp packages/*.deb root@<устройство>:/var/root/ && ssh root@<устройство> "dpkg -i /var/root/*.deb && killall -9 SpringBoard"`. Приложение появится в Launchpad (и в доке при `DMInDock`). Быстрее: скопируйте собранную папку `MyApp.dmapp` в `/var/mobile/Library/DesktopMode/Apps/` и нажмите Reload в Settings, респринг для нового приложения не нужен.

### 3. Ключи Info.plist

| Ключ | Обязателен | Значение |
|---|---|---|
| `DMAppId` | да | Уникальный id: строчные буквы, цифры, `.`, `_`, `-` |
| `DMAppName` | да | Название в заголовке окна, доке, Launchpad, Store |
| `NSPrincipalClass` | да | Ваш подкласс `UIView` |
| `CFBundleExecutable` | да | Имя бинарного файла в пакете |
| `DMDefaultWidth`, `DMDefaultHeight` | нет | Начальный размер содержимого (640 x 400 по умолчанию) |
| `DMInDock` | нет | Показывать в доке |
| `DMAppVersion` | нет | Версия для проверки обновлений (иначе `CFBundleVersion`) |
| `DMAppSummary`, `DMAppAuthor` | нет | Тексты для Store |
| `DMAppCategory` | нет | Категория в Store, например `Utilities` |
| `DMFeatured` | нет | Показать большой карточкой на странице Discover |
| `DMRequires` | нет | Минимальная версия DesktopMode |

Необязательный `icon.png` (квадрат) в корне пакета это иконка.

### 4. Ввод

На внешнем экране нет сенсора. Хост превращает **курсор** (тачпад на телефоне, позже мышь) в события:

- **Клик.** Хост находит самое глубокое вью под курсором и поднимается по цепочке `superview`. Первое вью с методом `dm_clickAtPoint:(CGPoint)p count:(NSInteger)count` получает клик (точка в координатах этого вью, `count` равен 1 для клика и 2 для двойного). Если такого нет:
  - `UITextField` и `UITextView` получают фокус клавиатуры;
  - `UIButton`, `UISwitch`, `UISegmentedControl` и прочие `UIControl` получают обычные действия (`UIControlEventTouchUpInside`, смену значения), поэтому обычный код target-action работает.
- **Клавиатура.** Поля ввода получают текст с экранной или Bluetooth-клавиатуры. Свой вью тоже может принимать текст: реализуйте `UIKeyInput` и метод `- (BOOL)dm_wantsKeyInput`, возвращающий `YES` после клика. Если есть `- (void)pressEnter`, клавиша Return вызывает его.
- **Прокрутка.** Прокрутка двумя пальцами двигает самый глубокий `UIScrollView` (включая `UITableView`) под курсором.
- **Правая кнопка** (касание двумя пальцами) над полем ввода открывает меню текста хоста (Cut, Copy, Paste, Select All). Свои пункты меню приложения пока добавлять не могут.
- **Недоступно:** распознаватели жестов, наведение, мультитач.

Протоколы объявлять не нужно: достаточно написать методы.

### 5. Внешний вид

- Светлая и тёмная тема: `DMThemeIsDark()` и уведомление `DMThemeDidChangeNotification`. Объявляйте их с `__attribute__((weak_import))` и проверяйте на `NULL` (см. `apps/HelloApp/HelloApp.m`), чтобы приложение загружалось и на хосте без темы.
- Ориентиры (светлая / тёмная): фон 0.98 / 0.17, карточка 1.0 / 0.24, текст 0.10 / 0.95, второстепенный текст 0.45 / 0.62, акцент `#0A73FA` в обеих.
- Заголовок окна и кнопки рисует хост. Вашему вью достаётся область под заголовком.
- Шрифт системный: 11 до 17 для текста, от 20 для заголовков.

### 6. Файлы

- Данные приложения храните в `/var/mobile/Library/DesktopMode/Data/<ваш DMAppId>/`. Это вне пакета, поэтому обновления твика и приложения их не стирают. Папку создайте сами.
- Не пишите внутрь своего `.dmapp`: Store заменяет его при обновлении.
- Версию хоста можно прочитать из `/var/lib/dpkg/status` или задать `DMRequires`.

### 7. Ограничения платформы

- Objective-C, ARC, `armv7`, только API iOS 8 (без Swift).
- На целевых устройствах 512 МБ памяти: не держите большие изображения, освобождайте кэши в `dm_appWillClose`.
- Необязательный метод жизненного цикла: `- (void)dm_appWillClose` (окно закрывается).

### 8. Публикация в Store

1. Положите проект в `apps/<Имя>/` репозитория DesktopMode.
2. Заполните ключи метаданных.
3. Выпустите версию DesktopMode (тег `v<версия>`). GitHub Actions соберёт все проекты из `apps/`, посчитает SHA-256 и опубликует каталог; пользователи нажимают Refresh в Store.

Чтобы обновить приложение, поднимите `DMAppVersion`: Store покажет «Update», когда версия в каталоге выше установленной.

### 9. Отладка

- `NSLog` попадает в системный журнал устройства (`syslog`).
- Если пакет не загрузился, в окне будет текст ошибки. Смотрите и `/var/mobile/DesktopMode.log`.
- Если после установки SpringBoard падает по кругу, удалите по SSH `/var/mobile/Library/DesktopMode/Apps/<id>.dmapp`.

### 10. Заметки для ИИ-ассистентов

Когда просят написать приложение для DesktopMode, следуйте правилам:

1. Выдавайте полный проект Theos (`Makefile`, `control`, `Resources/Info.plist`, один `.m`) по образцу `apps/HelloApp`, а не отдельное iOS-приложение.
2. Главный класс это подкласс `UIView`, создаваемый через `initWithFrame:`; задайте `autoresizingMask` с гибкими шириной и высотой и расставляйте подвью в `layoutSubviews`.
3. Только API iOS 8, ARC, Objective-C, `armv7`. Без storyboard, контроллеров вью и вызовов `UIApplication`.
4. Не используйте распознаватели жестов. Берите действия `UIButton`, `dm_clickAtPoint:count:` или `UIScrollView`.
5. Поддерживайте обе темы через `DMThemeIsDark` и `DMThemeDidChangeNotification` (weak import).
6. Постоянные данные держите в `/var/mobile/Library/DesktopMode/Data/<id>/`.
7. Прямо говорите, что код не компилировался и не запускался, и просите у пользователя вывод компилятора или журнал.

Минимальный каркас приведён в английской части выше.
