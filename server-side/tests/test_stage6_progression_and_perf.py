"""Тесты Этапа 6 (US-601, US-602): кривая прогрессии CPU -> GPU -> TPU, техпроцессы 14NM..2NM, ROI, IAP каталог и бюджет Gzip."""

from __future__ import annotations

import gzip
import hashlib
import hmac

from fastapi.testclient import TestClient

from app.core.config import settings
from app.main import app
from app.services.laboratory_service import complete_lab_slot, start_research
from app.services.progression_balance import (
    estimate_chip_payback_minutes,
    evaluate_progression_stage,
    resolve_tech_node_label,
    simulate_reference_progression_tiers,
    sum_infinite_levels,
)
from app.services.seed_factory import build_initial_player_state


def test_tech_node_progression_and_stage_advisor() -> None:
    """Проверяет ступени литографии 14NM -> 7NM -> 5NM -> 3NM -> 2NM и классификацию узких мест ЦОД."""
    assert resolve_tech_node_label(4, ["CPU"]) == "14NM"
    assert resolve_tech_node_label(5, ["CPU", "GPU"]) == "7NM"
    assert resolve_tech_node_label(6, ["CPU", "GPU"]) == "5NM"
    assert resolve_tech_node_label(7, ["CPU", "GPU"]) == "3NM"
    assert resolve_tech_node_label(7, ["CPU", "GPU", "TPU"]) == "2NM"

    early = evaluate_progression_stage(["CPU"], 4, 4200.0, 0.0, 0.0, 0)
    assert early["phase_id"] == "early_cpu"
    assert early["advisor_code"] == "RESEARCH_TPU"

    bn = evaluate_progression_stage(["CPU", "GPU"], 5, 16500.0, 18.4, 0.0, 12)
    assert bn["phase_id"] == "mid_gpu"
    assert bn["advisor_code"] == "CPU_BOTTLENECK"

    thr = evaluate_progression_stage(["CPU", "GPU"], 6, 22000.0, 0.0, 14.2, 20)
    assert thr["advisor_code"] == "INFRA_THROTTLE"

    endgame = evaluate_progression_stage(["CPU", "GPU", "TPU"], 7, 145000.0, 0.0, 0.0, 48)
    assert endgame["phase_id"] == "endgame_tpu"
    assert endgame["tech_node_label"] == "2NM"
    assert endgame["advisor_code"] == "ENDGAME_INFINITE"


def test_progression_curve_cpu_gpu_tpu_monotonicity_and_roi() -> None:
    """Проверяет плавный монотонный рост мощности и адекватное окно ROI на всех 3 этапах игры."""
    tiers = simulate_reference_progression_tiers()
    assert len(tiers) == 3
    c_cpu = float(tiers[0]["eval"]["compute_score"])
    c_gpu = float(tiers[1]["eval"]["compute_score"])
    c_tpu = float(tiers[2]["eval"]["compute_score"])

    assert 3000.0 < c_cpu < c_gpu < c_tpu
    assert c_gpu > c_cpu * 2.5
    assert c_tpu > c_gpu * 2.4

    for item in tiers:
        roi = float(item["roi_min"])
        assert 1.0 <= roi <= 25.0, f"Несбалансированный ROI {roi} мин на фазе {item['tier']}"

    mkt_roi = estimate_chip_payback_minutes(340_000_000.0, 14_000.0, "market", 65, 35)
    dc_roi = estimate_chip_payback_minutes(340_000_000.0, 14_000.0, "datacenter", 65, 0)
    assert mkt_roi == 6.8
    assert dc_roi == 7.6


def test_lab_unlocks_7x7_and_2nm_node_in_player_state() -> None:
    """Проверяет, что прокачка tech_die_6x6 до ур. 3 и tech_tpu_arch переводит профиль игрока на 7x7 и 2NM."""
    now = 1_800_000_000
    state = build_initial_player_state("plr_stage6_test", "SiliconPro", "RU", now)
    state["currencies"]["money"] = 50_000_000_000.0
    state["currencies"]["tech_points"] = 200

    assert sum_infinite_levels(state["laboratory"]) == 28

    for _ in range(2):
        start_research(state, "tech_die_6x6", now)
        slot = next(s for s in state["laboratory"]["slots"] if s["active_tech_id"] == "tech_die_6x6")
        complete_lab_slot(state, slot, now + 3600)

    assert state["chip_designer"]["max_unlocked_grid"] == 7
    assert state["profile"]["tech_node_label"] == "3NM"

    start_research(state, "tech_tpu_arch", now)
    tpu_slot = next(s for s in state["laboratory"]["slots"] if s["active_tech_id"] == "tech_tpu_arch")
    complete_lab_slot(state, tpu_slot, now + 3600)

    assert "TPU" in state["chip_designer"]["unlocked_classes"]
    assert state["profile"]["tech_node_label"] == "2NM"
    assert state["profile"]["stats"]["max_tech_node"] == "2NM"


def test_gzip_network_budget_and_store_iap_catalog() -> None:
    """Проверяет сетевой бюджет Gzip (< 8 KB на bootstrap) и серверную верификацию SKU iap_crystals_200."""
    with TestClient(app) as client:
        auth = client.post(
            "/api/v1/auth/guest",
            json={
                "request_id": "66666661-1111-4111-8111-111111111111",
                "client_utc": 1_800_000_000,
                "device_fingerprint": "stage6_perf_fp_001",
                "platform": "android",
                "locale": "RU",
            },
        ).json()
        token = auth["data"]["access_token"]
        hdrs = {"Authorization": f"Bearer {token}", "Accept-Encoding": "gzip"}

        boot = client.post(
            "/api/v1/economy/bootstrap",
            headers=hdrs,
            json={"request_id": "66666662-2222-4222-8222-222222222222", "client_utc": 1_800_000_005, "payload": {}},
        )
        assert boot.status_code == 200
        assert boot.headers.get("content-encoding") == "gzip"
        compressed_size = len(gzip.compress(boot.content))
        assert compressed_size < 8192, f"Bootstrap Gzip {compressed_size} B превысил мобильный бюджет 8 KB"

        offer_ids = {o["id"] for o in boot.json()["data"]["shop"]["offers"]}
        assert "iap_crystals_200" in offer_ids
        assert "iap_crystals_600" in offer_ids

        p_tok = "gp_stage6_tok_200"
        sig = hmac.new(
            settings.s2s_ad_webhook_secret.encode("utf-8"),
            f"google_play:iap_crystals_200:{p_tok}".encode("utf-8"),
            hashlib.sha256,
        ).hexdigest()
        iap_resp = client.post(
            "/api/v1/monetization/verify-iap",
            headers=hdrs,
            json={
                "request_id": "66666663-3333-4333-8333-333333333333",
                "client_utc": 1_800_000_010,
                "payload": {
                    "store": "google_play",
                    "product_id": "iap_crystals_200",
                    "purchase_token": p_tok,
                    "receipt_signature": sig,
                },
            },
        )
        assert iap_resp.status_code == 200
        assert iap_resp.json()["data"]["granted_crystals"] == 200
