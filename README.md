# 🍅 Pomodoro Telegram Bot

Telegram-бот для работы по технике Pomodoro с таймерами, статистикой и уведомлениями.

## 📋 Описание

Этот бот поможет вам эффективно работать по технике Pomodoro:
- **25 минут работы** → уведомление о перерыве
- **5 минут перерыва** → уведомление о возвращении к работе
- Статистика завершенных сессий
- Удобное управление через кнопки

## 🎮 Команды

- `/start` - Приветствие и главное меню с кнопками
- `/pomodoro` - Запуск 25-минутной рабочей сессии  
- `/break` - Запуск 5-минутного перерыва
- `/stop` - Остановка текущей сессии
- `/status` - Текущий статус и статистика
- `/help` - Справка по командам

## 🎯 Кнопки управления

```
▶️ Начать Pomodoro    ☕ Перерыв  
⏹ Остановить         ℹ️ Статус
```

## 🚀 Быстрый запуск

### 1. Клонирование проекта
```bash
git clone <your-repo-url>
cd pomodoro_bot_2
```

### 2. Настройка окружения
```bash
# Убедитесь, что .env файл настроен с вашими данными
cat .env
```

### 3. Запуск бота локально
```bash
# Запуск
./scripts/start.sh

# Просмотр логов
tail -f data/bot.log

# Остановка
./scripts/stop.sh
```

### 4. Деплой на сервер
```bash
# Полный деплой (первый раз)
./scripts/deploy.sh

# Обновление и перезапуск
./scripts/restart.sh
```

## 🔧 Структура проекта

```
pomodoro_bot_2/
├── bot/
│   ├── main.py          # Точка входа
│   ├── config.py        # Конфигурация из .env
│   ├── database.py      # Работа с SQLite
│   └── bot_logic.py     # Основная логика бота
├── scripts/
│   ├── start.sh         # Запуск бота
│   ├── stop.sh          # Остановка бота
│   ├── restart.sh       # Перезапуск с Git операциями
│   └── deploy.sh        # Деплой на сервер
├── data/                # База данных и логи (создается автоматически)
├── .env                 # Переменные окружения
├── .gitignore          # Git исключения
├── requirements.txt     # Python зависимости
└── README.md           # Документация
```

## ⚙️ Конфигурация (.env)

```bash
# === Telegram Bot ===
TELEGRAM_BOT_TOKEN=your_bot_token_here
TELEGRAM_BOT_USERNAME=your_bot_username

# === SSH Deployment ===
SSH_HOST=your_server_ip
SSH_PORT=22
SSH_USER=root
SSH_PRIVATE_KEY_PATH=~/ssh/id_rsa

# === Git Repository ===
GIT_REPO_URL=git@github.com:username/repo.git
GIT_BRANCH=main

# === Project ===
PROJECT_DIR=/root/project_name
```

## 📊 База данных

Бот использует SQLite базу данных с таблицей `sessions`:

| Поле | Тип | Описание |
|------|-----|----------|
| id | INTEGER | Primary Key |
| user_id | INTEGER | Telegram ID пользователя |
| username | TEXT | Username пользователя |
| session_type | TEXT | 'pomodoro' или 'break' |
| status | TEXT | 'active', 'completed', 'cancelled' |
| start_time | TIMESTAMP | Время начала сессии |
| end_time | TIMESTAMP | Время завершения сессии |
| created_at | TIMESTAMP | Время создания записи |

## 🛠 Управляющие скрипты

### start.sh
- Создает виртуальное окружение
- Устанавливает зависимости
- Запускает бота в фоне
- Сохраняет PID процесса

### stop.sh
- Останавливает бота по PID
- Поддерживает принудительную остановку (`--force`)
- Очищает PID файлы

### restart.sh
- Останавливает локального бота
- Делает git commit и push
- Подключается к серверу по SSH
- Обновляет код на сервере
- Перезапускает бота на сервере

