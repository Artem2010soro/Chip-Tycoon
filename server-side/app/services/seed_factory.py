"""Фабрика начального авторитарного состояния нового игрока, дефолтных кланов и лидербордов."""

from __future__ import annotations

import copy
from typing import Any

LEADERBOARD_SEEDS: dict[str, list[tuple[str, str, float]]] = {
    "best_chip": [
        ("LithoMaster", "ASML", 945000.0),
        ("TensorLord", "CORE", 882000.0),
        ("SiliconGod", "NVDA", 819000.0),
        ("CacheArchitect", "TSMC", 744000.0),
        ("CryoDie", "ZERO", 691000.0),
        ("DieShrink2nm", "HESH", 615000.0),
        ("ClockMultiplier", "GRID", 558000.0),
        ("MatrixEngine", "APEX", 497000.0),
    ],
    "dc_power": [
        ("SiliconGod", "NVDA", 4820000.0),
        ("TensorLord", "CORE", 3950000.0),
        ("CryoArchitect", "ZERO", 3410000.0),
        ("WaferKing", "TSMC", 2890000.0),
        ("VoltMaster", "GRID", 2140000.0),
        ("BusOverclock", "HESH", 1750000.0),
        ("Node2nm", "ASML", 1420000.0),
        ("RackCommander", "APEX", 980000.0),
    ],
    "hack_rating": [
        ("ZeroDayGhost", "ROOT", 3140.0),
        ("KernelPanic", "VOID", 2985.0),
        ("FirewallBreaker", "CORE", 2890.0),
        ("PacketStorm", "NVDA", 2742.0),
        ("ExploitCrafter", "HESH", 2618.0),
        ("CipheredBus", "ZERO", 2504.0),
        ("IceWall", "APEX", 2390.0),
        ("DeepProbe", "GRID", 2275.0),
    ],
    "clan_power": [
        ("APEX SILICON", "NVDA", 684000.0),
        ("QUANTUM FOUNDRY", "ASML", 519000.0),
        ("RUSSIA", "HESH", 412000.0),
        ("CRYO CLUSTER", "ZERO", 388000.0),
        ("HIGH VOLTAGE", "GRID", 245000.0),
    ],
}


