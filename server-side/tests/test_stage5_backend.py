"""Интеграционные тесты Этапа 5 (Epic 5): PostgreSQL DDL, JWT Auth, идемпотентность request_id, Gzip, Redis ZSET/TTL и 8 сервисов."""

from __future__ import annotations

import hashlib
import hmac
from uuid import uuid4

from fastapi.testclient import TestClient
from sqlalchemy.dialects import postgresql
from sqlalchemy.schema import CreateTable

from app.core.config import settings
from app.db.base import Base
from app.main import create_app
from app.services.monetization_service import sign_s2s_ad_callback


def test_postgresql_sqlalchemy_metadata_and_ddl_compilation() -> None:
    """Проверяет регистрацию всех 8 таблиц PostgreSQL 16 в Base.metadata (скилл db-migrations)."""
    expected_tables = {
        "players",
        "player_wallets",
        "economy_transactions",
        "chip_blueprints",
        "player_world_states",
        "clans",
        "clan_members",
        "clan_weekly_statuses",
    }
    assert expected_tables.issubset(set(Base.metadata.tables.keys()))

    pg_dialect = postgresql.dialect()
    compiled_sql = "\n".join(
        str(CreateTable(table).compile(dialect=pg_dialect))
        for table in Base.metadata.sorted_tables
    )
    assert "JSONB" in compiled_sql
    assert "TIMESTAMP WITH TIME ZONE" in compiled_sql
    assert "ck_player_wallets_non_negative" in compiled_sql
    assert "ck_clan_members_share_pct" in compiled_sql


def test_jwt_guest_auth_platform_bind_and_tamper_rejection() -> None:
    app = create_app()
    with TestClient(app) as client:
        guest_req = {
            "request_id": str(uuid4()),
            "device_fingerprint": "android_pixel9_fp_stage5_test_01",
            "platform": "android",
            "locale": "RU",
        }
        r = client.post("/api/v1/auth/guest", json=guest_req)
        assert r.status_code == 200
        body = r.json()
        assert body["ok"] is True
        token = body["data"]["access_token"]
        player_id = body["data"]["profile"]["player_id"]
        assert body["data"]["is_new_account"] is True

        # Подделанный JWT обязан отклоняться с HTTP 401
        bad_r = client.get("/api/v1/profile", headers={"Authorization": f"Bearer {token}tampered"})
        assert bad_r.status_code == 401
        assert bad_r.json()["ok"] is False

        # Привязка Google Play Games по валидному JWT
        bind_r = client.post(
            "/api/v1/auth/bind-platform",
            headers={"Authorization": f"Bearer {token}"},
            json={
                "request_id": str(uuid4()),
                "payload": {"provider": "google", "platform_token": "gp_oauth_id_token_sample_99"},
            },
        )
        assert bind_r.status_code == 200
        assert bind_r.json()["data"]["cloud_linked"] is True
        assert bind_r.json()["data"]["profile"]["player_id"] == player_id


def test_gzip_bootstrap_and_request_id_idempotency_deduplication() -> None:
    app = create_app()
    with TestClient(app) as client:
        auth = client.post(
            "/api/v1/auth/guest",
            json={"request_id": str(uuid4()), "device_fingerprint": "fp_idem_gzip_test_02"},
        ).json()["data"]
        headers = {"Authorization": f"Bearer {auth['access_token']}", "Accept-Encoding": "gzip"}

        boot = client.post("/api/v1/economy/bootstrap", headers=headers, json={"request_id": str(uuid4())})
        assert boot.status_code == 200
        assert boot.headers.get("content-encoding") == "gzip"
        assert boot.json()["data"]["currencies"]["crystals"] == 251

        # 1-я смена никнейма бесплатна, 2-я стоит 50 кристаллов
        client.post(
            "/api/v1/profile/rename",
            headers=headers,
            json={"request_id": str(uuid4()), "payload": {"new_nickname": "ChipMaster"}},
        )
        shared_req_id = str(uuid4())
        paid_payload = {"request_id": shared_req_id, "payload": {"new_nickname": "SiliconPro"}}

        r1 = client.post("/api/v1/profile/rename", headers=headers, json=paid_payload)
        r2 = client.post("/api/v1/profile/rename", headers=headers, json=paid_payload)
        assert r1.status_code == 200 and r2.status_code == 200
        # Повторный запрос с тем же request_id не списывает ещё 50 кристаллов!
        assert r1.json()["data"]["currencies"]["crystals"] == 201
        assert r2.json()["data"]["currencies"]["crystals"] == 201


