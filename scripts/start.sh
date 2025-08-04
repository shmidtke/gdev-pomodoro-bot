#!/bin/bash

# Скрипт запуска Pomodoro Bot
# Автор: Pomodoro Bot System
# Описание: Запускает бота с виртуальным окружением и сохраняет PID

set -e  # Остановка при ошибке

# Цвета для вывода
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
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

# Определяем директории
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
VENV_DIR="$PROJECT_DIR/venv"
PID_FILE="$PROJECT_DIR/data/bot.pid"
LOG_FILE="$PROJECT_DIR/data/bot.log"

log "🍅 Запуск Pomodoro Bot..."
log "Директория проекта: $PROJECT_DIR"

# Создаем директорию data если не существует
mkdir -p "$PROJECT_DIR/data"

# Проверяем, не запущен ли уже бот
if [ -f "$PID_FILE" ]; then
    OLD_PID=$(cat "$PID_FILE")
    if ps -p "$OLD_PID" > /dev/null 2>&1; then
        error "Бот уже запущен с PID: $OLD_PID"
        error "Для перезапуска используйте: ./scripts/restart.sh"
        exit 1
    else
        warning "Найден старый PID файл, удаляем..."
        rm -f "$PID_FILE"
    fi
fi

# Переходим в директорию проекта
cd "$PROJECT_DIR"

# Проверяем наличие .env файла
if [ ! -f ".env" ]; then
    error "Файл .env не найден!"
    error "Создайте .env файл на основе .env.template"
    exit 1
fi

# Создаем виртуальное окружение если не существует
if [ ! -d "$VENV_DIR" ]; then
    log "Создание виртуального окружения..."
    python3 -m venv "$VENV_DIR"
    success "Виртуальное окружение создано"
fi

# Активируем виртуальное окружение
log "Активация виртуального окружения..."
source "$VENV_DIR/bin/activate"

# Обновляем pip
log "Обновление pip..."
pip install --upgrade pip > /dev/null 2>&1

# Устанавливаем зависимости
log "Установка зависимостей..."
pip install -r requirements.txt > /dev/null 2>&1
success "Зависимости установлены"

# Проверяем Python модули
log "Проверка модулей Python..."
python3 -c "
import sys
sys.path.insert(0, '.')
try:
    from bot.config import TELEGRAM_BOT_TOKEN
    if not TELEGRAM_BOT_TOKEN:
        raise ValueError('TELEGRAM_BOT_TOKEN не найден')
    print('✅ Конфигурация корректна')
except Exception as e:
    print(f'❌ Ошибка конфигурации: {e}')
    sys.exit(1)
"

if [ $? -ne 0 ]; then
    error "Ошибка в конфигурации бота"
    exit 1
fi

# Запускаем бота в фоне
log "Запуск бота..."
nohup python3 -m bot.main > "$LOG_FILE" 2>&1 &
BOT_PID=$!

# Сохраняем PID
echo "$BOT_PID" > "$PID_FILE"

# Ждем немного и проверяем, что процесс запустился
sleep 2
if ps -p "$BOT_PID" > /dev/null 2>&1; then
    success "🍅 Pomodoro Bot запущен успешно!"
    success "PID: $BOT_PID"
    success "Лог файл: $LOG_FILE"
    success "PID файл: $PID_FILE"
    
    # Показываем последние строки лога
    log "Последние строки лога:"
    tail -n 5 "$LOG_FILE" 2>/dev/null || echo "Лог пока пуст"
    
    log "Для остановки используйте: ./scripts/stop.sh"
    log "Для просмотра логов: tail -f $LOG_FILE"
else
    error "Не удалось запустить бота!"
    error "Проверьте лог файл: $LOG_FILE"
    rm -f "$PID_FILE"
    exit 1
fi