def build_initial_player_state(player_id: str, nickname: str, locale: str, now_utc: int) -> dict[str, Any]:
    """Создаёт стартовый срез профиля игрока с полной совместимостью контракта GameState."""
    state: dict[str, Any] = {
        "profile": {
            "player_id": player_id,
            "nickname": nickname,
            "free_rename_available": True,
            "rename_cost_crystals": 50,
            "country_code": "RU",
            "country_name": "РОССИЯ",
            "clan_tag": "HESH",
            "clan_name": "RUSSIA",
            "tech_node_label": "7NM",
            "chip_slot_summary": "ЧИП 3 ИЗ 4",
            "datacenter_power": 14200.0,
            "best_chip_score": 9580.0,
            "hack_rating": 1484,
            "created_at_label": "янв. 2027 г.",
            "stats": {
                "best_chip_score": 9580.0,
                "datacenter_power": 14200.0,
                "total_money_earned": 890000000.0,
                "chips_released": 64,
                "max_tech_node": "7NM",
                "playtime_seconds": 19740,
                "researches_completed": 111,
                "started_at_label": "янв. 2027",
            },
            "world_ranks": {
                "hack_rank": 9,
                "hack_top_pct": 2,
                "best_chip_rank": 9,
                "best_chip_top_pct": 5,
                "dc_power_rank": 9,
                "dc_power_top_pct": 4,
                "clan_rank": 3,
                "clan_top_pct": 1,
            },
        },
        "currencies": {"money": 9660000000.0, "crystals": 251, "tech_points": 35},
        "economy": {
            "gross_income_per_min": 91500000.0,
            "electricity_cost_per_min": 8500000.0,
            "net_income_per_min": 83000000.0,
            "boost_multiplier": 2.0,
            "boost_seconds_left": 421,
            "power_used_kw": 4.7,
            "power_limit_kw": 6.7,
            "hall_temp_c": 77.0,
            "throttle_temp_c": 83.0,
            "power_saving_active": False,
            "allocation": {"farm_pct": 65, "firewall_pct": 20, "attack_pct": 15},
            "last_claim_utc": now_utc,
        },
        "settings": {
            "music_volume": 30,
            "sfx_volume": 30,
            "haptics_enabled": True,
            "battery_saver": False,
            "notifications_enabled": True,
            "notify_daily": True,
            "notify_timers": True,
            "notify_clan": True,
            "language": locale or "RU",
            "cloud_linked": False,
            "community_reward_claimed": False,
            "update_channel": "dev",
        },
        "shop": _build_default_shop(),
        "chip_inventory": [
            {
                "chip_id": "inv_cpu_atlas",
                "signature": "sig_7nm_atlas",
                "chip_class": "CPU",
                "model_name": "ATLAS-C6",
                "tech_node": "7NM",
                "grid_size": 4,
                "compute_score": 5240.0,
                "memory_bw_gbps": 410.0,
                "power_watts": 105.0,
                "heat_output_watts": 92.0,
                "tdp_limit_watts": 115.0,
                "local_throttling_pct": 0.0,
                "created_utc": now_utc - 1800,
            },
            {
                "chip_id": "inv_gpu_nova",
                "signature": "sig_7nm_nova",
                "chip_class": "GPU",
                "model_name": "NOVA-G1",
                "tech_node": "7NM",
                "grid_size": 4,
                "compute_score": 9580.0,
                "memory_bw_gbps": 760.0,
                "power_watts": 182.0,
                "heat_output_watts": 168.0,
                "tdp_limit_watts": 185.0,
                "local_throttling_pct": 0.0,
                "created_utc": now_utc - 900,
            },
        ],
        "chip_designer": {
            "selected_class": "CPU",
            "unlocked_classes": ["CPU", "GPU"],
            "grid_size": 4,
            "max_unlocked_grid": 5,
            "draft_name": "TITAN-X4",
            "draft_cells": [
                {"x": 0, "y": 0, "module": "mem_ctrl"},
                {"x": 1, "y": 0, "module": "bus"},
                {"x": 2, "y": 0, "module": "bus"},
                {"x": 3, "y": 0, "module": "mem_ctrl"},
                {"x": 1, "y": 1, "module": "core"},
                {"x": 2, "y": 1, "module": "cache_l1"},
                {"x": 1, "y": 2, "module": "cache_l1"},
                {"x": 2, "y": 2, "module": "core"},
                {"x": 0, "y": 2, "module": "heatsink"},
                {"x": 3, "y": 1, "module": "cache_l2"},
            ],
        },
        "datacenter": _build_default_datacenter(),
        "laboratory": _build_default_laboratory(now_utc),
        "market": _build_default_market(now_utc),
        "pvp": _build_default_pvp(now_utc),
        "clan": _build_default_clan(player_id, nickname, now_utc),
        "pending_afk_report": {},
        "notifications": {
            "market": "emerald",
            "chip_designer": "cyan",
            "datacenter": "",
            "laboratory": "emerald",
            "pvp": "",
            "clans": "emerald",
        },
    }
    return copy.deepcopy(state)


