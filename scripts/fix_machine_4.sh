#!/bin/bash
# fix_machine_4.sh — Восстановление: Кейс D (Права)
[[ $EUID -ne 0 ]] && echo "Нужен sudo" && exit 1
echo "[FIX] Машина 4 — восстанавливаем права..."
chown student:student /opt/app/start.sh 2>/dev/null || true
chmod +x /opt/app/start.sh 2>/dev/null || true
chmod 644 /opt/app/config.json 2>/dev/null || true
chown -R www-data:www-data /var/www/html
chmod 755 /var/www/html
chmod 644 /var/www/html/index.html
systemctl restart nginx
sed -i 's/STATUS=.*/STATUS=clean/' /etc/machine-info.txt 2>/dev/null || true
echo "[OK] Права восстановлены"
