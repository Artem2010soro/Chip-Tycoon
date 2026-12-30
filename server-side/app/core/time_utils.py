from datetime import datetime, timezone


def utc_now_dt() -> datetime:
    """Возвращает текущее серверное время строго в UTC."""
    return datetime.now(timezone.utc)


def utc_now_ts() -> int:
    """Возвращает серверную Unix-метку времени в секундах (UTC) для расчетов таймеров и AFK."""
    return int(utc_now_dt().timestamp())
