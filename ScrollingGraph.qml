import QtQuick
import qs.Commons

// A history graph that glides left between samples instead of jumping one
// step on every refresh. The canvas is drawn one sample wider than the
// graph, with the newest point just past the right edge, then slid left by
// one sample over the poll interval, so that point arrives as the next
// sample does. It repaints only when data changes; between samples it is
// only moved, which is cheap even for dozens of graphs.
Item {
  id: graph

  property var primary: []
  property var secondary: []
  property int historySize: 60
  property int intervalMs: 1000
  // function(ctx, width, height, primary, secondary): draws the series with
  // sample i of historySize at x = width * i / (historySize - 1).
  property var paintFn: null

  readonly property real step: width / Math.max(1, historySize - 1)
  readonly property bool gliding: !Style.reduceMotion && intervalMs > 0 && visible

  clip: true

  Canvas {
    id: canvas
    y: 0
    width: graph.width + graph.step
    height: graph.height

    onPaint: {
      var ctx = getContext("2d")
      ctx.reset()
      ctx.clearRect(0, 0, width, height)
      if (typeof graph.paintFn !== "function") return
      if (graph.gliding) ctx.translate(graph.step, 0)
      graph.paintFn(ctx, graph.width, graph.height, graph.primary, graph.secondary)
    }

    onPainted: {
      if (graph.gliding) slide.restart()
      else {
        slide.stop()
        canvas.x = 0
      }
    }
  }

  NumberAnimation {
    id: slide
    target: canvas
    property: "x"
    from: 0
    to: -graph.step
    duration: graph.intervalMs
  }

  onPrimaryChanged: canvas.requestPaint()
  onSecondaryChanged: canvas.requestPaint()
  onWidthChanged: canvas.requestPaint()
  onHeightChanged: canvas.requestPaint()
  onGlidingChanged: canvas.requestPaint()
}
