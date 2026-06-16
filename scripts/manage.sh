#!/bin/bash
# =============================================================================
# manage.sh — Пульт управления всеми машинами
# Запускается с ТВОЕГО компьютера (не с VM!)
#
# Использование:
#   bash manage.sh status              — статус всех машин
#   bash manage.sh break 1             — сломать машину 1
#   bash manage.sh break all           — сломать все машины
#   bash manage.sh fix 3               — починить машину 3
#   bash manage.sh fix all             — починить все машины
#   bash manage.sh rotate              — поменять кейсы между машинами
# =============================================================================

set -e

# ── Настройки — ИЗМЕНИ ЭТО ПОД СВОЮ СЕТЬ ─────────────────────────────────────
declare -A MACHINE_IPS=(
    [1]="192.168.2.11"
    [2]="192.168.2.12"
    [3]="192.168.2.13"
    [4]="192.168.2.14"
)
SSH_USER="student"
SSH_PASS="student123"
SCRIPTS_DIR="$(cd "$(dirname "$0")" && pwd)"

# ── Цвета ─────────────────────────────────────────────────────────────────────
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
CYAN='\033[0;36m'; BOLD='\033[1m'; NC='\033[0m'

info()    { echo -e "${CYAN}[INFO]${NC}  $1"; }
ok()      { echo -e "${GREEN}[OK]${NC}    $1"; }
warn()    { echo -e "${YELLOW}[WARN]${NC}  $1"; }
error()   { echo -e "${RED}[ERROR]${NC} $1"; }
section() { echo -e "\n${BOLD}━━━ $1 ━━━${NC}"; }

# ── Проверяем наличие sshpass ─────────────────────────────────────────────────
check_deps() {
    if ! command -v sshpass &>/dev/null; then
        warn "sshpass не установлен. Устанавливаем..."
        sudo apt-get install -y sshpass -qq || \
        brew install hudochenkov/sshpass/sshpass 2>/dev/null || \
        { error "Установи sshpass вручную: sudo apt install sshpass"; exit 1; }
    fi
}

# ── SSH-команда на машину ─────────────────────────────────────────────────────
SSH_OPTS=(-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=5)

ssh_run() {
    local ip="$1"
    local cmd="$2"
    sshpass -p "$SSH_PASS" ssh \
        "${SSH_OPTS[@]}" \
        -o BatchMode=no \
        "${SSH_USER}@${ip}" \
        "sudo bash -c '${cmd}'" 2>/dev/null
}

# ── Копировать скрипт на машину и запустить ───────────────────────────────────
ssh_upload_run() {
    local ip="$1"
    local script="$2"
    sshpass -p "$SSH_PASS" scp \
        "${SSH_OPTS[@]}" \
        "$script" "${SSH_USER}@${ip}:/tmp/" 2>/dev/null
    sshpass -p "$SSH_PASS" ssh \
        "${SSH_OPTS[@]}" \
        "${SSH_USER}@${ip}" \
        "sudo bash /tmp/$(basename $script)" 2>&1
}

# ── Статус всех машин ─────────────────────────────────────────────────────────
cmd_status() {
    section "Статус машин"
    printf "\n  %-6s %-16s %-12s %-20s %s\n" "№" "IP" "SSH" "Статус" "Кейс"
    printf "  %s\n" "──────────────────────────────────────────────────────"

    declare -A CASES=(
        [broken_disk]="A — Диск кончился"
        [broken_nginx]="B — Сервис упал"
        [broken_dns]="C — Нет DNS"
        [broken_perms]="D — Права доступа"
        [clean]="— чистая"
    )

    for num in 1 2 3 4; do
        local ip="${MACHINE_IPS[$num]}"
        # Проверяем SSH
        if sshpass -p "$SSH_PASS" ssh "${SSH_OPTS[@]}" \
            "${SSH_USER}@${ip}" "echo ok" &>/dev/null; then
            ssh_ok="${GREEN}✓ доступна${NC}"
            status=$(ssh_run "$ip" "grep STATUS /etc/machine-info.txt 2>/dev/null | cut -d= -f2" 2>/dev/null || echo "unknown")
            status=$(echo "$status" | tr -d '\r')
            case_name="${CASES[$status]:-$status}"
            if [[ "$status" == broken* ]]; then
                status_str="${RED}${status}${NC}"
            else
                status_str="${GREEN}${status}${NC}"
            fi
        else
            ssh_ok="${RED}✗ недоступна${NC}"
            status_str="${YELLOW}—${NC}"
            case_name="—"
        fi
        printf "  %-6s %-16s " "$num" "$ip"
        echo -en "$ssh_ok"
        printf "  "
        echo -e "$status_str  $case_name"
    done
    echo ""
}

