#!/bin/bash
# Берёт самый свежий DesktopMode-*.zip из Загрузок, подтягивает ваши картинки и обои из Загрузок,
# собирает пакет и ставит его на устройство.
#
# Запуск:   ~/dm-update.sh [IP устройства]
# Картинки: папка ~/Downloads/icons (files.png, browser.png, settings.png, device.png, ...) копируется в проект.
# Обои:     файл ~/Downloads/wallpaper.jpg (или .png/.jpeg) копируется в проект. Другой файл: DM_WALLPAPER=/путь/к/файлу
set -e

IP="${1:-192.168.1.145}"
PROJ="$HOME/DesktopMode052/DesktopMode"
DL="$HOME/Downloads"
ASSETS="$PROJ/layout/Library/DesktopMode"

ZIP=$(ls -t "$DL"/DesktopMode-*.zip 2>/dev/null | head -1)
[ -z "$ZIP" ] && { echo "В Загрузках нет DesktopMode-*.zip"; exit 1; }
echo "Архив: $ZIP"

TMP=$(mktemp -d)
unzip -q -o "$ZIP" -d "$TMP"
rsync -a "$TMP/DesktopMode/" "$PROJ/"
rm -rf "$TMP"
cd "$PROJ"

# --- ваши картинки и обои
mkdir -p "$ASSETS/icons"
if [ -d "$DL/icons" ]; then
    N=0
    for f in "$DL"/icons/*.png "$DL"/icons/*.jpg "$DL"/icons/*.jpeg; do
        [ -f "$f" ] || continue
        cp -f "$f" "$ASSETS/icons/"
        N=$((N+1))
    done
    echo "Иконки из $DL/icons: $N файл(ов)"
else
    echo "Папки $DL/icons нет: иконки не обновлялись"
fi

WP="${DM_WALLPAPER:-}"
if [ -z "$WP" ]; then
    WP=$(ls -t "$DL"/wallpaper.jpg "$DL"/wallpaper.jpeg "$DL"/wallpaper.png 2>/dev/null | head -1 || true)
fi
if [ -n "$WP" ] && [ -f "$WP" ]; then
    EXT=$(echo "${WP##*.}" | tr 'A-Z' 'a-z')
    rm -f "$ASSETS"/wallpaper.jpg "$ASSETS"/wallpaper.jpeg "$ASSETS"/wallpaper.png
    cp -f "$WP" "$ASSETS/wallpaper.$EXT"
    echo "Обои: $WP"
else
    echo "Обоев в Загрузках нет (нужен файл wallpaper.jpg): обои не обновлялись"
fi

# --- сборка и установка
echo "Версия: $(grep '^Version:' control | awk '{print $2}')"
rm -f packages/*.deb
make clean >/dev/null 2>&1 || true
make package 2>&1 | grep -v "built for iOS Simulator" | tail -30
DEB=$(ls packages/*.deb 2>/dev/null | head -1)
[ -z "$DEB" ] && { echo "Сборка не дала .deb"; exit 1; }
scp "$DEB" "root@$IP:/var/root/"
ssh "root@$IP" "dpkg -i /var/root/$(basename "$DEB") && killall -9 SpringBoard"

# --- обновить сами скрипты в домашней папке (через mv, чтобы не портить запущенный)
for s in dm-update.sh dm-release.sh; do
    if [ -f "$PROJ/tools/$s" ]; then
        cp "$PROJ/tools/$s" "$HOME/$s.new" && chmod +x "$HOME/$s.new" && mv "$HOME/$s.new" "$HOME/$s"
    fi
done
echo "Готово."
