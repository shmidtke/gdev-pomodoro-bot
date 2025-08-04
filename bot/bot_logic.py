import asyncio
import logging
from datetime import datetime, timedelta
from typing import Dict, Optional
from telegram import Update, InlineKeyboardButton, InlineKeyboardMarkup
from telegram.ext import Application, CommandHandler, CallbackQueryHandler, ContextTypes
from bot.config import POMODORO_DURATION, BREAK_DURATION
from bot.database import db_manager

class PomodoroBot:
    def __init__(self):
        self.active_timers: Dict[int, asyncio.Task] = {}
        
    def get_main_keyboard(self) -> InlineKeyboardMarkup:
        """Создает главную клавиатуру с кнопками управления"""
        keyboard = [
            [
                InlineKeyboardButton("▶️ Начать Pomodoro", callback_data="start_pomodoro"),
                InlineKeyboardButton("☕ Перерыв", callback_data="start_break")
            ],
            [
                InlineKeyboardButton("⏹ Остановить", callback_data="stop_session"),
                InlineKeyboardButton("ℹ️ Статус", callback_data="show_status")
            ]
        ]
        return InlineKeyboardMarkup(keyboard)
    
    async def start_command(self, update: Update, context: ContextTypes.DEFAULT_TYPE):
        """Обработчик команды /start"""
        user = update.effective_user
        welcome_text = (
            f"🍅 Добро пожаловать в Pomodoro Bot, {user.first_name}!\n\n"
            "Этот бот поможет вам работать по технике Pomodoro:\n"
            "• 25 минут работы\n"
            "• 5 минут перерыва\n\n"
            "Выберите действие:"
        )
        
        await update.message.reply_text(
            welcome_text,
            reply_markup=self.get_main_keyboard()
        )
        
        logging.info(f"Пользователь {user.id} ({user.username}) запустил бота")
    
    async def pomodoro_command(self, update: Update, context: ContextTypes.DEFAULT_TYPE):
        """Обработчик команды /pomodoro"""
        await self._start_session(update, context, 'pomodoro')
    
    async def break_command(self, update: Update, context: ContextTypes.DEFAULT_TYPE):
        """Обработчик команды /break"""
        await self._start_session(update, context, 'break')
    
    async def stop_command(self, update: Update, context: ContextTypes.DEFAULT_TYPE):
        """Обработчик команды /stop"""
        await self._stop_session(update, context)
    
    async def status_command(self, update: Update, context: ContextTypes.DEFAULT_TYPE):
        """Обработчик команды /status"""
        await self._show_status(update, context)
    
    async def help_command(self, update: Update, context: ContextTypes.DEFAULT_TYPE):
        """Обработчик команды /help"""
        help_text = (
            "🍅 *Pomodoro Bot - Справка*\n\n"
            "*Команды:*\n"
            "/start - Главное меню\n"
            "/pomodoro - Запуск 25-минутной рабочей сессии\n"
            "/break - Запуск 5-минутного перерыва\n"
            "/stop - Остановка текущей сессии\n"
            "/status - Текущий статус и статистика\n"
            "/help - Эта справка\n\n"
            "*Как работает:*\n"
            "1. Запустите Pomodoro сессию (25 мин)\n"
            "2. Сосредоточьтесь на работе\n"
            "3. После уведомления сделайте перерыв (5 мин)\n"
            "4. Повторите цикл\n\n"
            "Вы можете остановить сессию в любой момент командой /stop"
        )
        
        await update.message.reply_text(
            help_text,
            parse_mode='Markdown',
            reply_markup=self.get_main_keyboard()
        )
    
    async def button_callback(self, update: Update, context: ContextTypes.DEFAULT_TYPE):
        """Обработчик нажатий на кнопки"""
        query = update.callback_query
        await query.answer()
        
        user_id = query.from_user.id
        data = query.data
        
        if data == "start_pomodoro":
            await self._start_session(update, context, 'pomodoro', is_callback=True)
        elif data == "start_break":
            await self._start_session(update, context, 'break', is_callback=True)
        elif data == "stop_session":
            await self._stop_session(update, context, is_callback=True)
        elif data == "show_status":
            await self._show_status(update, context, is_callback=True)
    
    async def _start_session(self, update: Update, context: ContextTypes.DEFAULT_TYPE, 
                           session_type: str, is_callback: bool = False):
        """Запускает новую сессию"""
        user = update.effective_user
        user_id = user.id
        username = user.username or user.first_name
        
        # Проверяем, есть ли активная сессия
        active_session = db_manager.get_active_session(user_id)
        if active_session:
            message = "❌ У вас уже есть активная сессия! Сначала остановите её."
            if is_callback:
                await update.callback_query.edit_message_text(
                    message,
                    reply_markup=self.get_main_keyboard()
                )
            else:
                await update.message.reply_text(
                    message,
                    reply_markup=self.get_main_keyboard()
                )
            return
        
        # Останавливаем предыдущий таймер если есть
        if user_id in self.active_timers:
            self.active_timers[user_id].cancel()
            del self.active_timers[user_id]
        
        # Создаем новую сессию в базе данных
        try:
            session_id = db_manager.start_session(user_id, username, session_type)
            
            # Определяем длительность и сообщения
            if session_type == 'pomodoro':
                duration = POMODORO_DURATION
                start_message = "🍅 Pomodoro сессия начата! Сосредоточьтесь на работе.\n⏰ Время: 25 минут"
                end_message = "✅ Pomodoro окончен! Время для перерыва 🍃"
            else:
                duration = BREAK_DURATION
                start_message = "☕ Перерыв начат! Время отдохнуть.\n⏰ Время: 5 минут"
                end_message = "✅ Перерыв окончен! Пора фокусироваться 🍅"
            
            # Отправляем сообщение о начале сессии
            if is_callback:
                await update.callback_query.edit_message_text(
                    start_message,
                    reply_markup=self.get_main_keyboard()
                )
            else:
                await update.message.reply_text(
                    start_message,
                    reply_markup=self.get_main_keyboard()
                )
            
            # Запускаем таймер
            self.active_timers[user_id] = asyncio.create_task(
                self._session_timer(user_id, duration, end_message, context)
            )
            
            logging.info(f"Запущена {session_type} сессия для пользователя {user_id}")
            
        except Exception as e:
            error_message = f"❌ Ошибка при запуске сессии: {str(e)}"
            logging.error(f"Ошибка запуска сессии для пользователя {user_id}: {e}")
            
            if is_callback:
                await update.callback_query.edit_message_text(
                    error_message,
                    reply_markup=self.get_main_keyboard()
                )
            else:
                await update.message.reply_text(
                    error_message,
                    reply_markup=self.get_main_keyboard()
                )
    
    async def _stop_session(self, update: Update, context: ContextTypes.DEFAULT_TYPE, 
                          is_callback: bool = False):
        """Останавливает активную сессию"""
        user_id = update.effective_user.id
        
        # Проверяем, есть ли активная сессия
        active_session = db_manager.get_active_session(user_id)
        if not active_session:
            message = "❌ У вас нет активной сессии."
            if is_callback:
                await update.callback_query.edit_message_text(
                    message,
                    reply_markup=self.get_main_keyboard()
                )
            else:
                await update.message.reply_text(
                    message,
                    reply_markup=self.get_main_keyboard()
                )
            return
        
        # Останавливаем таймер
        if user_id in self.active_timers:
            self.active_timers[user_id].cancel()
            del self.active_timers[user_id]
        
        # Отменяем сессию в базе данных
        db_manager.cancel_session(user_id)
        
        session_type = active_session['session_type']
        message = f"⏹ {'Pomodoro' if session_type == 'pomodoro' else 'Перерыв'} сессия остановлена."
        
        if is_callback:
            await update.callback_query.edit_message_text(
                message,
                reply_markup=self.get_main_keyboard()
            )
        else:
            await update.message.reply_text(
                message,
                reply_markup=self.get_main_keyboard()
            )
        
        logging.info(f"Остановлена сессия для пользователя {user_id}")
    
    async def _show_status(self, update: Update, context: ContextTypes.DEFAULT_TYPE, 
                         is_callback: bool = False):
        """Показывает статус и статистику пользователя"""
        user_id = update.effective_user.id
        
        # Получаем активную сессию
        active_session = db_manager.get_active_session(user_id)
        
        # Получаем статистику
        stats = db_manager.get_user_statistics(user_id)
        
        # Формируем сообщение
        status_text = "📊 *Ваш статус:*\n\n"
        
        if active_session:
            session_type = active_session['session_type']
            start_time = datetime.fromisoformat(active_session['start_time'])
            
            # Вычисляем оставшееся время
            duration = POMODORO_DURATION if session_type == 'pomodoro' else BREAK_DURATION
            elapsed = (datetime.now() - start_time).total_seconds()
            remaining = max(0, duration - elapsed)
            
            remaining_minutes = int(remaining // 60)
            remaining_seconds = int(remaining % 60)
            
            session_name = "🍅 Pomodoro" if session_type == 'pomodoro' else "☕ Перерыв"
            status_text += f"*Активная сессия:* {session_name}\n"
            status_text += f"*Начата:* {start_time.strftime('%H:%M:%S')}\n"
            status_text += f"*Осталось:* {remaining_minutes:02d}:{remaining_seconds:02d}\n\n"
        else:
            status_text += "*Активная сессия:* Нет\n\n"
        
        status_text += "*Статистика:*\n"
        status_text += f"🍅 Завершено Pomodoro: {stats['completed_pomodoros']}\n"
        status_text += f"☕ Завершено перерывов: {stats['completed_breaks']}"
        
        if is_callback:
            await update.callback_query.edit_message_text(
                status_text,
                parse_mode='Markdown',
                reply_markup=self.get_main_keyboard()
            )
        else:
            await update.message.reply_text(
                status_text,
                parse_mode='Markdown',
                reply_markup=self.get_main_keyboard()
            )
    
    async def _session_timer(self, user_id: int, duration: int, end_message: str, 
                           context: ContextTypes.DEFAULT_TYPE):
        """Таймер сессии"""
        try:
            await asyncio.sleep(duration)
            
            # Завершаем сессию в базе данных
            db_manager.complete_session(user_id)
            
            # Отправляем уведомление о завершении
            await context.bot.send_message(
                chat_id=user_id,
                text=end_message,
                reply_markup=self.get_main_keyboard()
            )
            
            # Удаляем таймер из активных
            if user_id in self.active_timers:
                del self.active_timers[user_id]
            
            logging.info(f"Сессия завершена для пользователя {user_id}")
            
        except asyncio.CancelledError:
            logging.info(f"Таймер отменен для пользователя {user_id}")
        except Exception as e:
            logging.error(f"Ошибка в таймере для пользователя {user_id}: {e}")

# Глобальный экземпляр бота
pomodoro_bot = PomodoroBot()
