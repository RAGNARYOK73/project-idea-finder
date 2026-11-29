from sqlalchemy import Column, DateTime, ForeignKey, Integer, MetaData, String, Table, Text, create_engine, func, select
from sqlalchemy.dialects.postgresql import JSONB

from migration import migrate
from surveys import Survey

metadata = MetaData()
survey_table = Table(
    "surveys", metadata,
    Column("id", Integer, primary_key=True),
    Column("goal", String(30), nullable=False),
    Column("created_at", DateTime(timezone=True), nullable=False, server_default=func.now()),
    Column("ideas", JSONB, nullable=False, server_default="[]"),
    Column("timeframe", String(20), nullable=False, server_default="flexible"),
)
answer_table = Table(
    "survey_answers", metadata,
    Column("survey_id", ForeignKey("surveys.id", ondelete="CASCADE"), primary_key=True),
    Column("question", String(30), primary_key=True),
    Column("answer", Text, nullable=False),
)
event_table = Table(
    "survey_events", metadata,
    Column("id", Integer, primary_key=True),
    Column("survey_id", ForeignKey("surveys.id", ondelete="CASCADE"), nullable=False),
    Column("kind", String(30), nullable=False),
    Column("created_at", DateTime(timezone=True), nullable=False, server_default=func.now()),
    Column("read_at", DateTime(timezone=True)),
)


class PostgresStore:
    def __init__(self, database_url):
        self.engine = create_engine(database_url, pool_pre_ping=True)
        migrate(self.engine)

    def create(self, goal, answers, timeframe):
        with self.engine.begin() as connection:
            row = connection.execute(
                survey_table.insert().values(goal=goal, timeframe=timeframe).returning(survey_table)
            ).mappings().one()
            connection.execute(answer_table.insert(), [
                {"survey_id": row["id"], "question": key, "answer": value}
                for key, value in answers.items()
            ])
            connection.execute(event_table.insert().values(survey_id=row["id"], kind="survey_saved"))
            return Survey(row["id"], row["goal"], answers, row["created_at"], timeframe=row["timeframe"])

    def list(self):
        return self._read(self._query().order_by(survey_table.c.id.desc()))

    def get(self, survey_id):
        results = self._read(self._query().where(survey_table.c.id == survey_id))
        return results[0] if results else None

    def save_ideas(self, survey_id, ideas):
        with self.engine.begin() as connection:
            connection.execute(survey_table.update().where(survey_table.c.id == survey_id).values(ideas=ideas))

    def notifications(self):
        query = select(event_table, answer_table.c.answer.label("interests")).join(
            answer_table,
            (answer_table.c.survey_id == event_table.c.survey_id) & (answer_table.c.question == "interests"),
        ).order_by(event_table.c.id.desc())
        with self.engine.connect() as connection:
            return connection.execute(query).mappings().all()

    def mark_notification_read(self, event_id):
        with self.engine.begin() as connection:
            result = connection.execute(
                event_table.update()
                .where(event_table.c.id == event_id)
                .values(read_at=func.coalesce(event_table.c.read_at, func.now()))
            )
            return result.rowcount == 1

    def _read(self, query):
        with self.engine.connect() as connection:
            return [
                Survey(row.id, row.goal, row.answers, row.created_at, tuple(row.ideas), row.timeframe)
                for row in connection.execute(query)
            ]

    @staticmethod
    def _query():
        answers = select(func.jsonb_object_agg(answer_table.c.question, answer_table.c.answer)).where(
            answer_table.c.survey_id == survey_table.c.id
        ).scalar_subquery()
        return select(survey_table, answers.label("answers"))
