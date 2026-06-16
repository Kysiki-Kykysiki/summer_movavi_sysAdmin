#!/bin/bash
# =============================================================================
# 00_prepare.sh — Подготовка машины с нуля
# Запускается ОДИН РАЗ на свежеустановленной Ubuntu 22.04
# Использование: sudo bash 00_prepare.sh <номер_машины> <IP>
#   Пример:      sudo bash 00_prepare.sh 1 192.168.2.11
# =============================================================================

set -e

# ── Цвета для вывода ──────────────────────────────────────────────────────────
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
CYAN='\033[0;36m'; BOLD='\033[1m'; NC='\033[0m'

info()    { echo -e "${CYAN}[INFO]${NC}  $1"; }
ok()      { echo -e "${GREEN}[OK]${NC}    $1"; }
warn()    { echo -e "${YELLOW}[WARN]${NC}  $1"; }
error()   { echo -e "${RED}[ERROR]${NC} $1"; exit 1; }
section() { echo -e "\n${BOLD}━━━ $1 ━━━${NC}"; }

# ── Проверки ──────────────────────────────────────────────────────────────────
[[ $EUID -ne 0 ]] && error "Запусти скрипт через sudo"
[[ -z "$1" ]]    && error "Укажи номер машины: sudo bash 00_prepare.sh 1 192.168.2.11"
[[ -z "$2" ]]    && error "Укажи IP-адрес:     sudo bash 00_prepare.sh 1 192.168.2.11"

MACHINE_NUM="$1"
STATIC_IP="$2"
GATEWAY="${3:-192.168.2.1}"      # третий аргумент — шлюз, по умолчанию .1
DNS="${4:-8.8.8.8}"              # четвёртый — DNS
STUDENT_PASS="student123"        # пароль для пользователя student

echo -e "\n${BOLD}╔══════════════════════════════════════════╗${NC}"
echo -e "${BOLD}║   Подготовка машины №${MACHINE_NUM} — ${STATIC_IP}   ║${NC}"
echo -e "${BOLD}╚══════════════════════════════════════════╝${NC}\n"

# ── 1. Обновление системы ─────────────────────────────────────────────────────
section "1. Обновление системы"
apt-get update -qq
apt-get upgrade -y -qq
ok "Система обновлена"

# ── 2. Установка пакетов ──────────────────────────────────────────────────────
section "2. Установка пакетов"
apt-get install -y -qq \
    openssh-server \
    nginx \
    curl \
    htop \
    net-tools \
    dnsutils \
    ufw \
    jq \
    tree \
    ncdu \
    wpasupplicant \
    python3-yaml
ok "Пакеты установлены"

# ── 3. Создание пользователя student ─────────────────────────────────────────
section "3. Пользователь student"
if id "student" &>/dev/null; then
    warn "Пользователь student уже существует"
else
    useradd -m -s /bin/bash student
    echo "student:${STUDENT_PASS}" | chpasswd
    ok "Пользователь student создан (пароль: ${STUDENT_PASS})"
fi

# ── 4. Статический IP на WiFi через Netplan ──────────────────────────────────
# Идея: ноут уже подключён к WiFi (SSID/пароль сохранены в netplan при установке).
# Интернет для apt может временно идти по USB-тетерингу — его НЕ трогаем.
# Здесь мы только дописываем статический адрес в существующий WiFi-конфиг,
# сохраняя SSID и пароль. USB после подготовки можно отключить.
section "4. Статический IP (WiFi)"

