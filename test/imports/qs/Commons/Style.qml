pragma Singleton
import QtQuick
QtObject {
  readonly property int cornerRadius: 12
  readonly property int gapsOut: 5
  readonly property bool reduceMotion: false
  readonly property int easeOut: Easing.OutCubic
  readonly property var spacing: ({hairline:1,xs:2,sm:4,md:8,lg:12,xl:16,xxl:20,xxxl:24})
  readonly property var font: ({family:"Sans Serif",body:12,bodySmall:11,caption:10,heading:15,display:24,displayLarge:30,subtitle:12,title:16,icon:15,iconLarge:18})
  readonly property var bar: ({sizeHorizontal: 26,sizeVertical: 26})
  function space(v) { return v }
  function duration(v) { return v }
}
