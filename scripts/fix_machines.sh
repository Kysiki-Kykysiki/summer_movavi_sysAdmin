#!/bin/bash
# =============================================================================
# fix_machine_1.sh — Восстановление: Кейс A (Диск)
# =============================================================================
[[ $EUID -ne 0 ]] && echo "Нужен sudo" && exit 1
echo "[FIX] Машина 1 — чистим диск..."
rm -f /var/log/syslog.1.gz
systemctl enable --now nginx
sed -i 's/STATUS=.*/STATUS=clean/' /etc/machine-info.txt 2>/dev/null || true
echo "[OK] Диск очищен, nginx запущен"
df -h /

---SPLIT---

#!/bin/bash
# =============================================================================
# fix_machine_2.sh — Восстановление: Кейс B (nginx конфиг)
# =============================================================================
[[ $EUID -ne 0 ]] && echo "Нужен sudo" && exit 1
echo "[FIX] Машина 2 — восстанавливаем nginx конфиг..."
if [[ -f /etc/nginx/nginx.conf.orig ]]; then
    cp /etc/nginx/nginx.conf.orig /etc/nginx/nginx.conf
    echo "[OK] Конфиг восстановлен из бэкапа"
else
    # Генерируем свежий конфиг
    apt-get install --reinstall nginx -y -qq
    echo "[OK] nginx переустановлен"
fi
systemctl enable --now nginx
nginx -t && echo "[OK] Конфиг валидный"
sed -i 's/STATUS=.*/STATUS=clean/' /etc/machine-info.txt 2>/dev/null || true

---SPLIT---

#!/bin/bash
# =============================================================================
# fix_machine_3.sh — Восстановление: Кейс C (DNS)
# =============================================================================
[[ $EUID -ne 0 ]] && echo "Нужен sudo" && exit 1
echo "[FIX] Машина 3 — восстанавливаем DNS..."
chattr -i /etc/resolv.conf 2>/dev/null || true
if [[ -f /etc/resolv.conf.orig ]]; then
    cp /etc/resolv.conf.orig /etc/resolv.conf
    echo "[OK] resolv.conf восстановлен из бэкапа"
else
    cat > /etc/resolv.conf << 'EOF'
nameserver 8.8.8.8
nameserver 8.8.4.4
EOF
    echo "[OK] resolv.conf восстановлен вручную"
fi
sed -i 's/STATUS=.*/STATUS=clean/' /etc/machine-info.txt 2>/dev/null || true
ping -c 1 google.com &>/dev/null && echo "[OK] DNS работает" || echo "[WARN] DNS всё ещё не работает"

---SPLIT---

#!/bin/bash
# =============================================================================
# fix_machine_4.sh — Восстановление: Кейс D (Права)
# =============================================================================
[[ $EUID -ne 0 ]] && echo "Нужен sudo" && exit 1
echo "[FIX] Машина 4 — восстанавливаем права..."
chown student:student /opt/app/start.sh
chmod +x /opt/app/start.sh
chmod 644 /opt/app/config.json
chown -R www-data:www-data /var/www/html
chmod 755 /var/www/html
chmod 644 /var/www/html/index.html
systemctl restart nginx
sed -i 's/STATUS=.*/STATUS=clean/' /etc/machine-info.txt 2>/dev/null || true
echo "[OK] Права восстановлены"
ls -la /opt/app/
ls -la /var/www/html/
