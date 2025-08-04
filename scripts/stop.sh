#!/bin/bash

# Скрипт остановки Pomodoro Bot
# Автор: Pomodoro Bot System
# Описание: Останавливает бота по PID с поддержкой принудительной остановки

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
PID_FILE="$PROJECT_DIR/data/bot.pid"

# Параметры
FORCE_KILL=false
TIMEOUT=10

# Обработка аргументов
while [[ $# -gt 0 ]]; do
    case $1 in
        -f|--force)
            FORCE_KILL=true
            shift
            ;;
        -t|--timeout)
            TIMEOUT="$2"
            shift 2
            ;;
        -h|--help)
            echo "Использование: $0 [OPTIONS]"
            echo "Опции:"
            echo "  -f, --force     Принудительная остановка (SIGKILL)"
            echo "  -t, --timeout   Таймаут ожидания в секундах (по умолчанию: 10)"
            echo "  -h, --help      Показать эту справку"
            exit 0
            ;;
        *)
            error "Неизвестный параметр: $1"
            exit 1
            ;;
    esac
done

log "🛑 Остановка Pomodoro Bot..."

# Проверяем наличие PID файла
if [ ! -f "$PID_FILE" ]; then
    warning "PID файл не найден: $PID_FILE"
    
    # Ищем процессы бота по имени
    BOT_PIDS=$(pgrep -f "python.*bot.main" 2>/dev/null || true)
    if [ -n "$BOT_PIDS" ]; then
        warning "Найдены процессы бота без PID файла:"
        echo "$BOT_PIDS" | while read -r pid; do
            warning "PID: $pid"
        done
        
        if [ "$FORCE_KILL" = true ]; then
            log "Принудительная остановка найденных процессов..."
            echo "$BOT_PIDS" | xargs kill -9 2>/dev/null || true
            success "Процессы остановлены принудительно"
        else
            warning "Используйте --force для принудительной остановки"
        fi
    else
        success "Процессы бота не найдены"
    fi
    exit 0
fi

# Читаем PID
BOT_PID=$(cat "$PID_FILE")
log "Найден PID: $BOT_PID"

# Проверяем, что процесс существует
if ! ps -p "$BOT_PID" > /dev/null 2>&1; then
    warning "Процесс с PID $BOT_PID не найден"
    rm -f "$PID_FILE"
    success "PID файл удален"
    exit 0
fi

# Получаем информацию о процессе
PROCESS_INFO=$(ps -p "$BOT_PID" -o pid,ppid,cmd --no-headers 2>/dev/null || echo "")
if [ -n "$PROCESS_INFO" ]; then
    log "Информация о процессе:"
    echo "$PROCESS_INFO"
fi

# Остановка процесса
if [ "$FORCE_KILL" = true ]; then
    log "Принудительная остановка процесса..."
    kill -9 "$BOT_PID" 2>/dev/null || true
    success "Процесс остановлен принудительно (SIGKILL)"
else
    log "Мягкая остановка процесса (SIGTERM)..."
    kill -TERM "$BOT_PID" 2>/dev/null || true
    
    # Ждем завершения процесса
    log "Ожидание завершения процесса (таймаут: ${TIMEOUT}s)..."
    for i in $(seq 1 "$TIMEOUT"); do
        if ! ps -p "$BOT_PID" > /dev/null 2>&1; then
            success "Процесс завершен корректно"
            break
        fi
        
        if [ $i -eq "$TIMEOUT" ]; then
            warning "Процесс не завершился за ${TIMEOUT} секунд"
            log "Принудительная остановка..."
            kill -9 "$BOT_PID" 2>/dev/null || true
            success "Процесс остановлен принудительно"
        else
            echo -n "."
            sleep 1
        fi
    done
    echo
fi

# Удаляем PID файл
if [ -f "$PID_FILE" ]; then
    rm -f "$PID_FILE"
    success "PID файл удален"
fi

# Проверяем, что процесс действительно остановлен
if ps -p "$BOT_PID" > /dev/null 2>&1; then
    error "Процесс все еще работает!"
    exit 1
else
    success "🍅 Pomodoro Bot остановлен успешно"
fi

# Показываем статистику
log "Поиск других процессов бота..."
OTHER_PIDS=$(pgrep -f "python.*bot.main" 2>/dev/null || true)
if [ -n "$OTHER_PIDS" ]; then
    warning "Найдены другие процессы бота:"
    echo "$OTHER_PIDS" | while read -r pid; do
        warning "PID: $pid"
    done
else
    success "Других процессов бота не найдено"
fi
