# Building and releasing

Русская версия ниже / Russian version below.

## English

### Build

Requires [Theos](https://theos.dev), the iOS 10.3 SDK and the `armv7` target (`TARGET = iphone:clang:10.3:8.0`).

```
git clone https://github.com/yuracspro-cmd/desktopmode.git
cd desktopmode
make package
```

The package appears in `packages/`. Building 32-bit binaries needs a toolchain with the classic linker `ld-classic`; recent Xcode versions (27 and later) do not include it, see the [Theos documentation](https://theos.dev/docs/32-bit-deployment).

Default wallpaper and icons shipped in the package live in `layout/Library/DesktopMode/` (`wallpaper.jpg`, `icons/NAME.png`, see the README there). Files placed by the user in `/var/mobile/Library/DesktopMode/` override them.

### Releases

A tag of the form `vX.Y.Z` starts GitHub Actions (`.github/workflows/build.yml`), which:

1. builds the package and attaches the `.deb` to a GitHub release;
2. builds every example app in `apps/` and generates the Store catalog (`tools/build_store.py`);
3. publishes the Cydia repository and the catalog to GitHub Pages.

```
git tag v0.8.1 && git push --tags
```

Raise `Version` in the `control` file before tagging, otherwise Cydia will not offer an update. The version is shown in the Settings, About page, taken from the installed package.

### Project structure

| File | Purpose |
|---|---|
| `Tweak.xm` | SpringBoard entry point, desktop window creation, lock-screen handling |
| `DMDesktopView.*` | Desktop: menu bar, dock, windows, cursor, clicks, context menu |
| `DMWindowView.*` | Window: title bar, buttons, resize zones |
| `DMTouchpad.*` | Phone-side control: handle, touchpad, on-screen keyboard, "Second screen" mode |
| `DMAppRegistry.*` | Application catalog: built-in apps and the `.dmapp` loader |
| `DMApps.*` | Files, Notes, Browser, Settings |
| `DMStore.*` | Store app |
| `DMTheme.*` | Light and dark theme |
| `DMIcons.*`, `DMUtil.*`, `DMSettings.*`, `DMLog.*` | Icons, helpers, settings, logging |
| `apps/` | Example `.dmapp` projects (included in the Store catalog) |
| `docs/`, `tools/` | Documentation, release and catalog scripts |

## Русский

### Сборка

Нужны [Theos](https://theos.dev), iOS SDK 10.3 и цель `armv7` (`TARGET = iphone:clang:10.3:8.0`).

```
git clone https://github.com/yuracspro-cmd/desktopmode.git
cd desktopmode
make package
```

Пакет появится в `packages/`. Для 32-битных сборок нужен тулчейн с классическим компоновщиком `ld-classic`: в новых версиях Xcode (27 и выше) его нет, подробности в [документации Theos](https://theos.dev/docs/32-bit-deployment).

Стандартные обои и значки, идущие в пакете, лежат в `layout/Library/DesktopMode/` (`wallpaper.jpg`, `icons/ИМЯ.png`, подробности в README рядом). Файлы пользователя в `/var/mobile/Library/DesktopMode/` имеют приоритет.

### Выпуск версий

Тег вида `vX.Y.Z` запускает GitHub Actions (`.github/workflows/build.yml`), который:

1. собирает пакет и прикладывает `.deb` к релизу на GitHub;
2. собирает примеры приложений из `apps/` и генерирует каталог Store (`tools/build_store.py`);
3. публикует репозиторий Cydia и каталог на GitHub Pages.

```
git tag v0.8.1 && git push --tags
```

Перед тегом увеличьте `Version` в файле `control`, иначе Cydia не предложит обновление. Версия в Settings, About берётся из установленного пакета.

### Структура проекта

Таблица файлов приведена в английской части выше.