def test_lab_tpu_unlock_chip_validator_dc_market_and_leaderboards() -> None:
    app = create_app()
    with TestClient(app) as client:
        auth = client.post(
            "/api/v1/auth/guest",
            json={"request_id": str(uuid4()), "device_fingerprint": "fp_core_loop_test_03"},
        ).json()["data"]
        hdr = {"Authorization": f"Bearer {auth['access_token']}"}

        # Попытка выпустить закрытый TPU до изучения в Лаборатории отклоняется Chip Validator
        tpu_bp = {
            "chip_class": "TPU",
            "model_name": "TENSOR-Z9",
            "grid_size": 4,
            "cells": [
                {"x": 0, "y": 0, "module": "mem_ctrl"},
                {"x": 1, "y": 0, "module": "bus"},
                {"x": 1, "y": 1, "module": "core"},
                {"x": 2, "y": 1, "module": "cache_l2"},
            ],
        }
        locked_fab = client.post(
            "/api/v1/chips/fabricate",
            headers=hdr,
            json={"request_id": str(uuid4()), "payload": {"blueprint": tpu_bp, "target": "datacenter"}},
        )
        assert locked_fab.status_code == 400
        assert locked_fab.json()["error"]["code"] == "CLASS_LOCKED"

        # Изучаем tech_tpu_arch в слоте 2 и завершаем за Кристаллы
        st_lab = client.post(
            "/api/v1/laboratory/start",
            headers=hdr,
            json={"request_id": str(uuid4()), "payload": {"tech_id": "tech_tpu_arch"}},
        )
        assert st_lab.status_code == 200
        sp_lab = client.post(
            "/api/v1/laboratory/speedup",
            headers=hdr,
            json={"request_id": str(uuid4()), "payload": {"slot_index": 2, "mode": "crystals"}},
        )
        assert sp_lab.status_code == 200
        assert "TPU" in sp_lab.json()["data"]["chip_designer"]["unlocked_classes"]

        # Теперь выпуск TPU проходит валидацию и подписывается сервером
        ok_fab = client.post(
            "/api/v1/chips/fabricate",
            headers=hdr,
            json={"request_id": str(uuid4()), "payload": {"blueprint": tpu_bp, "target": "datacenter"}},
        )
        assert ok_fab.status_code == 200
        new_chip = ok_fab.json()["data"]["chip"]
        assert new_chip["signature"].startswith("sig_v1_")
        assert new_chip["compute_score"] > 5000.0

        # Устанавливаем чип в стойку ЦОД и проверяем КД балансировки мощностей
        mnt = client.post(
            "/api/v1/datacenter/mount",
            headers=hdr,
            json={"request_id": str(uuid4()), "payload": {"chip_id": new_chip["chip_id"]}},
        )
        assert mnt.status_code == 200

        al1 = client.post(
            "/api/v1/datacenter/allocation",
            headers=hdr,
            json={"request_id": str(uuid4()), "payload": {"farm_pct": 50, "firewall_pct": 25, "attack_pct": 25}},
        )
        assert al1.status_code == 200
        al2 = client.post(
            "/api/v1/datacenter/allocation",
            headers=hdr,
            json={"request_id": str(uuid4()), "payload": {"farm_pct": 70, "firewall_pct": 15, "attack_pct": 15}},
        )
        assert al2.status_code == 400
        assert al2.json()["error"]["code"] == "ALLOCATION_COOLDOWN"

        # Проверяем лидерборд из Redis Sorted Sets
        lb = client.get("/api/v1/leaderboards/best_chip", headers=hdr)
        assert lb.status_code == 200
        assert lb.json()["data"]["player_entry"]["score"] >= new_chip["compute_score"]


