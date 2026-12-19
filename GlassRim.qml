import QtQuick

// A static specular rim, not a desktop capture or a refraction shader.
Canvas {
  id: rim
  required property real radius
  required property real intensity
  onWidthChanged: requestPaint()
  onHeightChanged: requestPaint()
  onRadiusChanged: requestPaint()
  onIntensityChanged: requestPaint()
  onAvailableChanged: if (available) requestPaint()

  onPaint: {
    const c = getContext("2d")
    c.clearRect(0, 0, width, height)
    if (width < 3 || height < 3 || intensity <= 0) return
    const gradient = c.createLinearGradient(0, 0, width * 0.45, height)
    gradient.addColorStop(0, Qt.rgba(1, 1, 1, 0.82 * intensity))
    gradient.addColorStop(0.32, Qt.rgba(1, 1, 1, 0.13 * intensity))
    gradient.addColorStop(0.68, Qt.rgba(0, 0, 0, 0.22 * intensity))
    gradient.addColorStop(1, Qt.rgba(1, 1, 1, 0.46 * intensity))
    const r = Math.max(0, Math.min(radius - 0.7, (height - 2) / 2, (width - 2) / 2))
    c.beginPath()
    c.roundedRect(0.8, 0.8, width - 1.6, height - 1.6, r, r)
    c.lineWidth = 1.2
    c.strokeStyle = gradient
    c.stroke()
  }
}
