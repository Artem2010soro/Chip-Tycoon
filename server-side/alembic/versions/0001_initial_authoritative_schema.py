"""Initial authoritative PostgreSQL 16 schema (JSONB blueprints, wallets FOR UPDATE, clans).

Revision ID: 0001_initial_schema
Revises: None
Create Date: 2027-01-01 11:15:00
"""

from typing import Sequence, Union

import sqlalchemy as sa
from alembic import op
from sqlalchemy.dialects import postgresql

revision: str = "0001_initial_schema"
down_revision: Union[str, None] = None
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.create_table(
        "players",
        sa.Column("player_id", sa.String(length=64), primary_key=True),
        sa.Column("device_fingerprint", sa.String(length=128), nullable=False),
        sa.Column("google_sub", sa.String(length=128), nullable=True, unique=True),
        sa.Column("apple_sub", sa.String(length=128), nullable=True, unique=True),
        sa.Column("nickname", sa.String(length=16), nullable=False, server_default="Asortini"),
        sa.Column("free_rename_available", sa.Boolean(), nullable=False, server_default=sa.text("true")),
        sa.Column("country_code", sa.String(length=2), nullable=False, server_default="RU"),
        sa.Column("country_name", sa.String(length=32), nullable=False, server_default="РОССИЯ"),
        sa.Column("clan_id", sa.String(length=64), nullable=True),
        sa.Column("clan_tag", sa.String(length=8), nullable=False, server_default=""),
        sa.Column("clan_name", sa.String(length=32), nullable=False, server_default=""),
        sa.Column("tech_node_label", sa.String(length=16), nullable=False, server_default="7NM"),
        sa.Column("datacenter_power", sa.Float(), nullable=False, server_default="14200"),
        sa.Column("best_chip_score", sa.Float(), nullable=False, server_default="9580"),
        sa.Column("hack_rating", sa.Integer(), nullable=False, server_default="1484"),
        sa.Column("stats_json", postgresql.JSONB(astext_type=sa.Text()), nullable=False),
        sa.Column("settings_json", postgresql.JSONB(astext_type=sa.Text()), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False),
    )
    op.create_index("ix_players_device_fingerprint", "players", ["device_fingerprint"], unique=True)
    op.create_index("ix_players_clan_id", "players", ["clan_id"])
    op.create_index("ix_players_hack_rating", "players", ["hack_rating"])

    op.create_table(
        "player_wallets",
        sa.Column(
            "player_id",
            sa.String(length=64),
            sa.ForeignKey("players.player_id", ondelete="CASCADE"),
            primary_key=True,
        ),
        sa.Column("money", sa.Float(), nullable=False, server_default="9660000000"),
        sa.Column("crystals", sa.Integer(), nullable=False, server_default="251"),
        sa.Column("tech_points", sa.Integer(), nullable=False, server_default="35"),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False),
        sa.CheckConstraint(
            "money >= 0 AND crystals >= 0 AND tech_points >= 0",
            name="ck_player_wallets_non_negative",
        ),
    )

    op.create_table(
        "economy_transactions",
        sa.Column("tx_id", postgresql.UUID(as_uuid=True), primary_key=True),
        sa.Column("player_id", sa.String(length=64), nullable=False),
        sa.Column("request_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("action_kind", sa.String(length=48), nullable=False),
        sa.Column("money_delta", sa.Float(), nullable=False, server_default="0"),
        sa.Column("crystals_delta", sa.Integer(), nullable=False, server_default="0"),
        sa.Column("tech_points_delta", sa.Integer(), nullable=False, server_default="0"),
        sa.Column("meta_json", postgresql.JSONB(astext_type=sa.Text()), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
    )
    op.create_index("ix_economy_transactions_request_id", "economy_transactions", ["request_id"])
    op.create_index("ix_economy_tx_player_created", "economy_transactions", ["player_id", "created_at"])

    op.create_table(
        "chip_blueprints",
        sa.Column("chip_id", sa.String(length=64), primary_key=True),
        sa.Column(
            "player_id",
            sa.String(length=64),
            sa.ForeignKey("players.player_id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column("schema_version", sa.Integer(), nullable=False, server_default="1"),
        sa.Column("chip_type", sa.String(length=8), nullable=False),
        sa.Column("model_name", sa.String(length=32), nullable=False),
        sa.Column("tech_node", sa.String(length=16), nullable=False, server_default="7NM"),
        sa.Column("grid_size", sa.Integer(), nullable=False, server_default="4"),
        sa.Column("effective_power", sa.Float(), nullable=False),
        sa.Column("memory_bw_gbps", sa.Float(), nullable=False, server_default="0"),
        sa.Column("wattage", sa.Float(), nullable=False),
        sa.Column("heat_output_watts", sa.Float(), nullable=False, server_default="0"),
        sa.Column("tdp_limit_watts", sa.Float(), nullable=False, server_default="95"),
        sa.Column("tdp_throttle_pct", sa.Float(), nullable=False, server_default="0"),
        sa.Column("signature_hash", sa.String(length=64), nullable=False),
        sa.Column("location", sa.String(length=16), nullable=False, server_default="inventory"),
        sa.Column("blueprint_json", postgresql.JSONB(astext_type=sa.Text()), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
    )
    op.create_index("ix_chip_blueprints_player_loc", "chip_blueprints", ["player_id", "location"])
    op.create_index("ix_chip_blueprints_effective_power", "chip_blueprints", ["effective_power"])
    op.create_index(
        "ix_chip_blueprints_json_gin",
        "chip_blueprints",
        ["blueprint_json"],
        postgresql_using="gin",
    )

    op.create_table(
        "player_world_states",
        sa.Column(
            "player_id",
            sa.String(length=64),
            sa.ForeignKey("players.player_id", ondelete="CASCADE"),
            primary_key=True,
        ),
        sa.Column("economy_json", postgresql.JSONB(astext_type=sa.Text()), nullable=False),
        sa.Column("datacenter_json", postgresql.JSONB(astext_type=sa.Text()), nullable=False),
        sa.Column("chip_designer_json", postgresql.JSONB(astext_type=sa.Text()), nullable=False),
        sa.Column("chip_inventory_json", postgresql.JSONB(astext_type=sa.Text()), nullable=False),
        sa.Column("laboratory_json", postgresql.JSONB(astext_type=sa.Text()), nullable=False),
        sa.Column("market_json", postgresql.JSONB(astext_type=sa.Text()), nullable=False),
        sa.Column("pvp_json", postgresql.JSONB(astext_type=sa.Text()), nullable=False),
        sa.Column("shop_json", postgresql.JSONB(astext_type=sa.Text()), nullable=False),
        sa.Column("pending_afk_json", postgresql.JSONB(astext_type=sa.Text()), nullable=False),
        sa.Column("notifications_json", postgresql.JSONB(astext_type=sa.Text()), nullable=False),
        sa.Column("last_claim_time", sa.DateTime(timezone=True), nullable=False),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False),
    )

    op.create_table(
        "clans",
        sa.Column("clan_id", sa.String(length=64), primary_key=True),
        sa.Column("clan_tag", sa.String(length=8), nullable=False, unique=True),
        sa.Column("clan_name", sa.String(length=32), nullable=False),
        sa.Column("min_chip_score", sa.Float(), nullable=False, server_default="0"),
        sa.Column("open_join", sa.Boolean(), nullable=False, server_default=sa.text("true")),
        sa.Column("clan_dc_power", sa.Float(), nullable=False, server_default="38000"),
        sa.Column("clan_income_per_min", sa.Float(), nullable=False, server_default="58900000"),
        sa.Column("pool_chips_json", postgresql.JSONB(astext_type=sa.Text()), nullable=False),
        sa.Column("war_week_bucket", sa.Integer(), nullable=False, server_default="0"),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False),
    )
    op.create_index("ix_clans_clan_dc_power", "clans", ["clan_dc_power"])

    op.create_table(
        "clan_members",
        sa.Column("id", sa.Integer(), primary_key=True, autoincrement=True),
        sa.Column(
            "clan_id",
            sa.String(length=64),
            sa.ForeignKey("clans.clan_id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column("player_id", sa.String(length=64), nullable=False, unique=True),
        sa.Column("nickname", sa.String(length=16), nullable=False),
        sa.Column("role", sa.String(length=16), nullable=False, server_default="member"),
        sa.Column("best_chip_class", sa.String(length=8), nullable=False, server_default="CPU"),
        sa.Column("best_chip_name", sa.String(length=32), nullable=False, server_default="ATLAS-C4"),
        sa.Column("best_chip_score", sa.Float(), nullable=False, server_default="5000"),
        sa.Column("weekly_contribution", sa.Integer(), nullable=False, server_default="0"),
        sa.Column("income_share_pct", sa.Integer(), nullable=False, server_default="5"),
        sa.Column("joined_at", sa.DateTime(timezone=True), nullable=False),
        sa.CheckConstraint(
            "income_share_pct >= 0 AND income_share_pct <= 100",
            name="ck_clan_members_share_pct",
        ),
    )
    op.create_index("ix_clan_members_clan_id", "clan_members", ["clan_id"])

    op.create_table(
        "clan_weekly_statuses",
        sa.Column("player_id", sa.String(length=64), primary_key=True),
        sa.Column("war_week_bucket", sa.Integer(), nullable=False, server_default="0"),
        sa.Column("personal_weekly_pts", sa.Integer(), nullable=False, server_default="0"),
        sa.Column("qualified_chest_despite_kick", sa.Boolean(), nullable=False, server_default=sa.text("false")),
        sa.Column("qualified_war_rank", sa.Integer(), nullable=False, server_default="4"),
        sa.Column("chest_claimed_this_week", sa.Boolean(), nullable=False, server_default=sa.text("false")),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False),
    )


def downgrade() -> None:
    op.drop_table("clan_weekly_statuses")
    op.drop_index("ix_clan_members_clan_id", table_name="clan_members")
    op.drop_table("clan_members")
    op.drop_index("ix_clans_clan_dc_power", table_name="clans")
    op.drop_table("clans")
    op.drop_table("player_world_states")
    op.drop_index("ix_chip_blueprints_json_gin", table_name="chip_blueprints")
    op.drop_index("ix_chip_blueprints_effective_power", table_name="chip_blueprints")
    op.drop_index("ix_chip_blueprints_player_loc", table_name="chip_blueprints")
    op.drop_table("chip_blueprints")
    op.drop_index("ix_economy_tx_player_created", table_name="economy_transactions")
    op.drop_index("ix_economy_transactions_request_id", table_name="economy_transactions")
    op.drop_table("economy_transactions")
    op.drop_table("player_wallets")
    op.drop_index("ix_players_hack_rating", table_name="players")
    op.drop_index("ix_players_clan_id", table_name="players")
    op.drop_index("ix_players_device_fingerprint", table_name="players")
    op.drop_table("players")
