#!/bin/bash

# Скрипт деплоя Pomodoro Bot
# Автор: Pomodoro Bot System
# Описание: Полный деплой - установка зависимостей, клонирование репозитория, настройка systemd

set -e  # Остановка при ошибке

# Цвета для вывода
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Функция логирования
log() {
    echo -e "${BLUE}[$(date '+%Y-%m-%d %H:%M:%S')]${NC} $1"
}

error() {
    echo -e "${RED}[ERROR]${NC} $1" >&2
}

success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

info() {
    echo -e "${PURPLE}[INFO]${NC} $1"
}

step() {
    echo -e "${CYAN}[STEP]${NC} $1"
}

# Определяем директории
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"

# Переходим в директорию проекта
cd "$PROJECT_DIR"

# Загружаем переменные окружения
if [ -f ".env" ]; then
    source .env
else
    error "Файл .env не найден!"
    exit 1
fi

# Проверяем обязательные переменные
if [ -z "$SSH_HOST" ] || [ -z "$SSH_USER" ] || [ -z "$PROJECT_DIR" ] || [ -z "$GIT_REPO_URL" ]; then
    error "Не все обязательные переменные заданы в .env:"
    error "SSH_HOST, SSH_USER, PROJECT_DIR, GIT_REPO_URL"
    exit 1
fi

log "🚀 Начинаем полный деплой Pomodoro Bot..."
info "SSH Host: $SSH_HOST"
info "SSH User: $SSH_USER"
info "Remote Dir: $PROJECT_DIR"
info "Git Repo: $GIT_REPO_URL"

# Формируем SSH параметры
SSH_KEY_PARAM=""
if [ -n "$SSH_PRIVATE_KEY_PATH" ]; then
    SSH_KEY_PATH="${SSH_PRIVATE_KEY_PATH/#\~/$HOME}"
    if [ -f "$SSH_KEY_PATH" ]; then
        SSH_KEY_PARAM="-i $SSH_KEY_PATH"
        info "Используется SSH ключ: $SSH_KEY_PATH"
    else
        warning "SSH ключ не найден: $SSH_KEY_PATH"
    fi
fi

SSH_PORT_PARAM=""
if [ -n "$SSH_PORT" ] && [ "$SSH_PORT" != "22" ]; then
    SSH_PORT_PARAM="-p $SSH_PORT"
fi

# Проверяем SSH подключение
step "Проверка SSH подключения..."
ssh $SSH_KEY_PARAM $SSH_PORT_PARAM -o ConnectTimeout=10 -o StrictHostKeyChecking=no "$SSH_USER@$SSH_HOST" "echo 'SSH подключение работает'" || {
    error "Не удается подключиться к серверу по SSH"
    error "Проверьте SSH ключи, хост и права доступа"
    exit 1
}
success "SSH подключение установлено"

# Команды для выполнения на сервере
SERVER_DEPLOY_COMMANDS="
set -e

echo '🔧 Начинаем настройку сервера...'

# Обновляем систему
echo '📦 Обновление системы...'
apt-get update -qq
apt-get upgrade -y -qq

# Устанавливаем необходимые пакеты
echo '📦 Установка необходимых пакетов...'
apt-get install -y -qq python3 python3-pip python3-venv git curl wget htop

# Проверяем версию Python
echo '🐍 Проверка версии Python...'
python3 --version

# Создаем пользователя для бота если не существует
if ! id -u botuser >/dev/null 2>&1; then
    echo '👤 Создание пользователя botuser...'
    useradd -m -s /bin/bash botuser
    usermod -aG sudo botuser
else
    echo '👤 Пользователь botuser уже существует'
fi

# Создаем директорию проекта
echo '📁 Создание директории проекта...'
mkdir -p '$PROJECT_DIR'
chown -R $SSH_USER:$SSH_USER '$PROJECT_DIR'

# Переходим в директорию проекта
cd '$PROJECT_DIR'

# Клонируем или обновляем репозиторий
if [ -d '.git' ]; then
    echo '📥 Обновление существующего репозитория...'
    git fetch origin
    git reset --hard origin/${GIT_BRANCH:-main}
else
    echo '📥 Клонирование репозитория...'
    git clone '$GIT_REPO_URL' .
fi

# Создаем .env файл если не существует
if [ ! -f '.env' ]; then
    echo '⚙️ Создание .env файла...'
    cat > .env << 'EOF'
# === Telegram Bot ===
TELEGRAM_BOT_TOKEN=$TELEGRAM_BOT_TOKEN
TELEGRAM_BOT_USERNAME=$TELEGRAM_BOT_USERNAME

# === SSH Deployment ===
SSH_HOST=$SSH_HOST
SSH_PORT=$SSH_PORT
SSH_USER=$SSH_USER
SSH_PRIVATE_KEY_PATH=$SSH_PRIVATE_KEY_PATH

# === Git Repository ===
GIT_REPO_URL=$GIT_REPO_URL
GIT_BRANCH=$GIT_BRANCH

# === Project ===
PROJECT_DIR=$PROJECT_DIR
EOF
else
    echo '⚙️ Файл .env уже существует'
fi

