import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import "IslandModel.js" as IslandModel

// Use Omarchy’s installed Elsewhen visuals, with Notch’s own cities and clock.
Column {
  id: root

  required property var island

  readonly property color textColor: palette.windowText
  readonly property color dimColor: Util.alpha(palette.windowText, 0.72)
  readonly property var weather: island.weather

  function tr(key, arg) { return island.tr(key, arg) }

  function dayName(iso, index) {
    if (index === 0) return tr("today")
    var parts = String(iso).split("-")
    var d = new Date(parseInt(parts[0], 10), parseInt(parts[1], 10) - 1, parseInt(parts[2], 10))
    return island.locale.toString(d, "ddd")
  }

  function dayLabel(delta) {
    if (delta === 0) return ""
    return tr(delta > 0 ? "tomorrow" : "yesterday")
  }

  readonly property bool clockVisible: island.worldVisible === true
  readonly property string nativeDir: "file://" + (Quickshell.env("OMARCHY_PATH") || "/usr/share/omarchy")
    + "/shell/plugins/panels/elsewhen/"
  property bool nativeReady: false
  property bool globeFailed: false
  property bool globeOpen: false
  property real zoom: globeOpen ? 1 : 0
  property int scrubMinutes: 0
  property string focusZone: ""
  property var nativeCities: []
  readonly property real effectiveTime: Number(island.worldNow) + scrubMinutes * 60000
  readonly property bool motion: island.animate && island.cfg.motionStyle !== "minimal"
  readonly property var words: ({
    t: Commons.I18n.t, tn: Commons.I18n.tn, fmt: Commons.I18n.formatNumber,
    am: island.locale.amText, pm: island.locale.pmText
  })
  readonly property var rows: scrubMinutes === 0 ? island.worldRows
    : island.worldCities.map(city => IslandModel.worldRow(city, island.zoneProbe, effectiveTime, island.hour24)).filter(row => !!row)

  function placeFor(zone) {
    const city = nativeCities.find(row => row[1] === zone)
    return city ? {lat: city[2], lon: city[3]} : null
  }
  readonly property var focusPlace: placeFor(focusZone)
  readonly property string here: island.locale.toString(new Date(effectiveTime),
    island.hour24 ? "HH:mm" : "h:mm AP") + (scrubMinutes ? "  " + IslandModel.diffLabel(scrubMinutes) : "")
  function selectZone(zone) {
    const from = hero.item ? hero.item.spin : 0
    focusZone = zone
    if (hero.item && motion && focusPlace) hero.item.turn(from, focusPlace.lon)
  }
  function scrub(zone, fraction) {
    const now = island.worldRows.find(row => row.zone === zone)
    if (now) scrubMinutes = IslandModel.worldScrubMinutes(now.minuteOfDay, fraction)
  }
  function resetClockView() {
    globeOpen = false
    scrubMinutes = 0
    scrubHold.stop()
  }
  onClockVisibleChanged: {
    if (!clockVisible) resetClockView()
    else if (hero.item && motion) hero.item.spinOpening(focusPlace ? focusPlace.lon : 20)
  }
  Behavior on zoom {
    enabled: root.motion && root.clockVisible
    NumberAnimation { duration: Style.duration(root.globeOpen ? 280 : 210); easing.type: root.globeOpen ? Easing.OutQuart : Easing.OutCubic }
  }
  Timer { id: scrubHold; interval: 2500; onTriggered: root.scrubMinutes = 0 }

  FileView {
    path: root.nativeDir + "HeroTitle.qml"
    printErrors: false
    onLoaded: root.nativeReady = true
  }
  FileView {
    path: root.nativeReady ? root.nativeDir + "cities.json" : ""
    printErrors: false
    onLoaded: {
      try {
        const data = JSON.parse(text())
        if (Array.isArray(data)) root.nativeCities = data.slice(0, 250)
      } catch (_) {}
    }
  }

  spacing: Style.spacing.lg

  component Pill: Rectangle {
    id: pill
    property string label: ""
    signal clicked()
    width: pillText.implicitWidth + 2 * Style.spacing.xl
    height: Style.space(26)
    radius: Style.space(8)
    color: Util.alpha(root.textColor, pillMouse.containsMouse ? 0.13 : 0.07)
    scale: pillMouse.pressed ? 0.95 : 1
    Behavior on color { ColorAnimation { duration: Style.duration(120) } }
    Behavior on scale { NumberAnimation { duration: Style.duration(140) } }
    Text {
      id: pillText
      anchors.centerIn: parent
      text: pill.label
      color: root.textColor
      font.family: Style.font.family
      font.pixelSize: Style.font.caption
      font.bold: true
    }
    MouseArea {
      id: pillMouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: pill.clicked()
    }
  }

  Loader {
    id: hero
    width: parent.width
    active: root.nativeReady && Commons.I18n.t("elsewhen.world", "") !== ""
      && Commons.I18n.t("elsewhen.clock", "") !== ""
    source: active ? root.nativeDir + "HeroTitle.qml" : ""
    onLoaded: {
      item.caption = Qt.binding(() => Commons.I18n.t("elsewhen.here", "%1").arg(root.here))
      item.zoom = Qt.binding(() => root.zoom)
      item.globeEnabled = Qt.binding(() => !root.globeFailed)
      item.bigGlobeOpacity = Qt.binding(() => Math.min(1, root.zoom / 0.12))
      item.foreground = Qt.binding(() => root.textColor)
      item.dim = Qt.binding(() => root.dimColor)
      item.restLon = Qt.binding(() => root.focusPlace ? root.focusPlace.lon : 20)
      item.markerShown = Qt.binding(() => !!root.focusPlace)
      item.markerLat = Qt.binding(() => root.focusPlace ? root.focusPlace.lat : 0)
      item.markerLon = Qt.binding(() => root.focusPlace ? root.focusPlace.lon : 0)
      if (root.motion && root.clockVisible) item.spinOpening(item.restLon)
    }
    Connections {
      target: hero.item
      ignoreUnknownSignals: true
      function onGlobeClicked(slow) { if (!root.globeFailed) root.globeOpen = !root.globeOpen }
    }
  }

  Text {
    visible: hero.status !== Loader.Ready
    width: parent.width
    horizontalAlignment: Text.AlignHCenter
    textFormat: Text.PlainText
    text: root.tr("page_world") + "  ·  " + root.here
    color: root.textColor
    font.family: Style.font.family
    font.pixelSize: Style.font.display
    font.weight: Font.DemiBold
  }

  Item {
    id: stage
    width: parent.width
    height: cityList.implicitHeight + (globe.height - cityList.implicitHeight) * root.zoom
    clip: true

    Column {
      id: cityList
      width: parent.width
      spacing: Style.spacing.md
      visible: root.zoom < 1
      enabled: !root.globeOpen
      opacity: 1 - root.zoom

      Repeater {
        // The stable city list keeps hover, drag and focus through clock ticks.
        model: root.island.worldRows.length
        Rectangle {
          id: city
          required property int index
          readonly property var row: root.rows[index] || null
          readonly property string zone: row ? row.zone : ""
          readonly property bool night: !!row && row.night
          readonly property bool picked: root.focusZone === zone
          width: cityList.width
          height: Style.space(68)
          radius: Style.cornerRadius
          color: Util.alpha(root.textColor, picked || rowHover.hovered ? 0.15 : night ? 0.035 : 0.10)
          transform: Translate {
            x: (city.index % 2 === 0 ? -1 : 1) * Style.space(95) * root.zoom
            y: Style.space(86) * root.zoom
          }
          Behavior on color { enabled: root.motion; ColorAnimation { duration: Style.duration(120) } }
          HoverHandler { id: rowHover }
          TapHandler { onTapped: root.selectZone(city.zone) }

          Row {
            id: labels
            x: Style.space(15)
            y: Style.space(8)
            width: parent.width - 2 * x
            spacing: Style.spacing.lg
            Column {
              width: Math.max(0, parent.width - time.width - parent.spacing)
              Text {
                width: parent.width
                textFormat: Text.PlainText
                elide: Text.ElideRight
                text: city.row ? city.row.name : ""
                color: root.textColor
                font.family: Style.font.family
                font.pixelSize: Style.font.subtitle
                font.weight: Font.DemiBold
              }
              Text {
                width: parent.width
                textFormat: Text.PlainText
                elide: Text.ElideRight
                text: city.row ? [city.row.abbr, IslandModel.diffLabel(city.row.diffMinutes),
                  root.dayLabel(city.row.dayDelta)].filter(s => s !== "").join("  ·  ") : ""
                color: root.dimColor
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
              }
            }
            Text {
              id: time
              anchors.verticalCenter: parent.verticalCenter
              textFormat: Text.PlainText
              text: city.row ? city.row.time + (city.row.meridiem ? " " + city.row.meridiem : "") : ""
              color: root.textColor
              font.family: Style.font.family
              font.pixelSize: Style.font.subtitle
              font.features: { "tnum": 1 }
              font.weight: Font.DemiBold
            }
          }

          Loader {
            id: strip
            x: labels.x
            y: city.height - Style.space(23)
            width: labels.width
            active: root.nativeReady && !!city.row && root.zoom < 1
            source: active ? root.nativeDir + "DaylightStrip.qml" : ""
            onLoaded: {
              item.ready = Qt.binding(() => !!city.row)
              item.progress = Qt.binding(() => city.row ? city.row.minuteOfDay / 1440 : 0)
              item.offsetMinutes = Qt.binding(() => city.row ? city.row.offsetMinutes : 0)
              item.nowMs = Qt.binding(() => root.effectiveTime)
              item.fallbackLit = Qt.binding(() => !city.night)
              item.place = Qt.binding(() => root.placeFor(city.zone))
              item.hovered = Qt.binding(() => rowHover.hovered)
              item.hour24 = Qt.binding(() => root.island.hour24)
              item.foreground = Qt.binding(() => root.textColor)
              item.words = Qt.binding(() => root.words)
            }
            Connections {
              target: strip.item
              ignoreUnknownSignals: true
              function onScrubStarted(fraction) { scrubHold.stop(); root.scrub(city.zone, fraction) }
              function onScrubMoved(fraction) { root.scrub(city.zone, fraction) }
              function onScrubEnded() { scrubHold.restart() }
            }
          }
          Rectangle {
            visible: strip.status !== Loader.Ready && !!city.row
            x: labels.x
            y: city.height - Style.space(17)
            width: labels.width
            height: Style.space(3)
            radius: height / 2
            color: Util.alpha(root.textColor, 0.16)
            Rectangle {
              width: Style.space(9); height: width; radius: width / 2
              x: (parent.width - width) * (city.row ? city.row.minuteOfDay / 1440 : 0)
              anchors.verticalCenter: parent.verticalCenter
              color: city.night ? root.dimColor : "#e5c736"
            }
          }
        }
      }

      Text {
        width: parent.width
        visible: root.island.worldRows.length === 0
        wrapMode: Text.WordWrap
        textFormat: Text.PlainText
        text: root.tr("world_empty")
        color: root.dimColor
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
      }
    }

    Loader {
      id: globe
      width: parent.width
      height: Style.space(360)
      active: root.nativeReady && !root.globeFailed && root.clockVisible && (root.globeOpen || root.zoom > 0)
      source: active ? root.nativeDir + "Globe.qml" : ""
      opacity: Math.min(1, root.zoom / 0.20)
      transformOrigin: Item.Top
      scale: 0.18 + 0.82 * root.zoom
      enabled: root.globeOpen && root.zoom >= 0.9
      onStatusChanged: if (status === Loader.Error) { root.globeFailed = true; root.globeOpen = false }
      onLoaded: {
        item.foreground = Qt.binding(() => root.textColor)
        item.dim = Qt.binding(() => root.dimColor)
        item.fainter = Qt.binding(() => Qt.darker(root.textColor, 2.1))
        item.daylightMarker = "#e5c736"
        item.hour24 = Qt.binding(() => root.island.hour24)
        item.words = Qt.binding(() => root.words)
        item.homeOffsetMinutes = -(new Date()).getTimezoneOffset()
        item.transitioning = Qt.binding(() => root.zoom > 0 && root.zoom < 1)
        item.zoomLevel = Qt.binding(() => root.zoom)
        item.chromeOpacity = Qt.binding(() => Math.max(0, (root.zoom - 0.74) / 0.26))
        item.trackedNames = Qt.binding(() => root.island.worldRows.map(row => row.name.toLowerCase()))
        item.trackedCities = Qt.binding(() => root.island.worldRows.reduce((cities, row) => {
          const place = root.placeFor(row.zone)
          if (place) cities.push([row.name, row.zone, place.lat, place.lon, 0])
          return cities
        }, []))
        if (root.focusPlace) item.flyTo(root.focusPlace.lat, root.focusPlace.lon)
      }
      Connections {
        target: globe.item
        ignoreUnknownSignals: true
        function onExitRequested() { root.globeOpen = false }
      }
    }
  }

  // ---------------------------------------------------------------- weather

  Row {
    width: parent.width
    spacing: Style.spacing.xl
    visible: !!root.weather

    Glyph {
      anchors.verticalCenter: parent.verticalCenter
      text: root.island.weatherGlyph ?? ""
      color: root.textColor
      font.family: Style.font.family
      font.pixelSize: Style.space(30)
    }
    Column {
      anchors.verticalCenter: parent.verticalCenter
      width: parent.width - Style.space(40) - (root.island.cfg.forecast ? forecast.width : 0) - 2 * parent.spacing
      Text {
        width: parent.width
        elide: Text.ElideRight
        text: root.weather ? root.weather.temp + "  " + root.weather.desc : ""
        color: root.textColor
        font.family: Style.font.family
        font.pixelSize: Style.font.body
        font.bold: true
      }
      Text {
        width: parent.width
        elide: Text.ElideRight
        text: root.weather ? root.weather.place : ""
        visible: text !== ""
        color: root.dimColor
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
      }
    }

    Row {
      id: forecast
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.spacing.lg
      visible: root.island.cfg.forecast && !!root.weather && root.weather.days.length > 0
      Repeater {
        model: root.weather && root.island.cfg.forecast ? root.weather.days : []
        Column {
          id: day
          required property var modelData
          required property int index
          width: Style.space(52)
          spacing: Style.spacing.xs
          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.dayName(day.modelData.date, day.index)
            color: root.dimColor
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
            font.capitalization: Font.Capitalize
          }
          Glyph {
            anchors.horizontalCenter: parent.horizontalCenter
            text: IslandModel.weatherIcon(day.modelData.code, false)
            color: root.textColor
            font.family: Style.font.family
            font.pixelSize: Style.font.body + Style.space(4)
          }
          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: day.modelData.max + " " + day.modelData.min
            color: root.textColor
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
            font.features: { "tnum": 1 }
          }
        }
      }
    }
  }

  Flow {
    width: parent.width
    spacing: Style.spacing.sm
    Pill {
      visible: root.island.weatherOnBar
      label: root.tr("act_forecast")
      onClicked: root.island.openForecast()
    }
    Pill { label: root.tr("act_weatherPlace"); onClicked: root.island.changeWeatherPlace() }
  }

}