# Определяем WiFi-интерфейс (тот, у кого есть каталог wireless)
WIFI_IFACE=""
for i in /sys/class/net/*; do
    [[ -d "$i/wireless" ]] && WIFI_IFACE=$(basename "$i") && break
done
[[ -z "$WIFI_IFACE" ]] && error "WiFi-интерфейс не найден. Подключи ноут к WiFi при установке Ubuntu и повтори."
info "WiFi-интерфейс: ${WIFI_IFACE}"

# Ищем netplan-файл, в котором уже описан WiFi (блок wifis: с SSID/паролем)
NETPLAN_FILE=$(grep -l 'wifis:' /etc/netplan/*.yaml 2>/dev/null | head -1)
if [[ -z "$NETPLAN_FILE" ]]; then
    error "Не найден netplan-файл с настройкой WiFi (wifis:). Сначала подключи ноут к WiFi."
fi
info "Netplan-файл: ${NETPLAN_FILE}"
cp "$NETPLAN_FILE" "${NETPLAN_FILE}.bak"
ok "Бэкап: ${NETPLAN_FILE}.bak"

# Аккуратно дописываем статику в существующий WiFi-интерфейс, сохраняя access-points
NETPLAN_FILE="$NETPLAN_FILE" WIFI_IFACE="$WIFI_IFACE" STATIC_IP="$STATIC_IP" \
GATEWAY="$GATEWAY" DNS="$DNS" python3 - << 'PYEOF'
import os, sys, yaml

path  = os.environ['NETPLAN_FILE']
iface = os.environ['WIFI_IFACE']
ip    = os.environ['STATIC_IP']
gw    = os.environ['GATEWAY']
dns   = os.environ['DNS']

with open(path) as f:
    cfg = yaml.safe_load(f) or {}

net   = cfg.setdefault('network', {})
wifis = net.get('wifis', {})

# Если интерфейс назван иначе в конфиге — берём первый описанный WiFi
if iface not in wifis:
    if wifis:
        iface = next(iter(wifis))
    else:
        sys.exit("В netplan нет блока wifis — нечего настраивать")

dev = wifis[iface]
dev['dhcp4'] = False
dev['addresses'] = ["%s/24" % ip]
dev['routes'] = [{'to': 'default', 'via': gw}]
dev['nameservers'] = {'addresses': [dns, '8.8.4.4']}

with open(path, 'w') as f:
    yaml.safe_dump(cfg, f, default_flow_style=False, sort_keys=False)

print("OK: статика %s добавлена на WiFi-интерфейс %s" % (ip, iface))
PYEOF
[[ $? -ne 0 ]] && error "Не удалось обновить netplan (см. вывод выше)"

chmod 600 "$NETPLAN_FILE"
netplan apply 2>/dev/null || warn "netplan apply вернул предупреждение (это нормально)"
ok "Статический IP ${STATIC_IP} настроен на WiFi (${WIFI_IFACE})"
warn "USB-тетеринг можно отключить — ноут доступен по WiFi: ssh student@${STATIC_IP}"

# ── 5. SSH-сервер ─────────────────────────────────────────────────────────────
section "5. SSH-сервер"
systemctl enable ssh --now
# Разрешаем аутентификацию по паролю (нужно для практики)
sed -i 's/#PasswordAuthentication yes/PasswordAuthentication yes/' /etc/ssh/sshd_config
sed -i 's/PasswordAuthentication no/PasswordAuthentication yes/' /etc/ssh/sshd_config
systemctl restart ssh
ok "SSH запущен и включён в автозапуск"

# ── 6. Файрвол ────────────────────────────────────────────────────────────────
section "6. Файрвол"
ufw --force reset
ufw default deny incoming
ufw default allow outgoing
ufw allow ssh
ufw allow 80/tcp
ufw --force enable
ok "UFW настроен: SSH и HTTP открыты"

# ── 7. Nginx (используется в некоторых кейсах) ────────────────────────────────
section "7. Nginx"
systemctl enable nginx --now
ok "Nginx запущен"

# ── 8. Hostname ───────────────────────────────────────────────────────────────
section "8. Hostname"
NEW_HOSTNAME="machine-${MACHINE_NUM}"
hostnamectl set-hostname "$NEW_HOSTNAME"
echo "127.0.1.1 ${NEW_HOSTNAME}" >> /etc/hosts
ok "Hostname: ${NEW_HOSTNAME}"

# ── 9. Создаём маркерный файл ─────────────────────────────────────────────────
section "9. Маркер готовности"
cat > /etc/machine-info.txt << EOF
MACHINE_NUM=${MACHINE_NUM}
MACHINE_IP=${STATIC_IP}
MACHINE_HOSTNAME=${NEW_HOSTNAME}
STUDENT_PASS=${STUDENT_PASS}
SETUP_DATE=$(date '+%Y-%m-%d %H:%M:%S')
STATUS=clean
EOF
ok "Маркер записан: /etc/machine-info.txt"

# ── Итог ──────────────────────────────────────────────────────────────────────
echo ""
echo -e "${GREEN}${BOLD}╔══════════════════════════════════════════╗${NC}"
echo -e "${GREEN}${BOLD}║        Машина №${MACHINE_NUM} готова!               ║${NC}"
echo -e "${GREEN}${BOLD}╚══════════════════════════════════════════╝${NC}"
echo ""
echo -e "  IP:       ${BOLD}${STATIC_IP}${NC}"
echo -e "  Hostname: ${BOLD}${NEW_HOSTNAME}${NC}"
echo -e "  SSH:      ${BOLD}ssh student@${STATIC_IP}${NC}"
echo -e "  Пароль:   ${BOLD}${STUDENT_PASS}${NC}"
echo ""
echo -e "${YELLOW}Сделай снапшот VM прямо сейчас!${NC}"
echo -e "${YELLOW}Команда: VBoxManage snapshot \"${NEW_HOSTNAME}\" take \"clean\"${NC}"
echo ""
