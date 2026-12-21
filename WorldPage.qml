import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import "IslandModel.js" as IslandModel
import "IslandCities.js" as IslandCities

// Use Omarchy’s installed Elsewhen visuals, with Notch’s own cities and clock.
Column {
  id: root

  required property var island

  readonly property color textColor: palette.windowText
  readonly property color dimColor: Util.alpha(palette.windowText, 0.72)
  readonly property var weather: island.weather

  property var greeter: null
  property string homeZone: ""
  readonly property string homeCity: {
    // Several catalog cities share an ID (Delhi and Kolkata, for example).
    // Do not infer location from whichever city sorts first in the catalog.
    return homeZone.includes("/") && !homeZone.startsWith("Etc/")
      ? homeZone.split("/").pop().replace(/_/g, " ") : ""
  }
  readonly property string caption: (homeCity
    ? Commons.I18n.t("elsewhen.hereIn", "It's %1 here in %2").arg(localTime).arg(homeCity)
    : Commons.I18n.t("elsewhen.here", "It's %1 here").arg(localTime))
    + (scrubMinutes ? "  " + IslandModel.diffLabel(scrubMinutes) : "")

  Process {
    id: localZoneProbe
    running: root.clockVisible
    command: ["timedatectl", "show", "--property=Timezone", "--value"]
    stdout: StdioCollector {
      onStreamFinished: {
        const zone = text.trim()
        if (IslandCities.isValidZone(zone)) root.homeZone = zone
      }
    }
  }
  property bool addingCity: false
  property bool ownsKeyboard: false
  readonly property var cityMatches: addingCity
    ? IslandCities.worldMatches(nativeCities, island.worldCities, cityQuery.text) : []

  function greeting(zone, minute) {
    if (!greeter) return null
    return greeter.greeting(zone, Math.floor(minute / 60))
  }
  function cityDate(row) {
    const shifted = new Date(effectiveTime + row.offsetMinutes * 60000)
    // Format that city's calendar date rather than the host's timezone.
    return island.locale.toString(new Date(shifted.getUTCFullYear(), shifted.getUTCMonth(),
      shifted.getUTCDate()), Commons.I18n.t("elsewhen.dateFormat", "ddd MMM d"))
  }
  function weatherFor(row) {
    if (!row || !weather) return null
    const place = String(weather.place || "").split(",")[0].trim().toLowerCase()
    return place && place === row.name.toLowerCase() ? weather : null
  }
  function changeCity(row) {
    if (!row) return
    const cities = island.worldCities
    const i = IslandCities.matchingCity(cities, row.name, row.zone)
    if (i < 0 || cities.length <= 1) return
    island.saveSetting("cities", IslandCities.remove(cities, i))
  }
  function startAdding() {
    if (addingCity) return
    addingCity = true
    ownsKeyboard = !island.wantsKeyboard
    if (ownsKeyboard) island.wantsKeyboard = true
    Qt.callLater(() => { if (root.addingCity) cityQuery.forceActiveFocus() })
  }
  function stopAdding() {
    if (!addingCity) return
    cityQuery.focus = false
    cityQuery.text = ""
    addingCity = false
    if (ownsKeyboard) island.wantsKeyboard = false
    ownsKeyboard = false
  }
  function addCity(city) {
    if (!city) return
    const next = IslandCities.add(island.worldCities, city[0], city[1])
    if (next && island.saveSetting("cities", next)) stopAdding()
  }

  function tr(key, arg) { return island.tr(key, arg) }

  function dayName(iso, index) {
    if (index === 0) return tr("today")
    const parts = String(iso).split("-").map(Number)
    return island.locale.toString(new Date(parts[0], parts[1] - 1, parts[2]), "ddd")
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
  property string focusName: ""
  property var nativeCities: []
  readonly property real effectiveTime: Number(island.worldNow) + scrubMinutes * 60000
  readonly property bool motion: island.animate && island.cfg.motionStyle !== "minimal"
  readonly property var words: ({
    t: Commons.I18n.t, tn: Commons.I18n.tn, fmt: Commons.I18n.formatNumber,
    am: island.locale.amText, pm: island.locale.pmText
  })
  readonly property var rows: scrubMinutes === 0 ? island.worldRows
    : island.worldCities.map(city => IslandModel.worldRow(city, island.zoneProbe, effectiveTime, island.hour24)).filter(row => !!row)

  function placeFor(zone, name) {
    const city = IslandCities.catalogPlace(nativeCities, name, zone)
    return city ? {lat: city[2], lon: city[3]} : null
  }
  readonly property var focusPlace: placeFor(focusZone, focusName)
  readonly property string localTime: island.locale.toString(new Date(effectiveTime),
    island.hour24 ? "HH:mm" : "h:mm AP")
  function selectZone(zone, name) {
    const from = hero.item ? hero.item.spin : 0
    focusZone = zone
    focusName = name
    if (hero.item && motion && focusPlace) hero.item.turn(from, focusPlace.lon)
  }
  function scrub(zone, fraction) {
    const now = island.worldRows.find(row => row.zone === zone)
    if (now) scrubMinutes = IslandModel.worldScrubMinutes(now.minuteOfDay, fraction)
  }
  function resetClockView() {
    globeOpen = false
    stopAdding()
    scrubMinutes = 0
    scrubHold.stop()
  }
  onClockVisibleChanged: {
    if (!clockVisible) resetClockView()
    else if (hero.item && motion) hero.item.spinOpening(focusPlace ? focusPlace.lon : 20)
  }
  onGlobeOpenChanged: if (globeOpen) stopAdding()
  Behavior on zoom {
    enabled: root.motion && root.clockVisible
    NumberAnimation { duration: Style.duration(root.globeOpen ? 280 : 210); easing.type: root.globeOpen ? Easing.OutQuart : Easing.OutCubic }
  }
  Timer { id: scrubHold; interval: 2500; onTriggered: root.scrubMinutes = 0 }

  FileView {
    path: root.nativeDir + "HeroTitle.qml"
    printErrors: false
    onLoaded: {
      root.nativeReady = true
      // Let the packaged greetings table resolve exactly as in native Elsewhen.
      // Use a fixed, trusted file path; older shells simply keep dates on hover.
      try {
        root.greeter = Qt.createQmlObject('import QtQuick\nimport "Greetings.js" as Greetings\nQtObject { function greeting(zone, hour) { return Greetings.greeting(zone, hour) } }',
          root, root.nativeDir + "NotchGreetingAdapter.qml")
      } catch (_) {}
    }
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
    property bool outline: false
    signal clicked()
    activeFocusOnTab: visible
    Accessible.role: Accessible.Button
    Accessible.name: label
    Accessible.onPressAction: clicked()
    Keys.onReturnPressed: clicked()
    Keys.onSpacePressed: clicked()
    width: pillText.implicitWidth + 2 * Style.spacing.xl
    height: Style.space(26)
    radius: Style.space(8)
    color: Util.alpha(root.textColor, pillMouse.containsMouse || activeFocus ? 0.13 : outline ? 0 : 0.07)
    border.width: outline ? 1 : 0
    border.color: Util.alpha(root.textColor, 0.24)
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
    activeFocusOnTab: status === Loader.Ready && !root.globeFailed
    Keys.onReturnPressed: root.globeOpen = !root.globeOpen
    Keys.onSpacePressed: root.globeOpen = !root.globeOpen
    Accessible.role: Accessible.Button
    Accessible.name: Commons.I18n.t("elsewhen.world", "World") + " " + Commons.I18n.t("elsewhen.globe", "Globe")
    Accessible.onPressAction: if (!root.globeFailed) root.globeOpen = !root.globeOpen
    IslandFocusRing { anchors.fill: parent; radius: Style.cornerRadius }
    active: root.nativeReady && Commons.I18n.t("elsewhen.world", "") !== ""
      && Commons.I18n.t("elsewhen.clock", "") !== ""
    source: active ? root.nativeDir + "HeroTitle.qml" : ""
    onLoaded: {
      item.caption = Qt.binding(() => root.caption)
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
    text: root.tr("page_world") + "  ·  " + root.localTime
    color: root.textColor
    font.family: Style.font.family
    font.pixelSize: Style.font.display
    font.weight: Font.DemiBold
  }

  Item {
    id: stage
    width: parent.width
    height: (cityList.y + cityList.implicitHeight) * (1 - root.zoom) + globe.height * root.zoom
    clip: true

    Column {
      id: cityList
      y: Style.space(10)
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
          readonly property var greeting: row && rowHover.hovered ? root.greeting(zone, row.minuteOfDay) : null
          readonly property var weather: root.weatherFor(row)
          readonly property bool picked: root.focusZone === zone && !!row && root.focusName === row.name
          width: cityList.width
          height: Style.space(82)
          radius: Style.cornerRadius
          color: Util.alpha(root.textColor, picked || rowHover.hovered ? 0.15 : night ? 0.035 : 0.10)
          transform: Translate {
            x: (city.index % 2 === 0 ? -1 : 1) * Style.space(95) * root.zoom
            y: Style.space(86) * root.zoom
          }
          Behavior on color { enabled: root.motion; ColorAnimation { duration: Style.duration(120) } }
          HoverHandler { id: rowHover }
          TapHandler { onTapped: root.selectZone(city.zone, city.row ? city.row.name : "") }

          Row {
            id: labels
            x: Style.space(15)
            y: Style.space(8)
            width: parent.width - 2 * x
            spacing: Style.spacing.lg
            Column {
              width: Math.max(0, parent.width - clock.width - sky.width - 2 * parent.spacing)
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
              Item {
                width: parent.width
                implicitHeight: dateLine.implicitHeight
                Text {
                  id: dateLine
                  width: parent.width
                  elide: Text.ElideRight
                  text: city.row ? [root.cityDate(city.row), root.dayLabel(city.row.dayDelta)].filter(Boolean).join("  ·  ") : ""
                  color: root.dimColor
                  textFormat: Text.PlainText
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                  opacity: city.greeting ? 0 : 1
                  Behavior on opacity { enabled: root.motion; NumberAnimation { duration: Style.duration(110) } }
                }
                Row {
                  width: parent.width
                  spacing: Style.spacing.xs
                  opacity: city.greeting ? 1 : 0
                  Behavior on opacity { enabled: root.motion; NumberAnimation { duration: Style.duration(110) } }
                  Text {
                    id: nativeGreeting
                    width: Math.min(implicitWidth, parent.width)
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    text: city.greeting ? city.greeting.text : ""
                    color: root.textColor
                    font.family: Style.font.family
                    font.pixelSize: Style.font.caption
                  }
                  Text {
                    width: Math.max(0, parent.width - nativeGreeting.width - parent.spacing)
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    text: city.greeting ? city.greeting.roman : ""
                    color: root.dimColor
                    font.family: Style.font.family
                    font.pixelSize: Style.font.caption
                  }
                }
              }
            }
            Row {
              id: sky
              width: visible ? implicitWidth : 0
              visible: city.weather !== null
              spacing: Style.spacing.xs
              Text {
                textFormat: Text.PlainText
                text: city.weather ? city.weather.temp : ""
                color: root.dimColor
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
              }
              Glyph {
                text: city.weather ? root.island.weatherGlyph ?? "" : ""
                color: root.dimColor
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
              }
            }
            Column {
              id: clock
              Text {
                textFormat: Text.PlainText
                text: city.row ? city.row.time + (city.row.meridiem ? " " + city.row.meridiem : "") : ""
                color: root.textColor
                font.family: Style.font.family
                font.pixelSize: Style.font.display
                font.features: { "tnum": 1 }
              }
              Text {
                anchors.right: parent.right
                textFormat: Text.PlainText
                text: city.row ? [IslandModel.diffLabel(city.row.diffMinutes), city.row.abbr].filter(Boolean).join("  ·  ") : ""
                color: root.dimColor
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
              }
            }
          }

          Row {
            id: actions
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.topMargin: -Style.space(9)
            anchors.rightMargin: Style.space(5)
            opacity: rowHover.hovered || controlsHover.hovered
              || (cityActions.itemAt(0)?.activeFocus ?? false)
              || (cityActions.itemAt(1)?.activeFocus ?? false) ? 1 : 0
            Behavior on opacity { enabled: root.motion; NumberAnimation { duration: Style.duration(120) } }
            HoverHandler { id: controlsHover }
            Repeater {
              id: cityActions
              model: [{glyph: "󰆍", globe: true}, {glyph: "󰅖", globe: false}]
              IslandButton {
                required property var modelData
                glyph: modelData.glyph
                label: modelData.globe ? Commons.I18n.t("elsewhen.jumpToCity", "Jump to a city")
                  : root.tr("a11y_citiesRemove", city.row ? city.row.name : "")
                size: Style.space(20)
                glyphSize: Style.font.caption
                visible: modelData.globe ? root.nativeReady && !!root.placeFor(city.zone, city.row ? city.row.name : "") : root.island.worldCities.length > 1
                opacity: enabled ? 1 : 0.35
                Rectangle { anchors.fill: parent; z: -1; radius: width / 2; color: palette.window }
                onClicked: {
                  if (modelData.globe) { root.selectZone(city.zone, city.row ? city.row.name : ""); root.globeOpen = true }
                  else root.changeCity(city.row)
                }
              }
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
              item.place = Qt.binding(() => root.placeFor(city.zone, city.row ? city.row.name : ""))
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
        if (item.jumpOptions !== undefined)
          item.jumpOptions = Qt.binding(() => root.nativeCities.map(row => ({ label: row[0], value: row[1], description: row[1] })))
        item.trackedNames = Qt.binding(() => root.island.worldRows.map(row => row.name.toLowerCase()))
        item.trackedCities = Qt.binding(() => root.island.worldRows.reduce((cities, row) => {
          const place = root.placeFor(row.zone, row.name)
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
    visible: root.zoom === 0 && !!root.weather

    Glyph {
      anchors.verticalCenter: parent.verticalCenter
      text: root.island.weatherGlyph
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
        textFormat: Text.PlainText
        text: root.weather ? root.weather.temp + "  " + root.weather.desc : ""
        color: root.textColor
        font.family: Style.font.family
        font.pixelSize: Style.font.body
        font.bold: true
      }
      Text {
        width: parent.width
        elide: Text.ElideRight
        textFormat: Text.PlainText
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
    visible: root.zoom === 0 && root.island.weatherOn
    width: parent.width
    spacing: Style.spacing.sm
    Pill {
      visible: root.island.weatherOnBar
      label: root.tr("act_forecast")
      onClicked: root.island.openForecast()
    }
    Pill { label: root.tr("act_weatherPlace"); onClicked: root.island.changeWeatherPlace() }
  }

  Column {
    width: parent.width
    spacing: Style.spacing.sm
    visible: root.zoom < 1
    opacity: 1 - root.zoom

    Pill {
      visible: !root.addingCity
      anchors.horizontalCenter: parent.horizontalCenter
      outline: true
      label: Commons.I18n.t("elsewhen.addCity", "+  " + root.tr("a11y_citiesAdd"))
      onClicked: root.startAdding()
    }

    Rectangle {
      width: parent.width
      height: Style.space(34)
      radius: Style.cornerRadius
      color: Util.alpha(root.textColor, 0.10)
      visible: root.addingCity
      TextInput {
        id: cityQuery
        anchors.fill: parent
        anchors.leftMargin: Style.spacing.lg
        anchors.rightMargin: Style.space(35)
        verticalAlignment: TextInput.AlignVCenter
        font.family: Style.font.family
        font.pixelSize: Style.font.bodySmall
        color: root.textColor
        clip: true
        selectByMouse: true
        maximumLength: 90
        Accessible.name: root.tr("a11y_citiesAdd")
        onAccepted: root.addCity(root.cityMatches[0])
        Keys.onEscapePressed: root.stopAdding()
        Text {
          anchors.verticalCenter: parent.verticalCenter
          visible: cityQuery.text === ""
          text: Commons.I18n.t("elsewhen.searchCities", root.tr("cities_name"))
          color: root.dimColor
          font: cityQuery.font
        }
      }
      IslandButton {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        glyph: "󰅖"
        label: Commons.I18n.t("common.close", "Close")
        size: Style.space(28)
        glyphSize: Style.font.caption
        onClicked: root.stopAdding()
      }
    }
    Repeater {
      model: root.cityMatches
      Pill {
        required property var modelData
        width: parent.width
        label: modelData[0] + "  ·  " + modelData[1]
        onClicked: root.addCity(modelData)
      }
    }
    Text {
      visible: root.addingCity && root.cityMatches.length === 0
      text: root.tr("cities_noMatches")
      width: parent.width
      color: root.dimColor
      font.family: Style.font.family
      font.pixelSize: Style.font.caption
    }
  }
}
