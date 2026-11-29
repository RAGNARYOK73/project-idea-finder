from dataclasses import dataclass, replace
from datetime import datetime, timezone
from threading import Lock

GOALS = {"study": "ВКР или учебная работа", "startup": "Стартап", "other": "Другой проект", "unsure": "Пока ищу направление"}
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


def read_answers(form):
    goal = form.get("goal", "")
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
    return goal, {key: value for key, value in answers.items() if value}, errors


class SurveyStore:
    def __init__(self):
        self._records = {}
        self._lock = Lock()

    def create(self, goal, answers):
        with self._lock:
            survey = Survey(len(self._records) + 1, goal, answers, datetime.now(timezone.utc))
            self._records[survey.id] = survey
            return survey

    def list(self):
        with self._lock:
            return list(reversed(self._records.values()))

    def get(self, survey_id):
        with self._lock:
            return self._records.get(survey_id)

    def save_ideas(self, survey_id, ideas):
        with self._lock:
            self._records[survey_id] = replace(self._records[survey_id], ideas=tuple(ideas))