def _build_default_shop() -> dict[str, Any]:
    return {
        "equipped_chip_skin": "skin_chip_default",
        "equipped_rack_skin": "skin_rack_default",
        "offers": [
            {"id": "ad_boost_x2", "kind": "ad_boost", "title": "БУСТ ПРОФИТА ×2", "subtitle": "РЕКЛАМНЫЙ БОНУС · +15 МИН К ТАЙМЕРУ", "reward_text": "×2 ДОХОД ЦОД", "price_label": "▶ РЕКЛАМА (0 💎)", "cost_crystals": 0, "money_grant": 0.0, "crystals_grant": 0, "boost_sec_grant": 900},
            {"id": "cash_pack_small", "kind": "currency_exchange", "title": "ТРАНШ ИНВЕСТОРА", "subtitle": "МГНОВЕННЫЙ ОБМЕН КРИСТАЛЛОВ НА ВАЛЮТУ", "reward_text": "+$1.50B", "price_label": "💎 40", "cost_crystals": 40, "money_grant": 1500000000.0, "crystals_grant": 0, "boost_sec_grant": 0},
            {"id": "cash_pack_mega", "kind": "currency_exchange", "title": "ВЕНЧУРНЫЙ ФОНД ИИ", "subtitle": "КРУПНЫЙ КАПИТАЛ ДЛЯ АПГРЕЙДА ЦОД И ЛАБЫ", "reward_text": "+$6.50B", "price_label": "💎 150", "cost_crystals": 150, "money_grant": 6500000000.0, "crystals_grant": 0, "boost_sec_grant": 0},
            {"id": "iap_crystals_200", "kind": "iap", "title": "КОНТЕЙНЕР КРИСТАЛЛОВ", "subtitle": "STORE BILLING · ВЕРИФИКАЦИЯ ЧЕКА S2S", "reward_text": "+200 💎", "price_label": "STORE +200 💎", "cost_crystals": 0, "money_grant": 0.0, "crystals_grant": 200, "boost_sec_grant": 0},
            {"id": "iap_crystals_600", "kind": "iap", "title": "КРЕМНИЕВЫЙ РЕЗЕРВ", "subtitle": "STORE BILLING · ВЕРИФИКАЦИЯ ЧЕКА S2S", "reward_text": "+600 💎", "price_label": "STORE +600 💎", "cost_crystals": 0, "money_grant": 0.0, "crystals_grant": 600, "boost_sec_grant": 0},
        ],
        "cosmetics": [
            {"id": "skin_chip_default", "slot": "chip", "title": "КРЕМНИЙ STANDARD", "subtitle": "БАЗОВЫЙ ТЕХНИЧЕСКИЙ КОРПУС ЧИПА", "cost_crystals": 0, "owned": True},
            {"id": "skin_chip_obsidian", "slot": "chip", "title": "OBSIDIAN CARBON", "subtitle": "КОРПУС ЧИПА · МАТОВЫЙ ГРАФИТ И ЦИАН", "cost_crystals": 80, "owned": False},
            {"id": "skin_rack_default", "slot": "rack", "title": "СТОЙКА INDUSTRIAL", "subtitle": "СТАНДАРТНОЕ ШАССИ СЕРВЕРНОГО ЗАЛА", "cost_crystals": 0, "owned": True},
            {"id": "skin_rack_cryo", "slot": "rack", "title": "CRYO NEON BLADE", "subtitle": "ОФОРМЛЕНИЕ СТОЕК ЦОД · КРИО-ПОДСВЕТКА", "cost_crystals": 120, "owned": False},
        ],
        "daily_quests": [
            {"id": "q_collect_income", "title": "СИНХРОНИЗАЦИЯ ПОТОКА ЦОД", "subtitle": "Получить пассивный доход от серверного зала", "progress": 1, "target": 1, "reward_crystals": 15, "reward_tech_points": 5, "claimed": False},
            {"id": "q_check_leaderboards", "title": "АНАЛИЗ КОНКУРЕНТОВ", "subtitle": "Открыть глобальные таблицы лидеров", "progress": 0, "target": 1, "reward_crystals": 10, "reward_tech_points": 3, "claimed": False},
            {"id": "q_release_chips", "title": "СЕРИЙНЫЙ ВЫПУСК КРИСТАЛЛОВ", "subtitle": "Спроектировать и выпустить 3 новых чипа", "progress": 1, "target": 3, "reward_crystals": 25, "reward_tech_points": 10, "claimed": False},
            {"id": "q_pvp_hacks", "title": "АУДИТ FIREWALL (PVP)", "subtitle": "Провести 2 тактических взлома вражеских ЦОД", "progress": 0, "target": 2, "reward_crystals": 20, "reward_tech_points": 12, "claimed": False},
            {"id": "q_watch_ads", "title": "ИНВЕСТИЦИОННЫЙ ПАРТНЁР", "subtitle": "Активировать любой бонус Rewarded Ad", "progress": 0, "target": 1, "reward_crystals": 15, "reward_tech_points": 5, "claimed": False},
        ],
    }


