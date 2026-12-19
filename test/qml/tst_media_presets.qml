import QtQuick
import QtTest
import "../.." as Notch

Item {
  id: host
  width: 575
  height: 470

  QtObject {
    id: player
    property string preset: "sleeve"
    readonly property var cfg: ({mediaPreset: preset, motionStyle: "balanced", openLyrics: false})
    property string title: "Late Light"
    property string artist: "The Quiet Hours"
    property string source: "Sample track"
    property string artUrl: ""
    property bool canGoPrevious: true
    property bool canGoNext: false
    property bool canTogglePlaying: true
    property bool canSeek: false
    property int previousCalls: 0
    property int nextCalls: 0
    property int toggleCalls: 0
    property real lastSeek: -1
    function previous() { previousCalls++ }
    function next() { nextCalls++ }
    function togglePlaying() { toggleCalls++ }
    function seekTo(fraction) { lastSeek = fraction }
    readonly property bool animate: false
    readonly property bool playing: true
    readonly property bool hasMedia: true
    readonly property int position: 78
    readonly property int length: 214
    readonly property string lyricsState: "off"
    readonly property string lyricLine: ""
    readonly property string lyricNext: ""
    function tr(key, arg) { return key }
  }
  Notch.MediaPresetPreview {
    id: preview
    width: host.width
    island: player
  }
  Notch.MediaCard {
    id: card
    width: 225
    y: 300
    island: player
    inlineLyrics: false
  }

  TestCase {
    name: "MediaPresetPreview"
    when: windowShown

    function init() {
      card.controlsOnly = false
      preview.width = host.width
      player.preset = "sleeve"
      player.title = "Late Light"
      player.artist = "The Quiet Hours"
      player.source = "Sample track"
    }

    function test_both_previews_use_media_card_and_follow_the_setting() {
      const cards = preview.children.filter(child => child.modelData === "sleeve" || child.modelData === "compact")
      compare(cards.length, 2)
      compare(cards[0].selected, true)
      compare(cards[1].selected, false)
      for (const mock of cards) {
        const rendered = mock.children.find(child => child.compactPreset !== undefined)
        verify(rendered)
        compare(rendered.compactPreset, mock.modelData === "compact")
        verify(!rendered.enabled)
        verify(!rendered.inlineLyrics)
        const art = rendered.children[0].children[0].children.find(child => child.fillMode !== undefined)
        tryCompare(art, "status", Image.Ready)
      }
      player.preset = "compact"
      compare(cards[1].selected, true)
      compare(cards[0].selected, false)
      verify(preview.height > 100)
      verify(cards[0].y === cards[1].y)
      preview.width = 320
      tryVerify(() => cards[1].y > cards[0].y)
    }

    function test_controls_follow_player_capabilities() {
      const transport = card.children.find(item => item.children.some(child => child.label === "a11y_next"))
      verify(transport)
      const previous = transport.children.find(button => button.label === "a11y_prev")
      const next = transport.children.find(button => button.label === "a11y_next")
      const play = transport.children.find(button => button.label === "a11y_pause")
      verify(previous.enabled)
      verify(!next.enabled)
      verify(play.enabled)
      mouseClick(previous)
      mouseClick(next)
      compare(player.previousCalls, 1)
      compare(player.nextCalls, 0)
      player.canGoNext = true
      mouseClick(next)
      compare(player.nextCalls, 1)

      const timeline = card.children.find(item => item.progress !== undefined)
      const track = timeline.children.find(item => item.shown !== undefined)
      const seek = track.children.find(item => item.fractionAt !== undefined)
      verify(seek)
      verify(timeline.visible)
      verify(!seek.enabled)
      mouseClick(seek)
      compare(player.lastSeek, -1)
      player.canSeek = true
      mouseClick(seek)
      verify(player.lastSeek >= 0 && player.lastSeek <= 1)
    }

    function test_lyrics_player_only_shows_transport_and_seek() {
      card.forceLayout()
      const normalHeight = card.implicitHeight
      card.controlsOnly = true
      card.forceLayout()
      const shown = card.children.filter(item => item.visible)
      compare(shown.length, 2)
      verify(card.implicitHeight < normalHeight)
      verify(shown[0].progress > 0)
      const play = shown[1].children.find(button => button.label === "a11y_pause")
      verify(play)
      const before = player.toggleCalls
      mouseClick(play)
      compare(player.toggleCalls, before + 1)
    }

    function test_long_and_missing_metadata_keep_the_card_height() {
      for (const preset of ["sleeve", "compact"]) {
        player.preset = preset
        player.title = "Late Light"
        player.artist = "The Quiet Hours"
        player.source = "Sample track"
        wait(0)
        const baseline = card.implicitHeight
        player.title = "Late Light from the Other Side of the Very Long Morning " + "Dawn".repeat(40)
        player.artist = ""
        player.source = ""
        wait(0)
        compare(card.implicitHeight, baseline)
        const artwork = card.children[0].children[0]
        verify(artwork.children.some(child => child.text !== undefined && child.visible))
      }
    }
  }
}
