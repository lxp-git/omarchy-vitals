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
  Layout.fillWidth: true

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
            anchors.rightMargin: root.processListScrollGutter
            spacing: Style.spacing.sm

            Item {
              Layout.fillWidth: true
              Layout.minimumWidth: 0
              Layout.fillHeight: true
              Ui.Button {
                width: parent.width
                height: parent.height
                text: root.sortLabel("NAME", "name")
                fontSize: Style.font.caption
                horizontalPadding: root.processHeaderPadX
                verticalPadding: root.processHeaderPadY
                selected: root.processSort === "name"
                tooltipText: "Sort processes by name"
                leftAlign: true
                onClicked: root.toggleProcessSort("name")
              }
            }

            Item {
              id: cpuHeader
              Layout.preferredWidth: root.processColumnCpuWidth
              Layout.maximumWidth: root.processColumnCpuWidth
              Layout.fillHeight: true
              HoverHandler { id: cpuHeaderHover }
              // Unit switch, shown on hover in space kept free for it so the
              // header does not shift.
              Ui.Button {
                id: cpuUnitSwitch
                z: 1
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                width: root.processHeaderSwitchWidth
                opacity: cpuHeaderHover.hovered ? 1 : 0
                enabled: cpuHeaderHover.hovered
                iconText: "󰓡"
                iconSize: Style.font.caption
                horizontalPadding: 0
                verticalPadding: Style.spacing.xxs
                foreground: root.mutedText
                tooltipText: root.processCpuScale === "core" ? "Show as share of whole machine" : "Show as share of one core"
                onClicked: root.toggleProcessCpuScale()
              }
              Ui.Button {
                anchors.left: cpuUnitSwitch.right
                anchors.right: parent.right
                height: parent.height
                text: root.sortLabel(root.processCpuScale === "core" ? "CORE" : "CPU", "cpu")
                fontSize: Style.font.caption
                horizontalPadding: root.processHeaderPadX
                verticalPadding: root.processHeaderPadY
                selected: root.processSort === "cpu"
                tooltipText: root.processCpuScale === "core" ? "Sort by CPU (share of one core)" : "Sort by CPU (share of whole machine)"
                onClicked: root.toggleProcessSort("cpu")
                onRightClicked: root.toggleProcessCpuScale()
              }
            }

            Item {
              Layout.preferredWidth: root.processColumnGpuWidth
              Layout.maximumWidth: root.processColumnGpuWidth
              Layout.fillHeight: true
              Ui.Button {
                width: parent.width
                height: parent.height
                text: root.sortLabel("GPU", "gpu")
                fontSize: Style.font.caption
                horizontalPadding: root.processHeaderPadX
                verticalPadding: root.processHeaderPadY
                selected: root.processSort === "gpu"
                tooltipText: "Sort by GPU (share of the GPU)"
                onClicked: root.toggleProcessSort("gpu")
              }
            }

            Item {
              id: memHeader
              Layout.preferredWidth: root.processColumnMemWidth
              Layout.maximumWidth: root.processColumnMemWidth
              Layout.fillHeight: true
              HoverHandler { id: memHeaderHover }
              // Unit switch, shown on hover in space kept free for it so the
              // header does not shift.
              Ui.Button {
                id: memUnitSwitch
                z: 1
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                width: root.processHeaderSwitchWidth
                opacity: memHeaderHover.hovered ? 1 : 0
                enabled: memHeaderHover.hovered
                iconText: "󰓡"
                iconSize: Style.font.caption
                horizontalPadding: 0
                verticalPadding: Style.spacing.xxs
                foreground: root.mutedText
                tooltipText: root.processMemoryMode === "rss" ? "Show PSS: shared memory split between processes" : "Show RSS: all resident memory"
                onClicked: root.cycleProcessMemoryMode()
              }
              Ui.Button {
                anchors.left: memUnitSwitch.right
                anchors.right: parent.right
                height: parent.height
                text: root.sortLabel(root.processMemoryMode === "rss" ? "RSS" : "PSS", "memory")
                fontSize: Style.font.caption
                horizontalPadding: root.processHeaderPadX
                verticalPadding: root.processHeaderPadY
                selected: root.processSort === "memory"
                tooltipText: root.processMemoryMode === "rss" ? "Sort by memory (RSS)" : "Sort by memory (PSS)"
                onClicked: root.toggleProcessSort("memory")
                onRightClicked: root.cycleProcessMemoryMode()
              }
            }

            Item {
              Layout.leftMargin: root.processColumnPidGap
              Layout.preferredWidth: root.processColumnPidWidth
              Layout.maximumWidth: root.processColumnPidWidth
              Layout.fillHeight: true
              Ui.Button {
                width: parent.width
                height: parent.height
                text: root.sortLabel("PID", "pid")
                fontSize: Style.font.caption
                horizontalPadding: root.processHeaderPadX
                verticalPadding: root.processHeaderPadY
                selected: root.processSort === "pid"
                tooltipText: "Sort processes by pid"
                onClicked: root.toggleProcessSort("pid")
              }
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
                    Layout.preferredWidth: root.processColumnCpuWidth
                  }
                  Text {
                    text: root.processGpuLabel(processRow.proc)
                    color: root.usageIsUrgent(root.processGpuUsage(processRow.proc)) ? Color.urgent : root.barForeground
                    font.family: Style.font.family
                    font.pixelSize: Style.font.caption
                    horizontalAlignment: Text.AlignRight
                    Layout.preferredWidth: root.processColumnGpuWidth
                  }
                  Text {
                    text: root.processMemoryText(processRow.proc)

                    color: root.mutedText
                    font.family: Style.font.family
                    font.pixelSize: Style.font.caption
                    horizontalAlignment: Text.AlignRight
                    Layout.preferredWidth: root.processColumnMemWidth
                  }
                  Text {
                    text: processRow.isGroup ? "" : String(processRow.proc.pid || "")
                    Layout.leftMargin: root.processColumnPidGap
                    color: root.mutedText
                    font.family: Style.font.family
                    font.pixelSize: Style.font.caption
                    horizontalAlignment: Text.AlignRight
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
                      Layout.preferredWidth: root.processColumnCpuWidth
                    }
                    Text {
                      text: root.processGpuLabel(memberRow.modelData)
                      color: root.barForeground
                      font.family: Style.font.family
                      font.pixelSize: Style.font.caption
                      horizontalAlignment: Text.AlignRight
                      Layout.preferredWidth: root.processColumnGpuWidth
                    }
                    Text {
                      text: Model.formatMemory(root.processMemoryKB(memberRow.modelData))
                      color: root.mutedText
                      font.family: Style.font.family
                      font.pixelSize: Style.font.caption
                      horizontalAlignment: Text.AlignRight
                      Layout.preferredWidth: root.processColumnMemWidth
                    }
                    Text {
                      text: String(memberRow.modelData.pid || "")
                      Layout.leftMargin: root.processColumnPidGap
                      color: root.mutedText
                      font.family: Style.font.family
                      font.pixelSize: Style.font.caption
                      horizontalAlignment: Text.AlignRight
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
