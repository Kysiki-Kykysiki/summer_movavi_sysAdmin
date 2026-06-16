#!/bin/bash
# =============================================================================
# break_machine_4.sh — Кейс D: «Права доступа»
#
# Что сломано: скрипт /opt/app/start.sh не запускается из-за прав
#              директория /opt/app принадлежит root, файлы не исполняемые
#              дополнительно: /var/www/html принадлежит root, nginx не может читать
# Симптомы:    ./start.sh: Permission denied
#              nginx возвращает 403 Forbidden на все страницы
# Решение:     ls -la /opt/app → chmod +x, chown student
#              ls -la /var/www/html → chown www-data
# Сложность:   ★★☆ Средне
# =============================================================================

set -e
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; NC='\033[0m'
BOLD='\033[1m'

[[ $EUID -ne 0 ]] && echo -e "${RED}Нужен sudo${NC}" && exit 1

echo -e "\n${BOLD}[BREAK] Машина 4 — Права доступа${NC}\n"

# 1. Создаём приложение которое "не запускается"
mkdir -p /opt/app
cat > /opt/app/start.sh << 'APPEOF'
#!/bin/bash
echo "=== Web App Starting ==="
echo "Listening on port 8080..."
while true; do
    echo "$(date): App is running" >> /opt/app/app.log
    sleep 60
done
APPEOF

cat > /opt/app/config.json << 'CFGEOF'
{
  "port": 8080,
  "host": "0.0.0.0",
  "debug": false,
  "database": "localhost:5432"
}
CFGEOF

cat > /opt/app/README.txt << 'READEOF'
Запуск: ./start.sh
Логи:   ./app.log
Конфиг: ./config.json
READEOF

echo -e "  ${GREEN}✓${NC} Создано приложение /opt/app/"

# 2. Ломаем права — убираем исполняемость и меняем владельца
chmod 644 /opt/app/start.sh        # нет +x
chmod 600 /opt/app/config.json     # нет read для student
chown -R root:root /opt/app        # всё принадлежит root
echo -e "  ${GREEN}✓${NC} Права /opt/app/ сломаны (root:root, no +x)"

# 3. Ломаем nginx — меняем владельца web-директории
mkdir -p /var/www/html
echo "<h1>Hello from Machine 4</h1><p>App is running!</p>" > /var/www/html/index.html
chown -R root:root /var/www/html
chmod 700 /var/www/html
chmod 600 /var/www/html/index.html
echo -e "  ${GREEN}✓${NC} Права /var/www/html/ сломаны (nginx вернёт 403)"

# 4. Nginx должен быть запущен чтобы 403 был виден
systemctl start nginx 2>/dev/null || true

# 5. Метка
sed -i 's/STATUS=.*/STATUS=broken_perms/' /etc/machine-info.txt 2>/dev/null || true
echo ""

echo -e "${YELLOW}Кейс активирован. Два сломанных места:${NC}"
echo -e "  1. /opt/app/start.sh — нет прав на запуск"
echo -e "  2. /var/www/html     — nginx выдаёт 403"
echo ""
echo -e "${YELLOW}Подсказка для преподавателя:${NC}"
echo -e "  ls -la /opt/app/"
echo -e "  sudo chown student:student /opt/app/start.sh"
echo -e "  sudo chmod +x /opt/app/start.sh"
echo -e "  sudo chown -R www-data:www-data /var/www/html"
echo -e "  sudo chmod 755 /var/www/html"
echo -e "  sudo chmod 644 /var/www/html/index.html"
