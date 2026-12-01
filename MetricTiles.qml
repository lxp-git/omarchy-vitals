import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.Commons
import qs.Ui as Ui
import "Model.js" as Model

ColumnLayout {
  id: metricTiles
  required property var root
  Layout.fillWidth: true

        GridLayout {
          id: moduleGrid
          Layout.fillWidth: true
          Layout.preferredHeight: root.displayedModuleGridHeight
          Layout.minimumHeight: root.minimumModuleGridHeight
          Layout.maximumHeight: 560
          columns: 2
          rowSpacing: Style.space(2)
          columnSpacing: Style.space(2)

          Repeater {
            model: ["cpu", "memory", "network", "disk", "gpu", "storage"]

            Rectangle {
              id: tile
              required property string modelData
              Layout.fillWidth: true
              Layout.fillHeight: true
              Layout.minimumHeight: root.moduleTileMinimumHeight(tile.modelData)
              Layout.columnSpan: 1
              radius: Style.cornerRadius
              color: Util.alpha(root.barForeground, 0.075)
              clip: true

              readonly property bool graphable: modelData === "cpu" || modelData === "memory" || modelData === "network" || modelData === "disk" || modelData === "gpu"
              readonly property bool graphVisible: tile.graphable && root.moduleGraphEnabled(tile.modelData)
              readonly property string heading: modelData === "cpu" ? "CPU"
                : modelData === "memory" ? "MEMORY"
                : modelData === "network" ? "NETWORK"
                : modelData === "disk" ? "DISK I/O" : modelData === "gpu" ? "GPU" : "STORAGE"
              readonly property string value: modelData === "cpu" ? Math.round(root.cpuUsage) + "%"
                : modelData === "memory" ? Math.round(root.memoryUsage) + "%"
                : modelData === "network" ? "↓ " + Model.formatRate(root.networkRxRate) + "   ↑ " + Model.formatRate(root.networkTxRate)
                : modelData === "disk" ? "R " + Model.formatRate(root.diskReadRate) + " · W " + Model.formatRate(root.diskWriteRate)
                : modelData === "gpu" ? root.gpuDisplayValue()
                : (root.primaryStorage() ? Model.mountPercent(root.primaryStorage()) + "% used" : "Storage unavailable")
              readonly property string tileLabel: root.moduleTileHeading(tile.modelData, tile.heading) + root.moduleTileSuffix(tile.modelData)
              readonly property string tileStat: root.moduleTileValue(tile.modelData, tile.value)
              readonly property string tileCombined: root.moduleTileCombinedText(tile.modelData, tile.heading, tile.value)
              readonly property string detail: modelData === "cpu" ? (root.cpuTemperature > 0 ? Math.round(root.cpuTemperature) + "°C · cores " + (root.cpuCoresExpanded ? "⌃" : "⌄") : "cores " + (root.cpuCoresExpanded ? "⌃" : "⌄"))
                : modelData === "memory" ? root.memoryDetail()
                : modelData === "network" ? root.networkTileDetail()
                : modelData === "disk" ? root.diskCountLabel()
                : modelData === "gpu" ? (root.gpuName || "Detecting GPU…")
                : modelData === "storage" && root.primaryStorage() ? (root.primaryStorage().mount === "/" ? "Root volume · " : "Volume · ") + root.primaryStorage().mount : ""
              readonly property string secondDetail: modelData === "gpu"
                ? root.gpuDetails()
                : modelData === "storage" && root.primaryStorage() ? Model.formatBytes(root.primaryStorage().usedBytes) + " / " + Model.formatBytes(root.primaryStorage().sizeBytes)
                  + (root.otherStorageCount() > 0 ? " · +" + root.otherStorageCount() + " volume" + (root.otherStorageCount() > 1 ? "s" : "") : "") : ""
              readonly property var primaryHistory: modelData === "cpu" ? root.cpuHistory
                : modelData === "memory" ? root.memoryHistory
                : modelData === "network" ? root.rxHistory
                : modelData === "disk" ? root.readHistory
                : modelData === "gpu" ? root.gpuHistory : []
              readonly property var secondaryHistory: modelData === "network" ? root.txHistory
                : modelData === "disk" ? root.writeHistory : []
              readonly property string moduleTooltip: root.moduleTileTooltip(tile.modelData)
              // Room under the stacked text for the graph strip. Where a
              // usage bar also needs the bottom (GPU), the strip gets
              // shorter instead of running into the text.
              readonly property real stripRoom: (tileBar.visible ? tileBar.y - Style.spacing.xxs : tile.height)
                - (tileText.y + tileText.implicitHeight) - Style.spacing.xxs
              readonly property real stripHeight: root.modulesDense ? root.moduleGraphStripHeight
                : Math.max(6, Math.min(root.moduleGraphStripHeight, stripRoom))

              Text {
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.topMargin: root.modulesDense ? Style.spacing.xxs : Style.spacing.sm
                anchors.rightMargin: root.modulesDense ? Style.spacing.xxs : Style.spacing.sm
                z: 2
                visible: text !== "" && !root.modulesDense
                text: tile.modelData === "cpu" ? root.cpuTileBadge()
                  : tile.modelData === "gpu" ? root.gpuTileBadge()
                  : ""
                color: root.mutedText
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
              }

              Rectangle {
                id: tileBar
                visible: !root.modulesLine && !root.modulesPico
                  && ((tile.modelData === "storage" && root.primaryStorage() !== null)
                  || (tile.modelData === "memory" && root.totalMemoryKB > 0)
                  || (tile.modelData === "gpu" && (root.gpuVramTotalBytes > 0 || (root.gpuUsesSharedMemory && root.gpuSharedMemoryBytes >= 0 && root.totalMemoryKB > 0))))
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.leftMargin: Style.spacing.sm
                anchors.rightMargin: Style.spacing.sm
                anchors.bottomMargin: root.modulesNano ? Style.spacing.xxs : Style.spacing.sm
                height: root.modulesNano ? 2 : root.modulesMicro ? 2 : root.modulesMinimal ? 2 : root.modulesDense ? 3 : 4
                radius: 2
                color: Util.alpha(root.barForeground, 0.2)
                z: 2
                Rectangle {
                  width: parent.width * Math.max(0, Math.min(100, tile.modelData === "storage"
                    ? Model.mountPercent(root.primaryStorage())
                    : tile.modelData === "memory" ? root.memoryUsage
                    : root.gpuMemoryPercent())) / 100
                  height: parent.height
                  radius: parent.radius
                  color: (tile.modelData === "storage" || tile.modelData === "memory") && root.tileValueIsUrgent(tile.modelData) ? Color.urgent : Color.accent
                }
              }

              ScrollingGraph {
                id: tileGraphStrip
                anchors.left: parent.left
                anchors.right: parent.right
                // As a strip it sits at the bottom of the tile, under the
                // text, so the label stays top-left whether or not the tile
                // has a graph. On the roomy layout it fills the tile behind
                // the text.
                anchors.top: root.moduleGraphUsesStrip ? undefined : parent.top
                height: root.moduleGraphUsesStrip ? tile.stripHeight : undefined
                anchors.bottom: tileBar.visible ? tileBar.top : parent.bottom
                anchors.bottomMargin: tileBar.visible ? Style.spacing.xxs : 0
                visible: tile.graphVisible && !root.modulesLine
                opacity: root.modulesPico ? 0.62 : root.modulesNano ? 0.64 : root.modulesMicro ? 0.66
                  : root.modulesMinimal ? 0.68 : root.modulesDense ? 0.72 : root.modulesCompact ? 0.62 : 0.58
                primary: tile.primaryHistory
                secondary: tile.secondaryHistory
                historySize: root.historySize
                intervalMs: root.pollInterval
                paintFn: function(ctx, w, h, a, b) { root.paintTileGraph(ctx, w, h, tile.modelData, a, b, "line") }
              }

              RowLayout {
                visible: root.modulesLine
                anchors.fill: parent
                anchors.margins: 2
                spacing: 3
                z: 2

                Text {
                  text: tile.tileCombined
                  color: tile.modelData === "cpu" || tile.modelData === "memory" || tile.modelData === "storage"
                    ? (root.tileValueIsUrgent(tile.modelData) ? Color.urgent : root.barForeground)
                    : tile.modelData === "gpu" && root.gpuUsage >= 0 && root.usageIsUrgent(root.gpuUsage)
                    ? Color.urgent
                    : root.barForeground
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                  font.weight: Font.DemiBold
                  elide: Text.ElideRight
                  Layout.maximumWidth: parent.width * 0.42
                  Layout.alignment: Qt.AlignVCenter
                }

                ScrollingGraph {
                  visible: tile.graphVisible
                  Layout.fillWidth: true
                  Layout.fillHeight: true
                  Layout.preferredHeight: Math.max(10, parent.height - 2)
                  Layout.alignment: Qt.AlignVCenter
                  opacity: 0.58
                  primary: tile.primaryHistory
                  secondary: tile.secondaryHistory
                  historySize: root.historySize
                  intervalMs: root.pollInterval
                  paintFn: function(ctx, w, h, a, b) { root.paintTileGraph(ctx, w, h, tile.modelData, a, b, "line") }
                }
              }

              RowLayout {
                visible: root.modulesPico
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.leftMargin: Style.spacing.xxs
                anchors.rightMargin: Style.spacing.xxs
                // Strip room is kept under the text in every tile, graph or
                // not, so labels share a line across the grid.
                anchors.topMargin: Style.spacing.xxs
                anchors.bottomMargin: Style.spacing.xxs + root.moduleGraphStripHeight
                z: 2

                Text {
                  text: tile.tileCombined
                  color: tile.modelData === "cpu" || tile.modelData === "memory" || tile.modelData === "storage"
                    ? (root.tileValueIsUrgent(tile.modelData) ? Color.urgent : root.barForeground)
                    : tile.modelData === "gpu" && root.gpuUsage >= 0 && root.usageIsUrgent(root.gpuUsage)
                    ? Color.urgent
                    : root.barForeground
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                  font.weight: Font.DemiBold
                  elide: Text.ElideRight
                  Layout.fillWidth: true
                  Layout.alignment: Qt.AlignVCenter
                }
              }

              RowLayout {
                visible: root.modulesDense && !root.modulesPico && !root.modulesLine
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: tileBar.visible
                  ? tileBar.top : parent.bottom
                anchors.leftMargin: root.modulesNano ? 4 : root.modulesMicro ? Style.spacing.xxs : Style.spacing.xs
                anchors.rightMargin: root.modulesNano ? Style.spacing.xxs : root.modulesMicro ? Style.spacing.xxs : Style.spacing.xs
                anchors.topMargin: Style.spacing.xxs
                anchors.bottomMargin: Style.spacing.xxs + root.moduleGraphStripHeight
                spacing: root.modulesNano ? 2 : root.modulesMicro ? Style.spacing.xxs : Style.spacing.xs
                z: 2

                Text {
                  visible: !root.modulesNano
                  text: tile.tileLabel
                  color: Color.accent
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                  font.weight: Font.DemiBold
                  elide: Text.ElideRight
                  Layout.maximumWidth: parent.width * (root.modulesMicro ? 0.38 : root.modulesMinimal ? 0.42 : 0.55)
                }

                Text {
                  visible: root.modulesNano
                  text: root.moduleTileHeading(tile.modelData, tile.heading)
                  color: root.mutedText
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                  font.weight: Font.Medium
                  Layout.alignment: Qt.AlignVCenter
                }

                Item { Layout.fillWidth: true }

                Text {
                  text: tile.tileStat
                  color: tile.modelData === "cpu" || tile.modelData === "memory" || tile.modelData === "storage"
                    ? (root.tileValueIsUrgent(tile.modelData) ? Color.urgent : root.barForeground)
                    : tile.modelData === "gpu" && root.gpuUsage >= 0 && root.usageIsUrgent(root.gpuUsage)
                    ? Color.urgent
                    : root.barForeground
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                  font.weight: Font.DemiBold
                  horizontalAlignment: Text.AlignRight
                  elide: Text.ElideLeft
                  Layout.fillWidth: true
                }
              }

              ColumnLayout {
                id: tileText
                visible: !root.modulesDense
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: tileBar.visible
                  ? tileBar.top : parent.bottom
                anchors.leftMargin: root.modulesCompact ? Style.spacing.sm : Style.spacing.sm
                anchors.rightMargin: root.modulesCompact ? Style.spacing.sm : Style.spacing.sm
                anchors.topMargin: Style.spacing.sm
                anchors.bottomMargin: tileBar.visible
                  ? Style.space(16) : Style.spacing.sm
                spacing: root.modulesCompact ? 1 : 1
                z: 2
                Text {
                  text: tile.heading + " " + (root.expandedModule === tile.modelData ? "⌃" : "⌄")
                  color: Color.accent
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                  font.weight: Font.DemiBold
                }
                // Push the value to the bottom only when a graph fills the
                // tile behind it; otherwise keep it under the label.
                Item { visible: !root.moduleGraphUsesStrip && tile.graphVisible; Layout.fillHeight: true }
                Text {
                  text: tile.value
                  color: tile.modelData === "cpu" || tile.modelData === "memory" || tile.modelData === "storage"
                    ? (root.tileValueIsUrgent(tile.modelData) ? Color.urgent : root.barForeground)
                    : tile.modelData === "gpu" && root.gpuUsage >= 0 && root.usageIsUrgent(root.gpuUsage)
                    ? Color.urgent
                    : root.barForeground
                  font.family: Style.font.family
                  font.pixelSize: root.modulesDense
                    ? Style.font.bodySmall : Style.font.subtitle
                  font.weight: Font.DemiBold
                  elide: Text.ElideRight
                  Layout.fillWidth: true
                }
                Text {
                  visible: text !== ""
                  text: tile.detail
                  color: root.mutedText
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                  elide: Text.ElideRight
                  Layout.fillWidth: true
                }
                Text {
                  visible: !root.modulesCompact && text !== ""
                  text: tile.secondDetail
                  color: root.mutedText
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                  elide: Text.ElideRight
                  Layout.fillWidth: true
                }
                // Keep the text packed under the label instead of spreading
                // down the tile, so labels sit on one line across tiles and
                // the bottom stays free for the graph strip.
                Item { visible: root.moduleGraphUsesStrip || !tile.graphVisible; Layout.fillHeight: true }
              }

              MouseArea {
                id: tileMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                onClicked: function(mouse) {
                  if (mouse.button === Qt.MiddleButton) root.setBarMetric(tile.modelData)
                  else if (mouse.button === Qt.RightButton && tile.graphable) root.toggleModuleGraph(tile.modelData)
                  else if (mouse.button === Qt.RightButton && tile.modelData === "storage") root.toggleModule("storage")
                  else root.toggleModule(tile.modelData)
                }
              }

              HoverHandler { id: tileHover }

              // Tile actions, shown on hover. The pin stays visible while
              // the metric is pinned to the bar. Middle and right click on
              // the tile remain as shortcuts for the same actions.
              Row {
                id: tileActions
                z: 5
                visible: !root.modulesLine && !root.modulesPico
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.topMargin: Style.spacing.xxs
                anchors.rightMargin: Style.spacing.xxs
                spacing: 0

                Ui.Button {
                  visible: tileHover.hovered && tile.modelData === "storage"
                  iconText: "󰋊"
                  iconSize: Style.font.caption
                  horizontalPadding: Style.spacing.xs
                  verticalPadding: Style.spacing.xxs
                  selected: root.expandedModule === "storage"
                  tooltipText: root.expandedModule === "storage" ? "Close mount list" : "Choose mount"
                  onClicked: root.toggleModule("storage")
                }
                Ui.Button {
                  visible: tileHover.hovered && tile.graphable
                  iconText: "󰄪"
                  iconSize: Style.font.caption
                  horizontalPadding: Style.spacing.xs
                  verticalPadding: Style.spacing.xxs
                  selected: tile.graphVisible
                  tooltipText: tile.graphVisible ? "Hide graph" : "Show graph"
                  onClicked: root.toggleModuleGraph(tile.modelData)
                }
                Ui.Button {
                  readonly property bool pinned: root.barShows(tile.modelData)
                  visible: tileHover.hovered || pinned
                  iconText: pinned ? "󰐃" : "󰤱"
                  iconSize: Style.font.caption
                  horizontalPadding: Style.spacing.xs
                  verticalPadding: Style.spacing.xxs
                  foreground: pinned ? Color.accent : root.mutedText
                  tooltipText: pinned ? "Unpin from bar" : "Pin to bar"
                  onClicked: root.setBarMetric(tile.modelData)
                }
              }

              Ui.PanelToolTip {
                visible: tile.moduleTooltip !== "" && tileMouse.containsMouse
                text: tile.moduleTooltip
                fontFamily: root.processTreeFontFamily
                fontSize: Style.font.caption
              }
            }
          }
        }

        Rectangle {
          visible: root.cpuCoresExpanded
          Layout.fillWidth: true
          implicitHeight: coreContent.implicitHeight + Style.spacing.md * 2
          radius: Style.cornerRadius
          color: Util.alpha(root.barForeground, 0.075)

          HoverHandler { id: coreSectionHover }

          ColumnLayout {
            id: coreContent
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.margins: Style.spacing.md
            spacing: Style.spacing.sm

            RowLayout {
              Layout.fillWidth: true
              spacing: Style.spacing.sm

              Text {
                text: "PER-CORE LOAD"
                color: Color.accent
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
                font.weight: Font.DemiBold
              }

              Item { Layout.fillWidth: true }

              Ui.Button {
                opacity: coreSectionHover.hovered ? 1 : 0
                enabled: coreSectionHover.hovered
                text: root.cpuCoreViewLabel(root.cpuCoreViewMode)
                fontSize: Style.font.caption
                horizontalPadding: Style.spacing.xs
                verticalPadding: 0
                foreground: root.mutedText
                tooltipText: "Switch core view"
                onClicked: root.cycleCpuCoreViewMode()
              }
            }

            GridLayout {
              id: coreGrid
              Layout.fillWidth: true
              columns: 4
              rowSpacing: Style.spacing.xs
              columnSpacing: Style.spacing.xs

              Repeater {
                model: root.cpuCores

                Rectangle {
                  id: coreTile
                  required property var modelData
                  readonly property real coreUsage: Number(modelData.usage) || 0
                  readonly property var coreHistory: root.cpuCoreHistory(modelData.id)
                  readonly property real coreTemp: root.cpuCoreTemperature(modelData.id)
                  readonly property color coreColor: root.usageIsUrgent(coreUsage) ? Color.urgent : Color.accent
                  Layout.fillWidth: true
                  Layout.preferredHeight: root.cpuCoreViewMode === "spark" ? Style.space(40) : Style.space(34)
                  radius: Style.cornerRadius
                  color: Util.alpha(root.barForeground, 0.06)
                  clip: true

                  MouseArea {
                    id: coreMouse
                    anchors.fill: parent
                    acceptedButtons: Qt.RightButton
                    onClicked: function(mouse) {
                      if (mouse.button === Qt.RightButton) root.cycleCpuCoreViewMode()
                    }
                  }

                  Rectangle {
                    visible: root.cpuCoreViewMode === "fill"
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: parent.height * coreUsage / 100
                    color: Util.alpha(coreColor, 0.62)
                  }

                  Rectangle {
                    visible: root.cpuCoreViewMode === "bar"
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    width: parent.width * coreUsage / 100
                    height: 3
                    color: coreColor
                  }

                  ScrollingGraph {
                    id: coreSpark
                    visible: root.cpuCoreViewMode === "spark"
                    anchors.fill: parent
                    opacity: 0.88
                    primary: coreHistory
                    historySize: root.historySize
                    intervalMs: root.pollInterval
                    paintFn: function(ctx, w, h, values) {
                      if (!values || values.length < 2) return
                      var start = Math.max(0, root.historySize - values.length)
                      ctx.beginPath()
                      for (var index = 0; index < values.length; index++) {
                        var x = w * (start + index) / Math.max(1, root.historySize - 1)
                        var y = h - Math.min(1, values[index] / 100) * h * 0.92
                        if (index === 0) ctx.moveTo(x, y)
                        else ctx.lineTo(x, y)
                      }
                      ctx.strokeStyle = Util.alpha(coreTile.coreColor, 0.92)
                      ctx.lineWidth = 1.4
                      ctx.stroke()
                      ctx.lineTo(w, h)
                      ctx.lineTo(w * start / Math.max(1, root.historySize - 1), h)
                      ctx.closePath()
                      ctx.fillStyle = Util.alpha(coreTile.coreColor, 0.14)
                      ctx.fill()
                    }
                  }

                  RowLayout {
                    visible: root.cpuCoreViewMode === "bar"
                    anchors.fill: parent
                    anchors.leftMargin: Style.spacing.sm
                    anchors.rightMargin: Style.spacing.sm
                    z: 1
                    Text {
                      text: "C" + (Number(coreTile.modelData.id) + 1) + root.cpuCoreTemperatureLabel(coreTile.modelData.id)
                      color: root.mutedText
                      font.family: Style.font.family
                      font.pixelSize: Style.font.caption
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                      text: Math.round(coreUsage) + "%"
                      color: coreColor
                      font.family: Style.font.family
                      font.pixelSize: Style.font.caption
                      font.weight: Font.DemiBold
                    }
                  }

                  Column {
                    visible: root.cpuCoreViewMode === "fill" || root.cpuCoreViewMode === "spark"
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: Style.spacing.xxs
                    spacing: 0
                    z: 1

                    Text {
                      width: parent.width
                      horizontalAlignment: Text.AlignHCenter
                      text: "C" + (Number(coreTile.modelData.id) + 1) + root.cpuCoreTemperatureLabel(coreTile.modelData.id)
                      color: root.mutedText
                      font.family: Style.font.family
                      font.pixelSize: Style.font.caption
                    }
                    Text {
                      width: parent.width
                      horizontalAlignment: Text.AlignHCenter
                      text: Math.round(coreUsage) + "%"
                      color: coreColor
                      font.family: Style.font.family
                      font.pixelSize: Style.font.caption
                      font.weight: Font.DemiBold
                    }
                  }
                }
              }
            }
          }
        }

        Rectangle {
          visible: root.expandedModule !== "" && root.expandedModule !== "cpu"
          Layout.fillWidth: true
          implicitHeight: detailContent.implicitHeight + Style.spacing.md * 2
          radius: Style.cornerRadius
          color: Util.alpha(root.barForeground, 0.075)

          ColumnLayout {
            id: detailContent
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.margins: Style.spacing.md
            spacing: Style.spacing.xs

            Text {
              text: root.expandedTitle()
              color: Color.accent
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
              font.weight: Font.DemiBold
            }

            Repeater {
              model: root.expandedRows()

              ColumnLayout {
                id: detailEntry
                required property var modelData
                Layout.fillWidth: true
                spacing: 0

                Item {
                  Layout.fillWidth: true
                  implicitHeight: detailRow.implicitHeight

                  RowLayout {
                    id: detailRow
                    anchors.fill: parent
                    spacing: Style.spacing.sm
                    Text {
                      text: detailEntry.modelData.label
                      color: detailEntry.modelData.highlighted ? Color.accent : root.mutedText
                      font.family: Style.font.family
                      font.pixelSize: Style.font.caption
                      elide: Text.ElideRight
                      Layout.fillWidth: true
                    }
                    Text {
                      text: detailEntry.modelData.value
                      color: detailEntry.modelData.urgent ? Color.urgent : root.barForeground
                      font.family: Style.font.family
                      font.pixelSize: Style.font.caption
                      horizontalAlignment: Text.AlignRight
                      elide: Text.ElideLeft
                      Layout.maximumWidth: Style.space(310)
                    }
                  }

                  MouseArea {
                    id: detailRowMouse
                    anchors.fill: parent
                    visible: detailEntry.modelData.action === "networkPrimary" || detailEntry.modelData.action === "storageMount"
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: function(mouse) {
                      if (detailEntry.modelData.action === "storageMount") root.setStorageMount(detailEntry.modelData.actionData)
                      else if (mouse.button === Qt.LeftButton) root.setPrimaryNetworkInterface(detailEntry.modelData.actionData)
                    }
                  }

                  Ui.PanelToolTip {
                    visible: (detailEntry.modelData.action === "networkPrimary" || detailEntry.modelData.action === "storageMount") && detailRowMouse.containsMouse
                    text: detailEntry.modelData.action === "storageMount"
                      ? "Click · show this mount on the bar"
                      : "Left click · pin interface to bar totals"
                    fontSize: Style.font.caption
                  }
                }
              }
            }

            ColumnLayout {
              visible: root.expandedModule === "gpu"
              Layout.fillWidth: true
              Layout.topMargin: Style.spacing.sm
              spacing: Style.spacing.xxs

              Text {
                text: "GPU PROCESSES"
                color: Color.accent
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
                font.weight: Font.DemiBold
              }

              RowLayout {
                Layout.fillWidth: true
                spacing: Style.spacing.sm

                Text {
                  text: "NAME"
                  color: root.mutedText
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                  font.weight: Font.DemiBold
                  Layout.fillWidth: true
                }
                Text {
                  text: "GPU"
                  color: root.mutedText
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                  font.weight: Font.DemiBold
                  horizontalAlignment: Text.AlignRight
                  Layout.leftMargin: root.processColumnGutter
                  Layout.preferredWidth: root.processColumnCpuWidth
                }
                Text {
                  text: "MEM"
                  color: root.mutedText
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                  font.weight: Font.DemiBold
                  horizontalAlignment: Text.AlignRight
                  Layout.leftMargin: root.processColumnGutter
                  Layout.preferredWidth: root.processColumnMemWidth
                }
                Text {
                  text: "PID"
                  color: root.mutedText
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                  font.weight: Font.DemiBold
                  horizontalAlignment: Text.AlignRight
                  Layout.leftMargin: root.processColumnGutter
                  Layout.preferredWidth: root.processColumnPidWidth
                }
              }

              Repeater {
                model: root.gpuProcessRows()

                Rectangle {
                  id: gpuProcessTile
                  required property var modelData
                  Layout.fillWidth: true
                  implicitHeight: gpuProcessRow.implicitHeight + Style.spacing.xxs * 2
                  radius: Style.cornerRadius
                  color: gpuProcessMouse.containsMouse ? Util.alpha(root.barForeground, 0.06) : "transparent"

                  RowLayout {
                    id: gpuProcessRow
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.leftMargin: Style.spacing.xxs
                    anchors.rightMargin: Style.spacing.xxs
                    spacing: Style.spacing.sm

                    Text {
                      text: gpuProcessTile.modelData.name
                      textFormat: Text.PlainText
                      color: root.barForeground
                      font.family: Style.font.family
                      font.pixelSize: Style.font.caption
                      elide: Text.ElideRight
                      Layout.fillWidth: true
                    }
                    Text {
                      text: root.gpuProcessUsageText(gpuProcessTile.modelData.usage)
                      color: root.usageIsUrgent(gpuProcessTile.modelData.usage) ? Color.urgent : root.barForeground
                      font.family: Style.font.family
                      font.pixelSize: Style.font.caption
                      horizontalAlignment: Text.AlignRight
                      Layout.leftMargin: root.processColumnGutter
                      Layout.preferredWidth: root.processColumnCpuWidth
                    }
                    Text {
                      text: root.gpuProcessMemoryText(gpuProcessTile.modelData.memoryBytes)
                      color: root.mutedText
                      font.family: Style.font.family
                      font.pixelSize: Style.font.caption
                      horizontalAlignment: Text.AlignRight
                      Layout.leftMargin: root.processColumnGutter
                      Layout.preferredWidth: root.processColumnMemWidth
                    }
                    Text {
                      text: String(gpuProcessTile.modelData.pid || "")
                      color: root.mutedText
                      font.family: Style.font.family
                      font.pixelSize: Style.font.caption
                      horizontalAlignment: Text.AlignRight
                      Layout.leftMargin: root.processColumnGutter
                      Layout.preferredWidth: root.processColumnPidWidth
                    }
                  }

                  MouseArea {
                    id: gpuProcessMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.NoButton
                  }
                }
              }

              Text {
                visible: root.gpuProcessRows().length === 0
                text: root.gpuProcessSupportMessage()
                color: root.mutedText
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
                wrapMode: Text.Wrap
                Layout.fillWidth: true
              }
            }

            Text {
              visible: root.expandedRows().length === 0
              text: "Collecting details…"
              color: root.mutedText
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
            }
          }
        }
}
