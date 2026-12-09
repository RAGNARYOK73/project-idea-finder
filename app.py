import os

from flask import Flask, abort, redirect, render_template, request, url_for

from database import PostgresStore
from ideas import generate_ideas, ModelError
from surveys import ANSWER_FIELDS, GOALS, ACTIVITIES, TIMEFRAMES, read_answers

app = Flask(__name__)
app.config["MAX_CONTENT_LENGTH"] = 24_000
APP_VERSION = "0.0.7"
store = PostgresStore(os.environ["DATABASE_URL"])
ollama_url = os.getenv("OLLAMA_URL", "").strip().rstrip("/")


@app.context_processor
def page_context():
    return {"version": APP_VERSION, "goals": GOALS, "activities": ACTIVITIES, "timeframes": TIMEFRAMES}


@app.get("/")
def home():
    return render_template("index.html")


@app.get("/surveys/new")
def new_survey():
    return render_template("survey_new.html", answer_fields=ANSWER_FIELDS)


@app.post("/surveys/new")
def save_survey():
    goal, answers, timeframe, errors = read_answers(request.form)
    if errors:
        return redirect(url_for("survey_error", reason=errors), code=303)
    survey = store.create(goal, answers, timeframe)
    return redirect(url_for("survey_detail", survey_id=survey.id), code=303)


@app.get("/surveys")
def survey_history():
    query = request.args.get("q", "").strip()[:400]
    timeframe = request.args.get("timeframe", "")
    if timeframe not in TIMEFRAMES:
        timeframe = ""
    search = query.casefold()
    surveys = [
        survey for survey in store.list()
        if (not timeframe or survey.timeframe == timeframe)
        and search in survey.answers.get("interests", "").casefold()
    ]
    return render_template("surveys.html", surveys=surveys, query=query, timeframe=timeframe)


@app.get("/notifications")
def notifications():
    return render_template("notifications.html", events=store.notifications())


@app.post("/notifications/<int:event_id>/read")
def mark_notification_read(event_id):
    if not store.mark_notification_read(event_id):
        abort(404)
    return redirect(url_for("notifications"), code=303)


@app.route("/surveys/<int:survey_id>", methods=["GET", "POST"])
def survey_detail(survey_id):
    survey = store.get(survey_id)
    if survey is None:
        abort(404)
    error = None
    if request.method == "POST":
        if not ollama_url:
            abort(503)
        direction = request.form.get("direction", "initial")
        if direction not in {"initial", "broader", "closer"}:
            abort(400)
        try:
            ideas = generate_ideas(ollama_url, survey, direction)
        except ModelError as exc:
            error = str(exc)
        else:
            store.save_ideas(survey_id, ideas)
            return redirect(url_for("survey_detail", survey_id=survey_id), code=303)
    return render_template(
        "survey_detail.html", survey=survey, answer_fields=ANSWER_FIELDS,
        model_enabled=bool(ollama_url), model_error=error,
    )


@app.get("/surveys/error")
def survey_error():
    messages = {
        "goal": "Выберите цель проекта.",
        "interests": "Укажите, какие темы интересуют вас сейчас.",
        "activity": "Выберите занятие, которое вам ближе.",
        "length": "Сократите текстовые ответы до 400 символов.",
        "timeframe": "Выберите один из предложенных сроков реализации.",
    }
    reasons = [messages[key] for key in dict.fromkeys(request.args.getlist("reason")) if key in messages]
    return render_template("survey_error.html", reasons=reasons or [messages["goal"]]), 422
