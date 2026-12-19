import QtQuick

// Count visible consumers of the service's single deadline-aligned display
// clock. Multiple windows never start multiple ticking timers.
QtObject {
  id: demand
  required property var island
  required property bool wanted
  property var registered: null

  function update() {
    const next = wanted && typeof island?.adjustFocusDisplayConsumers === "function" ? island : null
    if (registered === next) return
    if (registered) registered.adjustFocusDisplayConsumers(-1)
    registered = next
    if (registered) registered.adjustFocusDisplayConsumers(1)
  }

  onIslandChanged: update()
  onWantedChanged: update()
  Component.onCompleted: update()
  Component.onDestruction: if (registered) registered.adjustFocusDisplayConsumers(-1)
}
