import QtQuick

QtObject {
  id: root
  property var targets: []
  property string focused: ""
  property bool pinned: false
  property string hoverScreen: ""
  property string pinnedScreen: ""
  readonly property string owner: pinned ? choose(pinnedScreen, hoverScreen)
    : (targets.includes(hoverScreen) ? hoverScreen : "")

  function choose(first, second) {
    if (targets.includes(first)) return first
    if (targets.includes(second)) return second
    if (targets.includes(focused)) return focused
    return targets[0] || ""
  }

  // Pin and retain the screen when another display gains desktop focus.
  onPinnedChanged: pinnedScreen = pinned ? choose(pinnedScreen, hoverScreen) : ""
  onTargetsChanged: {
    if (hoverScreen && !targets.includes(hoverScreen)) hoverScreen = ""
    if (pinned && !targets.includes(pinnedScreen)) pinnedScreen = choose("", hoverScreen)
  }

  function pinAt(screen) {
    if (targets.includes(screen)) pinnedScreen = screen
    pinned = true
    if (hoverScreen && hoverScreen !== owner) hoverScreen = ""
  }

  function close() {
    hoverScreen = ""
    pinned = false
  }

  function canHover(screen, keyboardBusy) {
    return targets.includes(screen) && !((pinned || keyboardBusy) && owner && owner !== screen)
  }

  function enterHover(screen, keyboardBusy) {
    if (!canHover(screen, keyboardBusy)) return false
    hoverScreen = screen
    return true
  }

  function leaveHover(screen) {
    if (hoverScreen === screen) hoverScreen = ""
  }
}