def _build_default_datacenter() -> dict[str, Any]:
    return {
        "cpu_control_ghz": 3.07,
        "memory_bw_gbps": 325.0,
        "cpu_bottleneck_pct": 0.0,
        "system_throttling_pct": 0.0,
        "cooling_used_kw": 4.3,
        "cooling_limit_kw": 6.4,
        "allocation_cooldown_until_utc": 0,
        "racks": [
            {"rack_id": "rack_1", "label": "C1", "unlocked": True, "load_pct": 75, "slots": [
                {"slot_index": 0, "unlocked": True, "chip_id": "dc_c1", "chip_class": "CPU", "model_name": "CORE-X4", "compute_score": 4120.0, "power_watts": 95.0},
                {"slot_index": 1, "unlocked": True, "chip_id": "dc_c2", "chip_class": "CPU", "model_name": "CORE-X4", "compute_score": 4120.0, "power_watts": 95.0},
                {"slot_index": 2, "unlocked": True, "chip_id": "dc_g1", "chip_class": "GPU", "model_name": "TENSOR-G2", "compute_score": 5960.0, "power_watts": 165.0},
                {"slot_index": 3, "unlocked": True, "chip_id": "", "chip_class": "", "model_name": "", "compute_score": 0.0, "power_watts": 0.0},
            ]},
            {"rack_id": "rack_2", "label": "C2", "unlocked": True, "load_pct": 67, "slots": [
                {"slot_index": 0, "unlocked": True, "chip_id": "dc_c3", "chip_class": "CPU", "model_name": "VEGA-4X", "compute_score": 4620.0, "power_watts": 88.0},
                {"slot_index": 1, "unlocked": True, "chip_id": "dc_g2", "chip_class": "GPU", "model_name": "NOVA-G1", "compute_score": 6400.0, "power_watts": 170.0},
                {"slot_index": 2, "unlocked": True, "chip_id": "", "chip_class": "", "model_name": "", "compute_score": 0.0, "power_watts": 0.0},
                {"slot_index": 3, "unlocked": False, "chip_id": "", "chip_class": "", "model_name": "", "compute_score": 0.0, "power_watts": 0.0},
            ]},
            {"rack_id": "rack_3", "label": "C3", "unlocked": True, "load_pct": 50, "slots": [
                {"slot_index": 0, "unlocked": True, "chip_id": "dc_c4", "chip_class": "CPU", "model_name": "CORE-S2", "compute_score": 2850.0, "power_watts": 72.0},
                {"slot_index": 1, "unlocked": True, "chip_id": "", "chip_class": "", "model_name": "", "compute_score": 0.0, "power_watts": 0.0},
                {"slot_index": 2, "unlocked": False, "chip_id": "", "chip_class": "", "model_name": "", "compute_score": 0.0, "power_watts": 0.0},
                {"slot_index": 3, "unlocked": False, "chip_id": "", "chip_class": "", "model_name": "", "compute_score": 0.0, "power_watts": 0.0},
            ]},
            {"rack_id": "rack_4", "label": "C4", "unlocked": False, "load_pct": 0, "slots": [
                {"slot_index": i, "unlocked": False, "chip_id": "", "chip_class": "", "model_name": "", "compute_score": 0.0, "power_watts": 0.0}
                for i in range(4)
            ]},
        ],
        "upgrades": [
            {"upgrade_id": "upg_rack_expand", "category": "rack", "title": "ШАССИ СТОЙКИ C4", "level": 3, "max_level": 8, "current_label": "3 СТОЙКИ", "next_label": "4 СТОЙКИ", "description": "Открывает новую вертикальную стойку и +2 слота монтажа", "cost_money": 320000000.0},
            {"upgrade_id": "upg_bus_clock", "category": "rack", "title": "ШИНА ИНТЕРКОННЕКТА", "level": 12, "max_level": 30, "current_label": "3.07 GHz", "next_label": "3.22 GHz", "description": "Повышает пропускную способность CPU → GPU без боттлнека", "cost_money": 185000000.0},
            {"upgrade_id": "upg_psu_grid", "category": "psu", "title": "ВЫСОКОВОЛЬТНЫЙ PSU", "level": 6, "max_level": 25, "current_label": "6.7 kW", "next_label": "8.2 kW", "description": "Добавляет ячейку подстанции и запас мощности энергосети", "cost_money": 240000000.0},
            {"upgrade_id": "upg_psu_tariff", "category": "psu", "title": "КОМПЕНСАТОР РЕАКТИВА", "level": 4, "max_level": 15, "current_label": "-10% СВЕТ", "next_label": "-12% СВЕТ", "description": "Снижает ежеминутный тариф на оплату электроэнергии ЦОД", "cost_money": 210000000.0},
            {"upgrade_id": "upg_cool_chiller", "category": "cooling", "title": "КРИО-ЧИЛЛЕР ЗАЛА", "level": 5, "max_level": 25, "current_label": "6.4 kW", "next_label": "7.9 kW", "description": "Увеличивает теплоотвод радиатора и снижает температуру зала", "cost_money": 260000000.0},
            {"upgrade_id": "upg_cool_airflow", "category": "cooling", "title": "ТУРБИННЫЕ КУЛЕРЫ", "level": 7, "max_level": 20, "current_label": "ПОРОГ 83°C", "next_label": "ПОРОГ 85°C", "description": "Отодвигает порог системного троттлинга стоек", "cost_money": 195000000.0},
        ],
    }


