import QtQuick
import QtQuick.Shapes
import qs.Commons
import qs.Commons as Commons
import "AgentModel.js" as AgentModel

Item {
  id: root
  property string agent: ""
  property string label: ""
  property real size: Style.space(22)
  property bool muted: false
  property string styleChoice: "agent"
  property bool levitating: false
  property bool animate: true
  readonly property bool spinning: levitating && animate && !muted && visible && opacity > 0 && Style.duration(4800) > 0
  property real phase: 0
  readonly property real bob: spinning ? Style.space(1.8) * Math.sin(phase * Math.PI / 180) : 0
  NumberAnimation on phase {
    running: root.spinning
    from: 0; to: 360
    duration: Style.duration(4800)
    loops: Animation.Infinite
  }
  readonly property string displayName: AgentModel.displayName(agent)
  readonly property string kind: AgentModel.hatKind(agent, styleChoice)
  readonly property color ink: muted ? Commons.Color.bar.text : Commons.Color.warning
  width: size
  height: size
  Accessible.role: Accessible.Graphic
  Accessible.name: label

  Shape {
    objectName: "northwestHat"
    anchors.centerIn: parent
    anchors.verticalCenterOffset: root.bob
    visible: root.kind !== "angel-ring"
    width: 20
    height: 20
    scale: root.size / width
    // The crown points northwest on every screen corner.
    rotation: -45
    transform: Rotation {
      origin.x: 10; origin.y: 10
      axis.x: 0; axis.y: 1; axis.z: 0
      angle: root.spinning ? root.phase : 0
    }
    antialiasing: true
    ShapePath {
      strokeColor: Commons.Color.bar.background
      strokeWidth: 1.15
      joinStyle: ShapePath.RoundJoin
      fillColor: root.ink
      PathSvg {
        path: {
          switch (root.kind) {
            case "top-hat":
              return "M6 4 Q10 3 14 4 L14 12 H18 Q19 13 18 15 Q10 17 2 15 Q1 13 2 12 H6 Z"
            case "wizard":
              return "M4 12 L8 3 Q12 4 15 7 L11 7 L15 12 H18 Q19 14 17 15 Q10 17 2 15 Q1 14 2 12 Z"
            case "beanie":
              return "M8.3 4 Q7 1 10 1 Q13 1 11.7 4 Q16 5 16 12 L17 13 V15 H3 V13 L4 12 Q4 5 8.3 4 Z"
            case "bucket":
              return "M6 5 Q10 3.5 14 5 L15 11 L18 14 Q10 17 2 14 L5 11 Z"
            case "cap":
              return "M3 12 Q3 5 10 5 Q15 5 15 11 L19 13 Q20 14 17 15 H6 Q2 15 3 12 Z"
            case "beret":
              return "M10 4 L12 4 L11 7 Q17 7 17 11 Q16 14 12 15 H5 Q2 14 2 11 Q3 8 9 7 Z"
            default:
              return "M5 12 L6 6 Q8 4 10 6 Q13 4 15 7 L15 12 Q17 13 19 11 Q20 14 17 15 Q10 17 2 15 Q1 13 5 12 Z"
          }
        }
      }
    }
    ShapePath {
      strokeColor: Commons.Color.bar.background
      strokeWidth: 1.2
      capStyle: ShapePath.RoundCap
      fillColor: "transparent"
      PathSvg {
        path: root.kind === "wizard" ? "M6 11 Q10 12 13 11"
          : root.kind === "cap" ? "M6 12 Q11 13 15 11"
          : root.kind === "beret" ? "M5 13 Q10 14 15 12"
          : "M5 11.5 Q10 13 15 11.5"
      }
    }
  }
  Shape {
    id: halo
    anchors.centerIn: parent
    anchors.verticalCenterOffset: root.bob
    visible: root.kind === "angel-ring"
    width: 20; height: 20
    scale: root.size / width
    antialiasing: true
    ShapePath {
      fillColor: "transparent"
      strokeColor: Commons.Color.bar.background
      strokeWidth: 3.6
      PathSvg { path: "M1.8 10 A8.2 3.4 0 1 0 18.2 10 A8.2 3.4 0 1 0 1.8 10" }
    }
    ShapePath {
      fillColor: "transparent"
      strokeColor: root.ink
      strokeWidth: 2.1
      PathSvg { path: "M1.8 10 A8.2 3.4 0 1 0 18.2 10 A8.2 3.4 0 1 0 1.8 10" }
    }
    Rectangle {
      readonly property real orbit: (root.spinning ? root.phase : 205) * Math.PI / 180
      width: 2.8; height: width; radius: width / 2
      x: 10 + 8.2 * Math.cos(orbit) - width / 2
      y: 10 + 3.4 * Math.sin(orbit) - height / 2
      color: Qt.lighter(root.ink, 1.7)
      opacity: 0.65 + 0.25 * Math.sin(orbit)
    }
  }

}
