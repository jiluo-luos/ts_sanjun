import QtQuick
import QtQuick.Controls
import Fk
import LunarLtk
import LunarLtk.Components

Item {
  id: board
  objectName: "tsBoard"
  required property var scene
  required property bool redView
  anchors.fill: parent
  z: 12
  property var result: null
  property var inspect: null
  property var current: null
  property var army: []
  property bool copied: false
  function layout() {
    const area = scene.roomArea
    const w = area.width, h = area.height
    const a = []
    for (let m of scene.dataModel.players) {
      const item = m.photoItem
      if (!item || m.seatNumber < 1 || m.seatNumber > 6) continue
      const i = (m.seatNumber + (redView ? 5 : 2)) % 6
      const scale = Math.min(1, h / 450, w / 940)
      item.scale = scale
      item.x = w * [0.5,0.77,0.77,0.5,0.23,0.23][i] - item.width/2
      item.y = h * [0.76,0.69,0.29,0.22,0.29,0.69][i] - item.height/2
      if (i===0 || i===1 || i===5) a.push(m)
      if (m.playerid === Cpp.self.id) current = m
    }
    if (a.length !== army.length || a.some((m,i) => army[i] !== m)) army = a
    scene.tablePile.y = h/2 - scene.tablePile.height/2
    scene.tablePile.width = w * 0.36
    scene.tablePile.x = w * 0.32
  }
  function save() {
    const info = Lua.client.getBanner("tsResult")
    if (!info || !info[0] || result) return
    result = info
    inspect = null
    if (!Config.observing) Db.saveModeSettings("ts_last",{code:info[0]})
  }
  // A controlled vanguard still has a battlefield photo. Never substitute the hand area.
  function drawLine(from, to) {
    if (from === to) return
    const a = scene.dataModel.getPhoto(from)?.photoItem
    const b = scene.dataModel.getPhoto(to)?.photoItem
    if (!a || !b) return
    const start = scene.mapFromItem(a,a.width/2,a.height/2)
    const end = scene.mapFromItem(b,b.width/2,b.height/2)
    const line = indicator.createObject(scene,{start:start,end:[end],color:"#96943D"})
    line.finished.connect(line.destroy)
    line.running = true
  }
  Component { id: indicator; IndicatorLine {} }
  function animate(sender,data) {
    if (data.type !== "Indicate") return scene.doAnimate(sender,data)
    layout()
    for (const group of data.to) {
      if (!group.length) continue
      drawLine(data.from,group[0])
      for (const target of group.slice(1)) drawLine(group[0],target)
    }
  }
  Component.onCompleted: {
    if (typeof scene.doAnimate === "function") scene.addCallback(Command.Animate,board.animate)
    Qt.callLater(layout)
  }
  Connections {
    target: board.scene.dataModel
    function onSeatChanged() { board.layout() }
    function onPopupReady(command,data,model) {
      if (command === Command.GameOver) board.save()
      board.inspect = null
    }
  }
  Connections {
    target: board.scene.roomArea
    function onWidthChanged() { Qt.callLater(board.layout) }
    function onHeightChanged() { Qt.callLater(board.layout) }
  }
  Repeater {
    model: board.army
    delegate: Item {
      required property var modelData
      readonly property var pic: modelData.photoItem
      parent: pic || board
      anchors.fill: parent
      TapHandler {
        enabled: !!pic && !!modelData.general && !board.result && !Config.observing
        onLongPressed: board.inspect = modelData
      }
    }
  }
  GeneralCardItem {
    anchors.bottom: parent.bottom; anchors.bottomMargin: 15
    anchors.right: parent.right; anchors.rightMargin: 18
    visible: !!board.current?.general
    dataModel: Ltk.createGeneralCardModel(board.current?.general || "blank_shibing")
    onClicked: if (!Config.observing) board.inspect = board.current
    Rectangle {
      anchors.bottom: parent.bottom; width: parent.width; height: 23
      color: "#e1172637"
      Text {
        anchors.centerIn: parent; color: "#ffdf9d"
        text: "操控 · " + (board.current?.seatNumber || "") + " 号"
      }
    }
  }
  Rectangle {
    visible: !!board.inspect
    anchors.centerIn: parent
    width: Math.min(620,board.width*0.8); height: 235; radius: 12
    color: "#fa172331"; border.color: "#cca462"
    MouseArea { anchors.fill: parent }
    Text {
      x: 20; y: 15; color: "#ffdf9d"; font.pixelSize: 20
      text: board.inspect ? Lua.tr(board.inspect.general) + "   ·   手牌与技能" : ""
    }
    Button { anchors.right: parent.right; text: "关闭"; onClicked: board.inspect = null }
    ScrollView {
      x: 20; y: 58; width: parent.width-40; height: 160
      TextArea {
        readOnly: true; wrapMode: Text.Wrap; textFormat: Text.RichText
        font.pixelSize: 16; color: "white"
        text: {
          const m = board.inspect
          if (!m) return ""
          const cards = Array.from(m.handcards).map(id =>
            Lua.selfPlayer.cardVisible(id) ? Ltk.getCard(id).toLogString(false) : "未知牌")
          const skills = Ltk.getPlayerSkills(m.playerid).map(s => "<b>"+s.name+"</b>　"+s.description)
          return (cards.join("  ") || "无手牌") + "<br><br>" + skills.join("<br>")
        }
      }
    }
  }
  Rectangle {
    visible: !!board.result
    anchors.horizontalCenter: parent.horizontalCenter; y: 6
    width: 580; height: 50; radius: 8; color: "#f31a2738"; border.color: "#eac68c"
    Text {
      x: 14; anchors.verticalCenter: parent.verticalCenter; color: "#ffe6ac"; font.pixelSize: 17
      text: board.result ? "一号座  " + result[1] + " ∶ " + result[2] + "  二号座     " +
        (result[3] ? "赛事结束" : "下局红方 " + result[4] + " 号座") : ""
    }
    Button {
      anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
      text: board.copied ? "已复制进程码" : "复制赛事进程码"
      onClicked: { Backend.copyToClipboard(board.result[0]); board.copied=true }
    }
  }
}
