import QtQuick
import qs.Commons
import qs.Commons as Commons
import "IslandSettings.js" as IslandSettings
import "IslandModel.js" as IslandModel
import "IslandGeometry.js" as IslandGeometry

// The settings window, drawn from IslandSettings' schema: a sidebar of
// sections with a search box, and for the section you pick, titled cards of
// settings with their explanations. A setting that depends on another is
// dimmed until you turn that on. Every change is written to the island's
// entry in shell.json right away, the same entry
// `omarchy bar set simayon.notch …` edits.
Item {
  id: root

  required property var island
  property string section: "general"
  property string query: ""
  readonly property bool searching: query.trim() !== ""
  // The Corner page only exists while Corner mode is on.
  readonly property var navSections: IslandSettings.SECTIONS.filter(function(s) { return s !== "corner" || island.cfg.cornerMode })
  onNavSectionsChanged: if (navSections.indexOf(section) < 0) section = "look"

  readonly property color textColor: Commons.Color.bar.text
  readonly property color dimColor: Util.alpha(Commons.Color.bar.text, 0.78)
  // A proportional sans for reading; glyph icons keep the shell's icon font.
  readonly property string uiFont: {
    var have = Qt.fontFamilies()
    var prefer = ["Inter", "Adwaita Sans", "Noto Sans", "Cantarell", "DejaVu Sans"]
    for (var i = 0; i < prefer.length; i++) if (have.indexOf(prefer[i]) >= 0) return prefer[i]
    return Style.font.family
  }
  readonly property int titleSize: Style.font.displayLarge
  readonly property int groupSize: Style.font.subtitle
  readonly property int labelSize: Style.font.subtitle
  readonly property int hintSize: Style.font.body
  readonly property real sideWidth: Style.space(210)

  implicitWidth: Style.space(860)
  implicitHeight: Style.space(640)

  function tr(key, arg) { return island.tr(key, arg) }
  function has(key) { return tr(key) !== key }

  function optionsFor(s) {
    if (s.type === "tristate")
      return [{ value: null, label: tr("opt_auto") }, { value: false, label: tr("opt_h12") }, { value: true, label: tr("opt_h24") }]
    if (s.type === "weekday")
      return [{ value: null, label: tr("opt_auto") }, { value: 1, label: tr("opt_mon") },
        { value: 6, label: tr("opt_sat") }, { value: 7, label: tr("opt_sun") }]
    return s.options.map(function(o) {
      if (s.key === "cornerPosition" && o === "auto") return { value: o, label: tr("corner_followBar") }
      if (s.key === "language") return { value: o, label: o === "" ? tr("opt_auto") : (o === "pt" ? "Português" : (o === "es" ? "Español" : "English")) }
      return { value: o, label: tr("opt_" + o) }
    })
  }

  function suffixFor(key) {
    if (key === "criticalBatteryPercent") return "%"
    if (key === "cornerHold" || key === "hoverDelay" || key === "peekDuration" || key === "notifyPeekDuration" || key === "agentPeekDuration" || key === "notifyKeyboardIdle") return " ms"
    if (key === "notifyHistoryLimit" || key === "longBreakEvery") return ""
    if (key === "focusMinutes" || key === "breakMinutes" || key === "longBreakMinutes") return " min"
    if (key === "reminderLead" || key === "icsRefresh" || key === "agentStale") return " min"
    return " px"
  }

  function save(key, value) {
    if (key === "osd") island.setOsd(value)
    else if (key === "notifications") island.setNotifications(value)
    else island.saveSetting(key, value)
  }

  // What the page shows: the section's cards, or the search results grouped
  // by the section each setting lives in.
  function matches(spec, words) {
    var hay = (tr("set_" + spec.key) + " " + (has("hint_" + spec.key) ? tr("hint_" + spec.key) : "") + " " + spec.key).toLowerCase()
    for (var i = 0; i < words.length; i++) if (hay.indexOf(words[i]) < 0) return false
    return true
  }
  readonly property var groups: {
    if (!searching) {
      return (IslandSettings.GROUPS[section] || []).map(function(g) { return { title: tr("grp_" + g.id), keys: g.keys } })
    }
    var words = query.toLowerCase().split(/\s+/).filter(function(w) { return w !== "" })
    var out = []
    IslandSettings.SECTIONS.forEach(function(sec) {
      var keys = IslandSettings.inSection(sec).filter(function(s) { return matches(s, words) }).map(function(s) { return s.key })
      if (keys.length > 0) out.push({ title: tr("sec_" + sec), keys: keys })
    })
    return out
  }

  readonly property string noteText: !island.hasEntry ? tr("note_noEntry")
    : (!island.omarchyTested ? tr("note_version", island.omarchyVersion)
      : (island.privateBlocked && (searching || section === "agenda") ? tr("note_privateBlocked")
      : ((section === "system" || section === "notify") && island.takeoverError
        ? tr(island.takeoverError === "osd" ? "note_osdHandoffFailed" : "note_notifyHandoffFailed")
      : ((section === "system" || section === "notify") && island.notifyFailed ? tr("note_notifyFailed")
      : ((section === "system" || section === "notify") && island.notificationsStandby ? tr("note_notifyStandby")
      : (section === "system" && island.osdEnabled && !island.osdLive ? tr("note_osdStandby")
      : (island.settingsWriteFailed ? tr("note_settingsWriteFailed") : "")))))))

  onSectionChanged: { flick.contentY = 0; pageIn.restart() }
  onQueryChanged: { flick.contentY = 0; pageIn.restart() }

  Shortcut {
    sequence: "Ctrl+F"
    onActivated: searchInput.forceActiveFocus()
  }

  component Pill: Rectangle {
    id: pill
    property string label: ""
    property bool danger: false
    signal clicked()
    activeFocusOnTab: visible
    Keys.onSpacePressed: pill.clicked()
    Keys.onReturnPressed: pill.clicked()
    Keys.onEnterPressed: pill.clicked()
    Accessible.role: Accessible.Button
    Accessible.name: label
    Accessible.onPressAction: pill.clicked()
    IslandFocusRing { radius: pill.radius + Style.space(2) }
    width: pillText.implicitWidth + 2 * Style.spacing.xl
    height: Style.space(32)
    radius: Style.space(10)
    color: pill.danger ? Util.alpha(Commons.Color.urgent, pillMouse.containsMouse ? 0.28 : 0.18)
      : Util.alpha(root.textColor, pillMouse.containsMouse ? 0.14 : 0.08)
    scale: pillMouse.pressed ? 0.96 : 1
    Behavior on color { ColorAnimation { duration: Style.duration(120) } }
    Behavior on scale { NumberAnimation { duration: Style.duration(140) } }
    Text {
      id: pillText
      anchors.centerIn: parent
      text: pill.label
      textFormat: Text.PlainText
      color: pill.danger ? Commons.Color.urgent : root.textColor
      font.family: root.uiFont
      font.pixelSize: root.hintSize
      font.weight: Font.DemiBold
    }
    MouseArea {
      id: pillMouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: pill.clicked()
    }
  }

  // ------------------------------------------------------------- sidebar

  Rectangle {
    id: side
    width: root.sideWidth
    height: parent.height
    color: Util.alpha(root.textColor, 0.045)

    Column {
      x: Style.space(14)
      y: Style.space(16)
      width: parent.width - 2 * x
      spacing: Style.space(14)

      Rectangle {
        id: searchBox
        width: parent.width
        height: Style.space(38)
        radius: Style.space(11)
        color: Util.alpha(root.textColor, 0.08)
        border.width: searchInput.activeFocus ? 1 : 0
        border.color: Commons.Color.accent
        Text {
          id: searchIcon
          x: Style.space(11)
          anchors.verticalCenter: parent.verticalCenter
          text: String.fromCodePoint(0xF0349)
          color: root.dimColor
          font.family: Style.font.family
          font.pixelSize: Style.font.body
        }
        TextInput {
          id: searchInput
          anchors.left: searchIcon.right
          anchors.leftMargin: Style.space(8)
          anchors.right: clearButton.left
          anchors.rightMargin: Style.space(4)
          anchors.verticalCenter: parent.verticalCenter
          clip: true
          color: root.textColor
          selectionColor: Util.alpha(Commons.Color.accent, 0.4)
          font.family: root.uiFont
          font.pixelSize: root.labelSize
          Accessible.role: Accessible.EditableText
          Accessible.name: root.tr("set_search")
          onTextChanged: root.query = text
          Keys.onEscapePressed: { text = ""; root.forceActiveFocus() }
          Text {
            visible: searchInput.text === ""
            anchors.verticalCenter: parent.verticalCenter
            text: root.tr("set_search")
            color: Util.alpha(root.textColor, 0.5)
            font: searchInput.font
          }
        }
        Text {
          id: clearButton
          anchors.right: parent.right
          anchors.rightMargin: Style.space(10)
          anchors.verticalCenter: parent.verticalCenter
          visible: searchInput.text !== ""
          text: String.fromCodePoint(0xF0156)
          color: root.dimColor
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          MouseArea {
            anchors.fill: parent
            anchors.margins: -Style.space(6)
            cursorShape: Qt.PointingHandCursor
            onClicked: searchInput.text = ""
          }
        }
      }

      Column {
        id: nav
        width: parent.width
        spacing: Style.space(2)
        Accessible.role: Accessible.PageTabList
        Accessible.name: root.tr("a11y_sections")
        function go(delta) {
          var next = IslandModel.stepChoice(root.navSections, root.section, delta)
          if (next === root.section) return
          root.section = next
          var item = navItems.itemAt(root.navSections.indexOf(next))
          if (item) item.forceActiveFocus()
        }
        Repeater {
          id: navItems
          model: root.navSections
          Rectangle {
            id: item
            required property string modelData
            readonly property bool active: !root.searching && root.section === modelData
            width: nav.width
            height: Style.space(40)
            radius: Style.space(11)
            color: active ? Util.alpha(Commons.Color.accent, 0.18)
              : Util.alpha(root.textColor, navMouse.containsMouse ? 0.08 : 0)
            Behavior on color { ColorAnimation { duration: Style.duration(140) } }
            activeFocusOnTab: active
            Keys.onUpPressed: nav.go(-1)
            Keys.onDownPressed: nav.go(1)
            Accessible.role: Accessible.PageTab
            Accessible.name: root.tr("sec_" + modelData)
            Accessible.checkable: true
            Accessible.checked: active
            Accessible.onPressAction: item.choose()
            IslandFocusRing { radius: item.radius + Style.space(2) }
            function choose() { searchInput.text = ""; root.section = modelData }
            Rectangle {
              visible: item.active
              x: 0
              anchors.verticalCenter: parent.verticalCenter
              width: Style.space(3)
              height: Style.space(16)
              radius: width / 2
              color: Commons.Color.accent
            }
            Text {
              id: glyph
              x: Style.space(14)
              anchors.verticalCenter: parent.verticalCenter
              text: IslandSettings.SECTION_ICONS[item.modelData] || ""
              color: item.active ? Commons.Color.accent : root.dimColor
              font.family: Style.font.family
              font.pixelSize: Style.font.title
            }
            Text {
              anchors.left: glyph.right
              anchors.leftMargin: Style.space(12)
              anchors.right: parent.right
              anchors.rightMargin: Style.space(8)
              anchors.verticalCenter: parent.verticalCenter
              elide: Text.ElideRight
              text: root.tr("sec_" + item.modelData)
              color: item.active ? root.textColor : root.dimColor
              font.family: root.uiFont
              font.pixelSize: root.labelSize
              font.weight: item.active ? Font.DemiBold : Font.Medium
            }
            MouseArea {
              id: navMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: item.choose()
            }
          }
        }
      }
    }

    // Who made it, small and quiet, at the very bottom.
    Text {
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.bottom: parent.bottom
      anchors.margins: Style.space(14)
      wrapMode: Text.WordWrap
      text: root.tr("credit", "simayon.notch" + (root.island.version ? " v" + root.island.version : ""))
      color: Util.alpha(root.textColor, 0.55)
      font.family: root.uiFont
      font.pixelSize: Style.font.bodySmall
    }
  }

  // ------------------------------------------------------------- page

  Flickable {
    id: flick
    x: root.sideWidth
    width: parent.width - root.sideWidth
    height: parent.height
    contentWidth: width
    contentHeight: page.height + 2 * page.y
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    Column {
      id: page
      readonly property real maxWidth: Style.space(760)
      x: Math.max(Style.space(28), (flick.width - maxWidth) / 2)
      y: Style.space(24)
      width: Math.min(maxWidth, flick.width - 2 * Style.space(28))
      spacing: Style.space(18)
      opacity: 1
      NumberAnimation { id: pageIn; target: page; property: "opacity"; from: 0; to: 1; duration: Style.duration(180); easing.type: Easing.OutCubic }

      Column {
        width: parent.width
        spacing: Style.space(4)
        Text {
          width: parent.width
          text: root.searching ? root.tr("settings_results") : root.tr("sec_" + root.section)
          color: root.textColor
          font.family: root.uiFont
          font.pixelSize: root.titleSize
          font.weight: Font.Bold
        }
        Text {
          width: parent.width
          visible: !root.searching
          text: root.tr("secdesc_" + root.section)
          color: root.dimColor
          wrapMode: Text.WordWrap
          lineHeight: 1.2
          font.family: root.uiFont
          font.pixelSize: root.labelSize
        }
      }

      // Things to know before you change anything on this page.
      Rectangle {
        width: parent.width
        visible: root.noteText !== ""
        height: noteLabel.height + 2 * Style.space(12)
        radius: Style.space(12)
        color: Util.alpha(Commons.Color.warning, 0.14)
        border.width: 1
        border.color: Util.alpha(Commons.Color.warning, 0.35)
        Text {
          id: noteLabel
          x: Style.space(14)
          y: Style.space(12)
          width: parent.width - 2 * x
          wrapMode: Text.WordWrap
          text: root.noteText
          color: root.textColor
          lineHeight: 1.2
          font.family: root.uiFont
          font.pixelSize: root.hintSize
        }
      }

      Text {
        width: parent.width
        visible: root.searching && root.groups.length === 0
        text: root.tr("settings_noResults", root.query.trim())
        color: root.dimColor
        wrapMode: Text.WordWrap
        font.family: root.uiFont
        font.pixelSize: root.labelSize
      }

      Repeater {
        model: root.groups
        Column {
          id: group
          required property var modelData
          width: page.width
          spacing: Style.space(8)

          Text {
            x: Style.space(4)
            text: group.modelData.title
            color: root.textColor
            font.family: root.uiFont
            font.pixelSize: root.groupSize
            font.weight: Font.Bold
          }

          Rectangle {
            width: parent.width
            height: cardRows.height
            radius: Style.space(14)
            color: Util.alpha(root.textColor, 0.05)
            border.width: 1
            border.color: Util.alpha(root.textColor, 0.07)

            Column {
              id: cardRows
              width: parent.width
              Repeater {
                model: group.modelData.keys
                Loader {
                  id: slot
                  required property string modelData
                  required property int index
                  width: cardRows.width
                  height: item ? item.height : 0
                  sourceComponent: modelData === "@layoutSetup" ? layoutSetupComp
                    : (modelData === "@monitorSetup" || modelData === "monitor") ? monitorSetupComp
                    : modelData === "@mediaPreview" ? (root.island.cfg.showMedia ? mediaPreviewComp : null)
                    : modelData === "@cornerPreview" ? previewComp
                    : modelData === "@systemActions" ? actionsComp : rowComp
                  // Read by the loaded item through its parent (the loader).
                  property string rowKey: modelData
                  property bool last: index === group.modelData.keys.length - 1
                }
              }
            }
          }
        }
      }

      Item { width: 1; height: Style.space(6) }
    }
  }

  Component {
    id: rowComp
    SettingsRow {
      view: root
      spec: IslandSettings.spec(parent.rowKey)
      last: parent.last
    }
  }

  Component {
    id: layoutSetupComp
    Column {
      id: setup
      x: Style.space(14)
      width: parent.width
      height: implicitHeight + Style.space(12)
      spacing: Style.space(8)
      property bool saveFailed: false
      Item { width: 1; height: Style.space(5) }
      Row {
        width: parent.width - Style.space(28)
        spacing: Style.space(10)
        Repeater {
          model: ["clock", "corner"]
          Column {
            id: choice
            required property string modelData
            readonly property bool corner: modelData === "corner"
            width: (parent.width - parent.spacing) / 2
            spacing: Style.space(5)
            Rectangle {
              id: sample
              width: parent.width; height: Style.space(68)
              radius: Style.space(9)
              color: Commons.Color.bar.background
              border.color: Util.alpha(root.textColor, 0.12); border.width: 1
              Rectangle {
                x: Style.space(7); y: Style.space(7)
                width: parent.width - 2*x; height: Style.space(15); radius: height/2
                color: Util.alpha(root.textColor, 0.14)
              }
              Rectangle {
                x: choice.corner ? sample.width - width - Style.space(10) : (sample.width-width)/2
                y: Style.space(23); width: Style.space(choice.corner ? 32 : 64); height: Style.space(32)
                radius: Style.space(choice.corner ? 16 : 11)
                color: Util.alpha(Commons.Color.accent, 0.18)
                border.color: Commons.Color.accent; border.width: 1
                Text {
                  anchors.centerIn: parent
                  text: choice.corner ? "2" : "9:41"
                  color: root.textColor; font.family: root.uiFont; font.pixelSize: root.hintSize
                }
              }
            }
            Pill {
              label: root.tr("layout_" + choice.modelData)
              enabled: root.island.canApplyLayout
              onClicked: setup.saveFailed = !root.island.chooseLayout(choice.modelData)
            }
          }
        }
      }
      Pill {
        label: root.tr("layout_undo")
        visible: !!root.island.layoutUndo && root.island.canApplyLayout
        onClicked: setup.saveFailed = !root.island.undoLastLayout()
      }
      Text {
        visible: setup.saveFailed || !root.island.canApplyLayout
        width: parent.width - Style.space(28)
        text: root.tr(setup.saveFailed ? "layout_saveFailed" : "layout_needsWriter")
        wrapMode: Text.WordWrap; color: root.dimColor
        font.family: root.uiFont; font.pixelSize: root.hintSize
      }
    }
  }

  Component {
    id: monitorSetupComp
    Column {
      id: displaySetup
      x: Style.space(14)
      width: parent.width
      height: implicitHeight + Style.space(14)
      spacing: Style.space(6)
      Item { width: 1; height: Style.space(2) }
      Text {
        text: root.tr("set_monitor"); color: root.textColor
        font.family: root.uiFont; font.pixelSize: root.labelSize
      }
      Flow {
        width: parent.width - Style.space(28)
        spacing: Style.space(7)
        Repeater {
          model: ["*"].concat(root.island.monitorNames)
          Pill {
            required property string modelData
            label: (root.island.cfg.monitor === modelData ? "✓  " : "")
              + (modelData === "*" ? root.tr("monitor_all") : modelData)
            onClicked: root.save("monitor", modelData)
          }
        }
      }
      Text {
        visible: !root.island.monitorNames.length || (root.island.cfg.monitor !== "*"
          && root.island.monitorNames.indexOf(root.island.cfg.monitor) < 0)
        width: parent.width - Style.space(28)
        text: !root.island.monitorNames.length ? root.tr("monitor_empty")
          : root.tr("monitor_fallback", root.island.monitorTargets[0] || "")
        textFormat: Text.PlainText
        wrapMode: Text.WordWrap; color: root.dimColor
        font.family: root.uiFont; font.pixelSize: root.hintSize
      }
    }
  }

  Component {
    id: mediaPreviewComp
    MediaPresetPreview { width: parent.width; island: root.island }
  }

  // A live look at the corner droplet in the chosen style, with the real
  // battery, volume, timer and music, on a stand-in for the screen's corner.
  Component {
    id: previewComp
    Item {
      id: preview
      height: Style.space(150)
      readonly property bool on: root.island.cfg.cornerDroplet && root.island.cfg.cornerMode
      readonly property string edge: root.island.barPosition || "top"
      readonly property string choice: root.island.cfg.cornerPosition === "auto"
        ? (edge === "bottom" ? "bottom-right" : "top-right") : root.island.cfg.cornerPosition

      Rectangle {
        id: stage
        x: Style.space(16); y: Style.space(14)
        width: parent.width - 2 * x; height: parent.height - 2 * y
        radius: Style.space(10)
        color: Util.alpha(Commons.Color.bar.background, 0.9)
        border.width: 1
        border.color: Util.alpha(root.textColor, 0.1)
        clip: true

        Rectangle {
          readonly property bool side: IslandGeometry.isVertical(preview.edge)
          x: preview.edge === "right" ? parent.width - width - Style.space(8) : Style.space(8)
          y: preview.edge === "bottom" ? parent.height - height - Style.space(8) : Style.space(8)
          width: side ? Style.space(16) : parent.width - Style.space(16)
          height: side ? parent.height - Style.space(16) : Style.space(16)
          radius: Style.space(6)
          color: Util.alpha(root.textColor, 0.1)
        }
        Rectangle {
          visible: preview.on
          readonly property var rect: IslandGeometry.cornerBox(preview.choice, preview.edge,
            stage.width, stage.height, width, height, Style.space(12), Style.space(12), Style.space(22))
          x: rect.x; y: rect.y
          width: glance.implicitWidth
          height: glance.implicitHeight
          radius: height / 2
          color: glance.badgeFace ? "transparent" : Util.alpha(root.textColor, 0.1)
          border.width: glance.badgeFace ? 0 : 1
          border.color: Util.alpha(root.textColor, 0.12)
          CornerGlance {
            id: glance
            anchors.centerIn: parent
            island: root.island
            look: root.island.cfg.cornerStyle
            cornerRight: !preview.choice.endsWith("-left")
            cornerBottom: preview.choice.startsWith("bottom-")
            faceFill: Util.alpha(root.textColor, 0.12)
          }
        }
        Text {
          visible: !preview.on
          anchors.centerIn: parent
          width: parent.width - Style.space(40)
          horizontalAlignment: Text.AlignHCenter
          wrapMode: Text.WordWrap
          text: root.tr("settings_previewOff")
          color: root.dimColor
          font.family: root.uiFont
          font.pixelSize: root.hintSize
        }
        Text {
          visible: preview.on
          anchors.left: preview.choice.endsWith("-left") ? undefined : parent.left
          anchors.right: preview.choice.endsWith("-left") ? parent.right : undefined
          anchors.bottom: parent.bottom
          anchors.margins: Style.space(10)
          text: root.tr("settings_preview")
          color: Util.alpha(root.textColor, 0.6)
          font.family: root.uiFont
          font.pixelSize: Style.font.bodySmall
        }
      }
    }
  }

  // Things that need Omarchy to change too, and the way back.
  Component {
    id: actionsComp
    Item {
      id: actions
      height: flow.height + actionsNote.height + Style.space(14) + Style.space(8) + Style.space(14)
      property bool confirming: false
      Timer { id: confirmTimer; interval: 3500; onTriggered: actions.confirming = false }
      Flow {
        id: flow
        x: Style.space(16); y: Style.space(14)
        width: parent.width - 2 * x
        spacing: Style.spacing.sm
        Pill {
          label: root.tr(root.island.osdEnabled ? "act_osdOff" : "act_osdOn")
          onClicked: root.island.setOsd(!root.island.osdEnabled)
        }
        Pill {
          label: root.tr(root.island.notificationsEnabled ? "act_notifyOff" : "act_notifyOn")
          onClicked: root.island.setNotifications(root.island.notificationsEnabled ? "off" : "island")
        }
        Pill { label: root.tr("act_place"); onClicked: root.island.placeByClock() }
        Pill { label: root.tr("act_openConfig"); onClicked: root.island.openConfig() }
        Pill {
          danger: true
          label: root.tr(actions.confirming ? "act_resetConfirm" : "act_reset")
          onClicked: {
            if (actions.confirming) { actions.confirming = false; root.island.resetSettings() }
            else { actions.confirming = true; confirmTimer.restart() }
          }
        }
      }
      Text {
        id: actionsNote
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Style.space(16)
        anchors.top: flow.bottom
        anchors.topMargin: Style.space(8)
        text: root.tr("note_reset")
        color: root.dimColor
        wrapMode: Text.WordWrap
        lineHeight: 1.2
        font.family: root.uiFont
        font.pixelSize: root.hintSize
      }
    }
  }
}
