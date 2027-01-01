"""Базовый класс DeclarativeBase для моделей SQLAlchemy 2.0."""

from sqlalchemy.orm import DeclarativeBase


class Base(DeclarativeBase):
    """Общий мета-реестр таблиц PostgreSQL 16 для SQLAlchemy и Alembic."""
