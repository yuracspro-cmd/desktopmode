Положите сюда ДО сборки (make package) стандартные картинки, они попадут в .deb:

  layout/Library/DesktopMode/wallpaper.jpg        обои
  layout/Library/DesktopMode/icons/files.png
  layout/Library/DesktopMode/icons/notes.png
  layout/Library/DesktopMode/icons/browser.png
  layout/Library/DesktopMode/icons/settings.png
  layout/Library/DesktopMode/icons/launchpad.png
  layout/Library/DesktopMode/icons/store.png
  layout/Library/DesktopMode/icons/apple.png      значок в меню (необязательно)
  layout/Library/DesktopMode/icons/folder.png     значок папки в Files (необязательно)
  layout/Library/DesktopMode/icons/file.png       значок файла в Files (необязательно)
  layout/Library/DesktopMode/icons/cursor.png     курсор (необязательно)
  layout/Library/DesktopMode/icons/device.png     картинка устройства в Settings > About (для модели: device-iPad2,5.png, device-iPhone5,2.png)

Свои файлы на телефоне в /var/mobile/DesktopMode/ имеют приоритет над этими.

Скрипт tools/dm-update.sh сам копирует сюда папку ~/Downloads/icons и файл ~/Downloads/wallpaper.jpg перед сборкой.
