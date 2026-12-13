import QtQuick
import QtQuick.Controls
import Fk
import Fk.Components.Common
import LunarLtk
import LunarLtk.Components
import LunarLtk.Pages.Popups

GraphicsBox {
  id: root
  objectName: "tsPick"
  property var request: null
  property var display: []
  anchors.centerIn: parent
  movable: false
  function begin(req) {
    picks = []
    if (stage !== req.stage) {
      display = req.display
      area.contentY = 0
    }
    stage = req.stage
    amount = req.amount
    slot = req.slot
    matchNo = req.matchNo
    isRed = req.isRed
    score = req.score
    candidates = req.candidates
    ours = req.ours
    theirs = req.theirs
    request = req
  }
  Connections {
    target: Ltk.roomModel
    function onPopupReady(command,data,model) {
      if (command === Command.GameOver) root.destroy()
    }
  }
  // General publication follows both sealed lineup submissions.
  Connections {
    target: Ltk.roomScene.dataModel.getPhoto(Cpp.self.id)
    function onGeneralChanged() {
      if (target.general) root.destroy()
    }
  }
  property string stage
  property int amount
  property int slot
  property int matchNo
  property bool isRed
  property var score
  property var candidates: []
  property var ours: []
  property var theirs: []
  property var picks: []
  width: 820
  height: 474
  title.text: "第 " + matchNo + " 局   ·   " + slot + " 号座  " + (isRed ? "红方" : "蓝方") +
    "      " + (!request ? "等待对方确认…" : stage === "pick" ? "选取 " + amount + " 名武将" :
      stage === "ban" ? "同时禁用对方 2 将" : "按顺序选择   主帅 → 左先锋 → 右先锋")
  function names(arr) { return Array.from(arr || []).map(g => Lua.tr(g)).join("  ") }
  Column {
    x: 20; y: 49; spacing: 4
    Repeater {
      model: [root.ours, root.theirs]
      Text {
        width: 780; elide: Text.ElideRight
        color: (index === 0) === root.isRed ? "#ffab98" : "#9fd7ff"
        font.pixelSize: 16
        text: (index ? "对方   " : "我方   ") + root.names(modelData)
      }
    }
  }
  Flickable {
    id: area
    x: 19; y: 105; width: 786; height: 300
    clip: true
    contentHeight: grid.implicitHeight
    ScrollBar.vertical: ScrollBar {}
    Grid {
      id: grid
      columns: 8
      spacing: 5
      Repeater {
        model: root.display
        GeneralCardItem {
          required property string modelData
          dataModel: Ltk.createGeneralCardModel(modelData)
          selectable: !!root.request && root.candidates.includes(modelData)
          opacity: root.candidates.includes(modelData) ? 1 : 0.3
          chosenInBox: root.picks.includes(modelData)
          onClicked: {
            if (!selectable) return
            let a = root.picks.slice()
            if (a.includes(modelData)) a.splice(a.indexOf(modelData),1)
            else if (a.length < root.amount) a.push(modelData)
            root.picks = a
          }
          onRightClicked: Ltk.roomScene.showInfoPopup(
            Qt.createComponent("LunarLtk.Pages.InfoPopups","GeneralDetail"),{generals:[modelData]})
          Rectangle {
            visible: parent.chosenInBox
            anchors.top: parent.top; anchors.horizontalCenter: parent.horizontalCenter
            width: 70; height: 24; radius: 5; color: "#eb142334"
            Text {
              anchors.centerIn: parent; color: "#ffe6a7"
              text: root.stage === "deploy" ? ["主帅","左先锋","右先锋"][root.picks.indexOf(modelData)] || "" :
                root.stage === "ban" ? "禁用" : "选中"
            }
          }
        }
      }
    }
  }
  Text {
    x: 22; y: 427; width: 510; elide: Text.ElideRight
    font.pixelSize: 17; color: "#ffe4a1"
    text: picks.length + " / " + amount + "     " + root.names(picks)
  }
  MetroButton {
    x: 540; y: 416; width: 110; text: "查看详情"
    enabled: root.picks.length > 0
    onClicked: Ltk.roomScene.showInfoPopup(
      Qt.createComponent("LunarLtk.Pages.InfoPopups","GeneralDetail"),{generals:root.picks})
  }
  MetroButton {
    x: 664; y: 416; width: 132; text: "确认"
    enabled: !!root.request && root.picks.length === root.amount
    onClicked: {
      const answer = root.picks.slice()
      if (!root.request) return
      root.request = null
      Ltk.roomModel.deActivate()
      ClientInstance.replyToServer("",{picks:answer})
    }
  }
}
