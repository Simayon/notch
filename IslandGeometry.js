.pragma library

// Where the island sits, for a bar on any edge. Everything is worked out in
// two axes: "along" runs with the bar (x on a top or bottom bar, y on a side
// bar) and "across" is the depth from the screen edge into the screen. The
// island's window spans the whole length of its edge, so along coordinates
// are the same as the screen's.

var EDGES = ["top", "bottom", "left", "right"]

function edge(position) {
  var p = String(position || "").toLowerCase()
  return EDGES.indexOf(p) !== -1 ? p : "top"
}

function isVertical(e) {
  return e === "left" || e === "right"
}

// A rectangle in window coordinates from along/across extents. winW and
// winH are the island window's size; across is measured from the edge the
// bar is on, so "from 0" always touches the screen edge.
function rect(e, winW, winH, alongStart, alongLen, acrossFrom, acrossLen) {
  var a = Math.round(alongStart), l = Math.max(0, Math.round(alongLen))
  var f = Math.round(acrossFrom), d = Math.max(0, Math.round(acrossLen))
  switch (e) {
    case "bottom": return { x: a, y: winH - f - d, width: l, height: d }
    case "left": return { x: f, y: a, width: d, height: l }
    case "right": return { x: winW - f - d, y: a, width: d, height: l }
    default: return { x: a, y: f, width: l, height: d }
  }
}

// A chosen corner is in screen coordinates, independent of the bar edge.
// Leave room for the bar only when it shares that side.
function cornerBox(position, barEdge, winW, winH, w, h, marginX, marginY, barSize) {
  var left = position.endsWith("-left")
  var bottom = position.startsWith("bottom-")
  var mx = marginX + ((left && barEdge === "left") || (!left && barEdge === "right") ? barSize : 0)
  var my = marginY + ((!bottom && barEdge === "top") || (bottom && barEdge === "bottom") ? barSize : 0)
  var x = left ? mx : winW - mx - w
  var y = bottom ? winH - my - h : my
  return { x: Math.round(Math.max(0, Math.min(winW - w, x))),
    y: Math.round(Math.max(0, Math.min(winH - h, y))), width: w, height: h }
}

// Keep a pushed droplet and its controls in the usable screen area, even
// when a long lyric, scaling, or a transition changes the actual footprint.
function lyricsPushedDropletY(top, bottom, lyricsY, lyricsHeight, gap, dropletHeight) {
  return Math.round(Math.max(top, Math.min(bottom - dropletHeight, lyricsY + lyricsHeight + gap)))
}

function lowerCornerForHat(y, h, screenHeight, shift, bottomInset) {
  if (!(shift > 0)) return y
  return Math.max(y, Math.min(y + shift, screenHeight - bottomInset - h))
}

// Keep the outgoing controls on their original screen coordinates as the
// container adds room inward for the slider.
function cornerMorphOffset(growth, anchoredAtEnd) {
  return (anchoredAtEnd ? 1 : -1) * growth / 2
}

// Capacity labels follow the menu axis, but stay inside the visible surface.
function cornerLabelBox(x, y, w, h, areaW, areaH, labelW, labelH, inset, stacked, left, safeTop) {
  var clamp = function(value, min, max) { return Math.max(min, Math.min(value, max)) }
  var capacityW = stacked ? areaW : left ? areaW - x - w - inset : x - inset
  var width = clamp(labelW, 0, Math.max(0, capacityW))
  var labelX = stacked ? x + (w - width) / 2 : left ? x + w + inset : x - width - inset
  var above = y - labelH - inset
  var labelY = !stacked ? y + (h - labelH) / 2 : above >= (safeTop || 0) ? above : y + h + inset
  return { x: Math.round(clamp(labelX, 0, areaW - width)),
    y: Math.round(clamp(labelY, 0, areaH - labelH)), width: width }
}

// Explicit corner clicks use the droplet even in Auto; passive peeks retain
// their existing fixed-corner behavior.
function panelAtCorner(corner, fixedCorner, mode, openAnchor) {
  return corner && (mode === "open" ? openAnchor === "corner" : mode === "peek" && fixedCorner)
}

// Keep the two screen-facing edges of the clicked pill fixed while growing
// inward. Clamp to the screen if the requested card is larger than the room.
function cornerPanelBox(pill, left, bottom, areaW, areaH, w, h) {
  var x = left ? pill.x : pill.x + pill.width - w
  var y = bottom ? pill.y + pill.height - h : pill.y
  return { x: Math.max(0, Math.min(areaW - w, x)),
    y: Math.max(0, Math.min(areaH - h, y)), width: w, height: h }
}

