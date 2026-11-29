FROM python:3.13.18-slim-bookworm

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

WORKDIR /app

COPY requirements.txt .
RUN python -m pip install --no-cache-dir -r requirements.txt

COPY app.py database.py surveys.py ideas.py migration.py ./
COPY migrations/ migrations/
COPY templates/ templates/
COPY static/ static/

USER 10001:10001
EXPOSE 8080

CMD ["waitress-serve", "--listen=0.0.0.0:8080", "app:app"]
