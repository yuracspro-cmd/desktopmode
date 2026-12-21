# DesktopMode

DEX-подобный рабочий стол для jailbreak-устройств на старых iOS:
iPhone 5 (iOS 10) и iPad mini 1 (iOS 8). Рабочий стол выводится на внешний
экран (AirPlay / Lightning→HDMI), телефон работает как тачпад и клавиатура.
На iPad рабочий стол можно открыть и на самом экране ("Second screen").

Bundle ID: `ai.local.desktopmode` · Лог: `/var/mobile/DesktopMode.log`

## Возможности (0.5.2)
- обои, меню, док, Launchpad, окна Files / Notes / Browser / Settings
- окна изменяются за любой край и угол (как в macOS), двойной клик по заголовку — zoom
- тачпад и экранная клавиатура EN/RU/123, Bluetooth-клавиатура

## Планы
- Bluetooth-мышь (через слой «источник указателя»)
- окна настоящих приложений iPhone/iPad (хостинг сцен в SpringBoard)
- рабочий стол на экране iPad в горизонтальной раскладке (как на подставке Smart Cover)

## Сборка
Нужен [Theos](https://theos.dev) и iOS SDK 10.3, цели `armv7`, `iphone:clang:10.3:8.0`.

    make package

Сборку на macOS Catalina (нет 32-бит armv7 в новом Xcode) см. в разделе ниже / в Releases.

## Установка на устройство

    scp packages/*.deb root@<IP>:/var/root/ && \
    ssh root@<IP> "dpkg -i /var/root/ai.local.desktopmode_*.deb && killall -9 SpringBoard"

(Если в `packages/` лежит несколько версий, оставь одну.)

## Релизы
Готовый `.deb` выкладывается в [Releases](../../releases). Чтобы выпустить версию:

    git tag v0.5.2 && git push --tags

GitHub Actions соберёт пакет и приложит его к релизу (`.github/workflows/build.yml`).

## Cydia-репозиторий
После первого релиза включи GitHub Pages: Settings → Pages → Branch `gh-pages`.
В Cydia: Sources → Edit → Add → `https://<твой-ник>.github.io/<репозиторий>/`.
Дальше твик ставится и обновляется прямо из Cydia (последняя версия из последнего тега).
