import QtQuick
import qs.Commons
import qs.Commons as Commons
import "IslandSettings.js" as IslandSettings
import "IslandIcons.js" as IslandIcons

// One setting inside a card: its name and explanation on the left, the
// control on the right (or below, when the control is too wide to share the
// line). A setting that depends on another is dimmed and says what to turn on.
Item {
  id: row

  required property var view
  required property var spec
  property bool last: false

  readonly property var island: view.island
  readonly property string key: spec.key
  readonly property var value: key === "motionStyle" && island.canApplyLayout && !island.cfg.animations ? "off" : island.cfg[key]
  readonly property string hintKey: "hint_" + key
  readonly property var need: IslandSettings.needOf(key)
  readonly property bool available: !need || island.cfg[need.key] === need.value
  readonly property real padX: Style.space(16)
  readonly property real padY: Style.space(13)
  readonly property real inner: Math.max(0, width - 2 * padX)
  // Wide controls and long text fields get their own line under the name.
  readonly property bool wideField: spec.key === "statusOrder" || spec.key === "icsSources" || spec.key === "agendaCommand"
    || spec.key === "statusPrivate"
  readonly property real labelRoom: view.has(hintKey) ? Style.space(220) : Style.space(145)
  readonly property bool stacked: spec.type === "cities" || wideField
    || control.width + Style.spacing.xl > inner - labelRoom

  height: 2 * padY + (stacked ? labels.height + Style.spacing.md + control.height
                              : Math.max(labels.height, control.height))
  opacity: available ? 1 : 0.5
  Behavior on opacity { NumberAnimation { duration: Style.duration(160) } }

  Column {
    id: labels
    x: row.padX
    y: row.stacked ? row.padY : (row.height - height) / 2
    width: row.stacked ? row.inner : Math.max(0, row.inner - control.width - Style.spacing.xl)
    spacing: Style.space(3)
    Text {
      width: parent.width
      text: row.view.tr("set_" + row.key)
      color: row.view.textColor
      wrapMode: Text.WordWrap
      font.family: row.view.uiFont
      font.pixelSize: row.view.labelSize
      font.weight: Font.Medium
    }
    Text {
      width: parent.width
      visible: row.view.has(row.hintKey)
      text: visible ? row.view.tr(row.hintKey) : ""
      color: row.view.dimColor
      wrapMode: Text.WordWrap
      lineHeight: 1.2
      font.family: row.view.uiFont
      font.pixelSize: row.view.hintSize
    }
    Text {
      width: parent.width
      visible: !row.available
      text: !visible ? "" : row.need.value === true
        ? row.view.tr("settings_needs", row.view.tr("set_" + row.need.key))
        : row.view.tr("settings_needsValue", row.view.tr("set_" + row.need.key)).replace("%2", row.view.tr("opt_" + row.need.value))
      color: Commons.Color.accent
      wrapMode: Text.WordWrap
      font.family: row.view.uiFont
      font.pixelSize: row.view.hintSize
      font.weight: Font.Medium
    }
  }

  Loader {
    id: control
    enabled: row.available
    x: row.stacked ? row.padX : row.width - row.padX - width
    y: row.stacked ? row.padY + labels.height + Style.spacing.md : (row.height - height) / 2
    sourceComponent: {
      if (row.key === "idleIcon") return iconPickerComp
      switch (row.spec.type) {
        case "bool": return toggleComp
        case "int": return stepperComp
        case "cities": return citiesComp
        case "string": return fieldComp
        default: return segmentComp
      }
    }
  }

  Rectangle {
    visible: !row.last
    x: row.padX
    y: row.height - 1
    width: row.inner
    height: 1
    color: Util.alpha(row.view.textColor, 0.07)
  }

  Component {
    id: toggleComp
    IslandToggle {
      label: row.view.tr("set_" + row.key)
      checked: row.value === true
      onToggled: (v) => row.view.save(row.key, v)
    }
  }
  Component {
    id: stepperComp
    IslandStepper {
      uiFamily: row.view.uiFont
      label: row.view.tr("set_" + row.key)
      value: row.value
      from: row.spec.min
      to: row.spec.max
      step: row.spec.step
      suffix: row.view.suffixFor(row.key)
      onStepped: (v) => row.view.save(row.key, v)
    }
  }
  // The icon in the notch: ‹ name › through the built-ins and the user's
  // files, with a live preview of what the notch will show.
  Component {
    id: iconPickerComp
    Row {
      id: picker
      readonly property var names: IslandIcons.pickerList(row.island.iconFiles, String(row.value || ""))
      readonly property int index: Math.max(0, names.indexOf(String(row.value || "")))
      readonly property string shown: names[index] || ""
      spacing: Style.spacing.md
      Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: Style.space(48)
        height: Style.space(22)
        radius: Style.space(7)
        color: Util.alpha(row.view.textColor, 0.07)
        IdleIcon {
          anchors.centerIn: parent
          builtin: row.island.iconBuiltin
          source: row.island.iconUrl
          tinted: row.island.iconTinted
          tint: Commons.Color.accent
          detailTint: Commons.Color.foreground
          along: Style.space(36)
          across: Style.space(12)
        }
      }
      IslandStepper {
        uiFamily: row.view.uiFont
        anchors.verticalCenter: parent.verticalCenter
        label: row.view.tr("set_idleIcon")
        text: picker.shown.length > 22 ? picker.shown.slice(0, 21) + "…" : picker.shown
        value: picker.index
        from: 0
        to: Math.max(0, picker.names.length - 1)
        leftGlyph: "‹"
        rightGlyph: "›"
        leftLabel: "‹"
        rightLabel: "›"
        wrap: true
        onStepped: (v) => row.view.save(row.key, picker.names[v])
      }
    }
  }
  Component {
    id: segmentComp
    IslandSegment {
      uiFamily: row.view.uiFont
      textSize: Style.font.body
      chipHeight: Style.space(26)
      maxWidth: row.inner
      label: row.view.tr("set_" + row.key)
      options: row.view.optionsFor(row.spec)
      value: row.value
      onPicked: (v) => row.view.save(row.key, v)
    }
  }
  // The city list is edited as rows, not as text: name and zone per row with
  // reorder/remove buttons, and an add row whose zone field searches the
  // IANA zone list.
  Component {
    id: citiesComp
    IslandCitiesEditor {
      uiFamily: row.view.uiFont
      island: row.island
      width: row.inner
      cities: row.value
      onAccepted: (c) => row.view.save(row.key, c)
    }
  }
  Component {
    id: fieldComp
    IslandField {
      uiFamily: row.view.uiFont
      island: row.island
      label: row.view.tr("set_" + row.key)
      revertOnLeave: true
      width: row.wideField ? row.inner : Math.min(Style.space(240), row.inner * 0.5)
      text: String(row.value || "")
      onAccepted: (t) => row.view.save(row.key, t)
    }
  }
}
