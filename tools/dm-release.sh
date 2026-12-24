#!/bin/bash
# Выпуск версии: коммит, пуш и тег v<версия из control>. Запускать только после проверки на устройстве:
# тег запускает сборку на GitHub и обновляет репозиторий для Cydia и каталог Store.
set -e
cd "$HOME/DesktopMode052/DesktopMode"
VER=$(grep '^Version:' control | awk '{print $2}')

git add .
if git diff --cached --quiet; then
    echo "Новых изменений нет, коммитить нечего"
else
    git commit -m "v$VER"
fi

# если на сайте GitHub что-то правилось, подтягиваем это перед отправкой
git pull --rebase
git push

if git rev-parse "v$VER" >/dev/null 2>&1; then
    echo "Тег v$VER уже есть. Поднимите версию в control, чтобы выпустить новую."
else
    git tag "v$VER"
    git push origin "v$VER"
    echo "Выпущена v$VER: сборка пойдёт в Actions"
fi
