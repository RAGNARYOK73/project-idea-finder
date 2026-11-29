from pathlib import Path

from alembic import command
from alembic.config import Config
from sqlalchemy import inspect, text

BASELINE = {
    "surveys": {"id", "goal", "created_at", "ideas"},
    "survey_answers": {"survey_id", "question", "answer"},
    "survey_events": {"id", "survey_id", "kind", "created_at", "read_at"},
}


def migrate(engine):
    config = Config()
    config.set_main_option("script_location", Path(__file__).with_name("migrations").as_posix())
    with engine.begin() as connection:
        connection.execute(text("SELECT pg_advisory_xact_lock(32706415)"))
        config.attributes["connection"] = connection
        inspector = inspect(connection)
        tables = set(inspector.get_table_names())
        if "alembic_version" not in tables and tables.intersection(BASELINE):
            for table, expected in BASELINE.items():
                if table not in tables or {column["name"] for column in inspector.get_columns(table)} != expected:
                    raise RuntimeError(f"Unexpected legacy schema for {table}")
            command.stamp(config, "0001_lab5")
        command.upgrade(config, "head")
