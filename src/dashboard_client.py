#!/usr/bin/env python3
"""Launch Classic on the configured physical display."""
import sys

from PyQt5.QtCore import QUrl
from PyQt5.QtGui import QGuiApplication
from PyQt5.QtQml import QQmlApplicationEngine

from dashboard_bridge import ROOT, DashboardBridge, read_json


def main() -> int:
    config = read_json(ROOT / "config" / "dashboard.json")
    use_web = config.get("classic_renderer") == "html"
    if use_web:
        try:
            from PyQt5.QtWebEngine import QtWebEngine
            QtWebEngine.initialize()
        except (ImportError, OSError) as exc:
            print(f"Classic HTML unavailable, loading QML: {exc}", file=sys.stderr)
            use_web = False
    app = QGuiApplication(sys.argv)
    app.setDesktopFileName("piathan-dashboard")
    output = config.get("physical_output")
    if not isinstance(output, str) or not output or output.startswith("NOOP-"):
        print("Configure physical_output in config/dashboard.json", file=sys.stderr)
        return 1
    screen = next((screen for screen in app.screens() if screen.name() == output), None)
    if screen is None:
        print(f"Configured physical display unavailable: {output}", file=sys.stderr)
        return 1
    bridge = DashboardBridge()
    engine = QQmlApplicationEngine()
    engine.rootContext().setContextProperty("dashboard", bridge)
    engine.rootContext().setContextProperty("useClassicWeb", use_web)
    engine.load(QUrl.fromLocalFile(str(ROOT / "src" / "dashboard.qml")))
    if not engine.rootObjects():
        return 1
    window = engine.rootObjects()[0]
    window.setScreen(screen)
    window.showFullScreen()
    return app.exec_()


if __name__ == "__main__":
    raise SystemExit(main())
