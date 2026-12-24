# Store

Русская версия ниже / Russian version below.

## English

Store is a built-in app that lists applications (`.dmapp` packages) from a catalog hosted on the project site (GitHub Pages) and installs them with one click.

- Default catalog: `https://yuracspro-cmd.github.io/desktopmode/store/index.json`
- To use another catalog, add the string key `storeURL` to `/var/mobile/Library/DesktopMode/settings.plist`
- Packages are installed into `/var/mobile/Library/DesktopMode/Apps/<id>.dmapp` (no root needed). The dock and Launchpad update immediately
- Every file is verified against the SHA-256 from the catalog before the package is put in place
- Buttons: Get (install), Update (a newer version is in the catalog), Open, Remove

### How the catalog is built

You do not edit `index.json` by hand. On every release (a `vX.Y.Z` tag) GitHub Actions builds every project in `apps/*`, takes the `.dmapp` out of the resulting package and runs `tools/build_store.py`, which writes `store/index.json` and copies the package files to `store/apps/<id>/` on the site. To publish a new app, add a Theos project under `apps/<Name>/` (copy `apps/HelloApp`) with the metadata keys from [APPS.md](APPS.md) in its `Info.plist`, and release.

Catalog format (version 1):

```
{ "version": 1,
  "apps": [ { "id": "hello", "name": "Hello", "version": "0.1.0",
              "summary": "...", "author": "...", "requires": "0.6.0",
              "base": "apps/hello/", "icon": "icon.png",
              "files": [ { "path": "Info.plist", "sha256": "..." }, ... ] } ] }
```

`base` and `icon` are relative to the URL of `index.json`.

Only install apps from catalogs you trust: a package runs inside SpringBoard.

## Русский

Store это встроенное приложение: оно показывает список приложений (пакеты `.dmapp`) из каталога на сайте проекта (GitHub Pages) и ставит их одним кликом.

- Каталог по умолчанию: `https://yuracspro-cmd.github.io/desktopmode/store/index.json`
- Чтобы взять другой каталог, добавьте строковый ключ `storeURL` в `/var/mobile/Library/DesktopMode/settings.plist`
- Пакеты ставятся в `/var/mobile/Library/DesktopMode/Apps/<id>.dmapp` (права root не нужны). Док и Launchpad обновляются сразу
- Каждый файл проверяется по SHA-256 из каталога, и только потом пакет попадает на место
- Кнопки: Get (установить), Update (в каталоге версия новее), Open, Remove

### Как строится каталог

`index.json` вручную не правится. При каждом релизе (тег `vX.Y.Z`) GitHub Actions собирает все проекты из `apps/*`, достаёт из пакета `.dmapp` и запускает `tools/build_store.py`: он пишет `store/index.json` и копирует файлы пакета в `store/apps/<id>/` на сайте. Чтобы опубликовать новое приложение, добавьте проект Theos в `apps/<Имя>/` (скопируйте `apps/HelloApp`), впишите в его `Info.plist` ключи из [APPS.md](APPS.md) и выпустите версию.

Формат каталога (версия 1) показан выше. Поля `base` и `icon` отсчитываются от адреса `index.json`.

Ставьте приложения только из каталогов, которым доверяете: пакет выполняется внутри SpringBoard.
