#!/bin/bash
# Выпуск версии: коммит, пуш и тег v<версия из control>. Запускать только после проверки на устройстве:
# тег запускает сборку на GitHub и обновляет репозиторий для Cydia и каталог Store.
set -e
cd "$HOME/DesktopMode052/DesktopMode"
VER=$(grep '^Version:' control | awk '{print $2}')
git add .
git commit -m "v$VER" || echo "Нечего коммитить"
git push
git tag "v$VER"
git push origin "v$VER"
echo "Выпущена v$VER: сборка пойдёт в Actions"
