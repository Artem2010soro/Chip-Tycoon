from fastapi import FastAPI, Request
from fastapi.middleware.gzip import GZipMiddleware
import uuid

app = FastAPI(title="Silicon & Server Tycoon API", version="0.1.0")

# Сжатие всех ответов Gzip
app.add_middleware(GZipMiddleware, minimum_size=500)


# --- Health Check ---

@app.get("/health")
async def health():
    return {"status": "ok", "version": app.version}


# --- Заглушки контрактов API ---
# Эти эндпоинты пока возвращают заглушки.
# Полноценная бизнес-логика появится в соответствующих этапах.


@app.post("/chips/validate")
async def chips_validate(payload: dict, request: Request):
    """Валидация и расчёт чертежа чипа."""
    return {"ok": True, "blueprint": payload}


@app.post("/chips/publish")
async def chips_publish(payload: dict, request: Request):
    """Публикация чипа на рынок."""
    return {"ok": True, "market_slot": 0}


@app.post("/datacenter/install")
async def datacenter_install(payload: dict, request: Request):
    """Установка чипа в стойку ЦОД."""
    return {"ok": True}


@app.post("/datacenter/collect")
async def datacenter_collect(payload: dict, request: Request):
    """Сбор дохода с дата-центра."""
    return {"ok": True, "amount": 0}


@app.post("/datacenter/upgrade_power")
async def datacenter_upgrade_power(payload: dict, request: Request):
    """Апгрейд энергосети ЦОД."""
    return {"ok": True}


@app.post("/datacenter/upgrade_cooling")
async def datacenter_upgrade_cooling(payload: dict, request: Request):
    """Апгрейд охлаждения ЦОД."""
    return {"ok": True}


@app.post("/datacenter/allocation")
async def datacenter_allocation(payload: dict, request: Request):
    """Изменение распределения мощности Фарм/Защита/Атака."""
    return {"ok": True}


@app.post("/economy/collect")
async def economy_collect(payload: dict, request: Request):
    """Сбор дохода с дата-центра."""
    return {"ok": True, "amount": 0}


@app.post("/lab/start")
async def lab_start(payload: dict, request: Request):
    """Запуск исследования (трата денег/техноочков, фиксация start_time/end_time)."""
    return {"ok": True, "research_id": payload.get("research_id", "")}


@app.post("/lab/skip")
async def lab_skip(payload: dict, request: Request):
    """Мгновенное завершение исследования за кристаллы."""
    return {"ok": True, "crystals_spent": 0}


@app.post("/pvp/start")
async def pvp_start(payload: dict, request: Request):
    """Старт сессии взлома."""
    return {"ok": True, "battle_id": str(uuid.uuid4())}


@app.post("/pvp/finish")
async def pvp_finish(payload: dict, request: Request):
    """Завершение сессии взлома."""
    return {"ok": True}


@app.get("/leaderboards/{leaderboard_type}")
async def get_leaderboard(leaderboard_type: str):
    """Таблица лидеров (заглушка)."""
    return {"type": leaderboard_type, "entries": []}