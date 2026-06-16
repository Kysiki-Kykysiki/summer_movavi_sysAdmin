#!/bin/bash
# fix_machine_2.sh — Восстановление: Кейс B (nginx конфиг)
[[ $EUID -ne 0 ]] && echo "Нужен sudo" && exit 1
echo "[FIX] Машина 2 — восстанавливаем nginx конфиг..."
if [[ -f /etc/nginx/nginx.conf.orig ]]; then
    cp /etc/nginx/nginx.conf.orig /etc/nginx/nginx.conf
    echo "[OK] Конфиг восстановлен из бэкапа"
else
    apt-get install --reinstall nginx -y -qq
    echo "[OK] nginx переустановлен"
fi
systemctl enable --now nginx
nginx -t && echo "[OK] Конфиг валидный"
sed -i 's/STATUS=.*/STATUS=clean/' /etc/machine-info.txt 2>/dev/null || true
