import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Fk

ColumnLayout {
  id: root
  property string title
  property string value: ""
  onValueChanged: if (code.text !== value) code.text = value
  function normalize(text) {
    const t = text.trim()
    if (t.startsWith("TS1-"))
      return "TS2-" + encodeURIComponent(t.slice(4)).replace(/'/g,"%27")
    return t.replace(/['"\\]/g,"")
  }
  Layout.fillWidth: true
  function describe() {
    if (!value.trim()) return "新赛事  ·  开局随机分边，红方先动，蓝方先选"
    try {
      const encoded = normalize(value)
      if (!encoded.startsWith("TS2-")) throw Error()
      const [pool, rounds] = JSON.parse(decodeURIComponent(encoded.slice(4)))
      const a = rounds.filter(m => m[0] === 1).length
      const b = rounds.length - a
      return pool.length + " 将  ·  一号座 " + a + " ∶ " + b + " 二号座  ·  " +
        (Math.max(a,b) >= 3 ? "已完赛" : "第 " + (rounds.length+1) + " 局，" +
          (rounds.length % 2 ? "二号座红方" : "一号座红方"))
    } catch(e) { return "进程码格式错误，请重新粘贴" }
  }
  Label { text: "赛事统帅专用   /   " + root.describe() }
  RowLayout {
    Layout.fillWidth: true
    TextField {
      id: code
      onTextChanged: root.value = root.normalize(text)
      Layout.fillWidth: true
      placeholderText: "粘贴进程码，新赛事请清空"
      selectByMouse: true
      maximumLength: 1000000
    }
    Button {
      text: "载入上次存档"
      onClicked: code.text = Db.getModeSettings("ts_last").code || ""
    }
    Button { text: "清空"; onClicked: code.clear() }
  }
}
