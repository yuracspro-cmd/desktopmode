#!/bin/bash
# Скачивает картинку устройства с Wikimedia Commons в layout/Library/DesktopMode/icons/device.png
# Запуск: bash fetch_device_image.sh "iPad mini 1st generation" "device-iPad2,5"  (второй параметр: имя файла без .png)
# Если картинка не та, запустите с другим запросом. Свободные лицензии Commons могут требовать указания автора.
Q="${1:-iPhone 5 front}"
OUT="layout/Library/DesktopMode/icons/${2:-device}.png"
mkdir -p "$(dirname "$OUT")"
ENC=$(printf '%s' "$Q" | sed 's/ /%20/g')
JSON=$(curl -s "https://commons.wikimedia.org/w/api.php?action=query&generator=search&gsrsearch=${ENC}&gsrnamespace=6&gsrlimit=10&prop=imageinfo&iiprop=url&iiurlwidth=400&format=json")
echo "$JSON" | grep -o '"title":"[^"]*"' | head -5
URL=$(echo "$JSON" | grep -o '"thumburl":"[^"]*"' | head -1 | sed 's/"thumburl":"//; s/"$//; s/\\//g')
[ -z "$URL" ] && { echo "Ничего не найдено"; exit 1; }
echo "Скачиваю: $URL"
curl -sL "$URL" -o "$OUT" && echo "Готово: $OUT"
