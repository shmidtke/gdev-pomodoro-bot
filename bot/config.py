import os
from dotenv import load_dotenv

# Загружаем переменные окружения из .env файла
load_dotenv()

# Telegram Bot настройки
TELEGRAM_BOT_TOKEN = os.getenv('TELEGRAM_BOT_TOKEN')
TELEGRAM_BOT_USERNAME = os.getenv('TELEGRAM_BOT_USERNAME')

# SSH настройки для деплоя
SSH_HOST = os.getenv('SSH_HOST')
SSH_PORT = int(os.getenv('SSH_PORT', 22))
SSH_USER = os.getenv('SSH_USER')
SSH_PRIVATE_KEY_PATH = os.getenv('SSH_PRIVATE_KEY_PATH')

# Git настройки
GIT_REPO_URL = os.getenv('GIT_REPO_URL')
GIT_BRANCH = os.getenv('GIT_BRANCH', 'main')

# Проект настройки
PROJECT_DIR = os.getenv('PROJECT_DIR')

# Настройки Pomodoro
POMODORO_DURATION = 25 * 60  # 25 минут в секундах
BREAK_DURATION = 5 * 60      # 5 минут в секундах

# База данных
DATABASE_PATH = 'data/pomodoro.db'

# Логирование
LOG_FILE = 'data/bot.log'

# Проверяем обязательные переменные
if not TELEGRAM_BOT_TOKEN:
    raise ValueError("TELEGRAM_BOT_TOKEN не найден в .env файле")

if not SSH_HOST:
    raise ValueError("SSH_HOST не найден в .env файле")

if not GIT_REPO_URL:
    raise ValueError("GIT_REPO_URL не найден в .env файле")

if not PROJECT_DIR:
    raise ValueError("PROJECT_DIR не найден в .env файле")
