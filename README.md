# DesktopMode

A desktop mode for jailbroken devices running legacy versions of iOS.

[Русская версия ниже / Russian version below](#desktopmode-русский)

DesktopMode renders a desktop with windows, a dock and a menu bar on an external display (AirPlay or a Lightning to HDMI cable). The phone itself acts as a touchpad and keyboard. On iPad the desktop can also be opened on the device's own screen in landscape orientation.

This is an experimental personal project. It is not affiliated with Apple or Samsung. The name and the idea are inspired by existing desktop modes on mobile devices, but the code is written from scratch.

- Package identifier: `ai.local.desktopmode`
- Current version: 0.7.0
- Dependencies: `mobilesubstrate`

## Compatibility

| Device | iOS | Status |
|---|---|---|
| iPhone 5 | 10.x | Main development device, tested over AirPlay |
| iPad mini (1st generation) | 8.x | Target device, testing in progress |

A jailbreak and a 32-bit architecture (`armv7`) are required. Other devices and iOS versions have not been tested and are not guaranteed to work.

Output over a Lightning to HDMI cable has not been verified in practice yet because the adapter has not arrived. AirPlay is currently the only verified way to get an image on an external display.

## Features

- Desktop on an external display: wallpaper, menu bar, a dock with icon magnification under the cursor, Launchpad
- Windows with a title bar and close, minimize and zoom buttons
- Resize a window by any edge or corner, move it by the title bar, double-click the title bar to zoom
- Window snapping: drag a window to the left or right screen edge to fill half of the screen, or to the top edge to zoom it
- Context menu on two-finger tap: on the desktop (Launchpad, Settings), on a window (Close, Minimize, Zoom) and on a dock icon (Open, Close)
- Battery level (with a charging indicator) in the menu bar
- Built-in apps: Files, Notes, Browser, Settings
- Store: a built-in app that installs, updates and removes `.dmapp` packages from a catalog on the project site; see [docs/STORE.md](docs/STORE.md)
- Application packages (`.dmapp`): third-party apps are loaded from `/Library/DesktopMode/Apps` and `/var/mobile/DesktopMode/Apps`, shown in the dock and Launchpad; see [docs/APPS.md](docs/APPS.md) and the example in `apps/HelloApp`
- Control from the phone: an on-screen touchpad (move, click, scroll) and an on-screen keyboard with EN, RU and numeric layouts
- Bluetooth keyboard support
- "Second screen" mode on iPad: the desktop on the device's own screen, always in landscape, with direct touch control; windows can be moved between screens from the Window menu
- The external display goes dark automatically when the device is locked
- Three performance modes (Power saving, Balanced, Performance), configurable in Settings

## Installation

### Via Cydia

1. Cydia, then Sources, Edit, Add
2. Repository URL: `https://yuracspro-cmd.github.io/desktopmode/`
3. Find the DesktopMode package and install it. SpringBoard restarts after installation.

### Manually

Download the `.deb` file from [Releases](../../releases) and install it on the device, for example over SSH:

```
scp ai.local.desktopmode_*.deb root@<device IP>:/var/root/
ssh root@<device IP> "dpkg -i /var/root/ai.local.desktopmode_*.deb && killall -9 SpringBoard"
```

## Usage

1. Connect an external display (AirPlay or cable). The desktop appears automatically.
2. Tap the narrow handle on the left edge of the phone screen to open the touchpad. The Exit and Keyboard buttons are at the top, and the keyboard slides up from the bottom.
3. On iPad the handle offers two options: Touchpad and Second screen.
4. When the device is locked, the external display goes dark. The desktop returns about a second after unlocking.

A two-finger tap on the touchpad acts as a secondary click and opens a context menu.

## Settings and files

- Settings are stored in `/var/mobile/DesktopMode/settings.plist`
- Custom wallpapers and icons can be placed in `/var/mobile/DesktopMode/`. They take priority over the default files shipped in the package (`/Library/DesktopMode/`). See `layout/Library/DesktopMode/README.txt` for the list of supported files
- Log file: `/var/mobile/DesktopMode.log`
- The installed DesktopMode version is shown in Settings, About
- Store catalog address: the `storeURL` key in `settings.plist` (optional)

## Known limitations

- Windows of real iOS apps are not supported: only built-in apps and `.dmapp` packages run inside windows
- Bluetooth mice are not supported. Native mouse support only appeared in iOS 13, and the third-party tweak BTC Mouse & Trackpad is paid and cannot be integrated without additional work
- The project has been tested on a limited set of devices. If SpringBoard enters Safe Mode after installation, remove the package over SSH (`dpkg -r ai.local.desktopmode`) and send the log file

## Roadmap

- Bluetooth mouse through a "pointer source" layer in the desktop
- Terminal and more apps for the Store; native desktop apps instead of hosting real iOS apps
- Automatic desktop launch on the iPad screen in landscape layout (as on a Smart Cover stand)
- Verification of Lightning to HDMI output

## Building

Requires [Theos](https://theos.dev), the iOS 10.3 SDK and the `armv7` target (`TARGET = iphone:clang:10.3:8.0`).

```
git clone https://github.com/yuracspro-cmd/desktopmode.git
cd desktopmode
make package
```

The result appears in the `packages/` directory.

Building 32-bit binaries requires a toolchain that supports the classic linker `ld-classic`. Recent Xcode versions (27 and later) do not include it; see the [Theos documentation](https://theos.dev/docs/32-bit-deployment) for details.

### Automated builds

When a tag of the form `vX.Y.Z` is pushed, GitHub Actions builds the package, attaches it to a release and updates the Cydia repository on GitHub Pages:

```
git tag v0.5.3 && git push --tags
```

Increase the version in the `control` file before releasing, otherwise Cydia will not offer the update.

## Project structure

| File | Purpose |
|---|---|
| `Tweak.xm` | SpringBoard entry point, desktop window creation, lock-screen handling |
| `DMDesktopView.*` | Desktop: menu bar, dock, windows, cursor, click handling |
| `DMWindowView.*` | Window: title bar, buttons, resize zones |
| `DMTouchpad.*` | Phone-side control: handle, touchpad, on-screen keyboard, "Second screen" mode |
| `DMApps.*` | Built-in apps: Files, Notes, Browser, Settings |
| `DMAppRegistry.*` | Application catalog: built-in apps and `.dmapp` package loader |
| `DMStore.*` | Store app: catalog download, install, update and removal of packages |
| `apps/`, `docs/`, `tools/` | Example package, documentation, release and catalog scripts |
| `DMIcons.*`, `DMUtil.*`, `DMSettings.*`, `DMLog.*` | Icons, helpers, settings, logging |

## Disclaimer

The tweak modifies SpringBoard and is intended only for jailbroken devices. You use it at your own risk. The author is not responsible for any consequences, including data loss or unstable device behavior.

---

# DesktopMode (русский)

[English version above](#desktopmode)

Десктопный режим для устройств на старых версиях iOS с джейлбрейком.

DesktopMode выводит рабочий стол с окнами, доком и меню на внешний экран (AirPlay или кабель Lightning → HDMI). Сам телефон при этом работает как тачпад и клавиатура. На iPad рабочий стол можно открыть и на экране самого устройства, в горизонтальной ориентации.

Проект экспериментальный и развивается как личный проект. Он не связан с Apple и Samsung. Название и идея режима вдохновлены существующими десктопными режимами мобильных устройств, но код написан с нуля.

- Идентификатор пакета: `ai.local.desktopmode`
- Текущая версия: 0.7.0
- Зависимости: `mobilesubstrate`

## Совместимость

| Устройство | iOS | Статус |
|---|---|---|
| iPhone 5 | 10.x | Основное устройство разработки, проверено через AirPlay |
| iPad mini (1-го поколения) | 8.x | Целевое устройство, проверка продолжается |

Требуется джейлбрейк и 32-битная архитектура (`armv7`). Работа на других устройствах и версиях iOS не проверялась и не гарантируется.

Подключение через кабель Lightning → HDMI пока не проверено на практике: адаптер ещё не получен. Проверенный способ вывода изображения сейчас только AirPlay.

## Возможности

- Рабочий стол на внешнем экране: обои, строка меню, док с увеличением значков под курсором, Launchpad
- Окна с заголовком и кнопками закрытия, сворачивания и разворачивания
- Изменение размера окна за любой край и угол, перемещение за заголовок, двойной клик по заголовку разворачивает окно
- Прилипание окон: перетащите окно к левому или правому краю экрана, чтобы оно заняло половину экрана, или к верхнему краю, чтобы развернуть его
- Контекстное меню по касанию двумя пальцами: на рабочем столе (Launchpad, Settings), на окне (Close, Minimize, Zoom) и на значке в доке (Open, Close)
- Уровень заряда батареи (с признаком зарядки) в строке меню
- Встроенные приложения: Files, Notes, Browser, Settings
- Store: встроенное приложение, которое ставит, обновляет и удаляет пакеты `.dmapp` из каталога на сайте проекта; см. [docs/STORE.md](docs/STORE.md)
- Пакеты приложений (`.dmapp`): сторонние приложения загружаются из `/Library/DesktopMode/Apps` и `/var/mobile/DesktopMode/Apps`, появляются в доке и Launchpad; см. [docs/APPS.md](docs/APPS.md) и пример в `apps/HelloApp`
- Управление с телефона: экранный тачпад (движение, клик, прокрутка) и экранная клавиатура с раскладками EN, RU и цифрами
- Поддержка Bluetooth-клавиатуры
- Режим «Second screen» на iPad: рабочий стол на экране самого устройства, всегда в горизонтальной ориентации, с управлением касанием; окна можно переносить между экранами через меню Window
- Автоматическое затемнение внешнего экрана при блокировке устройства
- Три режима производительности (Power saving, Balanced, Performance), настраиваются в Settings

## Установка

### Через Cydia

1. Cydia → Sources → Edit → Add
2. Адрес репозитория: `https://yuracspro-cmd.github.io/desktopmode/`
3. Найдите пакет DesktopMode и установите его. После установки SpringBoard перезапустится.

### Вручную

Скачайте файл `.deb` из раздела [Releases](../../releases) и установите его на устройстве, например, по SSH:

```
scp ai.local.desktopmode_*.deb root@<IP устройства>:/var/root/
ssh root@<IP устройства> "dpkg -i /var/root/ai.local.desktopmode_*.deb && killall -9 SpringBoard"
```

## Использование

1. Подключите внешний экран (AirPlay или кабель). Рабочий стол появится сам.
2. Коснитесь узкой ручки у левого края экрана телефона. Откроется тачпад. Сверху находятся кнопки Exit и Keyboard, клавиатура выдвигается снизу.
3. На iPad ручка предлагает два пункта: Touchpad и Second screen.
4. Если устройство заблокировать, внешний экран гаснет. После разблокировки рабочий стол возвращается примерно через секунду.

Касание двумя пальцами по тачпаду работает как правая кнопка и открывает контекстное меню.

## Настройки и файлы

- Параметры хранятся в `/var/mobile/DesktopMode/settings.plist`
- Свои обои и значки можно положить в `/var/mobile/DesktopMode/`. Они имеют приоритет над стандартными файлами из пакета (`/Library/DesktopMode/`). Список поддерживаемых файлов см. в `layout/Library/DesktopMode/README.txt`
- Журнал работы: `/var/mobile/DesktopMode.log`
- Установленная версия DesktopMode показана в Settings, About
- Адрес каталога Store: ключ `storeURL` в `settings.plist` (необязательно)

## Известные ограничения

- Окна настоящих приложений iOS не поддерживаются: в окнах работают только встроенные приложения и пакеты `.dmapp`
- Bluetooth-мышь не поддерживается. Системная поддержка мышей появилась только в iOS 13, а сторонний твик BTC Mouse & Trackpad платный и не подходит для интеграции без доработок
- Проект проверен на ограниченном наборе устройств. Если после установки SpringBoard уходит в безопасный режим, удалите пакет через SSH (`dpkg -r ai.local.desktopmode`) и пришлите журнал

## Планы

- Bluetooth-мышь через слой «источник указателя» в рабочем столе
- Терминал и новые приложения для Store; свои приложения для рабочего стола вместо запуска настоящих iOS-приложений
- Автоматический запуск рабочего стола на экране iPad в горизонтальной раскладке (как на подставке Smart Cover)
- Проверка вывода через кабель Lightning → HDMI

## Сборка

Требуется [Theos](https://theos.dev), iOS SDK 10.3, цель `armv7` (`TARGET = iphone:clang:10.3:8.0`).

```
git clone https://github.com/yuracspro-cmd/desktopmode.git
cd desktopmode
make package
```

Результат появится в каталоге `packages/`.

Для сборки 32-битных бинарников нужен тулчейн, поддерживающий классический компоновщик `ld-classic`. Новые версии Xcode (27 и выше) его не содержат, подробности в [документации Theos](https://theos.dev/docs/32-bit-deployment).

### Автоматическая сборка

При создании тега вида `vX.Y.Z` GitHub Actions собирает пакет, прикладывает его к релизу и обновляет репозиторий для Cydia на GitHub Pages:

```
git tag v0.5.3 && git push --tags
```

Перед выпуском новой версии увеличьте номер в файле `control`, иначе Cydia не предложит обновление.

## Структура проекта

| Файл | Назначение |
|---|---|
| `Tweak.xm` | Подключение к SpringBoard, создание окна рабочего стола, реакция на блокировку экрана |
| `DMDesktopView.*` | Рабочий стол: меню, док, окна, курсор, обработка кликов |
| `DMWindowView.*` | Окно: заголовок, кнопки, зоны изменения размера |
| `DMTouchpad.*` | Управление с телефона: ручка, тачпад, экранная клавиатура, режим «Second screen» |
| `DMApps.*` | Встроенные приложения Files, Notes, Browser, Settings |
| `DMAppRegistry.*` | Каталог приложений: встроенные и загрузчик пакетов `.dmapp` |
| `DMStore.*` | Приложение Store: загрузка каталога, установка, обновление и удаление пакетов |
| `apps/`, `docs/`, `tools/` | Пример пакета, документация, скрипты выпуска и каталога |
| `DMIcons.*`, `DMUtil.*`, `DMSettings.*`, `DMLog.*` | Значки, вспомогательные функции, настройки, журнал |

## Отказ от ответственности

Твик изменяет работу SpringBoard и устанавливается только на устройства с джейлбрейком. Вы используете его на свой страх и риск. Автор не несёт ответственности за возможные последствия, включая потерю данных и нестабильную работу устройства.
