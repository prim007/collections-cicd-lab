"""Create the sponsor_payments table.

Revision ID: 0001_create_sponsor_payments
Revises:
"""
from alembic import op
import sqlalchemy as sa

revision = '0001_create_sponsor_payments'
down_revision = None
branch_labels = None
depends_on = None


def upgrade():
    op.create_table(
        'sponsor_payments',
        sa.Column('id', sa.Integer(), primary_key=True),
        sa.Column('sponsor_reference', sa.String(length=100), nullable=False, unique=True),
    )


def downgrade():
    op.drop_table('sponsor_payments')
