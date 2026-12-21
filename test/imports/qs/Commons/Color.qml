pragma Singleton
import QtQuick
QtObject {
  readonly property color accent: "#ed987a"
  readonly property color foreground: "#f5f5f5"
  readonly property color warning: "#ffd666"
  readonly property color urgent: "#ff6655"
  readonly property var bar: ({background: Qt.color("#202020"),text: foreground})
  function pick(k, fallback) { return fallback }
  function composed(k, a, c, n) { const v = Qt.color(c); return Qt.rgba(v.r,v.g,v.b,n) }
}
