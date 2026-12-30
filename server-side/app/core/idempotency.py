from uuid import UUID


def build_idempotency_key(player_id: str, request_id: UUID) -> str:
    """Ключ дедупликации критических мобильных запросов в Redis."""
    return f"idem:{player_id}:{request_id}"
