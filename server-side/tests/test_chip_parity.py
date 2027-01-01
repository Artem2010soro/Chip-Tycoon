import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.services.chip_validator import evaluate_chip_blueprint, sign_validated_blueprint


class TestChipValidatorParity(unittest.TestCase):
    """Parity-тесты серверного ChipValidatorService на эталонных чертежах (синхронизировано со stage3_smoke_test.gd)."""

    def test_cpu_balanced_blueprint_parity(self) -> None:
        cells = [
            {"x": 0, "y": 0, "module": "mem_ctrl"},
            {"x": 1, "y": 0, "module": "bus"},
            {"x": 1, "y": 1, "module": "core"},
            {"x": 2, "y": 1, "module": "cache_l1"},
            {"x": 1, "y": 2, "module": "heatsink"},
        ]
        res = evaluate_chip_blueprint("CPU", 4, cells, {})
        self.assertEqual(res["compute_score"], 2251.4)
        self.assertEqual(res["memory_bw_gbps"], 398.0)
        self.assertEqual(res["power_watts"], 49.0)
        self.assertEqual(res["heat_output_watts"], 17.0)
        self.assertEqual(res["tdp_limit_watts"], 95.0)
        self.assertEqual(res["local_throttling_pct"], 0.0)
        self.assertEqual(res["adjacency_bonus_pct"], 22.4)
        self.assertEqual(res["peak_cell_temp_c"], 69.0)
        self.assertEqual(res["thermal_map"]["1:1"], 69.0)

    def test_gpu_overheated_local_throttling_parity(self) -> None:
        cells = [{"x": x, "y": y, "module": "core"} for y in range(3) for x in range(4)]
        res = evaluate_chip_blueprint("GPU", 4, cells, {})
        self.assertEqual(res["compute_score"], 14638.3)
        self.assertEqual(res["memory_bw_gbps"], 84.0)
        self.assertEqual(res["power_watts"], 484.7)
        self.assertEqual(res["heat_output_watts"], 431.4)
        self.assertEqual(res["tdp_limit_watts"], 185.0)
        self.assertEqual(res["local_throttling_pct"], 57.1)
        self.assertEqual(res["adjacency_bonus_pct"], -3.2)
        self.assertEqual(res["peak_cell_temp_c"], 118.0)

    def test_tpu_with_lab_bonuses_parity(self) -> None:
        cells = [
            {"x": 0, "y": 0, "module": "mem_ctrl"},
            {"x": 5, "y": 5, "module": "mem_ctrl"},
            {"x": 1, "y": 1, "module": "bus"},
            {"x": 2, "y": 1, "module": "core"},
            {"x": 3, "y": 1, "module": "cache_l1"},
            {"x": 2, "y": 2, "module": "cache_l2"},
            {"x": 3, "y": 2, "module": "heatsink"},
        ]
        bonuses = {"core_eff_lvl": 10, "cache_syn_lvl": 3, "undervolt_lvl": 5, "package_tdp_lvl": 4, "bus_bw_lvl": 2}
        res = evaluate_chip_blueprint("TPU", 6, cells, bonuses)
        self.assertEqual(res["compute_score"], 20072.4)
        self.assertEqual(res["memory_bw_gbps"], 1918.4)
        self.assertEqual(res["power_watts"], 155.6)
        self.assertEqual(res["heat_output_watts"], 33.7)
        self.assertEqual(res["tdp_limit_watts"], 511.8)
        self.assertEqual(res["local_throttling_pct"], 0.0)
        self.assertEqual(res["adjacency_bonus_pct"], 33.8)
        self.assertEqual(res["peak_cell_temp_c"], 90.5)
        self.assertEqual(res["isolated_blocks"], 2)
        self.assertEqual(res["thermal_map"]["1:1"], 55.1)

    def test_isolated_blocks_and_missing_bus_penalty_parity(self) -> None:
        cells = [
            {"x": 0, "y": 0, "module": "core"},
            {"x": 4, "y": 0, "module": "core"},
            {"x": 0, "y": 4, "module": "core"},
            {"x": 2, "y": 2, "module": "mem_ctrl"},
        ]
        res = evaluate_chip_blueprint("CPU", 5, cells, {})
        self.assertEqual(res["compute_score"], 2248.0)
        self.assertEqual(res["memory_bw_gbps"], 128.4)
        self.assertEqual(res["power_watts"], 75.5)
        self.assertEqual(res["heat_output_watts"], 50.3)
        self.assertEqual(res["adjacency_bonus_pct"], -42.8)
        self.assertEqual(res["isolated_blocks"], 4)
        self.assertFalse(res["has_bus"])
        self.assertEqual(res["thermal_map"]["1:1"], 37.5)

    def test_deterministic_signature_ignores_cell_input_order(self) -> None:
        c1 = [{"x": 2, "y": 1, "module": "core"}, {"x": 0, "y": 0, "module": "bus"}]
        c2 = [{"x": 0, "y": 0, "module": "bus"}, {"x": 2, "y": 1, "module": "core"}]
        self.assertEqual(
            sign_validated_blueprint("CPU", 4, c1, 1800000000),
            sign_validated_blueprint("CPU", 4, c2, 1800000000),
        )


if __name__ == "__main__":
    unittest.main()
