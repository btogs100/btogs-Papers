import sys, os
os.environ.setdefault("QT_QUICK_CONTROLS_STYLE", "Material")
os.environ.setdefault("QT_QUICK_CONTROLS_MATERIAL_THEME", "Dark")
os.environ.setdefault("QT_QUICK_CONTROLS_MATERIAL_ACCENT", "#00c4de")
os.environ["QML_XHR_ALLOW_FILE_READ"] = "1"; os.environ["QML_XHR_ALLOW_FILE_WRITE"] = "1"
from PySide6.QtCore import QUrl, QTimer
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickWindow
cfgpath = sys.argv[2]
app = QGuiApplication([sys.argv[0], "--config=" + cfgpath])
e = QQmlApplicationEngine()
e.load(QUrl.fromLocalFile(os.path.abspath(sys.argv[1])))
w = e.rootObjects()[0]
def g():
    w.grabWindow().save(sys.argv[3]); print("saved", flush=True); app.quit()
QTimer.singleShot(int(sys.argv[4]) if len(sys.argv) > 4 else 2500, g)
app.exec()