def _build_default_laboratory(now_utc: int) -> dict[str, Any]:
    return {
        "slots": [
            {"slot_index": 1, "unlocked": True, "unlock_cost_crystals": 0, "active_tech_id": "tech_inf_cores", "active_title": "ЭФФЕКТИВНОСТЬ ЯДЕР", "started_utc": now_utc - 340, "ends_utc": now_utc + 962, "instant_finish_crystals": 18},
            {"slot_index": 2, "unlocked": True, "unlock_cost_crystals": 0, "active_tech_id": "", "active_title": "", "started_utc": 0, "ends_utc": 0, "instant_finish_crystals": 0},
            {"slot_index": 3, "unlocked": True, "unlock_cost_crystals": 0, "active_tech_id": "", "active_title": "", "started_utc": 0, "ends_utc": 0, "instant_finish_crystals": 0},
            {"slot_index": 4, "unlocked": False, "unlock_cost_crystals": 120, "active_tech_id": "", "active_title": "", "started_utc": 0, "ends_utc": 0, "instant_finish_crystals": 0},
        ],
        "technologies": [
            {"tech_id": "tech_tpu_arch", "category": "chips_modules", "title": "АРХИТЕКТУРА TPU", "level": 0, "max_level": 1, "current_effect": "ЗАКРЫТО", "next_effect": "ОТКРЫВАЕТ TPU", "description": "Матричные тензорные ускорители для эндгейм ИИ-кластеров", "duration_sec": 2400, "cost_money": 1200000000.0, "cost_tech_points": 12, "in_progress": False},
            {"tech_id": "tech_cache_l3", "category": "chips_modules", "title": "3D V-CACHE МОДУЛИ", "level": 2, "max_level": 5, "current_effect": "+24% СОСЕДСТВО", "next_effect": "+30% СОСЕДСТВО", "description": "Усиливает синергию контакта Кэша L1/L2 с вычислительными ядрами", "duration_sec": 1300, "cost_money": 320000000.0, "cost_tech_points": 4, "in_progress": False},
            {"tech_id": "tech_die_6x6", "category": "grid_slots", "title": "ПОДЛОЖКА 6×6 (5NM)", "level": 1, "max_level": 3, "current_effect": "СЕТКА 5×5", "next_effect": "СЕТКА 6×6", "description": "Расширяет максимальный размер кристалла в Конструкторе чипов", "duration_sec": 1800, "cost_money": 640000000.0, "cost_tech_points": 8, "in_progress": False},
            {"tech_id": "tech_market_slot", "category": "grid_slots", "title": "ТОРГОВЫЙ ШЛЮЗ III", "level": 2, "max_level": 6, "current_effect": "2 СЛОТА РЫНКА", "next_effect": "3 СЛОТА РЫНКА", "description": "Открывает дополнительный торговый слот на глобальном Рынке", "duration_sec": 1100, "cost_money": 290000000.0, "cost_tech_points": 3, "in_progress": False},
            {"tech_id": "tech_immersion_cool", "category": "dc_infra", "title": "ИММЕРСИОННЫЕ ВАННЫ", "level": 1, "max_level": 5, "current_effect": "+25% ОТВОД", "next_effect": "+40% ОТВОД", "description": "Новое поколение жидкостного охлаждения для серверных стоек ЦОД", "duration_sec": 1500, "cost_money": 410000000.0, "cost_tech_points": 5, "in_progress": False},
            {"tech_id": "tech_hv_substation", "category": "dc_infra", "title": "ПОДСТАНЦИЯ 110 КВ", "level": 2, "max_level": 5, "current_effect": "+30% ЛИМИТ PSU", "next_effect": "+45% ЛИМИТ PSU", "description": "Повышает КПД промышленных блоков питания в машинном зале", "duration_sec": 1420, "cost_money": 380000000.0, "cost_tech_points": 5, "in_progress": False},
            {"tech_id": "tech_inf_cores", "category": "infinite", "title": "ЭФФЕКТИВНОСТЬ ЯДЕР", "level": 10, "max_level": 0, "current_effect": "+50%", "next_effect": "+55%", "description": "Бесконечное процентное усиление вычислительной мощи всех ядер", "duration_sec": 1302, "cost_money": 224000000.0, "cost_tech_points": 0, "in_progress": True},
            {"tech_id": "tech_inf_undervolt", "category": "infinite", "title": "ЭНЕРГОЭФФЕКТИВНОСТЬ", "level": 8, "max_level": 0, "current_effect": "-16% Вт", "next_effect": "-18% Вт", "description": "Снижает потребление Ватт и нагрев новых микропроцессоров", "duration_sec": 976, "cost_money": 148000000.0, "cost_tech_points": 0, "in_progress": False},
            {"tech_id": "tech_inf_tdp", "category": "infinite", "title": "ТЕПЛООТВОД КОРПУСА", "level": 10, "max_level": 0, "current_effect": "+30% TDP", "next_effect": "+33% TDP", "description": "Повышает безопасный тепловой пакет всех корпусов чипов", "duration_sec": 1562, "cost_money": 404000000.0, "cost_tech_points": 0, "in_progress": False},
        ],
    }


