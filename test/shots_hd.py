# usage: shots.py prefix WAITMS 'json1' 'json2' ...  (json may be partial: {"active":"aurora","scenes":{...}})
import sys, os, json
from PySide6.QtCore import QUrl, QTimer
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickWindow
from PIL import Image
app = QGuiApplication(sys.argv[:1])
prefix, wait = sys.argv[1], int(sys.argv[2]); jobs = sys.argv[3:]
icons = os.environ.get("ICONS", "1") == "1"
e = QQmlApplicationEngine()
e.rootContext().setContextProperty("initialConfig", jobs[0])
e.rootContext().setContextProperty("showIcons", icons)
e.load(QUrl.fromLocalFile(os.path.abspath(os.path.join(os.path.dirname(__file__), "harness_hd.qml"))))
w = e.rootObjects()[0]
from PySide6.QtCore import QObject
host = w.findChild(QObject, "host")
outs = []; st = {"i": 0}
def grab():
    i = st["i"]; fn = f"{prefix}_{i}.png"; w.grabWindow().save(fn); outs.append(fn); print("saved", fn, flush=True)
    st["i"] += 1
    if st["i"] >= len(jobs):
        ims = [Image.open(f) for f in outs]; cols = 2 if len(ims) > 1 else 1; rows = (len(ims) + cols - 1) // cols
        sheet = Image.new("RGB", (683 * cols, 384 * rows))
        for k, im in enumerate(ims): sheet.paste(im.resize((683, 384)), ((k % cols) * 683, (k // cols) * 384))
        sheet.save(prefix + "_sheet.png"); app.quit(); return
    host.setProperty("configJson", jobs[st["i"]]); QTimer.singleShot(wait, grab)
QTimer.singleShot(wait, grab); QTimer.singleShot(400000, app.quit)
app.exec()
