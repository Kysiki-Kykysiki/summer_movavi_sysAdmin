#!/bin/bash
# =============================================================================
# break_machine_2.sh — Кейс B: «Сервис упал»
#
# Что сломано: синтаксическая ошибка в конфиге nginx
# Симптомы:    nginx не запускается, journalctl показывает ошибку конфига
# Решение:     nginx -t → найти строку с ошибкой → исправить → systemctl start
# Сложность:   ★☆☆ Легко
# =============================================================================

set -e
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; NC='\033[0m'
BOLD='\033[1m'

[[ $EUID -ne 0 ]] && echo -e "${RED}Нужен sudo${NC}" && exit 1

echo -e "\n${BOLD}[BREAK] Машина 2 — Сервис упал (nginx)${NC}\n"

NGINX_CONF="/etc/nginx/sites-enabled/default"
NGINX_CONF_MAIN="/etc/nginx/nginx.conf"

# Бэкап оригинального конфига
cp /etc/nginx/nginx.conf /etc/nginx/nginx.conf.orig 2>/dev/null || true

# 1. Вносим синтаксическую ошибку в nginx.conf
#    Добавляем строку с опечаткой — лишняя точка с запятой внутри блока events
python3 - << 'PYEOF'
import re

with open('/etc/nginx/nginx.conf', 'r') as f:
    content = f.read()

# Вставляем ошибочную директиву в блок events
broken = content.replace(
    'events {',
    'events {\n\t# TODO: настроить воркеры\n\tworker_connections 1024\n\tuse epoll  # забыл точку с запятой'
)

with open('/etc/nginx/nginx.conf', 'w') as f:
    f.write(broken)
PYEOF

echo -e "  ${GREEN}✓${NC} Внесена ошибка в /etc/nginx/nginx.conf"

# 2. Останавливаем nginx
systemctl stop nginx 2>/dev/null || true
# Отключаем автозапуск чтобы не перезапустился сам
systemctl disable nginx 2>/dev/null || true
echo -e "  ${GREEN}✓${NC} Nginx остановлен и отключён из автозапуска"

# 3. Добавляем в journalctl правдоподобные ошибки через logger
logger -t nginx "2026/05/04 nginx: [emerg] unexpected end of file, expecting \";\" or \"}\" in /etc/nginx/nginx.conf:12"
logger -t nginx "2026/05/04 nginx: configuration file /etc/nginx/nginx.conf test failed"
echo -e "  ${GREEN}✓${NC} Ошибки добавлены в журнал\n"

# 4. Метка
sed -i 's/STATUS=.*/STATUS=broken_nginx/' /etc/machine-info.txt 2>/dev/null || true

echo -e "${YELLOW}Кейс активирован. Nginx упал из-за ошибки конфига.${NC}"
echo -e "${YELLOW}Подсказка для преподавателя:${NC}"
echo -e "  systemctl status nginx"
echo -e "  journalctl -u nginx -n 20"
echo -e "  nginx -t"
echo -e "  nano /etc/nginx/nginx.conf  # убрать строку 'use epoll  # забыл...', добавить ';'"
echo -e "  systemctl enable --now nginx"
