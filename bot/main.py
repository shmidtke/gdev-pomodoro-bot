#!/usr/bin/env python3
"""
Pomodoro Telegram Bot - Главный файл приложения
"""

import asyncio
import logging
import os
import sys
from datetime import datetime
from telegram.ext import Application, CommandHandler, CallbackQueryHandler
from bot.config import TELEGRAM_BOT_TOKEN, LOG_FILE
from bot.bot_logic import pomodoro_bot
from bot.database import db_manager

def setup_logging():
    """Настройка логирования"""
    # Создаем директорию для логов если не существует
    log_dir = os.path.dirname(LOG_FILE)
    if not os.path.exists(log_dir):
        os.makedirs(log_dir)
    
    # Настройка форматирования
    log_format = '%(asctime)s - %(name)s - %(levelname)s - %(message)s'
    date_format = '%Y-%m-%d %H:%M:%S'
    
    # Настройка логирования в файл и консоль
    logging.basicConfig(
        level=logging.INFO,
        format=log_format,
        datefmt=date_format,
        handlers=[
            logging.FileHandler(LOG_FILE, encoding='utf-8'),
            logging.StreamHandler(sys.stdout)
        ]
    )
    
    # Отключаем избыточное логирование от библиотек
    logging.getLogger('httpx').setLevel(logging.WARNING)
    logging.getLogger('telegram').setLevel(logging.WARNING)
    
    logging.info("=" * 50)
    logging.info("🍅 Pomodoro Bot запускается...")
    logging.info(f"Время запуска: {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}")
    logging.info("=" * 50)

def setup_handlers(application: Application):
    """Настройка обработчиков команд и кнопок"""
    # Команды
    application.add_handler(CommandHandler("start", pomodoro_bot.start_command))
    application.add_handler(CommandHandler("pomodoro", pomodoro_bot.pomodoro_command))
    application.add_handler(CommandHandler("break", pomodoro_bot.break_command))
    application.add_handler(CommandHandler("stop", pomodoro_bot.stop_command))
    application.add_handler(CommandHandler("status", pomodoro_bot.status_command))
    application.add_handler(CommandHandler("help", pomodoro_bot.help_command))
    
    # Обработчик кнопок
    application.add_handler(CallbackQueryHandler(pomodoro_bot.button_callback))
    
    logging.info("Обработчики команд настроены")

async def post_init(application: Application):
    """Действия после инициализации приложения"""
    bot_info = await application.bot.get_me()
    logging.info(f"Бот подключен: @{bot_info.username} ({bot_info.first_name})")
    logging.info(f"Bot ID: {bot_info.id}")

async def post_shutdown(application: Application):
    """Действия при завершении работы"""
    logging.info("Завершение работы бота...")
    
    # Отменяем все активные таймеры
    for user_id, timer in pomodoro_bot.active_timers.items():
        timer.cancel()
        logging.info(f"Отменен таймер для пользователя {user_id}")
    
    pomodoro_bot.active_timers.clear()
    logging.info("Все активные таймеры отменены")

def main():
    """Главная функция"""
    try:
        # Настройка логирования
        setup_logging()
        
        # Проверка токена
        if not TELEGRAM_BOT_TOKEN:
            logging.error("TELEGRAM_BOT_TOKEN не найден в переменных окружения!")
            sys.exit(1)
        
        # Инициализация базы данных
        logging.info("Инициализация базы данных...")
        # db_manager уже инициализирован при импорте
        
        # Создание приложения
        logging.info("Создание Telegram приложения...")
        application = Application.builder().token(TELEGRAM_BOT_TOKEN).build()
        
        # Настройка обработчиков
        setup_handlers(application)
        
        # Настройка хуков
        application.post_init = post_init
        application.post_shutdown = post_shutdown
        
        # Запуск бота
        logging.info("🚀 Запуск бота...")
        logging.info("Для остановки нажмите Ctrl+C")
        
        # Запуск polling
        application.run_polling(
            allowed_updates=['message', 'callback_query'],
            drop_pending_updates=True
        )
        
    except KeyboardInterrupt:
        logging.info("Получен сигнал остановки (Ctrl+C)")
    except Exception as e:
        logging.error(f"Критическая ошибка: {e}", exc_info=True)
        sys.exit(1)
    finally:
        logging.info("🍅 Pomodoro Bot остановлен")

if __name__ == "__main__":
    main()
