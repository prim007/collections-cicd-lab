"""Add a payment_status field, matching the interview example.

Revision ID: 0002_add_payment_status
Revises: 0001_create_sponsor_payments
"""
from alembic import op
import sqlalchemy as sa

revision = '0002_add_payment_status'
down_revision = '0001_create_sponsor_payments'
branch_labels = None
depends_on = None


def upgrade():
    op.add_column(
        'sponsor_payments',
        sa.Column('payment_status', sa.String(length=30), nullable=False, server_default='PENDING'),
    )


def downgrade():
    op.drop_column('sponsor_payments', 'payment_status')
