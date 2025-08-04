import sqlite3
import os
import logging
from datetime import datetime
from typing import Optional, List, Dict, Any
from bot.config import DATABASE_PATH

class DatabaseManager:
    def __init__(self):
        self.db_path = DATABASE_PATH
        self._ensure_data_directory()
        self._init_database()
    
    def _ensure_data_directory(self):
        """Создает директорию data если она не существует"""
        data_dir = os.path.dirname(self.db_path)
        if not os.path.exists(data_dir):
            os.makedirs(data_dir)
            logging.info(f"Создана директория: {data_dir}")
    
    def _init_database(self):
        """Инициализирует базу данных и создает таблицы"""
        try:
            with sqlite3.connect(self.db_path) as conn:
                cursor = conn.cursor()
                
                # Создаем таблицу sessions
                cursor.execute('''
                    CREATE TABLE IF NOT EXISTS sessions (
                        id INTEGER PRIMARY KEY AUTOINCREMENT,
                        user_id INTEGER NOT NULL,
                        username TEXT,
                        session_type TEXT NOT NULL CHECK (session_type IN ('pomodoro', 'break')),
                        status TEXT NOT NULL CHECK (status IN ('active', 'completed', 'cancelled')),
                        start_time TIMESTAMP NOT NULL,
                        end_time TIMESTAMP,
                        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
                    )
                ''')
                
                # Создаем индексы для оптимизации запросов
                cursor.execute('CREATE INDEX IF NOT EXISTS idx_user_id ON sessions(user_id)')
                cursor.execute('CREATE INDEX IF NOT EXISTS idx_status ON sessions(status)')
                cursor.execute('CREATE INDEX IF NOT EXISTS idx_user_status ON sessions(user_id, status)')
                
                conn.commit()
                logging.info("База данных инициализирована успешно")
                
        except sqlite3.Error as e:
            logging.error(f"Ошибка инициализации базы данных: {e}")
            raise
    
    def start_session(self, user_id: int, username: str, session_type: str) -> int:
        """Начинает новую сессию для пользователя"""
        try:
            with sqlite3.connect(self.db_path) as conn:
                cursor = conn.cursor()
                
                # Сначала завершаем все активные сессии пользователя
                self._cancel_active_sessions(cursor, user_id)
                
                # Создаем новую сессию
                cursor.execute('''
                    INSERT INTO sessions (user_id, username, session_type, status, start_time)
                    VALUES (?, ?, ?, 'active', ?)
                ''', (user_id, username, session_type, datetime.now()))
                
                session_id = cursor.lastrowid
                conn.commit()
                
                logging.info(f"Начата сессия {session_type} для пользователя {user_id} (ID: {session_id})")
                return session_id
                
        except sqlite3.Error as e:
            logging.error(f"Ошибка создания сессии: {e}")
            raise
    
    def complete_session(self, user_id: int) -> bool:
        """Завершает активную сессию пользователя"""
        try:
            with sqlite3.connect(self.db_path) as conn:
                cursor = conn.cursor()
                
                cursor.execute('''
                    UPDATE sessions 
                    SET status = 'completed', end_time = ?
                    WHERE user_id = ? AND status = 'active'
                ''', (datetime.now(), user_id))
                
                updated = cursor.rowcount > 0
                conn.commit()
                
                if updated:
                    logging.info(f"Сессия завершена для пользователя {user_id}")
                
                return updated
                
        except sqlite3.Error as e:
            logging.error(f"Ошибка завершения сессии: {e}")
            return False
    
    def cancel_session(self, user_id: int) -> bool:
        """Отменяет активную сессию пользователя"""
        try:
            with sqlite3.connect(self.db_path) as conn:
                cursor = conn.cursor()
                
                cursor.execute('''
                    UPDATE sessions 
                    SET status = 'cancelled', end_time = ?
                    WHERE user_id = ? AND status = 'active'
                ''', (datetime.now(), user_id))
                
                cancelled = cursor.rowcount > 0
                conn.commit()
                
                if cancelled:
                    logging.info(f"Сессия отменена для пользователя {user_id}")
                
                return cancelled
                
        except sqlite3.Error as e:
            logging.error(f"Ошибка отмены сессии: {e}")
            return False
    
    def get_active_session(self, user_id: int) -> Optional[Dict[str, Any]]:
        """Получает активную сессию пользователя"""
        try:
            with sqlite3.connect(self.db_path) as conn:
                conn.row_factory = sqlite3.Row
                cursor = conn.cursor()
                
                cursor.execute('''
                    SELECT * FROM sessions 
                    WHERE user_id = ? AND status = 'active'
                    ORDER BY start_time DESC
                    LIMIT 1
                ''', (user_id,))
                
                row = cursor.fetchone()
                return dict(row) if row else None
                
        except sqlite3.Error as e:
            logging.error(f"Ошибка получения активной сессии: {e}")
            return None
    
    def get_user_statistics(self, user_id: int) -> Dict[str, int]:
        """Получает статистику пользователя"""
        try:
            with sqlite3.connect(self.db_path) as conn:
                cursor = conn.cursor()
                
                # Количество завершенных Pomodoro сессий
                cursor.execute('''
                    SELECT COUNT(*) FROM sessions 
                    WHERE user_id = ? AND session_type = 'pomodoro' AND status = 'completed'
                ''', (user_id,))
                completed_pomodoros = cursor.fetchone()[0]
                
                # Количество завершенных перерывов
                cursor.execute('''
                    SELECT COUNT(*) FROM sessions 
                    WHERE user_id = ? AND session_type = 'break' AND status = 'completed'
                ''', (user_id,))
                completed_breaks = cursor.fetchone()[0]
                
                return {
                    'completed_pomodoros': completed_pomodoros,
                    'completed_breaks': completed_breaks
                }
                
        except sqlite3.Error as e:
            logging.error(f"Ошибка получения статистики: {e}")
            return {'completed_pomodoros': 0, 'completed_breaks': 0}
    
    def _cancel_active_sessions(self, cursor, user_id: int):
        """Отменяет все активные сессии пользователя (внутренний метод)"""
        cursor.execute('''
            UPDATE sessions 
            SET status = 'cancelled', end_time = ?
            WHERE user_id = ? AND status = 'active'
        ''', (datetime.now(), user_id))
    
    def cleanup_old_sessions(self, days: int = 30):
        """Удаляет старые сессии (старше указанного количества дней)"""
        try:
            with sqlite3.connect(self.db_path) as conn:
                cursor = conn.cursor()
                
                cursor.execute('''
                    DELETE FROM sessions 
                    WHERE created_at < datetime('now', '-{} days')
                '''.format(days))
                
                deleted = cursor.rowcount
                conn.commit()
                
                logging.info(f"Удалено {deleted} старых сессий")
                return deleted
                
        except sqlite3.Error as e:
            logging.error(f"Ошибка очистки старых сессий: {e}")
            return 0

# Глобальный экземпляр менеджера базы данных
db_manager = DatabaseManager()
