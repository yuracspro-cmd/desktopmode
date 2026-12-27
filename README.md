# DesktopMode

![Latest release](https://img.shields.io/github/v/release/yuracspro-cmd/desktopmode)

A desktop mode for jailbroken iPhones and iPads on legacy iOS. It shows a desktop with windows, a dock and a menu bar on an external display (AirPlay or a Lightning to HDMI cable), and the phone works as a touchpad and keyboard. On iPad the desktop can also run on the device's own screen.

Русская версия ниже / [Russian version below](#desktopmode-русский)

> The project is developed with the help of AI assistants and tested on real devices. Expect rough edges and please report them in [Issues](https://github.com/yuracspro-cmd/desktopmode/issues). Known problems and plans are tracked there too.

## Compatibility

| Device | iOS | Status |
|---|---|---|
| iPhone 5 | 10.x | Main development device, tested over AirPlay |
| iPad mini (1st generation) | 8.x | Target device |

A jailbreak and a 32-bit (`armv7`) device are required. Other devices have not been tested.

## Features

- Desktop with draggable windows that resize from any edge or corner (the cursor shows it), snapping to halves and quarters with a preview, one-click or automatic tiling so windows share the screen instead of overlapping (Settings, Display, Window layout), a dock, Launchpad and context menus, including Cut, Copy, Paste and Select All in text fields
- Phone as a touchpad and an on-screen keyboard (EN, RU); Bluetooth keyboards work too
- Built-in apps: Files, Notes, Browser, Settings
- Store with installable `.dmapp` apps; you can [write your own](docs/DEVELOPING.md)
- Light and dark theme

## Installation

**Via Cydia:** Sources, Edit, Add, then `https://yuracspro-cmd.github.io/desktopmode/`, and install DesktopMode.

**Manually:** download the `.deb` from [Releases](https://github.com/yuracspro-cmd/desktopmode/releases) and install it:

```
scp ai.local.desktopmode_*.deb root@<device IP>:/var/root/
ssh root@<device IP> "dpkg -i /var/root/ai.local.desktopmode_*.deb && killall -9 SpringBoard"
```

## Usage

1. Connect an external display. The desktop appears automatically.
2. Tap the handle on the left edge of the phone screen to open the touchpad.
3. On iPad the handle also offers "Second screen": the desktop on the iPad itself.

Settings are stored in `/var/mobile/Library/DesktopMode/` (outside the package, so updates keep them). Your own wallpaper and icons go there too: `wallpaper.jpg` and `icons/NAME.png`. The log is `/var/mobile/DesktopMode.log`.

## Documentation

- [Building and releasing](docs/BUILDING.md)
- [Writing apps](docs/DEVELOPING.md) (for people and AI assistants), [package format](docs/APPS.md), [Store catalog](docs/STORE.md)

The tweak modifies SpringBoard and is intended only for jailbroken devices. Use it at your own risk.

---

# DesktopMode (русский)

![Последний релиз](https://img.shields.io/github/v/release/yuracspro-cmd/desktopmode)

[English version above](#desktopmode)

Десктопный режим для iPhone и iPad с джейлбрейком на старых версиях iOS. Показывает рабочий стол с окнами, доком и строкой меню на внешнем экране (AirPlay или кабель Lightning → HDMI), а телефон работает как тачпад и клавиатура. На iPad рабочий стол можно запустить и на экране самого устройства.

> Проект разрабатывается с помощью ИИ-ассистентов и проверяется на реальных устройствах. Возможны шероховатости, о них можно сообщать в [Issues](https://github.com/yuracspro-cmd/desktopmode/issues). Известные проблемы и планы тоже ведутся там.

## Совместимость

| Устройство | iOS | Статус |
|---|---|---|
| iPhone 5 | 10.x | Основное устройство разработки, проверено через AirPlay |
| iPad mini (1-го поколения) | 8.x | Целевое устройство |

Нужен джейлбрейк и 32-битное устройство (`armv7`). Другие устройства не проверялись.

## Возможности

- Рабочий стол с окнами: перемещение, изменение размера за любой край и угол (курсор подсказывает), прилипание к половинам и четвертям экрана с подсказкой, раскладка окон одним кликом или автоматически, чтобы они делили экран, а не перекрывались (Settings, Display, Window layout), док, Launchpad, контекстные меню, в том числе Cut, Copy, Paste и Select All в полях ввода
- Телефон как тачпад и экранная клавиатура (EN, RU); Bluetooth-клавиатуры тоже работают
- Встроенные приложения: Files, Notes, Browser, Settings
- Store с устанавливаемыми приложениями `.dmapp`; можно [написать своё](docs/DEVELOPING.md)
- Светлая и тёмная тема

## Установка

**Через Cydia:** Sources, Edit, Add, адрес `https://yuracspro-cmd.github.io/desktopmode/`, затем установить DesktopMode.

**Вручную:** скачайте `.deb` из [Releases](https://github.com/yuracspro-cmd/desktopmode/releases) и установите:

```
scp ai.local.desktopmode_*.deb root@<IP устройства>:/var/root/
ssh root@<IP устройства> "dpkg -i /var/root/ai.local.desktopmode_*.deb && killall -9 SpringBoard"
```

## Использование

1. Подключите внешний экран. Рабочий стол появится сам.
2. Коснитесь ручки у левого края экрана телефона, откроется тачпад.
3. На iPad ручка предлагает ещё «Second screen»: рабочий стол на самом iPad.

Настройки лежат в `/var/mobile/Library/DesktopMode/` (вне пакета, поэтому обновления их сохраняют). Туда же можно положить свои обои и значки: `wallpaper.jpg` и `icons/ИМЯ.png`. Журнал: `/var/mobile/DesktopMode.log`.

## Документация

- [Сборка и выпуск версий](docs/BUILDING.md)
- [Как писать приложения](docs/DEVELOPING.md) (для людей и ИИ-ассистентов), [формат пакета](docs/APPS.md), [каталог Store](docs/STORE.md)

Твик изменяет работу SpringBoard и предназначен только для устройств с джейлбрейком. Используйте на свой страх и риск.
