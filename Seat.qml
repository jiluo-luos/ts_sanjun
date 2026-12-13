import QtQuick
import Fk

Rectangle {
  id: badge
  property bool owner
  property var config
  readonly property int seat: (config?.tsHost === "ts_second") === owner ? 2 : 1
  readonly property int redSeat: {
    if (config?.tsCode?.trim()) {
      try {
        const code = config.tsCode.trim()
        const raw = code.startsWith("TS2-") ? decodeURIComponent(code.slice(4)) : code.slice(4)
        return 1 + JSON.parse(raw)[1].length % 2
      }
      catch (e) { return 0 }
    }
    return 1
  }


  width: 150; height: 23; radius: 5
  color: seat === redSeat ? "#a03635" : "#235687"
  Text {
    anchors.centerIn: parent
    color: "white"; font.pixelSize: 14; font.bold: true
    text: (badge.seat === 1 ? "一号座" : "二号座") +
      (badge.seat === badge.redSeat ? "   红方 · 先动" : "   蓝方 · 先选")
  }
}