### deploy.sh
- Полная настройка сервера
- Установка зависимостей
- Клонирование репозитория
- Настройка systemd сервиса
- Запуск бота

## 🔐 SSH настройка

### Создание SSH ключей (если нужно)
```bash
# Создание ключей
ssh-keygen -t rsa -b 4096 -f ~/ssh/id_rsa

# Копирование на сервер
ssh-copy-id -i ~/ssh/id_rsa.pub user@server
```

### Добавление в GitHub (для Git операций)
```bash
# Показать публичный ключ
cat ~/ssh/id_rsa.pub

# Добавить в GitHub: Settings → SSH and GPG keys → New SSH key
```

## 🐧 Systemd сервис

Бот автоматически настраивается как systemd сервис:

```bash
# Статус сервиса
systemctl status pomodoro-bot.service

# Перезапуск
systemctl restart pomodoro-bot.service

# Остановка
systemctl stop pomodoro-bot.service

# Логи
journalctl -u pomodoro-bot.service -f
```

## 📝 Логирование

Бот ведет подробные логи:
- `data/bot.log` - основные логи бота
- `data/systemd.log` - логи systemd сервиса
- Консольный вывод при локальном запуске

## 🔍 Мониторинг

### Проверка статуса локально
```bash
# Статус процесса
./scripts/start.sh  # покажет статус если уже запущен

# Логи в реальном времени
tail -f data/bot.log
```

### Проверка статуса на сервере
```bash
# SSH подключение и проверка
ssh user@server 'systemctl status pomodoro-bot.service'

# Логи на сервере
ssh user@server 'tail -f /path/to/project/data/bot.log'
```

## ⚠️ Устранение неполадок

### Бот не запускается
1. Проверьте токен в `.env`
2. Убедитесь, что Python 3.11+ установлен
3. Проверьте права доступа к скриптам: `chmod +x scripts/*.sh`

### Ошибки SSH
1. Проверьте SSH ключи: `ssh -i ~/ssh/id_rsa user@server`
2. Убедитесь, что ключ добавлен в GitHub
3. Проверьте права доступа к ключам: `chmod 600 ~/ssh/id_rsa`

### Проблемы с Git
1. Проверьте URL репозитория в `.env`
2. Убедитесь, что SSH ключ добавлен в GitHub
3. Проверьте права доступа к репозиторию

### База данных
1. Директория `data/` создается автоматически
2. База SQLite создается при первом запуске
3. Для сброса удалите `data/pomodoro.db`

## 🔄 Обновление

### Локальное обновление
```bash
git pull origin main
./scripts/restart.sh
```

### Обновление на сервере
```bash
# Автоматическое обновление
./scripts/restart.sh

# Или вручную на сервере
ssh user@server 'cd /path/to/project && git pull && systemctl restart pomodoro-bot.service'
```

## 📈 Масштабирование

Для работы с большим количеством пользователей:
1. Используйте PostgreSQL вместо SQLite
2. Настройте Redis для кэширования
3. Используйте webhook вместо polling
4. Настройте мониторинг (Prometheus + Grafana)

## 🤝 Разработка

### Локальная разработка
```bash
# Создание виртуального окружения
python3 -m venv venv
source venv/bin/activate

# Установка зависимостей
pip install -r requirements.txt

# Запуск в режиме разработки
python3 -m bot.main
```

### Тестирование
```bash
# Проверка синтаксиса
python3 -m py_compile bot/*.py

# Проверка конфигурации
python3 -c "from bot.config import *; print('Config OK')"
```

## 📄 Лицензия

MIT License - используйте свободно для личных и коммерческих проектов.

## 🆘 Поддержка

При возникновении проблем:
1. Проверьте логи: `tail -f data/bot.log`
2. Убедитесь, что все переменные в `.env` заполнены
3. Проверьте SSH подключение к серверу
4. Убедитесь, что токен бота действителен

---

**🍅 Удачной работы с Pomodoro Bot!**