def _build_default_market(now_utc: int) -> dict[str, Any]:
    return {
        "trend": {},
        "slots": [
            {"slot_index": 1, "unlocked": True, "required_tech_label": "", "chip_id": "mkt_chip_1", "chip_class": "GPU", "model_name": "TENSOR-G2", "compute_score": 8420.0, "power_watts": 168.0, "listed_at_utc": now_utc - 6 * 3600, "age_hours": 6.0, "retention_pct": 100, "trend_matched": True, "income_per_min": 28400000.0},
            {"slot_index": 2, "unlocked": True, "required_tech_label": "", "chip_id": "mkt_chip_2", "chip_class": "CPU", "model_name": "VEGA-OLD", "compute_score": 3400.0, "power_watts": 92.0, "listed_at_utc": now_utc - 38 * 3600, "age_hours": 38.0, "retention_pct": 52, "trend_matched": False, "income_per_min": 7100000.0},
            {"slot_index": 3, "unlocked": False, "required_tech_label": "ЛАБОРАТОРИЯ · ТОРГОВЫЙ ШЛЮЗ III", "chip_id": "", "chip_class": "", "model_name": "", "compute_score": 0.0, "power_watts": 0.0, "listed_at_utc": 0, "age_hours": 0.0, "retention_pct": 100, "trend_matched": False, "income_per_min": 0.0},
        ],
    }