# ── Сломать машину ────────────────────────────────────────────────────────────
cmd_break() {
    local target="$1"
    local machines=()

    if [[ "$target" == "all" ]]; then
        machines=(1 2 3 4)
    elif [[ "$target" =~ ^[1-4]$ ]]; then
        machines=("$target")
    else
        error "Укажи номер машины (1-4) или 'all'"
        exit 1
    fi

    for num in "${machines[@]}"; do
        local ip="${MACHINE_IPS[$num]}"
        local script="${SCRIPTS_DIR}/break_machine_${num}.sh"
        section "Ломаем машину №${num} (${ip})"

        if [[ ! -f "$script" ]]; then
            error "Скрипт ${script} не найден"
            continue
        fi

        info "Загружаем и запускаем break_machine_${num}.sh..."
        if ssh_upload_run "$ip" "$script"; then
            ok "Машина №${num} сломана"
        else
            error "Не удалось сломать машину №${num}"
        fi
    done
}

# ── Починить машину ───────────────────────────────────────────────────────────
cmd_fix() {
    local target="$1"
    local machines=()

    if [[ "$target" == "all" ]]; then
        machines=(1 2 3 4)
    elif [[ "$target" =~ ^[1-4]$ ]]; then
        machines=("$target")
    else
        error "Укажи номер машины (1-4) или 'all'"
        exit 1
    fi

    for num in "${machines[@]}"; do
        local ip="${MACHINE_IPS[$num]}"
        local script="${SCRIPTS_DIR}/fix_machine_${num}.sh"
        section "Чиним машину №${num} (${ip})"

        if [[ ! -f "$script" ]]; then
            error "Скрипт ${script} не найден"
            continue
        fi

        info "Загружаем и запускаем fix_machine_${num}.sh..."
        if ssh_upload_run "$ip" "$script"; then
            ok "Машина №${num} восстановлена"
        else
            error "Не удалось восстановить машину №${num}"
        fi
    done
}

# ── Ротация кейсов ────────────────────────────────────────────────────────────
cmd_rotate() {
    section "Ротация кейсов"
    info "Чиним все машины..."
    cmd_fix "all"
    info "Перераспределяем кейсы..."
    # Ломаем в другом порядке: 1→B, 2→C, 3→D, 4→A
    ssh_upload_run "${MACHINE_IPS[1]}" "${SCRIPTS_DIR}/break_machine_2.sh"
    ssh_upload_run "${MACHINE_IPS[2]}" "${SCRIPTS_DIR}/break_machine_3.sh"
    ssh_upload_run "${MACHINE_IPS[3]}" "${SCRIPTS_DIR}/break_machine_4.sh"
    ssh_upload_run "${MACHINE_IPS[4]}" "${SCRIPTS_DIR}/break_machine_1.sh"
    ok "Кейсы ротированы"
    cmd_status
}

# ── Главное меню ──────────────────────────────────────────────────────────────
check_deps

echo -e "\n${BOLD}╔═══════════════════════════════════╗${NC}"
echo -e "${BOLD}║    Управление машинами — CTF      ║${NC}"
echo -e "${BOLD}╚═══════════════════════════════════╝${NC}"

ACTION="${1:-status}"
TARGET="${2:-}"

case "$ACTION" in
    status)          cmd_status ;;
    break)           cmd_break "$TARGET" ;;
    fix)             cmd_fix "$TARGET" ;;
    rotate)          cmd_rotate ;;
    *)
        echo -e "\nИспользование:"
        echo -e "  bash manage.sh status"
        echo -e "  bash manage.sh break <1-4|all>"
        echo -e "  bash manage.sh fix   <1-4|all>"
        echo -e "  bash manage.sh rotate"
        ;;
esac
