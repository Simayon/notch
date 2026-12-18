import QtQuick
import qs.Commons
import qs.Commons as Commons

// Render the actual Now Playing component with a local sample, not the user's player.
Flow {
  id: root
  required property var island

  readonly property real inset: Style.space(14)
  readonly property real available: Math.max(0, width - 2 * inset)
  readonly property bool sideBySide: available >= Style.space(446)
  readonly property url sampleArt: "data:image/svg+xml," + encodeURIComponent(
    '<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="0 0 96 96">' +
    '<path fill="#20293e" d="M0 0h96v96H0z"/><circle cx="66" cy="31" r="17" fill="#edb782"/>' +
    '<path fill="#44586c" d="M0 70l32-37 37 36 27-17v44H0z"/>' +
    '<path fill="#58796f" d="M0 80l26-14 24 17 46-10v23H0z"/></svg>')

  padding: inset
  spacing: Style.spacing.lg
  height: implicitHeight

  Repeater {
    model: ["sleeve", "compact"]
    delegate: Rectangle {
      id: preview
      required property string modelData
      readonly property bool selected: root.island.cfg.mediaPreset === modelData
      width: root.sideBySide ? Math.floor((root.available - root.spacing) / 2) : root.available
      height: label.height + sample.implicitHeight + Style.space(32)
      radius: Style.space(10)
      color: Commons.Color.bar.background
      border.width: 1
      border.color: selected ? Commons.Color.accent : Util.alpha(Commons.Color.bar.text, 0.18)

      Text {
        id: label
        x: Style.space(10)
        y: Style.space(8)
        text: root.island.tr("opt_" + preview.modelData)
        textFormat: Text.PlainText
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
        font.bold: true
        color: preview.selected ? Commons.Color.accent : Commons.Color.bar.text
      }
      QtObject {
        id: samplePlayer
        readonly property var cfg: ({mediaPreset: preview.modelData, motionStyle: root.island.cfg.motionStyle, openLyrics: false})
        readonly property bool animate: false
        readonly property bool playing: true
        readonly property bool hasMedia: true
        readonly property string title: "Late Light"
        readonly property string artist: "The Quiet Hours"
        readonly property string source: "Sample track"
        readonly property url artUrl: root.sampleArt
        readonly property int position: 78
        readonly property int length: 214
        readonly property string lyricsState: "off"
        readonly property string lyricLine: ""
        readonly property string lyricNext: ""
        function tr(key, arg) { return root.island.tr(key, arg) }
      }
      MediaCard {
        id: sample
        x: Style.space(10)
        y: label.y + label.height + Style.space(8)
        width: parent.width - 2 * x
        island: samplePlayer
        inlineLyrics: false
        enabled: false
        Accessible.ignored: true
      }
    }
  }
}
