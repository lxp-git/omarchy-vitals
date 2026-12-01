import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.Commons
import qs.Ui as Ui
import "Model.js" as Model

ColumnLayout {
  id: processListSection
  required property var root
  property alias searchInput: processSearchInput
  property alias listView: processList

  // GPU cell: a dimmed dash when the process does not use the GPU, so the
  // column still reads as a column instead of a hole in the row.
  component GpuCell: Text {
    property var panel
    property string label: ""
    property bool urgent: false
    text: label !== "" ? label : "–"
    color: urgent ? Color.urgent : panel.barForeground
    opacity: label !== "" ? 1 : 0.35
    font.family: Style.font.family
    font.pixelSize: Style.font.caption
    horizontalAlignment: Text.AlignRight
  }

  // Memory cell: the number and its unit are separate, with the unit in a
  // fixed slot, so numbers line up down the column whether the unit is
  // "B" or "MiB". No memory (kernel threads have none of their own) shows
  // the same dimmed dash as an unused GPU, in the digits' place.
  component MemoryCell: Item {
    id: memoryCell
    property var panel
    property string value: ""
    property bool empty: false
    readonly property int split: empty ? -1 : value.lastIndexOf(" ")
    implicitHeight: memoryNumber.implicitHeight
    TextMetrics { id: unitMetrics; font.family: Style.font.family; font.pixelSize: Style.font.caption; text: " MiB" }
    Text {
      id: memoryNumber
      anchors.right: memoryUnit.left
      anchors.verticalCenter: parent.verticalCenter
      text: memoryCell.empty ? "–" : memoryCell.split < 0 ? memoryCell.value : memoryCell.value.slice(0, memoryCell.split)
      textFormat: Text.PlainText
      opacity: memoryCell.empty ? 0.35 : 1
      color: memoryCell.empty ? memoryCell.panel.barForeground : memoryCell.panel.mutedText
      font.family: Style.font.family
      font.pixelSize: Style.font.caption
    }
    Text {
      id: memoryUnit
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      width: Math.ceil(unitMetrics.advanceWidth)
      text: memoryCell.split < 0 ? "" : memoryCell.value.slice(memoryCell.split)
      textFormat: Text.PlainText
      color: memoryCell.panel.mutedText
      font.family: Style.font.family
      font.pixelSize: Style.font.caption
    }
  }

  // Column header that sorts the list. The label never changes and never
  // moves: number columns keep it flush with the right edge of their values,
  // NAME with the left edge. The sort arrow sits on the label's inner side
  // (left of a number label, right of NAME), inside the pill, in a slot that
  // is always reserved. The slot is blank only while the header is idle and
  // has no background; on hover it previews the direction a click will sort,
  // and when sorted it shows the current direction, so the pill is the same
  // size and always filled whenever it is visible. Number columns with a unit
  // switch (⇄) show it before the pill on hover; right-click flips it too.
  component SortHeader: Item {
    id: header
    property var panel
    property string label: ""
    property string sortKey: ""
    property string switchTooltip: ""
    // The label the switch flips to. The pill is sized for the wider of the
    // two so ⇄ stays under the pointer when the label changes width.
    property string altLabel: ""
    property bool alignLeft: false
    readonly property bool hasSwitch: switchTooltip !== ""
    readonly property bool sorted: panel.processSort === sortKey
    readonly property real padX: panel.processHeaderPadX
    readonly property real arrowGap: Style.spacing.xxs
    readonly property real arrowWidth: Math.ceil(Math.max(upMetrics.advanceWidth, downMetrics.advanceWidth))
    readonly property real slotWidth: Math.ceil(Math.max(boldMetrics.advanceWidth, altLabel !== "" ? altBoldMetrics.advanceWidth : 0))
    readonly property real labelWidth: Math.ceil(sorted ? boldMetrics.advanceWidth : plainMetrics.advanceWidth)
    signal switchClicked()
    Layout.fillHeight: true

    TextMetrics { id: plainMetrics; font.family: Style.font.family; font.pixelSize: Style.font.caption; text: header.label }
    TextMetrics { id: boldMetrics; font.family: Style.font.family; font.pixelSize: Style.font.caption; font.bold: true; text: header.label }
    TextMetrics { id: altBoldMetrics; font.family: Style.font.family; font.pixelSize: Style.font.caption; font.bold: true; text: header.altLabel }
    TextMetrics { id: upMetrics; font.family: Style.font.family; font.pixelSize: Style.font.caption; font.bold: true; text: "↑" }
    TextMetrics { id: downMetrics; font.family: Style.font.family; font.pixelSize: Style.font.caption; font.bold: true; text: "↓" }

    Row {
      anchors.verticalCenter: parent.verticalCenter
      anchors.left: header.alignLeft ? parent.left : undefined
      anchors.right: header.alignLeft ? undefined : parent.right
      // Pull the pill's padding past the column edge so the label itself
      // lines up with the edge of the values.
      anchors.leftMargin: header.alignLeft ? -header.padX : 0
      anchors.rightMargin: header.alignLeft ? 0 : -header.padX
      spacing: 0

      // On the row, not the column: the switch can sit left of a narrow
      // column and must stay up while the pointer is on it.
      HoverHandler { id: headerHover }

      Ui.Button {
        visible: header.hasSwitch
        opacity: headerHover.hovered ? 1 : 0
        enabled: headerHover.hovered
        anchors.verticalCenter: parent.verticalCenter
        height: sortButton.height
        iconText: "󰓡"
        iconSize: Style.font.caption
        horizontalPadding: Style.spacing.xxs
        verticalPadding: 0
        foreground: header.panel.mutedText
        tooltipText: header.switchTooltip
        onClicked: header.switchClicked()
      }
      Item {
        visible: header.hasSwitch
        width: Style.spacing.xxs
        height: 1
      }
      Ui.Button {
        id: sortButton
        readonly property real borders: _reservedBorderLeft + _reservedBorderRight
        anchors.verticalCenter: parent.verticalCenter
        // Sized for the widest bold label it can show, so neither selecting
        // it nor flipping its unit resizes the pill or moves ⇄.
        width: header.slotWidth + header.arrowGap + header.arrowWidth + header.padX * 2 + borders
        leftAlign: true
        // Number columns: push the label right so it ends at the right
        // padding whatever its weight; the arrow fills the room on its left.
        leftPadding: header.alignLeft ? header.padX : width - borders - header.padX - header.labelWidth
        text: header.label
        fontSize: Style.font.caption
        horizontalPadding: header.padX
        verticalPadding: header.panel.processHeaderPadY
        selected: header.sorted
        onClicked: header.panel.toggleProcessSort(header.sortKey)
        onRightClicked: if (header.hasSwitch) header.switchClicked()

        Text {
          anchors.verticalCenter: parent.verticalCenter
          x: header.alignLeft
            ? sortButton.width - sortButton._reservedBorderRight - header.padX - header.arrowWidth
            : sortButton._reservedBorderLeft + sortButton.leftPadding - header.arrowGap - header.arrowWidth
          width: header.arrowWidth
          horizontalAlignment: Text.AlignHCenter
          textFormat: Text.PlainText
          text: header.panel.sortArrow(header.sortKey)
          color: header.sorted ? sortButton._selectedColor : sortButton.foreground
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
          font.bold: true
          opacity: header.sorted ? 1 : (sortButton.hot ? 0.45 : 0)
        }
      }
    }
  }


        Rectangle {
          id: splitHandle
          z: 20
          Layout.fillWidth: true
          Layout.preferredHeight: Style.space(12)
          Layout.minimumHeight: Style.space(12)
          Layout.maximumHeight: Style.space(12)
          color: "transparent"

          Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            height: 1
            color: Util.alpha(root.barForeground, 0.24)
          }

          Ui.PanelToolTip {
            visible: splitMouse.containsMouse
            text: "Left click + drag · resize\nMiddle click · reset"
            fontSize: Style.font.caption
          }

          Text {
            anchors.centerIn: parent
            visible: splitMouse.containsMouse || splitMouse.pressed
            text: "↕"
            color: Color.accent
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
          }

          MouseArea {
            id: splitMouse
            z: 31
            anchors.fill: parent
            hoverEnabled: true
            preventStealing: true
            propagateComposedEvents: false
            acceptedButtons: Qt.MiddleButton
            cursorShape: Qt.SizeVerCursor
            onClicked: root.resetLayout()
          }

          DragHandler {
            id: splitDrag
            target: null
            acceptedButtons: Qt.LeftButton
            cursorShape: Qt.SizeVerCursor
            grabPermissions: PointerHandler.CanTakeOverFromItems | PointerHandler.ApprovesCancellation
            property int dragStartModules: 0
            property int dragStartProcesses: 0
            property bool canceled: false
            onActiveChanged: {
              if (active) {
                canceled = false
                dragStartModules = root.moduleGridHeight
                dragStartProcesses = root.processListHeight
                root.splitterDelta = 0
                return
              }
              if (canceled) {
                canceled = false
                root.splitterDelta = 0
                return
              }
              root.moduleGridHeight = Math.max(root.minimumModuleGridHeight, Math.min(560, dragStartModules + root.splitterDelta))
              root.processListHeight = Math.max(120, dragStartProcesses - root.splitterDelta)
              root.splitterDelta = 0
              root.persistSplit()
            }
            onActiveTranslationChanged: if (active) {
              root.splitterDelta = root.clampSplitterDelta(
                Math.round(activeTranslation.y), dragStartModules, dragStartProcesses)
            }
            onCanceled: {
              canceled = true
              root.splitterDelta = 0
            }
          }

        }

        RowLayout {
          Layout.fillWidth: true
          spacing: Style.spacing.xs
          Text {
            text: root.processCountLabel
            color: Color.accent
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
            font.weight: Font.DemiBold
          }
          Item { Layout.fillWidth: true }
          // An on/off switch, so it does not read as a fourth option of
          // the All / User / System filter next to it.
          Text {
            text: "Group by name"
            color: root.processGroupByName ? root.barForeground : root.mutedText
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: root.setProcessGroupByName(!root.processGroupByName)
            }
          }
          // Filter buttons and the switch share one height so the row
          // lines up.
          Ui.ToggleSwitch {
            trackHeight: root.processFilterControlHeight
            cursorRing: false
            checked: root.processGroupByName
            onToggled: root.setProcessGroupByName(!root.processGroupByName)
          }
          Rectangle {
            Layout.leftMargin: Style.spacing.sm
            Layout.rightMargin: Style.spacing.sm
            implicitWidth: 1
            implicitHeight: Style.space(14)
            color: Util.alpha(root.barForeground, 0.15)
          }
          Repeater {
            model: [["All", "all"], ["User", "user"], ["System", "system"]]
            Ui.Button {
              required property var modelData
              text: modelData[0]
              fontSize: Style.font.caption
              verticalPadding: 0
              Layout.preferredHeight: root.processFilterControlHeight
              selected: root.processFilter === modelData[1]
              onClicked: root.processFilter = modelData[1]
            }
          }
        }

        RowLayout {
          Layout.fillWidth: true
          spacing: Style.spacing.xs
          Ui.TextField {
            id: processSearchInput
            Layout.fillWidth: true
            Layout.preferredHeight: root.processRowHeight
            horizontalPadding: root.processControlPadX
            verticalPadding: root.processControlPadY
            placeholderText: "Search name, command, or PID"
            text: root.processSearch
            onTextChanged: root.processSearch = text
          }
          Ui.Button {
            visible: processSearchInput.text.length > 0
            iconText: "󰅖"
            iconSize: Style.font.body
            tooltipText: "Clear process search"
            onClicked: {
              processSearchInput.text = ""
              processSearchInput.forceActiveFocus()
            }
          }
        }

        Item {
          Layout.fillWidth: true
          Layout.preferredHeight: root.processRowHeight
          z: 2

          RowLayout {
            anchors.fill: parent
            // Rows are narrower than the list by the same amount; match it
            // so header labels end exactly over their values.
            anchors.rightMargin: root.processListScrollGutter + Style.spacing.xs
            spacing: Style.spacing.sm

            SortHeader {
              panel: root
              label: "NAME"
              sortKey: "name"
              alignLeft: true
              Layout.fillWidth: true
              Layout.minimumWidth: 0
            }

            SortHeader {
              panel: root
              label: root.processCpuScale === "core" ? "CORE" : "CPU"
              altLabel: root.processCpuScale === "core" ? "CPU" : "CORE"
              sortKey: "cpu"
              switchTooltip: root.processCpuScale === "core" ? "Show as share of whole machine" : "Show as share of one core"
              onSwitchClicked: root.toggleProcessCpuScale()
              Layout.leftMargin: root.processColumnGutter
              Layout.preferredWidth: root.processColumnCpuWidth
              Layout.maximumWidth: root.processColumnCpuWidth
            }

            SortHeader {
              panel: root
              label: "GPU"
              sortKey: "gpu"
              Layout.leftMargin: root.processColumnGutter
              Layout.preferredWidth: root.processColumnGpuWidth
              Layout.maximumWidth: root.processColumnGpuWidth
            }

            SortHeader {
              panel: root
              label: root.processMemoryMode === "rss" ? "RSS" : "PSS"
              altLabel: root.processMemoryMode === "rss" ? "PSS" : "RSS"
              sortKey: "memory"
              switchTooltip: root.processMemoryMode === "rss" ? "Show PSS: shared memory split between processes" : "Show RSS: all resident memory"
              onSwitchClicked: root.cycleProcessMemoryMode()
              Layout.leftMargin: root.processColumnGutter
              Layout.preferredWidth: root.processColumnMemWidth
              Layout.maximumWidth: root.processColumnMemWidth
            }

            SortHeader {
              panel: root
              label: "PID"
              sortKey: "pid"
              Layout.leftMargin: root.processColumnGutter
              Layout.preferredWidth: root.processColumnPidWidth
              Layout.maximumWidth: root.processColumnPidWidth
            }
          }
        }

        Item {
          id: processListFrame
          Layout.fillWidth: true
          Layout.preferredHeight: root.displayedProcessListHeight
          Layout.minimumHeight: 120

          ListView {
            id: processList
            anchors.fill: parent
            clip: true
            spacing: Style.spacing.xs
            // Rows are fixed slots: slot i shows the i-th process. A refresh
            // changes what slots show and adds or drops slots at the end, but
            // never moves rows, which left delegates overlapping mid-scroll.
            model: ScriptModel {
              values: root.processSlots
            }
            reuseItems: true
            cacheBuffer: Style.space(160)
            displaced: null
            add: null
            remove: null
            onMovementStarted: root.captureProcessScroll(true)
            onMovementEnded: {
              root.captureProcessScroll(true)
              root.flushPendingProcessRebuild()
            }
            onContentYChanged: {
              if (root.processListRestoringScroll) return
              root.captureProcessScroll(false)
            }
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {
              policy: ScrollBar.AlwaysOn
              topPadding: root.processListScrollGutter + Style.space(2)
              bottomPadding: root.processListScrollGutter + Style.space(2)
            }

          delegate: Rectangle {
            id: processRow
            required property int index
            readonly property var proc: root.filteredProcesses[index] || ({})
            width: processList.width - Style.spacing.xs
            readonly property bool expanded: root.expandedPid === String(proc.pid || "")
            readonly property bool manageable: root.processCanBeManaged(proc)
            // The tree walks every process, so build it only for the row
            // whose tree is open, not for each row as it scrolls into view.
            readonly property bool isGroup: proc.isGroup === true
            readonly property bool treeOpen: !isGroup && root.processTreePid === String(proc.pid || "")
            readonly property var treeRows: treeOpen ? root.processTreeRows(proc.pid) : []
            implicitHeight: rowHeader.implicitHeight
              + (expanded ? (isGroup ? groupDetails.implicitHeight : details.implicitHeight) + Style.spacing.xs : 0)
              + (treeOpen ? treeDetails.implicitHeight + Style.spacing.xs : 0)
            radius: Style.cornerRadius
            color: rowMouse.containsMouse ? Util.alpha(root.barForeground, 0.08) : "transparent"
            border.width: rowMouse.containsMouse ? 1 : 0
            border.color: Util.alpha(Color.accent, 0.4)
            clip: true

            ColumnLayout {
              anchors.left: parent.left
              anchors.right: parent.right
              spacing: 0
              Item {
                id: rowHeader
                Layout.fillWidth: true
                implicitHeight: root.processRowContentHeight
                RowLayout {
                  anchors.fill: parent
                  anchors.rightMargin: root.processListScrollGutter
                  spacing: Style.spacing.sm

                  Text {
                    text: processRow.expanded ? "⌄" : "›"
                    color: root.mutedText
                    font.family: Style.font.family
                    font.pixelSize: Style.font.body
                  }
                  Text {
                    Layout.fillWidth: true
                    text: root.processDisplayName(processRow.proc) + (processRow.isGroup ? "  ×" + processRow.proc.count : "")
                    textFormat: Text.PlainText
                    color: root.barForeground
                    font.family: Style.font.family
                    font.pixelSize: Style.font.bodySmall
                    elide: Text.ElideRight
                  }
                  Text {
                    text: root.processCpuLabel(processRow.proc)
                    color: root.processCpuUrgent(processRow.proc) ? Color.urgent : root.barForeground
                    font.family: Style.font.family
                    font.pixelSize: Style.font.caption
                    horizontalAlignment: Text.AlignRight
                    Layout.leftMargin: root.processColumnGutter
                    Layout.preferredWidth: root.processColumnCpuWidth
                  }
                  GpuCell {
                    panel: root
                    label: root.processGpuLabel(processRow.proc)
                    urgent: root.usageIsUrgent(root.processGpuUsage(processRow.proc))
                    Layout.leftMargin: root.processColumnGutter
                    Layout.preferredWidth: root.processColumnGpuWidth
                  }
                  MemoryCell {
                    panel: root
                    value: root.processMemoryText(processRow.proc)
                    empty: root.processMemoryKB(processRow.proc) <= 0
                    Layout.leftMargin: root.processColumnGutter
                    Layout.preferredWidth: root.processColumnMemWidth
                  }
                  Text {
                    // A group has no single PID; dash it like other empty cells.
                    text: processRow.isGroup ? "–" : String(processRow.proc.pid || "")
                    opacity: processRow.isGroup ? 0.35 : 1
                    color: processRow.isGroup ? root.barForeground : root.mutedText
                    font.family: Style.font.family
                    font.pixelSize: Style.font.caption
                    horizontalAlignment: Text.AlignRight
                    Layout.leftMargin: root.processColumnGutter
                    Layout.preferredWidth: root.processColumnPidWidth
                  }
                }
                MouseArea {
                  id: rowMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  acceptedButtons: Qt.LeftButton | Qt.RightButton
                  cursorShape: Qt.PointingHandCursor
                  onClicked: function(mouse) {
                    var pid = String(processRow.proc.pid || "")
                    root.captureProcessScroll(true)
                    if (mouse.button === Qt.RightButton) {
                      if (!processRow.isGroup) root.toggleProcessTree(pid)
                    }
                    else root.expandedPid = processRow.expanded ? "" : pid
                  }
                }
              }

              ColumnLayout {
                id: details
                visible: processRow.expanded && !processRow.isGroup
                Layout.fillWidth: true
                Layout.leftMargin: Style.spacing.lg
                Layout.rightMargin: Style.spacing.lg
                Layout.bottomMargin: Style.spacing.sm
                spacing: Style.spacing.xs
                Text {
                  Layout.fillWidth: true
                  text: processRow.proc.fullCommand || processRow.proc.command || ""
                  textFormat: Text.PlainText
                  color: root.mutedText
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                  wrapMode: Text.WrapAnywhere
                  maximumLineCount: 4
                  elide: Text.ElideRight
                }
                Text {
                  visible: text !== ""
                  Layout.fillWidth: true
                  text: processRow.expanded ? root.processGpuDetails(processRow.proc.pid) : ""
                  textFormat: Text.PlainText
                  color: root.mutedText
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                  elide: Text.ElideRight
                }
                RowLayout {
                  Layout.fillWidth: true
                  Text {
                    text: "PID " + String(processRow.proc.pid || "--") + " · PPID " + String(processRow.proc.ppid || "--") + " · " + root.processMemoryLabel(processRow.proc)
                    textFormat: Text.PlainText
                    color: root.mutedText
                    font.family: Style.font.family
                    font.pixelSize: Style.font.caption
                  }
                  Item { Layout.fillWidth: true }
                  Ui.Button {
                    visible: processRow.manageable
                    text: "Terminate"
                    fontSize: Style.font.caption
                    foreground: Color.urgent
                    bordered: true
                    onClicked: root.requestProcessAction(processRow.proc, false)
                  }
                  Ui.Button {
                    visible: processRow.manageable
                    text: "Force kill"
                    fontSize: Style.font.caption
                    foreground: Color.urgent
                    bordered: true
                    onClicked: root.requestProcessAction(processRow.proc, true)
                  }
                  Ui.Button {
                    iconText: "󰙅"
                    text: processRow.treeOpen ? "Hide tree" : "Process tree"
                    iconSize: Style.font.caption
                    fontSize: Style.font.caption
                    bordered: true
                    selected: processRow.treeOpen
                    onClicked: root.toggleProcessTree(String(processRow.proc.pid || ""))
                  }
                }
              }

              ColumnLayout {
                id: groupDetails
                visible: processRow.expanded && processRow.isGroup
                Layout.fillWidth: true
                Layout.leftMargin: Style.spacing.lg
                Layout.rightMargin: root.processListScrollGutter
                Layout.bottomMargin: Style.spacing.sm
                spacing: 0

                Repeater {
                  model: processRow.expanded && processRow.isGroup ? processRow.proc.members : []

                  RowLayout {
                    id: memberRow
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: Style.spacing.sm
                    Text {
                      Layout.fillWidth: true
                      text: memberRow.modelData.fullCommand || memberRow.modelData.command || ""
                      textFormat: Text.PlainText
                      color: root.mutedText
                      font.family: Style.font.family
                      font.pixelSize: Style.font.caption
                      elide: Text.ElideRight
                    }
                    Text {
                      text: root.processCpuLabel(memberRow.modelData)
                      color: root.processCpuUrgent(memberRow.modelData) ? Color.urgent : root.barForeground
                      font.family: Style.font.family
                      font.pixelSize: Style.font.caption
                      horizontalAlignment: Text.AlignRight
                      Layout.leftMargin: root.processColumnGutter
                      Layout.preferredWidth: root.processColumnCpuWidth
                    }
                    GpuCell {
                      panel: root
                      label: root.processGpuLabel(memberRow.modelData)
                      Layout.leftMargin: root.processColumnGutter
                      Layout.preferredWidth: root.processColumnGpuWidth
                    }
                    MemoryCell {
                      panel: root
                      value: Model.formatMemory(root.processMemoryKB(memberRow.modelData))
                      empty: root.processMemoryKB(memberRow.modelData) <= 0
                      Layout.leftMargin: root.processColumnGutter
                      Layout.preferredWidth: root.processColumnMemWidth
                    }
                    Text {
                      text: String(memberRow.modelData.pid || "")
                                            color: root.mutedText
                      font.family: Style.font.family
                      font.pixelSize: Style.font.caption
                      horizontalAlignment: Text.AlignRight
                      Layout.leftMargin: root.processColumnGutter
                      Layout.preferredWidth: root.processColumnPidWidth
                    }
                    Ui.Button {
                      visible: root.processCanBeManaged(memberRow.modelData)
                      iconText: "󰅖"
                      iconSize: Style.font.caption
                      horizontalPadding: Style.spacing.xs
                      verticalPadding: 0
                      foreground: Color.urgent
                      tooltipText: "Terminate PID " + String(memberRow.modelData.pid || "")
                      onClicked: root.requestProcessAction(memberRow.modelData, false)
                    }
                  }
                }

                RowLayout {
                  Layout.fillWidth: true
                  Layout.topMargin: Style.spacing.xs
                  Text {
                    Layout.fillWidth: true
                    text: root.processMemoryIsEstimate(processRow.proc)
                      ? "≈ Memory counts shared libraries once. Switch to PSS for an exact total."
                      : "Memory is the PSS total."
                    color: root.mutedText
                    font.family: Style.font.family
                    font.pixelSize: Style.font.caption
                    wrapMode: Text.WordWrap
                  }
                  Ui.Button {
                    text: "Terminate all"
                    fontSize: Style.font.caption
                    foreground: Color.urgent
                    bordered: true
                    onClicked: root.requestGroupAction(processRow.proc, false)
                  }
                  Ui.Button {
                    text: "Force kill all"
                    fontSize: Style.font.caption
                    foreground: Color.urgent
                    bordered: true
                    onClicked: root.requestGroupAction(processRow.proc, true)
                  }
                }
              }

              ColumnLayout {
                id: treeDetails
                visible: processRow.treeOpen
                Layout.fillWidth: true
                Layout.leftMargin: Style.spacing.lg
                Layout.rightMargin: Style.spacing.lg
                Layout.bottomMargin: Style.spacing.sm
                spacing: Style.spacing.xxs

                Text {
                  text: "PROCESS TREE"
                  color: Color.accent
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                  font.weight: Font.DemiBold
                }
                Text {
                  Layout.fillWidth: true
                  visible: processRow.treeRows.length > 0
                  text: processRow.treeRows.length ? root.processTreeBlockTextFromRows(processRow.treeRows) : ""
                  textFormat: Text.PlainText
                  color: root.barForeground
                  font.family: root.processTreeFontFamily
                  font.pixelSize: Style.font.caption
                  lineHeight: 1
                  lineHeightMode: Text.ProportionalHeight
                  topPadding: 0
                  bottomPadding: 0
                  wrapMode: Text.NoWrap
                }
                Text {
                  visible: processRow.treeOpen && processRow.treeRows.length === 0
                  text: "No parent or child processes in the current snapshot"
                  color: root.mutedText
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                }
              }
            }
          }
          }

          Text {
            anchors.centerIn: parent
            visible: processList.count === 0
            text: root.processSearch ? "No matching processes" : "Collecting process data…"
            color: root.mutedText
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
          }

          Ui.Button {
            id: processJumpUp
            readonly property bool canScroll: processList.contentHeight > processList.height + Style.space(1)
            readonly property bool atTop: processList.contentY <= processList.originY + Style.space(1)
            visible: canScroll && root.processListHasScrolled && !atTop
            z: 3
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.rightMargin: 0
            anchors.topMargin: 0
            width: root.processListScrollGutter
            height: root.processListScrollGutter
            horizontalPadding: 0
            verticalPadding: 0
            iconText: "↑"
            iconSize: Style.font.body
            tooltipText: "Scroll to first process"
            onClicked: root.scrollProcessListToTop()
          }

          Ui.Button {
            id: processJumpDown
            readonly property bool canScroll: processList.contentHeight > processList.height + Style.space(1)
            readonly property bool atTop: processList.contentY <= processList.originY + Style.space(1)
            visible: canScroll && root.processListHasScrolled && !atTop
            z: 3
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.rightMargin: 0
            anchors.bottomMargin: 0
            width: root.processListScrollGutter
            height: root.processListScrollGutter
            horizontalPadding: 0
            verticalPadding: 0
            iconText: "↓"
            iconSize: Style.font.body
            tooltipText: "Scroll to last process"
            onClicked: root.scrollProcessListToBottom()
          }
        }

        Text {
          visible: root.actionMessage !== ""
          Layout.fillWidth: true
          text: root.actionMessage
          textFormat: Text.PlainText
          color: root.mutedText
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
          elide: Text.ElideRight
        }
}
