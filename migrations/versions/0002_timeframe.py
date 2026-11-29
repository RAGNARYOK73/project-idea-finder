from alembic import op
import sqlalchemy as sa

revision = "0002_timeframe"
down_revision = "0001_lab5"


def upgrade():
    op.add_column("surveys", sa.Column("timeframe", sa.String(20), nullable=False, server_default="flexible"))


def downgrade():
    op.drop_column("surveys", "timeframe")
