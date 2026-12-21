import QtQuick
import qs.Commons
import qs.Commons as Commons

// The open island: a slim header with the page's title and the page tabs,
// then the page itself. Home is built in; the other pages load on demand,
// so a page that fails to load leaves a line of text instead of breaking
// the island. Pages taller than the room the island has scroll.
Column {
  id: root

  required property var island
  property bool shown: false
  // Room the island has for this view; taller pages scroll.
  property real maxHeight: 10000

  readonly property color textColor: palette.windowText
  readonly property color dimColor: Util.alpha(palette.windowText, 0.72)
  readonly property var sources: ({
    focus: "FocusPage.qml",
    calendar: "CalendarPage.qml",
    world: "WorldPage.qml",
    notifications: "NotificationsPage.qml",
    settings: "SettingsView.qml"
  })
  property string page: "home"
  // The service resets its selection before the closing fade ends.
  Binding {
    target: root
    property: "page"
    when: root.shown && root.island.isOpen
    value: root.island.page
    restoreMode: Binding.RestoreNone
  }
  readonly property bool onHome: page === "home" || !sources[page]

  spacing: Style.spacing.lg

  Item {
    id: header
    width: parent.width
    height: tabs.height


    Text {
      anchors.left: parent.left
      anchors.right: tabs.left
      anchors.rightMargin: Style.spacing.lg
      anchors.verticalCenter: parent.verticalCenter
      elide: Text.ElideRight
      text: root.island.tabHint !== "" ? root.island.tabHint
        : (root.onHome ? root.island.locale.toString(new Date(), "dddd d MMMM")
          : root.island.tr("page_" + root.page))
      color: root.dimColor
      font.family: Style.font.family
      font.pixelSize: Style.font.caption
      font.bold: true
      font.capitalization: Font.AllUppercase
      font.letterSpacing: 0.6
    }

    PageTabs {
      id: tabs
      island: root.island
      selectedPage: root.page
      anchors.right: parent.right
    }
  }

  Flickable {
    id: flick
    width: parent.width
    readonly property real available: Math.max(0, root.maxHeight - header.height - root.spacing)
    readonly property real listHeight: Math.min(available, Style.space(360))
    height: root.page === "notifications" ? listHeight : Math.min(content.height, available)
    contentWidth: width
    contentHeight: content.height
    clip: contentHeight > height
    interactive: contentHeight > height
    boundsBehavior: Flickable.StopAtBounds

    Item {
      id: content
      width: flick.width
      // A page change slides the new page in a little from the side of its
      // tab, with a short fade; transforms and opacity only.
      property real slide: 0
      opacity: 1
      transform: Translate { x: content.slide }
      ParallelAnimation {
        id: pageIn
        NumberAnimation { target: content; property: "slide"; to: 0; duration: Style.duration(185); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut }
        NumberAnimation { target: content; property: "opacity"; to: 1; duration: Style.duration(root.island.refractionActive === true ? 105 : 160); easing.type: Easing.OutCubic }
      }
      height: root.onHome ? home.height : (loader.item ? loader.item.height : fallback.height)

      HomePage {
        id: home
        island: root.island
        width: parent.width
        visible: root.onHome
        shown: root.shown && root.onHome
      }

      Loader {
        id: loader
        width: parent.width
        // The outer view is already prewarmed. Don't switch this loader
        // from asynchronous to synchronous mid-load: Qt can restart the
        // page without the initial properties supplied by setSource().
        visible: !root.onHome && status === Loader.Ready
        function load() {
          var file = root.sources[root.page]
          if (!file) { setSource(""); return }
          var url = Qt.resolvedUrl(file)
          if (String(source) === String(url)) {
            if (status !== Loader.Error) return
            setSource("")
          }
          const props = { island: root.island }
          if (root.page === "notifications") props.viewportHeight = Qt.binding(() => flick.listHeight)
          setSource(String(url), props)
        }
        // Own the source lifecycle instead of toggling active: an automatic
        // reactivation can construct a page without its required host.
        Component.onCompleted: load()
        onLoaded: item.width = Qt.binding(function() { return loader.width })
      }

      Text {
        id: fallback
        width: parent.width
        visible: !root.onHome && loader.status === Loader.Error
        wrapMode: Text.WordWrap
        text: root.island.tr("page_missing")
        color: root.dimColor
        font.family: Style.font.family
        font.pixelSize: Style.font.bodySmall
      }
    }
  }

  property string lastPage: page
  onPageChanged: {
    flick.contentY = 0
    loader.load()
    var pages = island.pages
    var dir = pages.indexOf(page) >= pages.indexOf(lastPage) ? 1 : -1
    lastPage = page
    if (!island.animate || !shown) return
    pageIn.stop()
    content.slide = island.refractionActive === true || island.cfg.motionStyle === "minimal" ? 0 : dir * Style.space(9)
    content.opacity = 0.25
    pageIn.restart()
  }
}