def _build_default_pvp(now_utc: int) -> dict[str, Any]:
    return {
        "hack_rating": 1484,
        "attack_power": 14200.0,
        "attacker_vectors": {"compute": 5600.0, "network": 4500.0, "defense": 4100.0},
        "reroll_cost_money": 50000000.0,
        "selected_exploit_id": "exp_packet_flood",
        "exploits": [
            {"exploit_id": "none", "title": "БЕЗ СКРИПТА", "boost_label": "БАЗОВЫЕ ВЕКТОРЫ", "penalty_label": "БЕЗ РАСХОДА", "stock": 99},
            {"exploit_id": "exp_packet_flood", "title": "PACKET FLOOD v3", "boost_label": "+30% СЕТЬ", "penalty_label": "-15% ЗАЩИТА", "stock": 5},
            {"exploit_id": "exp_thermal_spike", "title": "THERMAL SPIKE", "boost_label": "+30% ВЫЧИСЛ.", "penalty_label": "-15% СЕТЬ", "stock": 4},
            {"exploit_id": "exp_ice_shield", "title": "CRYO FIREWALL", "boost_label": "+30% ЗАЩИТА", "penalty_label": "-15% ВЫЧИСЛ.", "stock": 3},
        ],
        "targets": [
            {"target_id": "tgt_volt", "nickname": "VoltMaster", "clan_tag": "GRID", "hack_rating": 1465, "estimated_dc_power": 13100.0, "vectors": {"compute": 4700.0, "network": 4200.0, "defense": 4200.0}, "reward_money": 310000000.0, "reward_tech_points": 7, "reward_elo": 16},
            {"target_id": "tgt_node", "nickname": "Node2nm", "clan_tag": "ASML", "hack_rating": 1510, "estimated_dc_power": 14900.0, "vectors": {"compute": 5900.0, "network": 4100.0, "defense": 4900.0}, "reward_money": 440000000.0, "reward_tech_points": 10, "reward_elo": 22},
            {"target_id": "tgt_rack", "nickname": "RackCommander", "clan_tag": "APEX", "hack_rating": 1430, "estimated_dc_power": 11800.0, "vectors": {"compute": 4100.0, "network": 3900.0, "defense": 3800.0}, "reward_money": 230000000.0, "reward_tech_points": 5, "reward_elo": 12},
        ],
        "last_battle": {"battle_id": "btl_init_01", "opponent_name": "CipheredBus [ZERO]", "victory": True, "breach_score_pct": 82, "vectors_won": 2, "exploit_used": "PACKET FLOOD v3", "money_delta": 295000000.0, "tech_points_delta": 7, "elo_delta": 17, "occurred_utc": now_utc - 900},
        "defense_log": [
            {"battle_id": "def_01", "opponent_name": "PacketStorm [NVDA]", "victory": True, "breach_score_pct": 34, "vectors_won": 2, "exploit_used": "FIREWALL ОТРАЗИЛ АТАКУ", "money_delta": 0.0, "tech_points_delta": 0, "elo_delta": 8, "occurred_utc": now_utc - 4200},
        ],
    }


