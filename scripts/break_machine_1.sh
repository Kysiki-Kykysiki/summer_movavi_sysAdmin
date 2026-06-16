#!/bin/bash
# =============================================================================
# break_machine_1.sh — Кейс A: «Диск кончился»
#
# Что сломано: раздел / заполнен мусором в /var/log/
# Симптомы:    nginx не запускается, системные команды пишут "No space left"
# Решение:     найти большой файл через du/ncdu, удалить его
# Сложность:   ★☆☆ Легко
# =============================================================================

set -e
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; NC='\033[0m'
BOLD='\033[1m'

[[ $EUID -ne 0 ]] && echo -e "${RED}Нужен sudo${NC}" && exit 1

echo -e "\n${BOLD}[BREAK] Машина 1 — Диск кончился${NC}\n"

# 1. Заполняем диск большим фиктивным лог-файлом
#    fallocate создаёт файл мгновенно без реальной записи данных
# Оставляем РЕЗЕРВ свободным, чтобы система и SSH не легли полностью —
# иначе на 100% забитом диске нельзя будет ни залогиниться, ни починить.
RESERVE_MB=1024                                          # оставить ~1 ГБ свободным
DISK_FREE_MB=$(df / --output=avail -B 1M | tail -1 | tr -d ' ')
FILL_MB=$(( DISK_FREE_MB - RESERVE_MB ))
if [[ $FILL_MB -le 100 ]]; then
    echo -e "${YELLOW}Свободно всего ${DISK_FREE_MB}MB — слишком мало, пропускаем fallocate${NC}"
else
    fallocate -l "${FILL_MB}M" /var/log/syslog.1.gz 2>/dev/null || \
    dd if=/dev/zero of=/var/log/syslog.1.gz bs=1M count="${FILL_MB}" 2>/dev/null || true
    echo -e "  ${GREEN}✓${NC} Создан мусорный файл /var/log/syslog.1.gz (${FILL_MB}MB, резерв ${RESERVE_MB}MB)"
fi

# 2. Останавливаем nginx — он не сможет писать логи
systemctl stop nginx 2>/dev/null || true
echo -e "  ${GREEN}✓${NC} Nginx остановлен"

# 3. Пишем в journald что диск полон (имитация)
echo "disk full simulation" >> /var/log/auth.log 2>/dev/null || true

# 4. Метка
sed -i 's/STATUS=.*/STATUS=broken_disk/' /etc/machine-info.txt 2>/dev/null || true
echo -e "  ${GREEN}✓${NC} Статус обновлён\n"

echo -e "${YELLOW}Кейс активирован. Диск заполнен, nginx упал.${NC}"
echo -e "${YELLOW}Подсказка для преподавателя:${NC}"
echo -e "  Решение: ls -lh /var/log/ → rm /var/log/syslog.1.gz → systemctl start nginx"
