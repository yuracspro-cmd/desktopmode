#!/bin/bash
# Берёт самый свежий DesktopMode-*.zip из Загрузок, подтягивает ваши иконки и обои, собирает пакет
# и ставит его на устройство.
#
#   ~/dm-update.sh [IP устройства]
#
# Иконки:  ищется папка icons в ~/Downloads и на Рабочем столе (до 3 уровней вглубь); если её нет, файлы
#          берутся прямо из ~/Downloads. Нужные имена: files notes settings browser launchpad store apple
#          folder file cursor device terminal (png, jpg). Другая папка: DM_ICONS=/путь/к/icons
# Обои:    файл wallpaper.jpg (или .png, .jpeg) в ~/Downloads. Другой файл: DM_WALLPAPER=/путь/к/файлу
# Только проверить, что найдётся (без сборки): DM_ASSETS_ONLY=1 ~/dm-update.sh
set -e

IP="${1:-192.168.1.145}"
PROJ="${DM_PROJECT:-$HOME/DesktopMode052/DesktopMode}"
DL="${DM_DOWNLOADS:-$HOME/Downloads}"
ASSETS="$PROJ/layout/Library/DesktopMode"
NAMES="files notes settings browser launchpad store apple folder file cursor device terminal"

find_named() {   # find_named <каталог> <имя без расширения>: файл png/jpg/jpeg без учёта регистра
    find "$1" -maxdepth 1 -type f \( -iname "$2.png" -o -iname "$2.jpg" -o -iname "$2.jpeg" \) 2>/dev/null | head -1
}

find_icons_dir() {
    if [ -n "${DM_ICONS:-}" ] && [ -d "$DM_ICONS" ]; then echo "$DM_ICONS"; return; fi
    local d n
    while IFS= read -r d; do
        for n in $NAMES; do
            if [ -n "$(find_named "$d" "$n")" ]; then echo "$d"; return; fi
        done
    done < <(find "$DL" "$HOME/Desktop" -maxdepth 3 -type d -iname icons -not -path "*/layout/*" -not -path "*/.git/*" 2>/dev/null)
}

collect_assets() {
    mkdir -p "$ASSETS/icons"
    local srcdir n f ext count=0 missing=""
    srcdir=$(find_icons_dir)
    echo "Иконки: ${srcdir:-папка icons не найдена (ищу файлы прямо в $DL)}"
    for n in $NAMES; do
        f=""
        [ -n "$srcdir" ] && f=$(find_named "$srcdir" "$n")
        [ -z "$f" ] && f=$(find_named "$DL" "$n")
        if [ -n "$f" ]; then
            ext=$(echo "${f##*.}" | tr 'A-Z' 'a-z')
            rm -f "$ASSETS/icons/$n.png" "$ASSETS/icons/$n.jpg" "$ASSETS/icons/$n.jpeg"
            cp -f "$f" "$ASSETS/icons/$n.$ext"
            echo "  + $n  <-  $f"
            count=$((count + 1))
        else
            missing="$missing $n"
        fi
    done
    echo "Скопировано иконок: $count"
    [ -n "$missing" ] && echo "  Не найдены (останутся стандартные):$missing"

    local wp="${DM_WALLPAPER:-}"
    if [ -z "$wp" ]; then
        wp=$(ls -t "$DL"/wallpaper.jpg "$DL"/wallpaper.jpeg "$DL"/wallpaper.png "$DL"/Wallpaper.jpg "$DL"/Wallpaper.png 2>/dev/null | head -1 || true)
    fi
    if [ -n "$wp" ] && [ -f "$wp" ]; then
        ext=$(echo "${wp##*.}" | tr 'A-Z' 'a-z')
        rm -f "$ASSETS/wallpaper.jpg" "$ASSETS/wallpaper.jpeg" "$ASSETS/wallpaper.png"
        cp -f "$wp" "$ASSETS/wallpaper.$ext"
        echo "Обои: $wp"
    else
        echo "Обои: файл wallpaper.jpg в $DL не найден (обои не обновлялись)."
        echo "  Подойдёт любой файл: DM_WALLPAPER=/путь/к/картинке ~/dm-update.sh. Свежие картинки в Загрузках:"
        ls -t "$DL"/*.jpg "$DL"/*.jpeg "$DL"/*.png 2>/dev/null | head -5 | sed 's/^/    /' || true
    fi
}

if [ -n "${DM_ASSETS_ONLY:-}" ]; then
    collect_assets
    exit 0
fi

ZIP=$(ls -t "$DL"/DesktopMode-*.zip 2>/dev/null | head -1)
[ -z "$ZIP" ] && { echo "В Загрузках нет DesktopMode-*.zip"; exit 1; }
echo "Архив: $ZIP"

TMP=$(mktemp -d)
unzip -q -o "$ZIP" -d "$TMP"
rsync -a "$TMP/DesktopMode/" "$PROJ/"
rm -rf "$TMP"
cd "$PROJ"

collect_assets

echo "Версия: $(grep '^Version:' control | awk '{print $2}')"
rm -f packages/*.deb
make clean >/dev/null 2>&1 || true
make package 2>&1 | grep -v "built for iOS Simulator" | tail -30
DEB=$(ls packages/*.deb 2>/dev/null | head -1)
[ -z "$DEB" ] && { echo "Сборка не дала .deb"; exit 1; }

echo "В пакет попали (Library/DesktopMode):"
ls -1 .theos/_/Library/DesktopMode/icons .theos/_/Library/DesktopMode/wallpaper.* 2>/dev/null | sed 's/^/    /' || true

scp "$DEB" "root@$IP:/var/root/"
ssh "root@$IP" "dpkg -i /var/root/$(basename "$DEB") && killall -9 SpringBoard"

# обновить сами скрипты в домашней папке (через mv, чтобы не портить запущенный)
for s in dm-update.sh dm-release.sh; do
    if [ -f "$PROJ/tools/$s" ]; then
        cp "$PROJ/tools/$s" "$HOME/$s.new" && chmod +x "$HOME/$s.new" && mv "$HOME/$s.new" "$HOME/$s"
    fi
done
echo "Готово."