def _build_default_clan(player_id: str, nickname: str, now_utc: int) -> dict[str, Any]:
    return {
        "in_clan": True,
        "clan_id": "clan_hesh",
        "clan_tag": "HESH",
        "clan_name": "RUSSIA",
        "player_role": "leader",
        "war_rank": 3,
        "war_ends_at_utc": now_utc + 3 * 86400 + 14 * 3600,
        "clan_dc_power": 412000.0,
        "clan_income_per_min": 64000000.0,
        "personal_weekly_pts": 1150,
        "min_weekly_pts_for_chest": 1000,
        "anti_abuse_chest_locked_this_week": False,
        "qualified_chest_despite_kick": True,
        "qualified_war_rank": 3,
        "members": [
            {"player_id": player_id, "nickname": nickname, "role": "leader", "best_chip_class": "GPU", "best_chip_name": "NOVA-G1", "best_chip_score": 9580.0, "weekly_contribution": 1150, "income_share_pct": 30},
            {"player_id": "plr_bus_02", "nickname": "BusOverclock", "role": "coleader", "best_chip_class": "GPU", "best_chip_name": "TENSOR-K8", "best_chip_score": 12400.0, "weekly_contribution": 1620, "income_share_pct": 25},
            {"player_id": "plr_die_03", "nickname": "DieShrink2nm", "role": "member", "best_chip_class": "CPU", "best_chip_name": "ZENITH-C8", "best_chip_score": 8900.0, "weekly_contribution": 940, "income_share_pct": 20},
            {"player_id": "plr_exp_04", "nickname": "ExploitCrafter", "role": "member", "best_chip_class": "CPU", "best_chip_name": "CORE-V6", "best_chip_score": 7650.0, "weekly_contribution": 810, "income_share_pct": 15},
        ],
        "pool_chips": [
            {"owner_nickname": "BusOverclock", "chip_class": "GPU", "model_name": "TENSOR-K8", "compute_score": 12400.0, "mounted_in_clan_dc": True},
            {"owner_nickname": nickname, "chip_class": "GPU", "model_name": "NOVA-G1", "compute_score": 9580.0, "mounted_in_clan_dc": True},
            {"owner_nickname": "DieShrink2nm", "chip_class": "CPU", "model_name": "ZENITH-C8", "compute_score": 8900.0, "mounted_in_clan_dc": True},
            {"owner_nickname": "ExploitCrafter", "chip_class": "CPU", "model_name": "CORE-V6", "compute_score": 7650.0, "mounted_in_clan_dc": True},
        ],
        "war_standings": [
            {"rank": 1, "clan_tag": "NVDA", "clan_name": "APEX SILICON", "war_score": 684000.0, "chest_tier": "ЗОЛОТОЙ СУНДУК (+500 💎 · +80 Ⓟ)", "is_player_clan": False},
            {"rank": 2, "clan_tag": "ASML", "clan_name": "QUANTUM FOUNDRY", "war_score": 519000.0, "chest_tier": "СЕРЕБРЯНЫЙ СУНДУК (+300 💎 · +50 Ⓟ)", "is_player_clan": False},
            {"rank": 3, "clan_tag": "HESH", "clan_name": "RUSSIA", "war_score": 412000.0, "chest_tier": "БРОНЗОВЫЙ СУНДУК (+180 💎 · +30 Ⓟ)", "is_player_clan": True},
            {"rank": 4, "clan_tag": "ZERO", "clan_name": "CRYO CLUSTER", "war_score": 388000.0, "chest_tier": "ВНЕ ПРИЗОВОЙ ТРОЙКИ", "is_player_clan": False},
        ],
        "recommended": [
            {"clan_id": "clan_hesh", "clan_tag": "HESH", "clan_name": "RUSSIA", "members_count": 14, "min_chip_score": 4000.0, "clan_dc_power": 412000.0, "open_join": True},
            {"clan_id": "clan_nvda", "clan_tag": "NVDA", "clan_name": "APEX SILICON", "members_count": 19, "min_chip_score": 8000.0, "clan_dc_power": 684000.0, "open_join": True},
            {"clan_id": "clan_grid", "clan_tag": "GRID", "clan_name": "HIGH VOLTAGE", "members_count": 11, "min_chip_score": 2500.0, "clan_dc_power": 245000.0, "open_join": True},
        ],
    }