# Устанавливаем права доступа
echo '🔧 Настройка прав доступа...'
chmod +x scripts/*.sh
chown -R $SSH_USER:$SSH_USER '$PROJECT_DIR'

# Создаем виртуальное окружение и устанавливаем зависимости
echo '🐍 Создание виртуального окружения...'
python3 -m venv venv
source venv/bin/activate
pip install --upgrade pip
pip install -r requirements.txt

echo '✅ Настройка сервера завершена'
"

# Выполняем команды настройки на сервере
step "Выполнение команд настройки на сервере..."
ssh $SSH_KEY_PARAM $SSH_PORT_PARAM -o StrictHostKeyChecking=no "$SSH_USER@$SSH_HOST" "$SERVER_DEPLOY_COMMANDS" || {
    error "Ошибка при настройке сервера"
    exit 1
}

# Создаем systemd сервис
step "Настройка systemd сервиса..."
SYSTEMD_SERVICE="
[Unit]
Description=Pomodoro Telegram Bot
After=network.target
Wants=network.target

[Service]
Type=forking
User=$SSH_USER
Group=$SSH_USER
WorkingDirectory=$PROJECT_DIR
ExecStart=$PROJECT_DIR/scripts/start.sh
ExecStop=$PROJECT_DIR/scripts/stop.sh
ExecReload=$PROJECT_DIR/scripts/restart.sh
Restart=always
RestartSec=10
PIDFile=$PROJECT_DIR/data/bot.pid

# Переменные окружения
Environment=PATH=$PROJECT_DIR/venv/bin:/usr/local/bin:/usr/bin:/bin
Environment=PYTHONPATH=$PROJECT_DIR

# Логирование
StandardOutput=append:$PROJECT_DIR/data/systemd.log
StandardError=append:$PROJECT_DIR/data/systemd.log

[Install]
WantedBy=multi-user.target
"

ssh $SSH_KEY_PARAM $SSH_PORT_PARAM -o StrictHostKeyChecking=no "$SSH_USER@$SSH_HOST" "
echo 'Создание systemd сервиса...'
cat > /etc/systemd/system/pomodoro-bot.service << 'EOF'
$SYSTEMD_SERVICE
EOF

# Перезагружаем systemd и включаем сервис
systemctl daemon-reload
systemctl enable pomodoro-bot.service

echo '✅ Systemd сервис настроен'
" || {
    error "Ошибка при настройке systemd сервиса"
    exit 1
}

# Запускаем бота
step "Запуск бота на сервере..."
ssh $SSH_KEY_PARAM $SSH_PORT_PARAM -o StrictHostKeyChecking=no "$SSH_USER@$SSH_HOST" "
cd '$PROJECT_DIR'

# Останавливаем если запущен
if [ -f 'scripts/stop.sh' ]; then
    bash scripts/stop.sh --force || echo 'Бот не был запущен'
fi

# Запускаем через systemd
systemctl start pomodoro-bot.service

# Проверяем статус
sleep 3
if systemctl is-active --quiet pomodoro-bot.service; then
    echo '✅ Бот запущен через systemd'
    systemctl status pomodoro-bot.service --no-pager -l
else
    echo '❌ Ошибка запуска через systemd'
    systemctl status pomodoro-bot.service --no-pager -l
    exit 1
fi
" || {
    error "Ошибка при запуске бота"
    exit 1
}

# Финальная проверка
step "Финальная проверка деплоя..."
ssh $SSH_KEY_PARAM $SSH_PORT_PARAM -o StrictHostKeyChecking=no "$SSH_USER@$SSH_HOST" "
cd '$PROJECT_DIR'

echo '🔍 Проверка статуса бота...'

# Проверяем PID файл
if [ -f 'data/bot.pid' ]; then
    PID=\$(cat data/bot.pid)
    if ps -p \"\$PID\" > /dev/null 2>&1; then
        echo '✅ Бот работает (PID: '\$PID')'
    else
        echo '❌ Процесс бота не найден'
        exit 1
    fi
else
    echo '❌ PID файл не найден'
    exit 1
fi

# Проверяем systemd сервис
if systemctl is-active --quiet pomodoro-bot.service; then
    echo '✅ Systemd сервис активен'
else
    echo '❌ Systemd сервис не активен'
    exit 1
fi

# Показываем последние строки лога
echo '📋 Последние строки лога:'
tail -n 5 data/bot.log 2>/dev/null || echo 'Лог недоступен'

echo '🎉 Деплой завершен успешно!'
" || {
    warning "Ошибка при финальной проверке"
}

success "🍅 Деплой Pomodoro Bot завершен успешно!"
success "Бот запущен на сервере: $SSH_HOST"
success "Systemd сервис: pomodoro-bot.service"

log "📋 Полезные команды для управления:"
log "  Статус:      ssh $SSH_USER@$SSH_HOST 'systemctl status pomodoro-bot.service'"
log "  Перезапуск:  ssh $SSH_USER@$SSH_HOST 'systemctl restart pomodoro-bot.service'"
log "  Остановка:   ssh $SSH_USER@$SSH_HOST 'systemctl stop pomodoro-bot.service'"
log "  Логи:        ssh $SSH_USER@$SSH_HOST 'tail -f $PROJECT_DIR/data/bot.log'"
log "  Логи systemd: ssh $SSH_USER@$SSH_HOST 'journalctl -u pomodoro-bot.service -f'"

log "🎯 Деплой завершен! Бот готов к работе."
