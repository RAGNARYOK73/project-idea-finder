# Подбор проектных идей

Информационная система помогает подобрать направление для стартапа с учётом интересов, опыта и целей пользователя. В версии `0.0.1` Flask показывает первую страницу с названием и описанием системы.

## Выбор платформы

| Способ | Выбор | Обоснование |
| --- | --- | --- |
| Чистый Python | Нет | Для анкеты, результатов и сравнения пришлось бы самостоятельно писать маршрутизацию и обработку форм. |
| Python и отдельные библиотеки | Нет | Сборка HTTP-слоя и шаблонов из отдельных компонентов даёт мало преимуществ для небольшого приложения. |
| Python и Flask | Да | Flask даёт маршруты, обработку форм и шаблоны Jinja. Этого достаточно для первой страницы и следующих экранов анкеты и результатов. |
| Готовый продукт WordPress | Нет | Анкета с уточняющими вопросами и выдача персональных идей потребовали бы собственной разработки поверх редактора страниц. |

| Компонент | Версия | Назначение |
| --- | --- | --- |
| Python в Docker | `3.13.18` | Выполняет серверный код. |
| Flask | `3.1.3` | Обрабатывает HTTP-запросы и отрисовывает шаблон. |
| Waitress | `3.0.2` | Запускает приложение на порту `8080`. |

## Запуск

```text
Репозиторий: https://github.com/RAGNARYOK73/project-idea-finder
Pull Request: https://github.com/RAGNARYOK73/project-idea-finder/pull/1
Образ: https://hub.docker.com/r/ragnaryok/project-idea-finder

docker pull ragnaryok/project-idea-finder:0.0.1
docker run --rm -p 8080:8080 ragnaryok/project-idea-finder:0.0.1
```

Страница открывается по адресу `http://localhost:8080`.

## Локальный запуск в Docker

```powershell
docker build -t project-idea-finder:0.0.1 .
docker run --rm -p 8080:8080 project-idea-finder:0.0.1
```

## Локальный запуск на Windows с Python 3.13

```powershell
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
.\.venv\Scripts\waitress-serve.exe --listen=localhost:8080 app:app
```
