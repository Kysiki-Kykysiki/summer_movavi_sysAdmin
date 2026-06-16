#!/bin/bash
# fix_machine_3.sh — Восстановление: Кейс C (DNS)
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
    echo "[OK] resolv.conf прописан вручную"
fi
sed -i 's/STATUS=.*/STATUS=clean/' /etc/machine-info.txt 2>/dev/null || true
ping -c 1 8.8.8.8 &>/dev/null && echo "[OK] Сеть работает" || echo "[WARN] Нет связи"
