import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "src"))
from quran_controller import QuranController


class QuranControllerTests(unittest.TestCase):
    def test_next_preserves_playback_state(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            album = root / "Reciter"
            album.mkdir()
            for name in ("001.mp3", "002.mp3", "003.mp3"):
                (album / name).touch()
            starts = []
            controller = QuranController(root, lambda path, pos: starts.append((path.name, pos)), lambda: None)
            controller.refresh(probe=lambda path: {"title": path.stem, "duration": 10})
            controller.select("Reciter", "001.mp3")
            controller.next()
            self.assertEqual(controller.track, "002.mp3")
            self.assertFalse(controller.playing)
            self.assertEqual(starts, [])
            controller.play()
            controller.next()
            self.assertEqual(starts[-1], ("003.mp3", 0))
            self.assertTrue(controller.playing)
            controller.athan_started(1)
            with self.assertRaises(RuntimeError):
                controller.next()
            self.assertTrue(controller.interrupted)

    def test_completion_modes_and_persistence(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            album = root / "Reciter"
            album.mkdir()
            for name in ("001.mp3", "002.mp3"):
                (album / name).touch()
            starts = []
            state = root / "state.json"
            controller = QuranController(root, lambda path, pos: starts.append((path.name, pos)), lambda: None, state)
            controller.refresh(probe=lambda path: {"title": path.stem, "duration": 10})
            controller.select("Reciter", "001.mp3")
            controller.play()
            controller.track_finished()
            self.assertEqual(starts[-1], ("002.mp3", 0))
            controller.track_finished()
            self.assertFalse(controller.playing)
            self.assertEqual(controller.track, "002.mp3")
            controller.cycle_repeat_mode()
            controller.play()
            controller.track_finished()
            self.assertEqual(starts[-1], ("002.mp3", 0))
            controller.cycle_repeat_mode()
            controller.track_finished()
            self.assertEqual(starts[-1], ("001.mp3", 0))
            restored = QuranController(root, lambda *_: None, lambda: None, state)
            self.assertEqual(restored.repeat_mode, "album")
            controller.cycle_repeat_mode()
            self.assertEqual(controller.repeat_mode, "stop")

    def test_seek_playing_paused_and_interrupted(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            album = root / "Reciter"
            album.mkdir()
            (album / "001.mp3").touch()
            events = []
            controller = QuranController(root, lambda path, position: events.append(position), lambda: None)
            controller.refresh(probe=lambda path: {"title": path.stem, "duration": 100})
            controller.select(album.name, "001.mp3")
            controller.seek(25)
            self.assertEqual(controller.position, 25)
            self.assertFalse(controller.playing)
            self.assertEqual(events, [])
            controller.play()
            controller.seek(120)
            self.assertEqual(events[-1], 100)
            controller.seek(-5)
            self.assertEqual(events[-1], 0)
            with self.assertRaises(ValueError):
                controller.seek(float("nan"))
            controller.athan_started(4)
            with self.assertRaises(RuntimeError):
                controller.seek(30)
            self.assertEqual(controller.position, 4)

    def test_explicit_restart_and_previous_track(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            album = root / "Reciter"
            album.mkdir()
            for name in ("001.mp3", "002.mp3"):
                (album / name).touch()
            events = []
            controller = QuranController(root, lambda path, position: events.append((path.name, position)), lambda: None)
            controller.refresh(probe=lambda path: {"title": path.stem, "duration": 10})
            controller.select(album.name, "002.mp3")
            controller.play()
            events.clear()
            controller.position = 7
            controller.restart_track()
            self.assertEqual(events, [("002.mp3", 0)])
            controller.previous_track()
            self.assertEqual(events[-1], ("001.mp3", 0))
            with self.assertRaisesRegex(ValueError, "No previous track"):
                controller.previous_track()

    def test_backward_controls_preserve_pause(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            album = root / "Reciter"
            album.mkdir()
            for name in ("001.mp3", "002.mp3"):
                (album / name).touch()
            events = []
            state = root / "state.json"
            controller = QuranController(root, lambda path, position: events.append((path.name, position)), lambda: None, state)
            controller.refresh(probe=lambda path: {"title": path.stem, "duration": 10})
            controller.select(album.name, "002.mp3")
            controller.position = 7
            controller.restart_track()
            self.assertEqual(controller.position, 0)
            self.assertFalse(controller.playing)
            self.assertEqual(events, [])
            restored = QuranController(root, lambda *_: None, lambda: None, state)
            self.assertEqual(restored.position, 0)
            controller.previous_track()
            self.assertEqual(controller.track, "001.mp3")
            self.assertFalse(controller.playing)
            self.assertEqual(events, [])

    def test_previous_double_tap_and_athan_resume(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            album = root / "Al-Husary - Hafs"
            album.mkdir()
            for name in ("001.mp3", "002.mp3"):
                (album / name).touch()
            events = []
            controller = QuranController(root, lambda path, position: events.append((path.name, position)),
                                         lambda: events.append("stop"))
            controller.refresh(probe=lambda path: {"title": path.stem, "duration": 10})
            controller.select(album.name, "002.mp3")
            controller.play()
            controller.position = 4
            controller.previous(now=10)
            self.assertEqual(events[-1], ("002.mp3", 0))
            controller.previous(now=10.4)
            self.assertEqual(events[-1], ("001.mp3", 0))
            controller.athan_started(3.5)
            self.assertTrue(controller.status()["interrupted"])
            controller.athan_finished()
            self.assertEqual(events[-1], ("001.mp3", 3.5))

    def test_rejects_unlisted_track(self):
        with tempfile.TemporaryDirectory() as directory:
            controller = QuranController(Path(directory), lambda *_: None, lambda: None)
            controller.refresh(probe=lambda path: {})
            with self.assertRaises(ValueError):
                controller.select("..", "secret.mp3")

    def test_status_exposes_metadata_track_number(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            album = root / "Reciter"
            album.mkdir()
            (album / "track.mp3").touch()
            controller = QuranController(root, lambda *_: None, lambda: None)
            controller.refresh(probe=lambda _: {"title": "Ar-Rad", "track_number": "13"})
            controller.select("Reciter", "track.mp3")
            self.assertEqual(controller.status()["track_number"], "13")

    def test_selected_track_and_position_survive_restart(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory) / "Quran"
            album = root / "Reciter - Hafs"
            album.mkdir(parents=True)
            (album / "001.mp3").touch()
            state = Path(directory) / "settings.json"
            controller = QuranController(root, lambda *_: None, lambda: None, state)
            controller.refresh(probe=lambda path: {"title": path.stem})
            controller.select(album.name, "001.mp3")
            controller.position = 12.5
            controller.save()
            restored = QuranController(root, lambda *_: None, lambda: None, state)
            restored.refresh(probe=lambda path: {"title": path.stem})
            self.assertEqual(restored.track, "001.mp3")
            self.assertEqual(restored.position, 12.5)


if __name__ == "__main__":
    unittest.main()
