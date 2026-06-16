#!/bin/bash
# fix_machine_1.sh — Восстановление: Кейс A (Диск)
[[ $EUID -ne 0 ]] && echo "Нужен sudo" && exit 1
echo "[FIX] Машина 1 — чистим диск..."
rm -f /var/log/syslog.1.gz
systemctl enable --now nginx
sed -i 's/STATUS=.*/STATUS=clean/' /etc/machine-info.txt 2>/dev/null || true
echo "[OK] Диск очищен, nginx запущен"
df -h /
