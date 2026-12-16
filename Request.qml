import QtQuick
import Fk
import LunarLtk

// The room destroys each request item on deactivation. Keep the visible draft
// in the scene and let this short-lived item own only the current reply.
Item {
  id: req
  visible: false
  signal shown()
  signal finished()
  property bool quick
  property bool freeAssign
  property string stage
  property int amount
  property int slot
  property int matchNo
  property bool isRed
  property var score
  property var banned
  property var display
  property var candidates
  property var ours
  property var theirs
  property var panel
  onShown: {
    const scene = Ltk.roomScene
    let board = null
    for (const obj of scene.children) {
      if (obj.objectName === "tsBoard") board = obj
      if (obj.objectName === "tsPick") panel = obj
    }
    if (!board) {
      board = Lua.createComponent({url:"packages/ts_sanjun/Board.qml"})
        .createObject(scene,{scene:scene,redView:isRed})
    }
    if (!panel) {
      panel = Lua.createComponent({url:"packages/ts_sanjun/Pick.qml"})
        .createObject(scene,{z:990})
    }
    panel.begin(req)
  }
  onFinished: {
    if (panel && panel.request === req) panel.request = null
  }
}
