import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.services.pvp_simulator import resolve_hack


class TestPvpSimulatorParity(unittest.TestCase):
    """Parity-тесты тактического боя 3 векторов, эксплойтов и рейтинга ELO (синхронизировано со stage4_smoke_test.gd)."""

    def test_no_exploit_defeat_vs_higher_elo_fortress(self) -> None:
        atk = {"compute": 4600.0, "network": 4200.0, "defense": 4100.0}
        dfn = {"compute": 5100.0, "network": 4000.0, "defense": 4700.0}
        res = resolve_hack(atk, dfn, 1480, 1520, "none", 350000000.0, 9)
        self.assertFalse(res["victory"])
        self.assertEqual(res["vectors_won"], 1)
        self.assertEqual(res["breach_score_pct"], 59)
        self.assertEqual(res["elo_delta"], -14)
        self.assertEqual(res["money_delta"], 0.0)
        self.assertEqual(res["tech_points_delta"], 0)

    def test_thermal_spike_exploit_flips_duel_to_victory(self) -> None:
        atk = {"compute": 4600.0, "network": 4200.0, "defense": 4100.0}
        dfn = {"compute": 5100.0, "network": 4000.0, "defense": 4700.0}
        res = resolve_hack(atk, dfn, 1480, 1520, "exp_thermal_spike", 350000000.0, 9)
        self.assertTrue(res["victory"])
        self.assertEqual(res["vectors_won"], 2)
        self.assertEqual(res["breach_score_pct"], 62)
        self.assertEqual(res["elo_delta"], 18)
        self.assertEqual(res["defender_elo_delta"], -18)
        self.assertEqual(res["money_delta"], 350000000.0)
        self.assertEqual(res["tech_points_delta"], 9)


if __name__ == "__main__":
    unittest.main()
