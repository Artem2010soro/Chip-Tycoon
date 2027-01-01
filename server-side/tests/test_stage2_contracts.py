from uuid import uuid4

import pytest
from fastapi.testclient import TestClient

from app.main import app
from app.schemas.datacenter import PowerAllocationDTO

client = TestClient(app)


def test_openapi_includes_all_stage2_routes() -> None:
    resp = client.get("/openapi.json")
    assert resp.status_code == 200
    paths = set(resp.json()["paths"].keys())
    expected = {
        "/api/v1/chips/inventory",
        "/api/v1/chips/validate",
        "/api/v1/chips/fabricate",
        "/api/v1/datacenter",
        "/api/v1/datacenter/allocation",
        "/api/v1/datacenter/upgrade",
        "/api/v1/datacenter/mount",
        "/api/v1/laboratory",
        "/api/v1/laboratory/start",
        "/api/v1/laboratory/speedup",
        "/api/v1/laboratory/unlock-slot",
        "/api/v1/market",
        "/api/v1/market/list",
        "/api/v1/market/unlist",
        "/api/v1/pvp",
        "/api/v1/pvp/reroll",
        "/api/v1/pvp/hack",
        "/api/v1/clans",
        "/api/v1/clans/join",
        "/api/v1/clans/create",
        "/api/v1/clans/shares",
    }
    assert expected.issubset(paths)


def test_power_allocation_sum_must_equal_100() -> None:
    valid = PowerAllocationDTO(farm_pct=65, firewall_pct=20, attack_pct=15)
    assert valid.farm_pct + valid.firewall_pct + valid.attack_pct == 100
    with pytest.raises(ValueError):
        PowerAllocationDTO(farm_pct=60, firewall_pct=20, attack_pct=10)


def test_stage2_stub_endpoints_return_valid_envelopes() -> None:
    for get_url in [
        "/api/v1/chips/inventory",
        "/api/v1/datacenter",
        "/api/v1/laboratory",
        "/api/v1/market",
        "/api/v1/pvp",
        "/api/v1/clans",
    ]:
        r = client.get(get_url)
        assert r.status_code == 200
        body = r.json()
        assert body["ok"] is True
        assert body["server_utc"] > 0

    fab = client.post(
        "/api/v1/chips/fabricate",
        json={
            "request_id": str(uuid4()),
            "payload": {
                "blueprint": {
                    "chip_class": "GPU",
                    "model_name": "NOVA-G1",
                    "grid_size": 4,
                    "cells": [{"x": 1, "y": 1, "module": "core", "tier": 1}],
                },
                "target": "datacenter",
            },
        },
    )
    assert fab.status_code == 200
    assert fab.json()["ok"] is True
    assert fab.json()["data"]["chip"]["chip_class"] == "GPU"
