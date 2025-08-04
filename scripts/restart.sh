#!/bin/bash

# Скрипт перезапуска Pomodoro Bot с Git операциями
# Автор: Pomodoro Bot System
# Описание: Останавливает бота, делает git push, обновляет код на сервере и запускает бота

set -e  # Остановка при ошибке

# Цвета для вывода
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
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

log "🔄 Перезапуск Pomodoro Bot с обновлением..."
info "SSH Host: $SSH_HOST"
info "SSH User: $SSH_USER"
info "Remote Dir: $PROJECT_DIR"
info "Git Repo: $GIT_REPO_URL"

# Шаг 1: Остановка локального бота
log "1️⃣ Остановка локального бота..."
if [ -f "$SCRIPT_DIR/stop.sh" ]; then
    bash "$SCRIPT_DIR/stop.sh" || warning "Ошибка при остановке локального бота"
else
    warning "Скрипт stop.sh не найден"
fi

# Шаг 2: Git операции (локально)
log "2️⃣ Выполнение Git операций..."

# Проверяем статус Git
if [ ! -d ".git" ]; then
    warning "Git репозиторий не инициализирован"
    log "Инициализация Git репозитория..."
    git init
    git remote add origin "$GIT_REPO_URL" || true
fi

# Добавляем все изменения
log "Добавление изменений в Git..."
git add .

# Проверяем, есть ли изменения для коммита
if git diff --staged --quiet; then
    info "Нет изменений для коммита"
else
    # Создаем коммит
    COMMIT_MESSAGE="Auto update $(date '+%Y-%m-%d %H:%M:%S')"
    log "Создание коммита: $COMMIT_MESSAGE"
    git commit -m "$COMMIT_MESSAGE"
fi

# Пушим изменения
log "Отправка изменений в репозиторий..."
git push origin "${GIT_BRANCH:-main}" || {
    error "Ошибка при отправке в Git репозиторий"
    error "Проверьте SSH ключи и права доступа к репозиторию"
    exit 1
}
success "Изменения отправлены в репозиторий"

# Шаг 3: SSH подключение и обновление на сервере
log "3️⃣ Подключение к серверу и обновление кода..."

# Формируем SSH команду
SSH_KEY_PARAM=""
if [ -n "$SSH_PRIVATE_KEY_PATH" ]; then
    # Расширяем путь с тильдой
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

# Команды для выполнения на сервере
SERVER_COMMANDS="
set -e
echo '🔄 Обновление кода на сервере...'

# Переходим в директорию проекта
cd '$PROJECT_DIR' || {
    echo '❌ Директория проекта не найдена: $PROJECT_DIR'
    exit 1
}

# Останавливаем бота на сервере
echo '⏹ Остановка бота на сервере...'
if [ -f 'scripts/stop.sh' ]; then
    bash scripts/stop.sh --force || echo '⚠️ Ошибка при остановке бота'
fi

# Обновляем код
echo '📥 Получение обновлений из Git...'
git fetch origin
git reset --hard origin/${GIT_BRANCH:-main}

# Обновляем права доступа к скриптам
echo '🔧 Обновление прав доступа...'
chmod +x scripts/*.sh

# Запускаем бота
echo '🚀 Запуск обновленного бота...'
bash scripts/start.sh

echo '✅ Бот успешно обновлен и запущен на сервере'
"

# Выполняем команды на сервере
log "Выполнение команд на сервере..."
ssh $SSH_KEY_PARAM $SSH_PORT_PARAM -o StrictHostKeyChecking=no "$SSH_USER@$SSH_HOST" "$SERVER_COMMANDS" || {
    error "Ошибка при выполнении команд на сервере"
    error "Проверьте SSH подключение и права доступа"
    exit 1
}

success "🍅 Перезапуск завершен успешно!"
success "Бот обновлен и запущен на сервере: $SSH_HOST"

# Шаг 4: Проверка статуса на сервере
log "4️⃣ Проверка статуса бота на сервере..."
ssh $SSH_KEY_PARAM $SSH_PORT_PARAM -o StrictHostKeyChecking=no "$SSH_USER@$SSH_HOST" "
cd '$PROJECT_DIR'
if [ -f 'data/bot.pid' ]; then
    PID=\$(cat data/bot.pid)
    if ps -p \"\$PID\" > /dev/null 2>&1; then
        echo '✅ Бот работает на сервере (PID: '\$PID')'
        echo '📋 Последние строки лога:'
        tail -n 3 data/bot.log 2>/dev/null || echo 'Лог недоступен'
    else
        echo '❌ Бот не работает на сервере'
        exit 1
    fi
else
    echo '❌ PID файл не найден на сервере'
    exit 1
fi
" || warning "Не удалось проверить статус бота на сервере"

log "🎉 Процесс перезапуска завершен!"
log "Для просмотра логов на сервере: ssh $SSH_USER@$SSH_HOST 'tail -f $PROJECT_DIR/data/bot.log'"