def test_pvp_15m_battle_session_recovery_clans_and_s2s_antifraud() -> None:
    app = create_app()
    with TestClient(app) as client:
        auth = client.post(
            "/api/v1/auth/guest",
            json={"request_id": str(uuid4()), "device_fingerprint": "fp_pvp_clan_s2s_04"},
        ).json()["data"]
        pid = auth["profile"]["player_id"]
        hdr = {"Authorization": f"Bearer {auth['access_token']}"}

        pvp_state = client.get("/api/v1/pvp", headers=hdr).json()["data"]
        target_id = pvp_state["targets"][0]["target_id"]

        # 1. Старт PvP-сессии в Redis (TTL 15м) -> обрыв сети -> восстановление по battle_id
        sess = client.post(
            "/api/v1/pvp/start-session",
            headers=hdr,
            json={"request_id": str(uuid4()), "payload": {"target_id": target_id, "exploit_id": "exp_packet_flood"}},
        ).json()["data"]
        battle_id = sess["battle_id"]
        assert sess["ttl_seconds_left"] > 0

        rec = client.get(f"/api/v1/pvp/session/{battle_id}", headers=hdr)
        assert rec.status_code == 200
        assert rec.json()["data"]["battle_id"] == battle_id

        hack = client.post(
            "/api/v1/pvp/hack",
            headers=hdr,
            json={
                "request_id": str(uuid4()),
                "payload": {"target_id": target_id, "exploit_id": "exp_packet_flood", "battle_id": battle_id},
            },
        )
        assert hack.status_code == 200
        assert hack.json()["data"]["pvp"]["last_battle"]["battle_id"] == battle_id
        # После завершения боя сессия удалена из Redis
        assert client.get(f"/api/v1/pvp/session/{battle_id}", headers=hdr).status_code == 404

        # 2. Валидация суммы долей клана <= 100% и воркер еженедельной выдачи сундуков Топ-3
        bad_share = client.post(
            "/api/v1/clans/shares",
            headers=hdr,
            json={"request_id": str(uuid4()), "payload": {"member_player_id": pid, "income_share_pct": 95}},
        )
        assert bad_share.status_code == 400
        assert bad_share.json()["error"]["code"] == "SHARES_EXCEED_100"

        settle = client.post("/api/v1/clans/weekly-war/settle", json={"request_id": str(uuid4())})
        assert settle.status_code == 200
        assert settle.json()["data"]["chests_awarded"] >= 1

        # Повторное получение сундука заблокировано анти-абьюз флагом
        dup_chest = client.post(
            "/api/v1/clans/mutate",
            headers=hdr,
            json={"request_id": str(uuid4()), "payload": {"action": "claim_chest"}},
        )
        assert dup_chest.status_code == 400
        assert dup_chest.json()["error"]["code"] == "CHEST_WEEKLY_LIMIT"

        # 3. S2S рекламный коллбэк и верификация IAP-чека
        sig = sign_s2s_ad_callback(pid, "lab_skip", "ad_tx_777", 25)
        s2s_ok = client.post(
            "/api/v1/monetization/s2s-ad-callback",
            json={
                "request_id": str(uuid4()),
                "payload": {
                    "player_id": pid,
                    "placement": "lab_skip",
                    "transaction_id": "ad_tx_777",
                    "reward_crystals": 25,
                    "signature": sig,
                },
            },
        )
        assert s2s_ok.status_code == 200
        assert s2s_ok.json()["data"]["granted_crystals"] == 25

        # Повтор той же рекламной транзакции отклоняется (anti-replay 409)
        s2s_dup = client.post(
            "/api/v1/monetization/s2s-ad-callback",
            json={
                "request_id": str(uuid4()),
                "payload": {
                    "player_id": pid,
                    "placement": "lab_skip",
                    "transaction_id": "ad_tx_777",
                    "reward_crystals": 25,
                    "signature": sig,
                },
            },
        )
        assert s2s_dup.status_code == 409

        iap_sig = hmac.new(
            settings.s2s_ad_webhook_secret.encode("utf-8"),
            b"google_play:iap_crystals_600:gp_tok_12345",
            hashlib.sha256,
        ).hexdigest()
        iap_ok = client.post(
            "/api/v1/monetization/verify-iap",
            headers=hdr,
            json={
                "request_id": str(uuid4()),
                "payload": {
                    "store": "google_play",
                    "product_id": "iap_crystals_600",
                    "purchase_token": "gp_tok_12345",
                    "receipt_signature": iap_sig,
                },
            },
        )
        assert iap_ok.status_code == 200
        assert iap_ok.json()["data"]["granted_crystals"] == 600


def test_rate_limiter_protects_clan_creation_endpoint() -> None:
    app = create_app()
    with TestClient(app) as client:
        auth = client.post(
            "/api/v1/auth/guest",
            json={"request_id": str(uuid4()), "device_fingerprint": "fp_ratelimit_test_05"},
        ).json()["data"]
        hdr = {"Authorization": f"Bearer {auth['access_token']}", "X-Forwarded-For": "203.0.113.42"}

        codes: list[int] = []
        for idx in range(6):
            resp = client.post(
                "/api/v1/clans/create",
                headers=hdr,
                json={
                    "request_id": str(uuid4()),
                    "payload": {"clan_tag": f"T{idx}X", "clan_name": f"TEST CLAN {idx}", "min_chip_score": 0.0},
                },
            )
            codes.append(resp.status_code)
        assert 429 in codes
