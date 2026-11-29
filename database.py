from sqlalchemy import Column, DateTime, ForeignKey, Integer, MetaData, String, Table, Text, create_engine, func, select
from sqlalchemy.dialects.postgresql import JSONB

from surveys import Survey

metadata = MetaData()
survey_table = Table(
    "surveys", metadata,
    Column("id", Integer, primary_key=True),
    Column("goal", String(30), nullable=False),
    Column("created_at", DateTime(timezone=True), nullable=False, server_default=func.now()),
    Column("ideas", JSONB, nullable=False, server_default="[]"),
)
answer_table = Table(
    "survey_answers", metadata,
    Column("survey_id", ForeignKey("surveys.id", ondelete="CASCADE"), primary_key=True),
    Column("question", String(30), primary_key=True),
    Column("answer", Text, nullable=False),
)


class PostgresStore:
    def __init__(self, database_url):
        self.engine = create_engine(database_url, pool_pre_ping=True)
        metadata.create_all(self.engine)

    def create(self, goal, answers):
        with self.engine.begin() as connection:
            row = connection.execute(
                survey_table.insert().values(goal=goal).returning(survey_table)
            ).mappings().one()
            connection.execute(answer_table.insert(), [
                {"survey_id": row["id"], "question": key, "answer": value}
                for key, value in answers.items()
            ])
            return Survey(row["id"], row["goal"], answers, row["created_at"])

    def list(self):
        return self._read(self._query().order_by(survey_table.c.id.desc()))

    def get(self, survey_id):
        results = self._read(self._query().where(survey_table.c.id == survey_id))
        return results[0] if results else None

    def save_ideas(self, survey_id, ideas):
        with self.engine.begin() as connection:
            connection.execute(survey_table.update().where(survey_table.c.id == survey_id).values(ideas=ideas))

    def _read(self, query):
        with self.engine.connect() as connection:
            return [
                Survey(row.id, row.goal, row.answers, row.created_at, tuple(row.ideas))
                for row in connection.execute(query)
            ]

    @staticmethod
    def _query():
        answers = select(func.jsonb_object_agg(answer_table.c.question, answer_table.c.answer)).where(
            answer_table.c.survey_id == survey_table.c.id
        ).scalar_subquery()
        return select(survey_table, answers.label("answers"))
