import sys
import unittest
from pathlib import Path
from unittest.mock import Mock, patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "src"))
import sht31


class SHT31Tests(unittest.TestCase):
    def test_datasheet_crc(self):
        self.assertEqual(sht31.crc8(bytes.fromhex("beef")), 0x92)

    def test_measurement(self):
        device = Mock()
        device.write.return_value = 2
        device.read.return_value = bytes.fromhex("6666 93 8000 a2")
        with patch.object(sht31.time, "sleep") as wait:
            temp, rh = sht31.measure(device)
        device.write.assert_called_once_with(b"\x24\x00")
        wait.assert_called_once_with(0.020)
        device.read.assert_called_once_with(6)
        self.assertEqual(temp, 25)
        self.assertAlmostEqual(rh, 50, places=2)

    def test_bad_data(self):
        for data in ("6666", "6666 00 8000 a2", "6666 93 8000 00"):
            with self.subTest(data=data), self.assertRaises(ValueError):
                sht31.decode(bytes.fromhex(data))

    def test_existing_bus_needs_no_setup(self):
        with patch.object(sht31, "BUS") as bus, patch.object(sht31.subprocess, "run") as run:
            bus.exists.return_value = True
            sht31.enable_i2c()
            run.assert_not_called()
