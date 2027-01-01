from uuid import UUID

from fastapi import APIRouter, Header

from app.core.time_utils import utc_now_ts
from app.schemas.common import ApiResponse, CurrencyBalances
from app.schemas.pvp import (
    CombatVectorsDTO,
    ExecuteHackRequest,
    ExploitItemDTO,
    PvpBattleReportDTO,
    PvpMutationResponse,
    PvpStateDTO,
    PvpTargetDTO,
    RerollTargetsRequest,
)

router = APIRouter(prefix="/pvp", tags=["pvp"])


def _build_stub_pvp() -> PvpStateDTO:
    now = utc_now_ts()
    return PvpStateDTO(
        hack_rating=1484,
        attack_power=14200.0,
        attacker_vectors=CombatVectorsDTO(compute=5400.0, network=4600.0, defense=4200.0),
        reroll_cost_money=50000000.0,
        selected_exploit_id="exp_overclock",
        exploits=[
            ExploitItemDTO(
                exploit_id="none",
                title="БЕЗ ЭКСПЛОЙТА",
                boost_label="БАЗОВЫЙ БАЛАНС",
                penalty_label="БЕЗ ШТРАФА",
                stock=99,
            ),
            ExploitItemDTO(
                exploit_id="exp_overclock",
                title="PACKET FLOOD v3",
                boost_label="+30% СЕТЬ",
                penalty_label="-15% ЗАЩИТА",
                stock=4,
            ),
        ],
        targets=[
            PvpTargetDTO(
                target_id="tgt_01",
                nickname="VoltMaster",
                clan_tag="GRID",
                hack_rating=1492,
                estimated_dc_power=13800.0,
                vectors=CombatVectorsDTO(compute=4900.0, network=4100.0, defense=4800.0),
                reward_money=320000000.0,
                reward_tech_points=8,
                reward_elo=18,
            )
        ],
        last_battle=PvpBattleReportDTO(
            battle_id="btl_stub_01",
            opponent_name="Node2nm",
            victory=True,
            breach_score_pct=78,
            vectors_won=2,
            exploit_used="PACKET FLOOD v3",
            money_delta=280000000.0,
            tech_points_delta=7,
            elo_delta=16,
            occurred_utc=now - 600,
        ),
        defense_log=[],
    )


@router.get("", response_model=ApiResponse[PvpStateDTO])
async def get_pvp_state_stub(
    x_request_id: UUID | None = Header(default=None, alias="X-Request-ID"),
) -> ApiResponse[PvpStateDTO]:
    """Стаб получения пула целей, эксплойтов и журнала защит PvP."""
    return ApiResponse.success(data=_build_stub_pvp(), request_id=x_request_id)


@router.post("/reroll", response_model=ApiResponse[PvpMutationResponse])
async def reroll_pvp_targets_stub(body: RerollTargetsRequest) -> ApiResponse[PvpMutationResponse]:
    """Стаб обновления списка противников за Деньги или Rewarded Ad."""
    resp = PvpMutationResponse(
        pvp=_build_stub_pvp(),
        currencies=CurrencyBalances(money=9610000000.0, crystals=251, tech_points=35),
    )
    return ApiResponse.success(data=resp, request_id=body.request_id)


@router.post("/hack", response_model=ApiResponse[PvpMutationResponse])
async def execute_pvp_hack_stub(body: ExecuteHackRequest) -> ApiResponse[PvpMutationResponse]:
    """Стаб проведения тактического взлома ЦОД по 3 боевым векторам."""
    resp = PvpMutationResponse(
        pvp=_build_stub_pvp(),
        currencies=CurrencyBalances(money=9980000000.0, crystals=251, tech_points=43),
    )
    return ApiResponse.success(data=resp, request_id=body.request_id)