// On a bottom corner, reserve the larger of the open-player and open-menu
// footprints. The compact lyric and full player keep the same top anchor.
function lyricsPushTop(top, bottom, fromBottom, playerHeight, dropletHeight, compactHeight, menuHeight, gap) {
  var stack = Math.max(playerHeight + dropletHeight, compactHeight + menuHeight) + gap
  return fromBottom ? Math.max(top, bottom - stack) : top
}

// Keep the lyrics and player attached to the same edge of the droplet.
function lyricsNextToCorner(pill, areaW, areaH, w, h, gap, left, bottom, stack, grownWidth) {
  var sideRoom = left ? areaW - (pill.x + pill.width) : pill.x
  var stacked = stack || sideRoom < grownWidth + 2 * gap
  var x = stacked ? (left ? pill.x : pill.x + pill.width - w)
    : left ? pill.x + pill.width + gap : pill.x - w - gap
  // An explicitly stacked rail reserves room on the screen-edge side.
  // A narrow-screen fallback with no reserved rail still grows inward.
  var y = stack ? (bottom ? pill.y + pill.height + gap : pill.y - gap - h)
    : stacked ? (bottom ? pill.y - gap - h : pill.y + pill.height + gap)
    : bottom ? pill.y + pill.height - h : pill.y
  return { x: Math.max(0, Math.min(areaW - w, x)), y: Math.max(0, Math.min(areaH - h, y)) }
}

function lyricsNextToClock(edge, areaW, areaH, center, clockLength, inset, w, h, gap, preferLeft, grownWidth, pillDepth) {
  var vertical = isVertical(edge)
  var span = vertical ? areaH : areaW
  var along = vertical ? h : w
  var needed = vertical ? h : grownWidth
  var leftEnd = center - clockLength / 2 - gap
  var rightStart = center + clockLength / 2 + gap
  var fitsLeft = leftEnd - needed >= gap
  var fitsRight = rightStart + needed <= span - gap
  var sideLeft = fitsLeft && (preferLeft || !fitsRight)
  var beside = fitsLeft || fitsRight
  var start = beside ? (sideLeft ? leftEnd - along : rightStart) : center - along / 2
  var depth = inset + (beside ? 0 : pillDepth + gap)
  var rectValue = rect(edge, areaW, areaH, start, along, depth, vertical ? w : h)
  return { x: Math.max(0, Math.min(areaW - w, rectValue.x)), y: Math.max(0, Math.min(areaH - h, rectValue.y)) }
}

// Keeps a span of `len` centered on `center` inside [margin, total - margin],
// so an island anchored to a clock near a screen corner stays on screen.
function clampCenter(center, len, total, margin) {
  var half = len / 2
  var lo = half + margin, hi = total - half - margin
  if (hi < lo) return total / 2
  return Math.max(lo, Math.min(hi, center))
}

// The 4x4 matrix (row-major, as Qt.matrix4x4 takes it) that turns the
// island silhouette, drawn hanging from a top bar with its ears at y = 0,
// into the right orientation for edge `e`. u runs along the silhouette
// (0..along + 2 * ear), v is its depth (0..depth). The result sits in the
// body's own coordinates, ears sticking out by `ear` on both ends.
function shapeMatrix(e, depth, ear) {
  switch (e) {
    case "bottom": return [1, 0, 0, -ear, 0, -1, 0, depth, 0, 0, 1, 0, 0, 0, 0, 1]
    case "left": return [0, 1, 0, 0, 1, 0, 0, -ear, 0, 0, 1, 0, 0, 0, 0, 1]
    case "right": return [0, -1, 0, depth, 1, 0, 0, -ear, 0, 0, 1, 0, 0, 0, 0, 1]
    default: return [1, 0, 0, -ear, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]
  }
}

// Breadth-first search below `rootItem` for the bar slot or widget of
// `moduleName`. Best effort over the bar's internals: anything unexpected
// just means "not found". Visits at most `limit` items.
function findModule(rootItem, moduleName, limit) {
  if (!rootItem) return null
  var queue = [rootItem], seen = 0, max = limit || 4000
  while (queue.length > 0 && seen < max) {
    var item = queue.shift()
    seen++
    try {
      if (item !== rootItem && item.moduleName === moduleName && item.width > 0 && item.height > 0
          && item.visible !== false)
        return item
      var kids = item.children
      if (kids) for (var i = 0; i < kids.length; i++) if (kids[i]) queue.push(kids[i])
    } catch (e) {
      // A child torn down mid-walk; skip it.
    }
  }
  return null
}

// Along-axis center and length of `item` in its window's coordinates.
function alongSpan(item, vertical) {
  var p = item.mapToItem(null, 0, 0)
  return vertical
    ? { center: p.y + item.height / 2, length: item.height }
    : { center: p.x + item.width / 2, length: item.width }
}
