from dataclasses import dataclass
from datetime import datetime

GOALS = {"study": "ВКР или учебная работа", "startup": "Стартап", "other": "Другой проект", "unsure": "Пока ищу направление"}
TIMEFRAMES = {"flexible": "Гибкий", "month": "До месяца", "term": "До конца семестра", "long": "Дольше семестра"}
ACTIVITIES = {
    "research": ("Исследовать", "Что тебе особенно нравится выяснять или наблюдать?"),
    "make": ("Создавать", "Что тебе нравится делать своими руками или с помощью инструментов?"),
    "organize": ("Организовывать", "Какой процесс или информацию тебе нравится упорядочивать?"),
    "help": ("Помогать людям", "Чью задачу тебе было бы интересно решить?"),
}
ANSWER_FIELDS = {
    "interests": ("Что интересно сейчас?", "Темы, которыми хотелось бы заняться в проекте."),
    "experience": ("Какой опыт пригодится?", "Навыки, любимые занятия или проекты, которые уже пробовал."),
    "past": ("Какие увлечения хотелось бы вернуть?", "Можно вспомнить то, что увлекало раньше."),
    "detail": ("Что тебе нравится в этом занятии?", "Коротко опиши, какая часть занятия тебе интересна."),
    "own_idea": ("Есть своя идея?", "Коротко опиши её, если хочешь учитывать при подборе."),
}


@dataclass(frozen=True)
class Survey:
    id: int
    goal: str
    answers: dict
    created_at: datetime
    ideas: tuple = ()
    timeframe: str = "flexible"


def read_answers(form):
    goal = form.get("goal", "")
    timeframe = form.get("timeframe", "flexible")
    answers = {key: form.get(key, "").strip() for key in ANSWER_FIELDS}
    answers["activity"] = form.get("activity", "")
    errors = []
    if goal not in GOALS:
        errors.append("goal")
    if not answers["interests"]:
        errors.append("interests")
    if answers["activity"] not in ACTIVITIES:
        errors.append("activity")
    if any(len(value) > 400 for value in answers.values()):
        errors.append("length")
    if timeframe not in TIMEFRAMES:
        errors.append("timeframe")
    return goal, {key: value for key, value in answers.items() if value}, timeframe, errors
