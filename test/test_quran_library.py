"""Offline tests for folder discovery and path containment."""

import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "src"))
from quran_library import discover_library, load_library, save_library
from quran_controller import QuranController


class LibraryTests(unittest.TestCase):
    def test_cache_restore_position_and_incremental_scan(self):
        with tempfile.TemporaryDirectory() as temp:
            base = Path(temp)
            root = base / "audio"
            album = root / "Reciter"
            album.mkdir(parents=True)
            track = album / "001.mp3"
            track.write_bytes(b"first")
            cache_path = base / "library.json"
            state_path = base / "settings.json"
            calls = []
            def probe(path):
                calls.append(path.name)
                return {"title": path.stem, "duration": 100, "track_number": "1"}
            library = discover_library(root, probe=probe)
            save_library(library, cache_path)
            controller = QuranController(root, lambda *_: None, lambda: None, state_path)
            controller.install_library(library)
            controller.select("Reciter", "001.mp3")
            controller.position = 37
            controller.save()
            starts = []
            restored = QuranController(root, lambda path, position: starts.append(position), lambda: None, state_path)
            cached = load_library(cache_path, root)
            restored.library = cached
            restored.play()
            self.assertEqual(starts, [37])
            calls.clear()
            fresh = discover_library(root, probe=probe, cached=cached)
            self.assertEqual(calls, [])
            track.write_bytes(b"changed data")
            discover_library(root, probe=probe, cached=fresh)
            self.assertEqual(calls, ["001.mp3"])
            self.assertIsNone(load_library(cache_path, base / "other"))

    def test_folders_tracks_and_natural_order(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            for folder in ("Reciter 10", "Reciter 2"):
                (root / folder).mkdir()
            for name in ("10 sura.mp3", "2 sura.mp3", "notes.txt"):
                (root / "Reciter 2" / name).touch()
            data = discover_library(root, probe=lambda path: {"title": path.stem})
            self.assertEqual([x["folder"] for x in data["albums"]],
                             ["Reciter 2", "Reciter 10"])
            self.assertEqual([x["file"] for x in data["albums"][0]["tracks"]],
                             ["2 sura.mp3", "10 sura.mp3"])
            self.assertEqual(data["albums"][1]["tracks"], [])

    def test_missing_root_is_reported(self):
        with tempfile.TemporaryDirectory() as temp:
            data = discover_library(Path(temp) / "absent")
            self.assertTrue(data["error"])
            self.assertEqual(data["albums"], [])


if __name__ == "__main__":
    unittest.main()
