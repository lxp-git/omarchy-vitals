import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui as Ui
import "Model.js" as Model
import "GpuLogic.js" as GpuLogic
import "ProcessLogic.js" as ProcessLogic

Ui.Panel {
  id: root
  moduleName: "lxp.vitals"
  manageIpc: false

  property var anchorItem: null
  property var hostWidget: null
  readonly property var barIdentity: hostWidget || root
  readonly property string currentUser: Quickshell.env("USER")

  // While closed, the bar polls only the pinned metric. Full reads run when
  // the dashboard is open on the configured poll interval.
  property real cpuUsage: 0
  property real memoryUsage: 0
  property real cpuTemperature: 0
  property real cpuFanRpm: -1
  property var cpuCores: []
  property var cpuCoreHistories: ({})
  property var cpuCoreTemperatures: ({})
  property string expandedModule: ""
  readonly property bool cpuCoresExpanded: expandedModule === "cpu"
  property int usedMemoryKB: 0
  property int totalMemoryKB: 0
  property int usedSwapKB: 0
  property int totalSwapKB: 0
  property string cpuModel: ""
  property string uptime: ""
  property var availableGpus: []
  property int selectedGpuIndex: 0
  property string gpuName: ""
  property real gpuUsage: -1
  property real gpuTemperature: -1
  property double gpuVramUsedBytes: -1
  property double gpuVramTotalBytes: -1
  property double gpuSharedMemoryBytes: -1
  property bool gpuUsesSharedMemory: false
  property real networkRxRate: 0
  property real networkTxRate: 0
  property string networkInterface: ""
  property string localIpAddress: ""
  property var networkInterfaces: []
  property var networkInterfaceStats: []
  property string networkActiveInterface: ""
  property var networkProcesses: []
  property var cpuCorePhysicalIds: ({})
  property var previousNetworkByPid: ({})
  property var previousNetworkByInterface: ({})
  property var pressureStats: ({})
  property real diskReadRate: 0
  property real diskWriteRate: 0
  property var processes: []
  property var processRecordsByPid: ({})
  property var mounts: []
  property string selectedGpuBdf: ""
  property string intelGpuTopBdf: ""
  property string intelGpuTopState: "" // missing, denied, ok
  property var gpuMetricsByBdf: ({})
  property var processGpuMetricsByPid: ({})
  property var previousProcessCpu: ({})
  property double previousProcessSystemCpuTimes: 0
  property var previousCpu: null
  property var previousCpuCores: ({})
  property var previousGpuEnginesByPid: ({})
  property double previousGpuSampleEndMs: 0
  property double lastIntelGpuTopAt: 0
  property double lastSensorsAt: 0
  property double lastNetworkProcessAt: 0
  property int dashboardPollTick: 0
  property int gpuFdInfoPollTick: 0
  property bool processCpuWarmupPending: false
  readonly property int processProcTimeoutSec: 12
  readonly property int gpuFdInfoTimeoutSec: 8
  readonly property int intelGpuTopTimeoutSec: 10
  property bool cpuInfoLoaded: false
  property bool cpuTopologyLoaded: false
  property var previousNetwork: null
  property var previousDisk: null
  property var previousDiskDevices: ({})
  property var diskDevices: []
  property var diskIoDetails: []
  property var memoryStats: ({})
  property var cpuHistory: []
  property var memoryHistory: []
  property var rxHistory: []
  property var txHistory: []
  property var readHistory: []
  property var writeHistory: []
  property var gpuHistory: []
  property int gpuHistorySampleAt: 0
  readonly property int historySize: 60

  // Client-side filtering/sorting lets users pivot instantly without another
  // process scan.
  property string processSearch: ""
  property string processFilter: "all" // all, user, system
  property string processSort: "memory" // name, cpu, memory, pid
  property string processMemoryMode: "rss" // rss, pss
  // PSS is slow to read (the kernel walks each memory map), so it is
  // collected in its own pass, at most every processPssRefreshMs, only in
  // PSS mode, and cached by PID between passes.
  property var processPssByPid: ({})
  property double lastProcessPssAt: 0
  readonly property int processPssRefreshMs: 10000
  readonly property int processPssTimeoutSec: 20
  property bool processSortAscending: false
  property var filteredProcesses: []
  property var processSlots: []
  readonly property bool processGroupByName: setting("processGroupByName", false) === true
  // "machine": process CPU as a share of the whole machine, matching the CPU
  // tile. "core": share of one core, like top (a busy thread reads ~100%).
  readonly property string processCpuScale: setting("processCpuScale", "machine") === "core" ? "core" : "machine"
  property int processCoreCount: 1
  property bool processRebuildPending: false
  property int processMetricsEpoch: 0
  property bool processListScrollLocked: false
  property real processScrollContentY: 0
  property string processScrollAnchorPid: ""
  property bool processListRestoringScroll: false
  readonly property int processScrollTopThreshold: 2
  readonly property int processScrollUnlockThreshold: 8
  property string expandedPid: ""
  property string processTreePid: ""

  property var pendingProcess: null
  // [{ pid, starttime }] signalled by the pending action: one process, or
  // every member of a group.
  property var pendingTargets: []
  property bool pendingForceKill: false
  property string actionMessage: ""
  property var procDeadlineAt: ({})
  property var procStopAt: ({})
  readonly property var clearedProcEnv: ({
    PATH: "/usr/bin:/bin",
    LANG: "C.UTF-8",
    LC_ALL: "C.UTF-8"
  })
  readonly property int capProcfs: 65536
  readonly property int capSensors: 262144
  readonly property int capProcessList: 524288
  readonly property int capNetworkSs: 524288
  readonly property int capGpuFdInfo: 1048576
  readonly property int capIntelGpu: 262144
  readonly property int capPci: 131072
  readonly property int capSmall: 4096
  readonly property var allowedBins: ({
    "/usr/bin/cat": true,
    "/usr/bin/timeout": true,
    "/usr/bin/bash": true,
    "/usr/bin/head": true,
    "/usr/bin/ss": true,
    "/usr/bin/ip": true,
    "/usr/bin/sensors": true,
    "/usr/bin/nvidia-smi": true,
    "/usr/bin/lspci": true,
    "/usr/bin/lscpu": true,
    "/usr/bin/df": true,
    "/usr/bin/find": true,
    "/usr/bin/test": true,
    "/usr/bin/kill": true,
    "/usr/bin/intel_gpu_top": true,
    "/usr/bin/env": true,
    "/usr/bin/setsid": true,
    "/usr/bin/false": true
  })
  property string processCountLabel: "PROCESSES (0/0)"

  // The handle between the metric grid and process list keeps both regions
  // useful at different sizes. Values are persisted with the widget settings.
  readonly property int minimumModuleGridHeight: 54
  property int moduleGridHeight: {
    var configured = Number(setting("moduleGridHeight", defaultModuleGridHeight))
    return isFinite(configured) ? Math.max(minimumModuleGridHeight, Math.min(560, Math.round(configured))) : defaultModuleGridHeight
  }
  property int processListHeight: {
    var configured = Number(setting("processListHeight", defaultProcessListHeight))
    return isFinite(configured) ? Math.max(120, Math.round(configured)) : defaultProcessListHeight
  }
  // Compact tiles by default (graph strip on top, text under it); the
  // height saved from the roomy 300 px layout goes to the process list,
  // so the panel keeps its size. Drag the divider for other densities.
  readonly property int defaultModuleGridHeight: 240
  readonly property int moduleGridHeightSavedForList: 60
  // Process rows are one line of text, so they stay compact; the list keeps
  // its earlier default height and shows more rows in it.
  readonly property int processRowContentHeight: Style.space(28)
  readonly property int processRowStride: processRowContentHeight + Style.spacing.xs
  readonly property int defaultProcessListHeight: (Style.space(38) + Style.spacing.xs) * 5 - Style.spacing.xs + moduleGridHeightSavedForList
  // Number columns are sized for the widest value they are expected to
  // show (a fixed sample, never the live rows, so nothing shifts as values
  // change) and separated by one gutter, so the space between columns reads
  // as even. A rare wider value spills left into the gutter.
  readonly property string processCpuSample: processCpuScale === "core"
    ? (Math.max(1, processCoreCount) * 100).toFixed(1) + "%" : "100.0%"
  readonly property int processColumnCpuWidth: Math.ceil(cpuColumnMetrics.advanceWidth) + 1
  readonly property int processColumnMemWidth: Math.ceil(memColumnMetrics.advanceWidth) + 1
  readonly property int processColumnGpuWidth: Math.ceil(gpuColumnMetrics.advanceWidth) + 1
  readonly property int processFilterControlHeight: Style.space(16)
  readonly property int processColumnPidWidth: Math.ceil(pidColumnMetrics.advanceWidth) + 1
  readonly property int processColumnGap: Style.space(14)
  // The gap as a left margin, on top of the row's own item spacing.
  readonly property int processColumnGutter: Math.max(0, processColumnGap - Style.spacing.sm)
  // Wide enough for the jump-to-top/bottom buttons, which sit at the ends
  // of the scrollbar track instead of over the PID column.
  readonly property int processListScrollGutter: Style.space(24)
  readonly property int processControlPadX: Style.spacing.controlPaddingX
  readonly property int processControlPadY: Style.spacing.inputPaddingY
  readonly property int processHeaderPadX: Style.spacing.xs
  readonly property int processHeaderPadY: Style.spacing.xxs
  readonly property int processRowHeight: Style.space(32)
  readonly property string processTreeFontFamily: "Liberation Mono"
  readonly property bool processListHasScrolled: processListScrollLocked
  // Color.muted is often too dark on themed panels; lift it toward bar text.
  readonly property color mutedText: Qt.rgba(
    Color.muted.r * 0.18 + barForeground.r * 0.82,
    Color.muted.g * 0.18 + barForeground.g * 0.82,
    Color.muted.b * 0.18 + barForeground.b * 0.82,
    1)
  property int splitterDelta: 0
  readonly property int displayedModuleGridHeight: Math.max(minimumModuleGridHeight, Math.min(560, moduleGridHeight + splitterDelta))
  readonly property int displayedProcessListHeight: Math.max(120, processListHeight - splitterDelta)
  // Eight tile densities. The last tier keeps label, stat, and graph inline per tile.
  readonly property int moduleDensity: displayedModuleGridHeight >= 260 ? 0
    : displayedModuleGridHeight >= 210 ? 1
    : displayedModuleGridHeight >= 170 ? 2
    : displayedModuleGridHeight >= 140 ? 3
    : displayedModuleGridHeight >= 110 ? 4
    : displayedModuleGridHeight >= 88 ? 5
    : displayedModuleGridHeight >= 66 ? 6 : 7
  readonly property bool modulesCompact: moduleDensity >= 1
  readonly property bool modulesDense: moduleDensity >= 2
  readonly property bool modulesMinimal: moduleDensity >= 3
  readonly property bool modulesMicro: moduleDensity >= 4
  readonly property bool modulesNano: moduleDensity >= 5
  readonly property bool modulesPico: moduleDensity >= 6
  readonly property bool modulesLine: moduleDensity >= 7
  readonly property int moduleGraphStripHeight: moduleDensity >= 7 ? 0
    : moduleDensity >= 6 ? 3
    : moduleDensity >= 5 ? 4
    : moduleDensity >= 4 ? 8
    : moduleDensity >= 3 ? 12
    : moduleDensity >= 2 ? 16
    : moduleDensity >= 1 ? 24 : 0
  readonly property bool moduleGraphUsesStrip: moduleGraphStripHeight > 0
  readonly property real usageUrgentThreshold: 90

  function warnParseFailure(kind, detail) {
    console.warn("Vitals:", kind, detail || "")
  }

  function clipPlain(value, maxLen) {
    var text = String(value || "")
    var limit = Number(maxLen) || 0
    if (limit > 0 && text.length > limit) return text.slice(0, limit)
    return text
  }

  function takeBoundedStdout(text, bytes, maxBytes) {
    var size = Number(bytes)
    if (!isFinite(size)) size = (typeof text === "string") ? text.length : 0
    if (size > maxBytes) return null
    if (typeof text !== "string") return null
    return text
  }

  function shellQuote(value) {
    return "'" + String(value).replace(/'/g, "'\\''") + "'"
  }

  function supervisorCommand(pipeline) {
    var body = [
      "set -o pipefail",
      "pgid=\"\"",
      "cleanup() {",
      "  trap - TERM INT",
      "  if [ -n \"$pgid\" ]; then",
      "    /usr/bin/kill -s TERM -- \"-$pgid\" 2>/dev/null || true",
      "    /usr/bin/sleep 0.2",
      "    /usr/bin/kill -s KILL -- \"-$pgid\" 2>/dev/null || true",
      "  fi",
      "  /usr/bin/wait 2>/dev/null || true",
      "  exit 143",
      "}",
      "trap cleanup TERM INT",
      "/usr/bin/setsid /usr/bin/bash --noprofile --norc -c " + shellQuote(pipeline) + " &",
      "pgid=$!",
      "wait \"$pgid\"",
      "status=$?",
      "trap - TERM INT",
      "exit $status"
    ].join("\n")
    return [
      "/usr/bin/env", "-i",
      "PATH=/usr/bin:/bin",
      "LANG=C.UTF-8",
      "LC_ALL=C.UTF-8",
      "/usr/bin/bash", "--noprofile", "--norc", "-c", body
    ]
  }

  function boundedArgvCommand(timeoutSec, maxBytes, argv) {
    if (!argv || !argv.length || !allowedBins[argv[0]]) {
      warnParseFailure("command", argv && argv[0])
      return ["/usr/bin/false"]
    }
    var quoted = []
    for (var i = 0; i < argv.length; i++) quoted.push(shellQuote(argv[i]))
    var sec = Math.max(1, Math.min(20, Number(timeoutSec) || 2))
    var cap = Math.max(2, Number(maxBytes) || 4096) + 1
    return supervisorCommand(
      "set -o pipefail; /usr/bin/timeout --kill-after=1s " + sec + "s " + quoted.join(" ")
      + " | /usr/bin/head -c " + cap)
  }

  function boundedShellCommand(timeoutSec, maxBytes, inner) {
    var sec = Math.max(1, Math.min(20, Number(timeoutSec) || 2))
    var cap = Math.max(2, Number(maxBytes) || 4096) + 1
    return supervisorCommand(
      "set -o pipefail; /usr/bin/timeout --kill-after=1s " + sec + "s /usr/bin/bash --noprofile --norc -c "
      + shellQuote(inner) + " | /usr/bin/head -c " + cap)
  }

  function applyClearedEnv(proc) {
    if (!proc) return
    proc.clearEnvironment = true
    proc.environment = clearedProcEnv
  }

  function setProcDeadline(name, timeoutSec) {
    var next = Object.assign({}, procDeadlineAt)
    next[name] = Date.now() + Math.max(1, Number(timeoutSec) || 2) * 1000 + 1500
    procDeadlineAt = next
  }

  function runBounded(proc, name, timeoutSec, maxBytes, argv) {
    if (!proc || proc.running) return false
    applyClearedEnv(proc)
    proc.command = boundedArgvCommand(timeoutSec, maxBytes, argv)
    setProcDeadline(name, timeoutSec)
    proc.running = true
    return true
  }

  function runBoundedShell(proc, name, timeoutSec, maxBytes, inner) {
    if (!proc || proc.running) return false
    applyClearedEnv(proc)
    proc.command = boundedShellCommand(timeoutSec, maxBytes, inner)
    setProcDeadline(name, timeoutSec)
    proc.running = true
    return true
  }

  function stopProcTree(proc, name) {
    if (!proc || !proc.running) return
    proc.signal(15)
    if (name) {
      var next = Object.assign({}, procStopAt)
      next[name] = Date.now()
      procStopAt = next
    }
  }

  function namedMonitorProcs() {
    return [
      ["memInfoProc", memInfoProc],
      ["cpuProc", cpuProc],
      ["processProc", processProc],
      ["processPssProc", processPssProc],
      ["uptimeProc", uptimeProc],
      ["cpuInfoProc", cpuInfoProc],
      ["cpuTemperatureProc", cpuTemperatureProc],
      ["cpuTopologyProc", cpuTopologyProc],
      ["networkProc", networkProc],
      ["networkInfoProc", networkInfoProc],
      ["networkProcessProc", networkProcessProc],
      ["diskProc", diskProc],
      ["mountProc", mountProc],
      ["pressureProc", pressureProc],
      ["gpuDiscoveryProc", gpuDiscoveryProc],
      ["nvidiaProc", nvidiaProc],
      ["nvidiaProcessProc", nvidiaProcessProc],
      ["gpuFdInfoProc", gpuFdInfoProc],
      ["intelGpuTopProc", intelGpuTopProc],
      ["intelGpuSetupCheckProc", intelGpuSetupCheckProc],
      ["gpuSensorFindProc", gpuSensorFindProc],
      ["gpuHwmonBatchProc", gpuHwmonBatchProc],
      ["gpuTemperatureProc", gpuTemperatureProc],
      ["gpuVramUsedProc", gpuVramUsedProc],
      ["gpuVramTotalProc", gpuVramTotalProc],
      ["actionProc", actionProc]
    ]
  }

  function reapOverdueProcs() {
    var now = Date.now()
    var named = namedMonitorProcs()
    for (var i = 0; i < named.length; i++) {
      var name = named[i][0]
      var proc = named[i][1]
      if (!proc || !proc.running) continue
      if (procStopAt[name] && now - procStopAt[name] >= 250) {
        proc.signal(9)
        continue
      }
      var deadline = procDeadlineAt[name]
      if (deadline && now >= deadline) stopProcTree(proc, name)
    }
  }

  function stopAllMonitorProcs() {
    var named = namedMonitorProcs()
    for (var i = 0; i < named.length; i++) stopProcTree(named[i][1], named[i][0])
  }

  function isSafeUsername(name) {
    return /^[A-Za-z0-9_][A-Za-z0-9._-]*$/.test(String(name || ""))
  }

  function isSafeGpuHwmonTempPath(path, bdf) {
    if (!isFixedPciBdf(bdf)) return false
    path = String(path || "")
    if (path.indexOf("\0") !== -1 || path.indexOf("..") !== -1) return false
    if (path.indexOf("/sys/bus/pci/devices/" + bdf + "/hwmon/") !== 0) return false
    return /\/hwmon[0-9]+\/temp[0-9]+_input$/.test(path)
  }

  function gpuSysfsFile(bdf, name) {
    if (!isFixedPciBdf(bdf)) return ""
    if (name !== "mem_info_vram_used" && name !== "mem_info_vram_total") return ""
    return "/sys/bus/pci/devices/" + bdf + "/" + name
  }

  function usageIsUrgent(value) {
    return Number(value) > usageUrgentThreshold
  }

  function tileMetricPercent(moduleName) {
    if (moduleName === "cpu") return cpuUsage
    if (moduleName === "memory") return memoryUsage
    if (moduleName === "storage") {
      var storage = primaryStorage()
      return storage ? Model.mountPercent(storage) : -1
    }
    return -1
  }

  function tileValueIsUrgent(moduleName) {
    var value = tileMetricPercent(moduleName)
    return value >= 0 && usageIsUrgent(value)
  }

  function moduleRateCompact(bytes) {
    return Model.formatRate(bytes).replace(/ /g, "")
  }

  function moduleDiskCompactValue(both) {
    if (both)
      return "R " + moduleRateCompact(diskReadRate) + " W " + moduleRateCompact(diskWriteRate)
    var read = diskReadRate || 0
    var write = diskWriteRate || 0
    if (read >= write) return "R " + moduleRateCompact(read)
    return "W " + moduleRateCompact(write)
  }

  function moduleTileHeading(moduleName, heading) {
    if (moduleDensity >= 5) {
      if (moduleName === "cpu") return "C"
      if (moduleName === "memory") return "M"
      if (moduleName === "network") return "N"
      if (moduleName === "disk") return "D"
      if (moduleName === "gpu") return "G"
      if (moduleName === "storage") return "S"
      return String(heading || "?").charAt(0)
    }
    if (moduleDensity >= 4) {
      if (moduleName === "network") return "N"
      if (moduleName === "disk") return "D"
      if (moduleName === "storage") return "S"
      return heading
    }
    if (moduleDensity >= 3) {
      if (moduleName === "network") return "NET"
      if (moduleName === "disk") return "DISK"
      if (moduleName === "storage") return "STOR"
      return heading
    }
    return heading
  }

  function moduleTileSuffix(moduleName) {
    if (moduleDensity >= 4) return ""
    var suffix = ""
    if (barShows(moduleName)) suffix += " •"
    var expanded = moduleName === "cpu" ? cpuCoresExpanded : expandedModule === moduleName
    suffix += " " + (expanded ? "⌃" : "⌄")
    return suffix
  }

  function moduleTileValue(moduleName, fallbackValue) {
    if (moduleDensity >= 5) {
      if (moduleName === "cpu") return Math.round(cpuUsage) + "%"
      if (moduleName === "memory") return Math.round(memoryUsage) + "%"
      if (moduleName === "storage") {
        var nanoStorage = primaryStorage()
        return nanoStorage ? Model.mountPercent(nanoStorage) + "%" : "…"
      }
      if (moduleName === "gpu") {
        if (gpuUsage >= 0) return Math.round(gpuUsage) + "%"
        return gpuDisplayValue()
      }
      if (moduleName === "network") {
        var rx = networkRxRate || 0
        var tx = networkTxRate || 0
        return (rx >= tx ? "↓" : "↑") + moduleRateCompact(rx >= tx ? rx : tx)
      }
      if (moduleName === "disk")
        return moduleDiskCompactValue(false)
      return fallbackValue
    }
    if (moduleDensity >= 4) {
      if (moduleName === "network")
        return "↓" + moduleRateCompact(networkRxRate) + " ↑" + moduleRateCompact(networkTxRate)
      if (moduleName === "disk")
        return moduleDiskCompactValue(true)
      if (moduleName === "storage") {
        var microStorage = primaryStorage()
        return microStorage ? Model.mountPercent(microStorage) + "%" : fallbackValue
      }
      if (moduleName === "gpu" && gpuUsage >= 0) return Math.round(gpuUsage) + "%"
      return fallbackValue
    }
    if (moduleDensity >= 3) {
      if (moduleName === "network")
        return "↓" + moduleRateCompact(networkRxRate) + " ↑" + moduleRateCompact(networkTxRate)
      if (moduleName === "disk")
        return moduleDiskCompactValue(true)
      if (moduleName === "storage") {
        var miniStorage = primaryStorage()
        return miniStorage ? Model.mountPercent(miniStorage) + "%" : fallbackValue
      }
      return fallbackValue
    }
    return fallbackValue
  }

  function moduleTileCombinedText(moduleName, heading, fallbackValue) {
    return moduleTileHeading(moduleName, heading) + " " + moduleTileValue(moduleName, fallbackValue)
  }

  function moduleTileMinimumHeight(moduleName) {
    if (moduleDensity >= 7) return Style.space(16)
    if (moduleDensity >= 6) return Style.space(20)
    if (moduleDensity >= 5) return Style.space(22)
    if (moduleDensity >= 4) return Style.space(26)
    if (moduleDensity >= 3) return Style.space(32)
    if (moduleDensity >= 2) return Style.space(42)
    if (moduleDensity >= 1) return Style.space(58)
    return moduleName === "gpu" || moduleName === "storage" || moduleName === "memory" ? Style.space(108) : Style.space(94)
  }

  function graphStrokeColor(moduleName, values, opacity) {
    var color = Color.accent
    if (moduleName === "cpu" || moduleName === "memory" || moduleName === "gpu") {
      var latest = values && values.length ? values[values.length - 1] : 0
      if (usageIsUrgent(latest)) color = Color.urgent
    }
    return Util.alpha(color, opacity)
  }

  // Network and disk graphs scale to their recent peak. The scale shrinks by
  // at most 10% per repaint, so a spike leaving the graph does not make the
  // whole graph jump taller at once.
  property var graphScaleByModule: ({})

  // Callers (ScrollingGraph) clear the canvas and set its transform.
  function paintTileGraph(ctx, width, height, moduleName, primary, secondary, mode) {
    if (!primary || primary.length < 2) return
    var maximum = 100
    if (moduleName === "network" || moduleName === "disk") {
      maximum = 1
      if (primary) for (var i = 0; i < primary.length; i++) maximum = Math.max(maximum, primary[i])
      if (secondary) for (var j = 0; j < secondary.length; j++) maximum = Math.max(maximum, secondary[j])
      var previous = Number(graphScaleByModule[moduleName]) || 0
      maximum = Math.max(maximum, previous * 0.9)
      graphScaleByModule[moduleName] = maximum
    }

    function yFor(value) {
      return height - Math.min(1, value / maximum) * height * 0.86
    }

    function drawLineSeries(values, opacity, filled) {
      if (!values || values.length < 2) return
      var start = Math.max(0, root.historySize - values.length)
      ctx.beginPath()
      for (var k = 0; k < values.length; k++) {
        var x = width * (start + k) / Math.max(1, root.historySize - 1)
        var y = yFor(values[k])
        if (k === 0) ctx.moveTo(x, y)
        else ctx.lineTo(x, y)
      }
      if (filled) {
        ctx.lineTo(width, height)
        ctx.lineTo(width * start / Math.max(1, root.historySize - 1), height)
        ctx.closePath()
        ctx.fillStyle = root.graphStrokeColor(moduleName, values, opacity * 0.2)
        ctx.fill()
        ctx.beginPath()
        for (var f = 0; f < values.length; f++) {
          var fx = width * (start + f) / Math.max(1, root.historySize - 1)
          var fy = yFor(values[f])
          if (f === 0) ctx.moveTo(fx, fy)
          else ctx.lineTo(fx, fy)
        }
      }
      ctx.strokeStyle = root.graphStrokeColor(moduleName, values, opacity)
      ctx.lineWidth = 1.4
      ctx.stroke()
    }

    function drawBarSeries(values, opacity) {
      if (!values || !values.length) return
      var count = Math.min(values.length, 24)
      var slice = values.slice(values.length - count)
      var barWidth = width / count
      ctx.fillStyle = root.graphStrokeColor(moduleName, values, opacity)
      for (var b = 0; b < slice.length; b++) {
        var barHeight = height * 0.86 * Math.min(1, slice[b] / maximum)
        var x = b * barWidth + 1
        ctx.fillRect(x, height - barHeight, Math.max(1, barWidth - 2), barHeight)
      }
    }

    if (mode === "bar") {
      drawBarSeries(secondary, 0.34)
      drawBarSeries(primary, 0.82)
      return
    }

    var filled = mode === "fill"
    drawLineSeries(secondary, 0.34, filled)
    drawLineSeries(primary, 0.82, filled)
  }

  // Compact bar metrics. `barMetrics` pins several tiles; older configs stored
  // a single `barMetric` string, which is still read as a fallback.
  readonly property var moduleOrder: ["cpu", "memory", "network", "disk", "gpu", "storage"]
  readonly property var barMetrics: {
    var ordered = normalizeBarMetrics(setting("barMetrics", null))
    if (ordered.length) return ordered
    ordered = normalizeBarMetrics(setting("barMetric", "memory"))
    return ordered.length ? ordered : ["memory"]
  }
  readonly property string barMetric: barMetrics.length ? barMetrics[0] : "memory"
  property var barMetricSnapshot: null
  property bool barSyncPending: false
  property string barMetricDisplayText: "…"
  readonly property string barLabel: {
    void barMetricDisplayText
    var parts = []
    for (var i = 0; i < barMetrics.length; i++) {
      var metric = barMetrics[i]
      parts.push(barIcon(metric) + " " + barMetricValueFromSnapshot(metric))
    }
    return parts.length ? parts.join("  ") : " …"
  }
  readonly property bool barTooltipEnabled: setting("barTooltip", false) === true
  readonly property string barTooltip: {
    if (!barTooltipEnabled) return ""
    void tooltipEpoch
    void cpuUsage
    void cpuTemperature
    void cpuCores
    void memoryUsage
    void usedMemoryKB
    void totalMemoryKB
    void memoryStats
    void totalSwapKB
    void usedSwapKB
    void networkRxRate
    void networkTxRate
    void networkProcesses
    void diskReadRate
    void diskWriteRate
    void gpuUsage
    void gpuTemperature
    void gpuName
    void gpuVramUsedBytes
    void gpuVramTotalBytes
    void gpuSharedMemoryBytes
    void mounts
    var parts = []
    for (var i = 0; i < barMetrics.length; i++)
      parts.push(barMetricTooltip(barMetrics[i], tooltipEpoch))
    return parts.join("\n\n")
  }
  property int tooltipEpoch: 0

  function normalizeBarMetrics(raw) {
    var list = (raw && typeof raw === "object" && typeof raw.length === "number")
      ? raw
      : (raw !== undefined && raw !== null && String(raw) !== "" ? [raw] : [])
    var seen = {}
    for (var i = 0; i < list.length; i++)
      seen[String(list[i])] = true
    var ordered = []
    for (var j = 0; j < moduleOrder.length; j++)
      if (seen[moduleOrder[j]]) ordered.push(moduleOrder[j])
    return ordered
  }

  function notifyTooltipRefresh() {
    tooltipEpoch += 1
  }
  readonly property string primaryNetworkInterface: String(setting("primaryNetworkInterface", ""))
  readonly property string storageMount: String(setting("storageMount", "/") || "/").trim().replace(/\/+$/, "") || "/"
  readonly property string defaultProcessSort: {
    var sort = String(setting("processSort", "memory"))
    return sort === "name" || sort === "cpu" || sort === "gpu" || sort === "memory" || sort === "pid" ? sort : "memory"
  }
  readonly property int pollInterval: {
    var configured = Number(setting("pollIntervalMs", 3000))
    if (!isFinite(configured)) configured = 3000
    return Math.max(500, Math.min(15000, Math.round(configured / 500) * 500))
  }
  readonly property int backgroundPollInterval: {
    var configured = Number(setting("backgroundPollIntervalMs", 5000))
    if (!isFinite(configured) || configured <= 0) return pollInterval
    return Math.max(500, Math.min(15000, Math.round(configured / 500) * 500))
  }

  property bool cpuIncludeCores: true

  function trackMetricHistory() {
    return opened
  }

  function open() {
    controller.show()
  }

  function toggle() {
    if (opened) close()
    else open()
  }

  function refreshNow() {
    if (opened) {
      refreshGpuDiscovery(true)
      refreshFull()
    } else {
      barSyncPending = true
      refreshSummary(true)
    }
  }

  function barShows(metric) {
    return barMetrics.indexOf(metric) >= 0
  }

  function refreshSummary(includeBarDetail) {
    if (opened) return
    var detail = includeBarDetail === true
    if (barShows("cpu")) refreshCpu(detail)
    if (barShows("memory")) refreshMemory()
    if (barShows("network")) {
      refreshNetworkRates()
      if (detail) refreshNetworkDetails()
    }
    if (barShows("disk")) refreshDisk()
    if (barShows("gpu")) {
      if (!availableGpus.length) refreshGpuDiscovery()
      else refreshSelectedGpuMetrics()
    }
    if (barShows("storage")) refreshMounts()
    if (!barMetrics.length) refreshMemory()
    if (detail) tooltipEpoch += 1
  }

  readonly property var cpuCoreViewModes: ["bar", "fill", "spark"]
  readonly property string cpuCoreViewMode: {
    var mode = String(setting("cpuCoreViewMode", "bar"))
    return cpuCoreViewModes.indexOf(mode) >= 0 ? mode : "bar"
  }

  function cpuCoreHistory(coreId) {
    return cpuCoreHistories[String(Number(coreId))] || []
  }

  function cpuCoreViewLabel(mode) {
    if (mode === "bar") return "Bars"
    if (mode === "fill") return "Fill"
    if (mode === "spark") return "Graph"
    return "Bars"
  }

  function cycleCpuCoreViewMode() {
    var modes = cpuCoreViewModes
    var index = modes.indexOf(cpuCoreViewMode)
    var nextMode = modes[(index + 1) % modes.length]
    persistSettings({ cpuCoreViewMode: nextMode })
  }

  readonly property bool gpuGraphEnabled: setting("gpuGraphEnabled", true) !== false

  function toggleGpuGraph() {
    persistSettings({ gpuGraphEnabled: !gpuGraphEnabled })
  }

  function moduleGraphSettings() {
    var raw = setting("moduleGraphEnabled", null)
    return raw && typeof raw === "object" ? raw : ({})
  }

  function moduleGraphEnabled(moduleName) {
    if (moduleName === "gpu") return gpuGraphEnabled
    if (moduleName !== "cpu" && moduleName !== "memory" && moduleName !== "network" && moduleName !== "disk") return true
    return moduleGraphSettings()[moduleName] !== false
  }

  function toggleModuleGraph(moduleName) {
    if (moduleName === "gpu") {
      toggleGpuGraph()
      return
    }
    if (moduleName !== "cpu" && moduleName !== "memory" && moduleName !== "network" && moduleName !== "disk") return
    var stored = Object.assign({}, moduleGraphSettings())
    stored[moduleName] = !moduleGraphEnabled(moduleName)
    persistSettings({ moduleGraphEnabled: stored })
  }

  function sampleGpuHistory() {
    if (gpuUsage < 0) return
    var now = Date.now()
    if (now - gpuHistorySampleAt < pollInterval * 0.4) return
    gpuHistorySampleAt = now
    gpuHistory = Model.append(gpuHistory, gpuUsage, historySize)
  }

  function persistSettings(patch) {
    var next = Object.assign({}, root.settings, patch)
    root.settings = next
    if (root.hostWidget && "settings" in root.hostWidget) root.hostWidget.settings = next
    if (root.bar && root.bar.shell && typeof root.bar.shell.updateEntryInline === "function")
      root.bar.shell.updateEntryInline(root.moduleName, next)
  }

  function persistSplit() {
    persistSettings({
      moduleGridHeight: moduleGridHeight,
      processListHeight: processListHeight
    })
  }

  function resetLayout() {
    moduleGridHeight = defaultModuleGridHeight
    processListHeight = defaultProcessListHeight
    splitterDelta = 0
    persistSplit()
  }

  function clampSplitterDelta(delta, baseModules, baseProcesses) {
    var modules = baseModules === undefined ? moduleGridHeight : Number(baseModules)
    var processes = baseProcesses === undefined ? processListHeight : Number(baseProcesses)
    var minimumDelta = minimumModuleGridHeight - modules
    var maximumDelta = Math.min(560 - modules, processes - 120)
    return Math.max(minimumDelta, Math.min(maximumDelta, Number(delta) || 0))
  }

  function refreshFull() {
    if (!opened) return
    refreshDashboardMetrics()
    refreshProcesses()
    deferredGpuPollTimer.restart()
  }

  function refreshDashboardMetrics() {
    if (!opened) return
    dashboardPollTick += 1
    refreshCpu()
    refreshMemory()
    refreshSystem()
    refreshNetwork()
    refreshDisk()
    refreshMounts()
    refreshPressure()
    refreshCpuTemperature(false)
    if (!cpuTopologyLoaded) refreshCpuTopology()
    refreshGpuHwmonBatch()
    if (availableGpus.length) refreshSelectedGpuMetrics()
  }

  function refreshCpu(includeCores) {
    // Keep per-core samples flowing when CPU is pinned so the bar tooltip stays current.
    cpuIncludeCores = (includeCores !== false) || barShows("cpu")
    runBounded(cpuProc, "cpuProc", 2, capProcfs, ["/usr/bin/cat", "/proc/stat"])
  }

  function refreshMemory() {
    runBounded(memInfoProc, "memInfoProc", 2, capProcfs, ["/usr/bin/cat", "/proc/meminfo"])
  }

  function refreshSystem() {
    runBounded(uptimeProc, "uptimeProc", 2, capSmall, ["/usr/bin/cat", "/proc/uptime"])
    if (!cpuInfoLoaded)
      runBounded(cpuInfoProc, "cpuInfoProc", 3, capProcfs, ["/usr/bin/lscpu", "-J"])
  }

  function refreshCpuTemperature(force) {
    if (cpuTemperatureProc.running) return
    var now = Date.now()
    if (!force && now - lastSensorsAt < 10000 && !cpuCoresExpanded) return
    lastSensorsAt = now
    runBounded(cpuTemperatureProc, "cpuTemperatureProc", 3, capSensors, ["/usr/bin/sensors", "-j"])
  }

  function refreshGpuHwmonBatch() {
    if (gpuHwmonBatchProc.running) return
    var bdfs = gpuBdfList()
    if (!bdfs.length) return
    var safe = []
    for (var i = 0; i < bdfs.length; i++) {
      if (isFixedPciBdf(bdfs[i])) safe.push(bdfs[i])
    }
    if (!safe.length) return
    var script = "for bdf in " + safe.join(" ") + "; do "
      + "[ -d \"/sys/bus/pci/devices/$bdf\" ] || continue; "
      + "best_fan=0; "
      + "for fan in /sys/bus/pci/devices/$bdf/hwmon/hwmon*/fan*_input; do "
      + "[ -f \"$fan\" ] || continue; "
      + "v=$(/usr/bin/cat \"$fan\" 2>/dev/null) || continue; "
      + "[ \"${v%%.*}\" -gt 0 ] 2>/dev/null || continue; "
      + "[ \"$v\" -gt \"$best_fan\" ] 2>/dev/null && best_fan=$v; "
      + "done; "
      + "[ \"$best_fan\" -gt 0 ] 2>/dev/null && /usr/bin/printf '%s fan %s\\n' \"$bdf\" \"$best_fan\"; "
      + "done"
    runBoundedShell(gpuHwmonBatchProc, "gpuHwmonBatchProc", 3, capSmall, script)
  }

  function refreshNetworkRates() {
    runBounded(networkProc, "networkProc", 2, capProcfs, ["/usr/bin/cat", "/proc/net/dev"])
  }

  function refreshNetworkDetails() {
    if (!networkInfoProc.running) {
      runBounded(networkInfoProc, "networkInfoProc", 3, capSensors, ["/usr/bin/ip", "-j", "addr", "show", "up", "scope", "global"])
    }
    var now = Date.now()
    if (expandedModule === "network" || barShows("network") || now - lastNetworkProcessAt >= 15000)
      refreshNetworkProcesses()
  }

  function refreshNetwork() {
    refreshNetworkRates()
    refreshNetworkDetails()
  }

  function refreshNetworkProcesses() {
    if (networkProcessProc.running) return
    lastNetworkProcessAt = Date.now()
    runBounded(networkProcessProc, "networkProcessProc", 5, capNetworkSs, ["/usr/bin/ss", "-H", "-tanpi"])
  }

  function refreshCpuTopology() {
    if (cpuTopologyLoaded || cpuTopologyProc.running) return
    runBoundedShell(cpuTopologyProc, "cpuTopologyProc", 3, capSmall,
      "for d in /sys/devices/system/cpu/cpu[0-9]*; do "
      + "n=${d##*cpu}; c=$(/usr/bin/cat \"$d/topology/core_id\" 2>/dev/null) || continue; "
      + "[ -n \"$c\" ] && /usr/bin/printf '%s %s\\n' \"$n\" \"$c\"; done")
  }

  function refreshDisk() {
    runBounded(diskProc, "diskProc", 2, capProcfs, ["/usr/bin/cat", "/proc/diskstats"])
  }

  function refreshMounts() {
    runBounded(mountProc, "mountProc", 3, capProcfs, ["/usr/bin/df", "-B1", "--output=source,target,used,size,pcent"])
  }

  function refreshPressure() {
    runBoundedShell(pressureProc, "pressureProc", 2, capSmall,
      "for kind in cpu memory io; do "
      + "f=/proc/pressure/$kind; [ -f \"$f\" ] || continue; "
      + "line=$(/usr/bin/head -c 256 \"$f\") || continue; "
      + "/usr/bin/printf '%s %s\\n' \"$kind\" \"$line\"; done")
  }

  function setStorageMount(mount) {
    var next = String(mount || "/")
    if (next === storageMount) return
    persistSettings({ storageMount: next })
    notifyTooltipRefresh()
    touchBarMetricSnapshot("storage")
  }

  function setPrimaryNetworkInterface(name) {
    persistSettings({ primaryNetworkInterface: String(name || "") })
    refreshNetwork()
  }

  function formatNetworkAddresses(entry, ipv4Only) {
    if (!entry) return ""
    var parts = []
    if (entry.ipv4) parts.push(entry.ipv4)
    if (!ipv4Only && entry.ipv6) parts.push(entry.ipv6)
    return parts.join(" · ")
  }

  function networkInterfaceAddress(name, ipv4Only) {
    for (var index = 0; index < networkInterfaces.length; index++) {
      if (networkInterfaces[index].name === name)
        return formatNetworkAddresses(networkInterfaces[index], ipv4Only)
    }
    return ""
  }

  function networkInterfaceIsWireless(name) {
    return GpuLogic.networkInterfaceIsWireless(name)
  }

  function networkInterfaceIsEthernet(name) {
    return GpuLogic.networkInterfaceIsEthernet(name)
  }

  function networkInterfaceKindLabel(name) {
    return GpuLogic.networkInterfaceKindLabel(name)
  }

  function networkUsedInterface() {
    if (networkActiveInterface) return networkActiveInterface
    if (primaryNetworkInterface) return primaryNetworkInterface
    return networkInterface || ""
  }

  function networkUsedInterfaceLabel() {
    var iface = networkUsedInterface()
    return networkInterfaceKindLabel(iface) || iface
  }

  function mergeNetworkInterfaceInfo() {
    if (!networkInterfaceStats.length) return
    var next = networkInterfaceStats.slice()
    for (var index = 0; index < next.length; index++)
      next[index] = Object.assign({}, next[index], { address: networkInterfaceAddress(next[index].name) })
    networkInterfaceStats = next
  }

  function memoryPressureLabel() {
    var memory = pressureStats.memory
    if (!memory || memory.avg10 === undefined) return "Unavailable"
    var value = Number(memory.avg10)
    if (!isFinite(value)) return "Unavailable"
    if (value >= 25) return "High (" + value.toFixed(1) + ")"
    if (value >= 5) return "Medium (" + value.toFixed(1) + ")"
    return "Low (" + value.toFixed(1) + ")"
  }

  function gpuProcessRows() {
    var rows = []
    for (var pid in processGpuMetricsByPid) {
      var metric = processGpuMetricsByPid[pid]
      if (!metric) continue
      var memoryBytes = metric.vramUsedBytes > 0 ? metric.vramUsedBytes : metric.sharedMemoryBytes
      var usage = metricOrUnknown(metric.usage)
      if ((!memoryBytes || memoryBytes <= 0) && usage < 0) continue
      var proc = processByPid(pid)
      rows.push({
        pid: pid,
        name: proc ? processDisplayName(proc) : ("PID " + pid),
        usage: usage,
        memoryBytes: Math.max(0, Number(memoryBytes) || 0)
      })
    }
    rows.sort(function(left, right) {
      var memoryDelta = (Number(right.memoryBytes) || 0) - (Number(left.memoryBytes) || 0)
      if (memoryDelta !== 0) return memoryDelta
      return (Number(right.usage) || 0) - (Number(left.usage) || 0)
    })
    return rows.slice(0, 12)
  }

  function gpuProcessUsageText(usage) {
    var value = Number(usage)
    if (!isFinite(value) || value < 0) return "—"
    return Math.round(value) + "%"
  }

  function gpuProcessMemoryText(bytes) {
    var value = Number(bytes)
    if (!isFinite(value) || value <= 0) return "—"
    return Model.formatBytes(value)
  }

  function gpuProcessSupportMessage() {
    if (!availableGpus.length) return "No GPU detected"
    if (gpuProcessRows().length) return ""
    var selected = availableGpus[selectedGpuIndex]
    if (!selected) return "GPU process metrics unavailable"
    if (String(selected.vendor) === "NVIDIA") return "No GPU compute clients reported by nvidia-smi"
    if (String(selected.vendor) === "Intel") return "Per-process GPU usage appears when desktop apps use DRM fdinfo"
    if (String(selected.vendor) === "AMD") return "GPU usage appears when apps use the DRM engine counters"
    return "Per-process GPU metrics unavailable for this GPU"
  }

  function instantProcessCpuPercent(pid, utime, stime, deltaSystem, coreCount) {
    var result = ProcessLogic.instantProcessCpuPercent(
      pid, utime, stime, deltaSystem, coreCount, previousProcessCpu)
    previousProcessCpu = result.previousProcessCpu
    return result.cpu
  }

  function refreshProcesses() {
    if (!opened) return
    runBoundedShell(processProc, "processProc", processProcTimeoutSec, capProcessList,
      ProcessLogic.buildProcessRefreshScript())
    refreshProcessPss(false)
  }

  function refreshProcessPss(force) {
    if (!opened || processMemoryMode !== "pss") return
    if (!force && Date.now() - lastProcessPssAt < processPssRefreshMs) return
    if (runBoundedShell(processPssProc, "processPssProc", processPssTimeoutSec, capProcfs,
      ProcessLogic.buildProcessPssScript()))
      lastProcessPssAt = Date.now()
  }

  function parseProcessPss(raw) {
    var next = ({})
    var lines = String(raw || "").split("\n")
    for (var index = 0; index < lines.length; index++) {
      var tab = lines[index].indexOf("\t")
      if (tab <= 0) continue
      var kb = Number(lines[index].slice(tab + 1)) || 0
      if (kb > 0) next[lines[index].slice(0, tab)] = kb
    }
    processPssByPid = next
    // Rows are plain objects, so copy them for the view to see new values.
    var updated = []
    for (var procIndex = 0; procIndex < processes.length; procIndex++) {
      var proc = processes[procIndex]
      var pss = next[String(proc.pid)] || 0
      updated.push(Object.assign({}, proc, {
        pssKB: pss,
        memoryKB: pss > 0 ? pss : proc.rssKB,
        memoryCalculation: pss > 0 ? "pss" : "rss"
      }))
    }
    processes.splice(0, processes.length)
    for (var pushIndex = 0; pushIndex < updated.length; pushIndex++)
      processes.push(updated[pushIndex])
    processMetricsEpoch += 1
    rebuildProcessesFromRefresh()
  }

  function refreshGpuDiscovery(force) {
    if (!force && availableGpus.length) return
    runBounded(gpuDiscoveryProc, "gpuDiscoveryProc", 3, capPci, ["/usr/bin/lspci", "-Dnn"])
  }

  function metricOrUnknown(value) {
    if (value === undefined || value === null || value === "") return -1
    var number = Number(value)
    return isFinite(number) ? number : -1
  }

  function normalizeBdf(bdf) {
    return GpuLogic.normalizeBdf(bdf)
  }

  function isFixedPciBdf(bdf) {
    return /^[0-9a-f]{4}:[0-9a-f]{2}:[0-9a-f]{2}\.[0-9a-f]$/.test(String(bdf || ""))
  }

  function gpuBdfList() {
    var bdfs = []
    for (var index = 0; index < availableGpus.length; index++) {
      var bdf = normalizeBdf(availableGpus[index].bdf)
      if (bdf) bdfs.push(bdf)
    }
    return bdfs
  }

  function compactMemoryPair(usedKB, totalKB) {
    var used = Math.max(0, Number(usedKB) || 0) * 1024
    var total = Math.max(0, Number(totalKB) || 0) * 1024
    if (total >= 1073741824) {
      var usedGiB = used / 1073741824
      var totalGiB = total / 1073741824
      var usedText = usedGiB < 0.05 ? "0" : usedGiB.toFixed(usedGiB >= 10 ? 0 : 1)
      return usedText + "/" + totalGiB.toFixed(totalGiB >= 10 ? 0 : 1) + " GiB"
    }
    return Model.formatBytes(used) + "/" + Model.formatBytes(total)
  }

  function memoryDetail() {
    var value = compactMemoryPair(usedMemoryKB, totalMemoryKB)
    if (totalSwapKB > 0) value += " · SWP: " + compactMemoryPair(usedSwapKB, totalSwapKB)
    return value
  }

  function barIcon(metric) {
    if (metric === "cpu") return ""
    if (metric === "memory") return ""
    if (metric === "network") return "󰛳"
    if (metric === "disk") return "󰋊"
    if (metric === "gpu") return "󰢮"
    if (metric === "storage") return "󰆼"
    return ""
  }

  function syncBarMetricSnapshot() {
    var storage = primaryStorage()
    barMetricSnapshot = {
      cpuUsage: cpuUsage,
      memoryUsage: memoryUsage,
      networkRxRate: networkRxRate,
      networkTxRate: networkTxRate,
      diskReadRate: diskReadRate,
      gpuUsage: gpuUsage,
      storagePercent: storage ? Model.mountPercent(storage) : -1
    }
    barMetricDisplayText = barMetricValueFromSnapshot(barMetric)
  }

  function touchBarMetricSnapshot(source) {
    if (!barShows(source) && source !== barMetric) return
    barSyncPending = false
    syncBarMetricSnapshot()
  }

  function barMetricValueFromSnapshot(metric) {
    var snap = barMetricSnapshot
    if (!snap) return "…"
    if (metric === "cpu") return Model.formatBarPercent(snap.cpuUsage)
    if (metric === "memory") return Model.formatBarPercent(snap.memoryUsage)
    if (metric === "network")
      return "↓" + Model.formatBarRate(snap.networkRxRate) + " ↑" + Model.formatBarRate(snap.networkTxRate)
    if (metric === "disk")
      return "R" + Model.formatBarRate(snap.diskReadRate) + " W" + Model.formatBarRate(snap.diskWriteRate)
    if (metric === "gpu") return Model.formatBarPercent(snap.gpuUsage)
    if (metric === "storage") return Model.formatBarPercent(snap.storagePercent)
    return "…"
  }

  function barMetricTooltip(metric, epoch) {
    if (epoch === undefined) epoch = tooltipEpoch
    void epoch
    if (metric === "cpu") {
      var sorted = cpuCores.slice()
      sorted.sort(function(left, right) { return Number(left.id) - Number(right.id) })
      if (!sorted.length)
        return "CPU"
      var maxCoreNum = Number(sorted[sorted.length - 1].id) + 1
      var labelWidth = ("C" + maxCoreNum).length
      var coreGap = 3
      var usageWidth = 4
      var cpuLines = []
      for (var coreIndex = 0; coreIndex < sorted.length; coreIndex++) {
        var core = sorted[coreIndex]
        cpuLines.push(processTreePadRight("C" + (Number(core.id) + 1), labelWidth)
          + processTreePadRight("", coreGap)
          + processTreePadLeft(Math.round(Number(core.usage) || 0) + "%", usageWidth))
      }
      return "CPU\n" + cpuLines.join("\n")
    }
    if (metric === "memory") {
      var memoryLines = [
        "Used · " + compactMemoryPair(usedMemoryKB, totalMemoryKB) + " (" + Math.round(memoryUsage) + "%)"
      ]
      if (totalSwapKB > 0) memoryLines.push("SWP · " + compactMemoryPair(usedSwapKB, totalSwapKB))
      return "Memory\n" + memoryLines.join("\n")
    }
    if (metric === "network") {
      var networkLines = ["↓ " + Model.formatRate(networkRxRate) + " · ↑ " + Model.formatRate(networkTxRate)]
      var ifaceLabel = networkUsedInterfaceLabel()
      var iface = networkUsedInterface()
      var address = networkInterfaceAddress(iface, true)
      if (ifaceLabel || address) networkLines.push([ifaceLabel, address].filter(function(part) { return !!part }).join(" · "))
      var topNetwork = networkTopProcessLabel()
      if (topNetwork) networkLines.push(topNetwork)
      return "Network\n" + networkLines.join("\n")
    }
    if (metric === "disk") {
      return "Disk I/O\nR " + Model.formatRate(diskReadRate) + " · W " + Model.formatRate(diskWriteRate)
        + "\n" + diskDeviceLabel()
    }
    if (metric === "gpu") {
      var gpuLines = []
      if (gpuUsage >= 0) {
        var usageLine = Math.round(gpuUsage) + "%"
        if (gpuTemperature >= 0) usageLine += " · " + Math.round(gpuTemperature) + "°C"
        gpuLines.push(usageLine)
      }
      if (gpuVramTotalBytes > 0)
        gpuLines.push("VRAM · " + Model.formatBytes(gpuVramUsedBytes) + " / " + Model.formatBytes(gpuVramTotalBytes))
      else if (gpuUsesSharedMemory && gpuSharedMemoryBytes >= 0)
        gpuLines.push("Shared · " + Model.formatBytes(gpuSharedMemoryBytes) + " / " + Model.formatMemory(totalMemoryKB))
      return (gpuName || "GPU") + (gpuLines.length ? "\n" + gpuLines.join("\n") : "")
    }
    if (metric === "storage") {
      var storage = primaryStorage()
      if (!storage) return "Storage\nUnavailable"
      return "Storage\n" + Model.mountPercent(storage) + "% · " + Model.formatBytes(storage.usedBytes) + " / " + Model.formatBytes(storage.sizeBytes)
        + "\n" + storage.mount
    }
    return "Vitals"
  }

  // Tile actions are shown as hover buttons, so the tile itself needs no
  // tooltip listing clicks.
  function moduleTileTooltip(moduleName) {
    return ""
  }

  function setBarMetric(metric) {
    if (!metric || moduleOrder.indexOf(metric) < 0) return
    var pinned = []
    for (var i = 0; i < barMetrics.length; i++) pinned.push(String(barMetrics[i]))
    var index = pinned.indexOf(metric)
    if (index >= 0) {
      if (pinned.length === 1) return
      pinned.splice(index, 1)
    } else {
      pinned.push(metric)
    }
    var ordered = normalizeBarMetrics(pinned)
    persistSettings({ barMetrics: ordered, barMetric: ordered[0] })
    if (index < 0) {
      if (metric === "network") refreshNetwork()
      else if (metric === "disk") refreshDisk()
      else if (metric === "storage") refreshMounts()
      else if (metric === "gpu") refreshGpuDiscovery()
    }
    if (barMetricSnapshot) barMetricDisplayText = barMetricValueFromSnapshot(ordered[0])
  }

  function setPollInterval(value) {
    var interval = Math.max(500, Math.min(15000, Math.round(Number(value) / 500) * 500))
    if (!isFinite(interval) || pollInterval === interval) return
    persistSettings({ pollIntervalMs: interval })
  }

  readonly property var pollIntervalChoices: [500, 1000, 2000, 3000, 5000, 10000, 15000]

  function pollIntervalShortLabel(ms) {
    var seconds = Number(ms) / 1000
    return (seconds < 1 ? seconds.toFixed(1) : String(Math.round(seconds * 10) / 10)) + " s"
  }

  // "Intel(R) Core(TM) i9-14900K CPU @ 3.20GHz" -> "Intel Core i9-14900K".
  function cpuModelShort() {
    return String(cpuModel || "")
      .replace(/\((R|TM|tm|r)\)/g, "")
      .replace(/\s+CPU\b/g, "")
      .replace(/\s*@\s*[0-9.]+\s*GHz/i, "")
      .replace(/\s+\d+-Core Processor$/i, "")
      .replace(/\s+/g, " ")
      .trim()
  }

  function toggleModule(moduleName) {
    expandedModule = expandedModule === moduleName ? "" : moduleName
    if (expandedModule === "cpu") {
      refreshCpuTemperature(true)
      if (!cpuTopologyLoaded) refreshCpuTopology()
    }
    if (expandedModule === "network") refreshNetworkProcesses()
  }

  function cpuCoreTemperature(coreId) {
    var id = String(Number(coreId))
    var direct = cpuCoreTemperatures[id]
    if (direct !== undefined && direct !== null && direct >= 0) return Number(direct)

    var physicalId = cpuCorePhysicalIds[id]
    if (physicalId !== undefined && physicalId !== null) {
      var physical = cpuCoreTemperatures[String(Number(physicalId))]
      if (physical !== undefined && physical !== null && physical >= 0) return Number(physical)
    }
    return -1
  }

  function networkProcessRateLabel(proc) {
    if (!proc) return ""
    var parts = []
    if (proc.rxRate > 0) parts.push("↓ " + Model.formatRate(proc.rxRate))
    if (proc.txRate > 0) parts.push("↑ " + Model.formatRate(proc.txRate))
    return parts.join(" · ")
  }

  function networkTopProcess() {
    for (var index = 0; index < networkProcesses.length; index++) {
      var proc = networkProcesses[index]
      if ((proc.rxRate || 0) + (proc.txRate || 0) > 0) return proc
    }
    return null
  }

  function networkTopProcessLabel() {
    var top = networkTopProcess()
    if (!top) return ""
    var name = processDisplayName(processByPid(top.pid)) || top.name
    var rates = networkProcessRateLabel(top)
    return rates ? name + " · " + rates : name
  }

  function networkTileDetail() {
    var parts = []
    var label = networkUsedInterfaceLabel()
    if (label) parts.push(label)
    var iface = networkUsedInterface()
    var address = networkInterfaceAddress(iface, true) || localIpAddress
    if (address) parts.push(address)
    if (!parts.length) return "Local IP unavailable"
    return parts.join(" · ")
  }

  function cpuCoreTemperatureLabel(coreId) {
    var temp = cpuCoreTemperature(coreId)
    return temp >= 0 ? " · " + Math.round(temp) + "°" : ""
  }

  function expandedTitle() {
    if (expandedModule === "memory") return "MEM STATS"
    if (expandedModule === "network") return "NETWORK DETAILS"
    if (expandedModule === "disk") return "DISK I/O BY DEVICE"
    if (expandedModule === "gpu") return "GRAPHICS DETAILS"
    if (expandedModule === "storage") return "STORAGE VOLUMES"
    return ""
  }

  function expandedRows() {
    var rows = []
    if (expandedModule === "memory") {
      rows.push({ label: "Used", value: Model.formatMemory(usedMemoryKB) + " / " + Model.formatMemory(totalMemoryKB) })
      rows.push({ label: "Available", value: Model.formatMemory(memoryStats.MemAvailable || 0) })
      rows.push({ label: "Cache", value: Model.formatMemory((memoryStats.Cached || 0) + (memoryStats.SReclaimable || 0)) })
      if (totalSwapKB > 0)
        rows.push({ label: "SWP:", value: Model.formatMemory(usedSwapKB) + " / " + Model.formatMemory(totalSwapKB) })
    } else if (expandedModule === "network") {
      if (primaryNetworkInterface)
        rows.push({ label: "Primary interface", value: primaryNetworkInterface })
      else if (networkActiveInterface)
        rows.push({ label: "Most active", value: networkActiveInterface })
      for (var networkIndex = 0; networkIndex < networkInterfaceStats.length; networkIndex++) {
        var iface = networkInterfaceStats[networkIndex]
        var label = iface.name
        if (iface.name === primaryNetworkInterface) label += " · primary"
        else if (iface.name === networkActiveInterface) label += " · active"
        var value = "↓ " + Model.formatRate(iface.rxRate) + " · ↑ " + Model.formatRate(iface.txRate)
        if (iface.address) value += " · " + iface.address
        rows.push({
          label: label,
          value: value,
          action: "networkPrimary",
          actionData: iface.name,
          highlighted: iface.name === primaryNetworkInterface || iface.name === networkActiveInterface
        })
      }
      if (!networkInterfaceStats.length) {
        for (var fallbackIndex = 0; fallbackIndex < networkInterfaces.length; fallbackIndex++) {
          var network = networkInterfaces[fallbackIndex]
          rows.push({ label: network.name, value: formatNetworkAddresses(network) })
        }
      }
      if (networkProcesses.length) {
        var shown = 0
        for (var procIndex = 0; procIndex < networkProcesses.length && shown < 4; procIndex++) {
          var netProc = networkProcesses[procIndex]
          if ((netProc.rxRate || 0) + (netProc.txRate || 0) <= 0) continue
          var procName = processDisplayName(processByPid(netProc.pid)) || netProc.name
          rows.push({ label: procName, value: networkProcessRateLabel(netProc) })
          shown++
        }
        if (!shown) rows.push({ label: "Network usage", value: "No active traffic" })
      } else {
        rows.push({ label: "Network usage", value: "No active traffic" })
      }
    } else if (expandedModule === "disk") {
      for (var diskIndex = 0; diskIndex < diskIoDetails.length; diskIndex++) {
        var disk = diskIoDetails[diskIndex]
        rows.push({ label: disk.name, value: "R " + Model.formatRate(disk.readRate) + " · W " + Model.formatRate(disk.writeRate) })
      }
    } else if (expandedModule === "gpu") {
      var selectedGpu = availableGpus[selectedGpuIndex]
      var gpuMetric = selectedGpu ? gpuMetricsByBdf[normalizeBdf(selectedGpu.bdf)] || ({}) : ({})
      rows.push({ label: selectedGpu ? selectedGpu.displayName : "GPU", value: root.gpuDisplayValue() })
      if (gpuMetric.temperature >= 0) rows.push({ label: "Temperature", value: Math.round(gpuMetric.temperature) + "°C" })
      if (gpuMetric.vramTotalBytes > 0)
        rows.push({ label: "VRAM", value: Model.formatBytes(gpuMetric.vramUsedBytes) + " / " + Model.formatBytes(gpuMetric.vramTotalBytes) })
      else if (gpuMetric.sharedMemoryBytes >= 0)
        rows.push({ label: "Shared memory", value: Model.formatBytes(gpuMetric.sharedMemoryBytes) })
    } else if (expandedModule === "storage") {
      var shownStorage = primaryStorage()
      for (var mountIndex = 0; mountIndex < mounts.length; mountIndex++) {
        var mount = mounts[mountIndex]
        var isShown = shownStorage !== null && mount.mount === shownStorage.mount
        rows.push({
          label: (mount.mount === "/" ? "Root (/)" : mount.mount) + (isShown ? " · shown" : ""),
          value: Model.formatBytes(mount.usedBytes) + " / " + Model.formatBytes(mount.sizeBytes) + " · " + Model.mountPercent(mount) + "%",
          action: "storageMount",
          actionData: mount.mount,
          highlighted: isShown
        })
      }
    }
    return rows
  }

  function selectedGpuStats() {
    return selectedGpuBdf ? gpuMetricsByBdf[selectedGpuBdf] : null
  }

  function updateSelectedGpuMetrics() {
    if (!availableGpus.length) {
      gpuName = ""
      gpuUsage = -1
      gpuTemperature = -1
      gpuVramUsedBytes = -1
      gpuVramTotalBytes = -1
      gpuSharedMemoryBytes = -1
      gpuUsesSharedMemory = false
      touchBarMetricSnapshot("gpu")
      return
    }
    if (selectedGpuIndex < 0 || selectedGpuIndex >= availableGpus.length) selectedGpuIndex = 0
    var selected = availableGpus[selectedGpuIndex]
    selectedGpuBdf = normalizeBdf(selected.bdf || "")
    gpuName = String(selected.displayName || selected.name || "GPU")
    var stat = selectedGpuStats()
    gpuUsage = stat ? metricOrUnknown(stat.usage) : -1
    gpuTemperature = stat ? metricOrUnknown(stat.temperature) : -1
    gpuVramUsedBytes = stat ? metricOrUnknown(stat.vramUsedBytes) : -1
    gpuVramTotalBytes = stat ? metricOrUnknown(stat.vramTotalBytes) : -1
    gpuSharedMemoryBytes = stat ? metricOrUnknown(stat.sharedMemoryBytes) : -1
    gpuUsesSharedMemory = gpuVramTotalBytes <= 0 && String(selected.vendor || "").toLowerCase().indexOf("intel") !== -1
    sampleGpuHistory()
    notifyTooltipRefresh()
    touchBarMetricSnapshot("gpu")
  }

  function parseProcesses(raw) {
    var rows = String(raw || "").trim().split("\n")
    var systemCpuTimes = 0
    var coreCount = Math.max(1, cpuCores.length || 1)
    var startIndex = 0
    if (rows.length && rows[0].indexOf("__CPU__\t") === 0) {
      var meta = rows[0].split("\t")
      systemCpuTimes = Number(meta[1]) || 0
      coreCount = Math.max(1, Number(meta[2]) || coreCount)
      if (processCoreCount !== coreCount) processCoreCount = coreCount
      startIndex = 1
    }
    var deltaSystem = 0
    if (previousProcessSystemCpuTimes > 0 && systemCpuTimes > previousProcessSystemCpuTimes)
      deltaSystem = systemCpuTimes - previousProcessSystemCpuTimes

    var nextProcesses = []
    var seen = ({})
    for (var index = startIndex; index < rows.length; index++) {
      var fields = rows[index].split("\t")
      if (fields.length < 10) continue
      var pid = Number(fields[0]) || 0
      if (!pid) continue
      var key = String(pid)
      seen[key] = true
      var cpu = instantProcessCpuPercent(pid, fields[3], fields[4], deltaSystem, coreCount)
      var starttime = String(fields[5] || "").trim()
      if (!/^[0-9]+$/.test(starttime)) continue
      var rss = Number(fields[6]) || 0
      var sharedKB = Math.min(rss, Number(fields[7]) || 0)
      var pss = processPssByPid[key] || 0
      var rawCommand = fields[8]
      var rawArgs = fields[9]
      var proc = processRecordsByPid[key]
      // Most rows are unchanged between refreshes: reuse their cleaned
      // strings and display name instead of rebuilding them.
      var sameText = proc && proc.rawCommand === rawCommand && proc.rawArgs === rawArgs
      var username = sameText ? proc.username : clipPlain(String(fields[2] || "").trim(), 64)
      var command = sameText ? proc.command : clipPlain(String(rawCommand || "").trim(), 128)
      var fullCommand = sameText ? proc.fullCommand : clipPlain(String(rawArgs || "").trim(), 512)
      var displayName = sameText ? proc.displayName : computeProcessDisplayName(command, fullCommand)
      var sortName = sameText ? proc.sortName : displayName.toLowerCase()
      if (!proc) {
        proc = {
          pid: pid,
          ppid: Number(fields[1]) || 0,
          username: username,
          cpu: cpu,
          starttime: starttime,
          rssKB: rss,
          sharedKB: sharedKB,
          pssKB: pss,
          memoryKB: pss > 0 ? pss : rss,
          memoryCalculation: pss > 0 ? "pss" : "rss",
          command: command,
          fullCommand: fullCommand,
          displayName: displayName,
          sortName: sortName,
          rawCommand: rawCommand,
          rawArgs: rawArgs
        }
        processRecordsByPid[key] = proc
      } else {
        proc.ppid = Number(fields[1]) || 0
        proc.username = username
        proc.cpu = cpu
        proc.starttime = starttime
        proc.rssKB = rss
        proc.sharedKB = sharedKB
        proc.pssKB = pss
        proc.memoryKB = pss > 0 ? pss : rss
        proc.memoryCalculation = pss > 0 ? "pss" : "rss"
        proc.command = command
        proc.fullCommand = fullCommand
        proc.displayName = displayName
        proc.sortName = sortName
        proc.rawCommand = rawCommand
        proc.rawArgs = rawArgs
      }
      nextProcesses.push({
        pid: proc.pid,
        ppid: proc.ppid,
        username: proc.username,
        cpu: cpu,
        starttime: proc.starttime,
        rssKB: proc.rssKB,
        sharedKB: proc.sharedKB,
        pssKB: proc.pssKB,
        memoryKB: proc.memoryKB,
        memoryCalculation: proc.memoryCalculation,
        command: proc.command,
        fullCommand: proc.fullCommand,
        displayName: proc.displayName,
        sortName: proc.sortName
      })
    }
    for (var staleKey in processRecordsByPid) {
      if (!seen[staleKey]) delete processRecordsByPid[staleKey]
    }
    for (var staleCpuKey in previousProcessCpu) {
      if (!seen[staleCpuKey]) delete previousProcessCpu[staleCpuKey]
    }
    if (systemCpuTimes > 0) previousProcessSystemCpuTimes = systemCpuTimes
    processes.splice(0, processes.length)
    for (var pushIndex = 0; pushIndex < nextProcesses.length; pushIndex++)
      processes.push(nextProcesses[pushIndex])
    processMetricsEpoch += 1
    rebuildProcessesFromRefresh()
  }

  function parseMemory(raw) {
    var values = ({})
    var lines = String(raw || "").split("\n")
    for (var index = 0; index < lines.length; index++) {
      var parts = lines[index].match(/^([^:]+):\s+(\d+)/)
      if (parts) values[parts[1]] = Number(parts[2]) || 0
    }
    totalMemoryKB = values.MemTotal || 0
    usedMemoryKB = Math.max(0, totalMemoryKB - (values.MemAvailable || 0))
    totalSwapKB = values.SwapTotal || 0
    usedSwapKB = Math.max(0, totalSwapKB - (values.SwapFree || 0))
    memoryUsage = totalMemoryKB > 0 ? usedMemoryKB * 100 / totalMemoryKB : 0
    memoryStats = values
    memoryHistory = trackMetricHistory() ? Model.append(memoryHistory, memoryUsage, historySize) : memoryHistory
    notifyTooltipRefresh()
    touchBarMetricSnapshot("memory")
  }

  function parseCpu(raw) {
    var content = String(raw || "")
    var match = content.match(/^cpu\s+(.+)$/m)
    if (!match) return
    var values = match[1].trim().split(/\s+/).map(Number)
    var total = 0
    for (var index = 0; index < values.length; index++) total += values[index] || 0
    var idle = (values[3] || 0) + (values[4] || 0)
    if (previousCpu && total > previousCpu.total) {
      cpuUsage = Math.max(0, Math.min(100, 100 * (1 - (idle - previousCpu.idle) / (total - previousCpu.total))))
      if (trackMetricHistory()) cpuHistory = Model.append(cpuHistory, cpuUsage, historySize)
    }
    previousCpu = { total: total, idle: idle }

    if (!cpuIncludeCores) {
      notifyTooltipRefresh()
      touchBarMetricSnapshot("cpu")
      return
    }

    var lines = content.split("\n")
    var nextCores = []
    var nextPrevious = ({})
    var nextHistories = Object.assign({}, cpuCoreHistories)
    for (var lineIndex = 0; lineIndex < lines.length; lineIndex++) {
      var coreMatch = lines[lineIndex].match(/^cpu(\d+)\s+(.+)$/)
      if (!coreMatch) continue
      var coreValues = coreMatch[2].trim().split(/\s+/).map(Number)
      var coreTotal = 0
      for (var valueIndex = 0; valueIndex < coreValues.length; valueIndex++) coreTotal += coreValues[valueIndex] || 0
      var coreIdle = (coreValues[3] || 0) + (coreValues[4] || 0)
      var coreId = coreMatch[1]
      var previousCore = previousCpuCores[coreId]
      var coreUsage = 0
      if (previousCore && coreTotal > previousCore.total)
        coreUsage = Math.max(0, Math.min(100, 100 * (1 - (coreIdle - previousCore.idle) / (coreTotal - previousCore.total))))
      nextCores.push({ id: Number(coreId), usage: coreUsage })
      nextPrevious[coreId] = { total: coreTotal, idle: coreIdle }
      nextHistories[coreId] = trackMetricHistory()
        ? Model.append(nextHistories[coreId] || [], coreUsage, historySize)
        : (nextHistories[coreId] || [])
    }
    cpuCores = nextCores
    cpuCoreHistories = nextHistories
    previousCpuCores = nextPrevious
    notifyTooltipRefresh()
    touchBarMetricSnapshot("cpu")
  }

  function parseUptime(raw) {
    var seconds = Number(String(raw || "").trim().split(/\s+/)[0]) || 0
    var days = Math.floor(seconds / 86400)
    var hours = Math.floor((seconds % 86400) / 3600)
    var minutes = Math.floor((seconds % 3600) / 60)
    uptime = "up" + (days ? " " + days + "d" : "") + (hours ? " " + hours + "h" : "") + " " + minutes + "m"
  }

  function parseCpuInfo(raw) {
    try {
      var entries = JSON.parse(String(raw || "")).lscpu || []
      for (var index = 0; index < entries.length; index++) {
        if (String(entries[index].field || "").replace(/:$/, "") === "Model name") {
          cpuModel = String(entries[index].data || cpuModel || "System")
          cpuInfoLoaded = true
          return
        }
      }
    } catch (error) { warnParseFailure("lscpu JSON", error) }
    cpuInfoLoaded = true
  }

  function formatFanRpm(rpm) {
    var value = Math.round(Number(rpm))
    if (!isFinite(value) || value <= 0) return ""
    return value + " RPM"
  }

  function cpuTileBadge() {
    return formatFanRpm(cpuFanRpm)
  }

  function gpuTileBadge() {
    var stat = selectedGpuStats()
    return stat ? formatFanRpm(stat.fanRpm) : ""
  }

  function chipFanRpm(chip) {
    if (!chip || typeof chip !== "object") return -1
    var best = -1
    for (var label in chip) {
      var entry = chip[label]
      if (!entry || typeof entry !== "object") continue
      for (var key in entry) {
        if (key.indexOf("fan") === -1 || key.indexOf("_input") === -1) continue
        var rpm = metricOrUnknown(entry[key])
        if (rpm > 0) best = Math.max(best, rpm)
      }
    }
    return best
  }

  function sensorChipHaystack(chipName, chip) {
    var haystack = String(chipName || "").toLowerCase()
    for (var label in chip) haystack += " " + String(label || "").toLowerCase()
    return haystack
  }

  function sensorChipIsGpu(chipName, haystack) {
    var chipLower = String(chipName || "").toLowerCase()
    return chipLower.indexOf("amdgpu") !== -1
      || chipLower.indexOf("nvidia") !== -1
      || chipLower.indexOf("nouveau") !== -1
      || chipLower.indexOf("radeon") !== -1
      || chipLower.indexOf("i915") !== -1
      || chipLower.indexOf("xe") !== -1
      || haystack.indexOf("gpu") !== -1
      || haystack.indexOf("graphics") !== -1
  }

  function sensorChipIsCpu(chipName, haystack) {
    var chipLower = String(chipName || "").toLowerCase()
    if (sensorChipIsGpu(chipName, haystack)) return false
    if (chipLower.indexOf("k10temp") !== -1 || chipLower.indexOf("zenpower") !== -1) return false
    return haystack.indexOf("cpu") !== -1
      || chipLower.indexOf("asus") !== -1
      || chipLower.indexOf("nct") !== -1
      || chipLower.indexOf("it87") !== -1
      || chipLower.indexOf("dell") !== -1
      || chipLower.indexOf("thinkpad") !== -1
      || chipLower.indexOf("acpi_fan") !== -1
  }

  function sensorChipToBdf(chipName) {
    var text = String(chipName || "")
    var pciMatch = text.match(/([0-9a-f]{1,2}):([0-9a-f]{2})\.([0-9a-f])/i)
    if (pciMatch) return normalizeBdf(pciMatch[0])
    var compact = text.match(/-pci-([0-9a-f]{4})$/i)
    if (!compact) return ""
    var hex = compact[1].toLowerCase()
    function hex2(value) {
      var part = Number(value).toString(16)
      return part.length < 2 ? "0" + part : part
    }
    var bus = parseInt(hex.substring(0, 2), 16)
    var dev = parseInt(hex.substring(2, 3), 16)
    var fn = parseInt(hex.substring(3, 4), 16)
    if (!isFinite(bus) || !isFinite(dev) || !isFinite(fn)) return ""
    return "0000:" + hex2(bus) + ":" + hex2(dev) + "." + fn
  }

  function mapSensorFanToGpu(fanChipName, fanRpm) {
    var bdf = sensorChipToBdf(fanChipName)
    if (bdf) {
      updateGpuMetric(bdf, { fanRpm: fanRpm })
      return
    }
    var chipLower = String(fanChipName || "").toLowerCase()
    for (var index = 0; index < availableGpus.length; index++) {
      var gpu = availableGpus[index]
      var vendor = String(gpu.vendor || "").toLowerCase()
      if (vendor === "intel") continue
      if (chipLower.indexOf(vendor) !== -1 || (vendor === "amd" && chipLower.indexOf("amdgpu") !== -1)
        || (vendor === "nvidia" && chipLower.indexOf("nvidia") !== -1)) {
        updateGpuMetric(gpu.bdf, { fanRpm: fanRpm })
        return
      }
    }
  }

  function parseGpuHwmonBatch(raw) {
    var lines = String(raw || "").trim().split("\n")
    for (var index = 0; index < lines.length; index++) {
      var parts = lines[index].trim().split(/\s+/)
      if (parts.length < 3) continue
      var bdf = normalizeBdf(parts[0])
      if (!bdf) continue
      var kind = parts[1]
      var value = metricOrUnknown(parts[2])
      if (value <= 0) continue
      if (kind === "fan") updateGpuMetric(bdf, { fanRpm: value })
    }
  }

  function chipSensorTemperature(entry) {
    if (!entry || typeof entry !== "object") return -1
    for (var key in entry) {
      if (key.indexOf("temp") === -1 || key.indexOf("_input") === -1) continue
      var reading = metricOrUnknown(entry[key])
      if (reading >= 0) return reading
    }
    return -1
  }

  function parseCpuTemperature(raw) {
    try {
      var sensors = JSON.parse(String(raw || ""))
      var packageTemperature = -1
      var coreTemperatures = ({})
      for (var chipName in sensors) {
        var chipLower = chipName.toLowerCase()
        if (chipLower.indexOf("coretemp") === -1
          && chipLower.indexOf("k10temp") === -1
          && chipLower.indexOf("zenpower") === -1) continue
        var chip = sensors[chipName]
        for (var label in chip) {
          var entry = chip[label]
          var temp = chipSensorTemperature(entry)
          if (temp < 0) continue
          var labelLower = String(label || "").toLowerCase()
          if (labelLower.indexOf("package") !== -1 || labelLower === "tctl") {
            packageTemperature = temp
            continue
          }
          var core = label.match(/^Core\s+(\d+)$/i)
          if (core) coreTemperatures[String(Number(core[1]))] = temp
        }
      }
      if (packageTemperature >= 0) cpuTemperature = packageTemperature
      cpuCoreTemperatures = coreTemperatures

      var nextCpuFan = -1
      for (var fanChipName in sensors) {
        var fanChip = sensors[fanChipName]
        var fanRpm = chipFanRpm(fanChip)
        if (fanRpm <= 0) continue
        var haystack = sensorChipHaystack(fanChipName, fanChip)
        if (sensorChipIsGpu(fanChipName, haystack)) {
          mapSensorFanToGpu(fanChipName, fanRpm)
          continue
        }
        if (sensorChipIsCpu(fanChipName, haystack)) nextCpuFan = Math.max(nextCpuFan, fanRpm)
      }
      cpuFanRpm = nextCpuFan
      notifyTooltipRefresh()
    } catch (error) { /* lm-sensors is optional */ }
  }

  function parseCpuTopology(raw) {
    var next = ({})
    var lines = String(raw || "").trim().split("\n")
    for (var index = 0; index < lines.length; index++) {
      var parts = lines[index].trim().split(/\s+/)
      if (parts.length < 2) continue
      next[parts[0]] = Number(parts[1])
    }
    cpuCorePhysicalIds = next
    cpuTopologyLoaded = Object.keys(next).length > 0
  }

  function parseNetworkProcesses(raw) {
    var lines = String(raw || "").split("\n")
    var now = Date.now()
    var pending = null
    var txTotals = ({})
    var rxTotals = ({})
    var names = ({})
    for (var index = 0; index < lines.length; index++) {
      var line = lines[index]
      var userMatch = line.match(/users:\(\(\"([^\"]+)\",pid=(\d+)/)
      if (userMatch) {
        pending = { pid: userMatch[2], name: userMatch[1] }
        names[pending.pid] = pending.name
      }
      if (line.indexOf("bytes_") < 0) continue
      var ackedMatch = line.match(/bytes_acked:(\d+)/)
      var sentMatch = line.match(/bytes_sent:(\d+)/)
      var receivedMatch = line.match(/bytes_received:(\d+)/)
      if (!ackedMatch && !sentMatch && !receivedMatch) continue
      var pid = pending ? pending.pid : null
      if (!pid) continue
      var txBytes = ackedMatch ? Number(ackedMatch[1]) : (sentMatch ? Number(sentMatch[1]) : 0)
      var rxBytes = receivedMatch ? Number(receivedMatch[1]) : 0
      txTotals[pid] = (txTotals[pid] || 0) + txBytes
      rxTotals[pid] = (rxTotals[pid] || 0) + rxBytes
      pending = null
    }

    var next = []
    var nextPrevious = ({})
    for (var pidKey in names) {
      var tx = txTotals[pidKey] || 0
      var rx = rxTotals[pidKey] || 0
      var previous = previousNetworkByPid[pidKey]
      var rxRate = 0
      var txRate = 0
      if (previous) {
        var seconds = Math.max(0.5, (now - previous.at) / 1000)
        rxRate = Math.max(0, (rx - previous.rx) / seconds)
        txRate = Math.max(0, (tx - previous.tx) / seconds)
      }
      nextPrevious[pidKey] = { rx: rx, tx: tx, at: now }
      if (!previous && rx + tx <= 0) continue
      next.push({ pid: pidKey, name: names[pidKey], rxRate: rxRate, txRate: txRate })
    }
    previousNetworkByPid = nextPrevious
    next.sort(function(left, right) {
      return (right.rxRate + right.txRate) - (left.rxRate + left.txRate)
    })
    networkProcesses = next
    notifyTooltipRefresh()
  }

  function parseNetwork(raw) {
    var lines = String(raw || "").split("\n")
    var now = Date.now()
    var nextStats = []
    var totalRx = 0
    var totalTx = 0
    var activeName = ""
    var activeTotal = -1
    var nextPrevious = ({})
    for (var index = 2; index < lines.length; index++) {
      var line = lines[index].trim()
      if (!line) continue
      var colon = line.indexOf(":")
      if (colon < 0) continue
      var name = line.slice(0, colon).trim()
      if (name === "lo") continue
      var parts = line.slice(colon + 1).trim().split(/\s+/)
      if (parts.length < 9) continue
      var rxBytes = Number(parts[0]) || 0
      var txBytes = Number(parts[8]) || 0
      totalRx += rxBytes
      totalTx += txBytes
      var previous = previousNetworkByInterface[name]
      var rxRate = 0
      var txRate = 0
      if (previous) {
        var seconds = Math.max(0.5, (now - previous.at) / 1000)
        rxRate = Math.max(0, (rxBytes - previous.rx) / seconds)
        txRate = Math.max(0, (txBytes - previous.tx) / seconds)
      }
      nextStats.push({
        name: name,
        rxRate: rxRate,
        txRate: txRate,
        rxBytes: rxBytes,
        txBytes: txBytes,
        address: networkInterfaceAddress(name)
      })
      nextPrevious[name] = { rx: rxBytes, tx: txBytes, at: now }
      var activity = rxRate + txRate
      if (activity > activeTotal) {
        activeTotal = activity
        activeName = name
      }
    }
    nextStats.sort(function(left, right) {
      return (right.rxRate + right.txRate) - (left.rxRate + left.txRate)
    })
    networkInterfaceStats = nextStats
    networkActiveInterface = activeName
    previousNetworkByInterface = nextPrevious
    mergeNetworkInterfaceInfo()

    var displayRx = totalRx
    var displayTx = totalTx
    if (primaryNetworkInterface) {
      displayRx = 0
      displayTx = 0
      for (var pick = 0; pick < nextStats.length; pick++) {
        if (nextStats[pick].name !== primaryNetworkInterface) continue
        displayRx = nextStats[pick].rxBytes
        displayTx = nextStats[pick].txBytes
        break
      }
    }
    updateIoRates("network", displayRx, displayTx)
  }

  function parseNetworkInfo(raw) {
    try {
      var interfaces = JSON.parse(String(raw || ""))
      var byName = ({})
      for (var index = 0; index < interfaces.length; index++) {
        var entry = interfaces[index]
        var name = String(entry.ifname || "Network")
        if (!byName[name]) byName[name] = { name: name, ipv4: "", ipv6: "" }
        var addresses = entry.addr_info || []
        for (var addressIndex = 0; addressIndex < addresses.length; addressIndex++) {
          var addr = addresses[addressIndex]
          if (!addr.local) continue
          if (addr.family === "inet" && !byName[name].ipv4)
            byName[name].ipv4 = String(addr.local)
          else if (addr.family === "inet6" && !byName[name].ipv6) {
            var local = String(addr.local)
            if (local.indexOf("fe80:") === 0) continue
            byName[name].ipv6 = local
          }
        }
      }
      var result = []
      for (var key in byName) result.push(byName[key])
      networkInterfaces = result
      var preferred = primaryNetworkInterface
      var picked = preferred ? result.filter(function(entry) { return entry.name === preferred })[0] : null
      if (!picked) picked = result.length ? result[0] : null
      networkInterface = picked ? picked.name : ""
      localIpAddress = formatNetworkAddresses(picked)
      mergeNetworkInterfaceInfo()
    } catch (error) { /* iproute2 is expected on Omarchy, keep the tile usable if it fails */ }
  }

  function parseDisk(raw) {
    var read = 0, write = 0, devices = []
    var current = ({})
    var lines = String(raw || "").split("\n")
    for (var index = 0; index < lines.length; index++) {
      var fields = lines[index].trim().split(/\s+/)
      if (fields.length < 10) continue
      var name = fields[2] || ""
      if (/^(loop|ram|zram|dm-|nvme.+p|sd.+\d+$)/.test(name)) continue
      read += (Number(fields[5]) || 0) * 512
      write += (Number(fields[9]) || 0) * 512
      devices.push(name)
      current[name] = { read: (Number(fields[5]) || 0) * 512, write: (Number(fields[9]) || 0) * 512 }
    }
    diskDevices = devices
    var now = Date.now()
    var details = []
    var nextPrevious = ({})
    for (var deviceName in current) {
      var counter = current[deviceName]
      var previous = previousDiskDevices[deviceName]
      var seconds = previous ? Math.max(0.5, (now - previous.at) / 1000) : 0
      details.push({
        name: deviceName,
        readRate: previous && seconds > 0 ? Math.max(0, (counter.read - previous.read) / seconds) : 0,
        writeRate: previous && seconds > 0 ? Math.max(0, (counter.write - previous.write) / seconds) : 0
      })
      nextPrevious[deviceName] = { read: counter.read, write: counter.write, at: now }
    }
    diskIoDetails = details
    previousDiskDevices = nextPrevious
    updateIoRates("disk", read, write)
  }

  function updateIoRates(kind, first, second) {
    var now = Date.now()
    var previous = kind === "network" ? previousNetwork : previousDisk
    var seconds = previous && previous.at > 0 ? Math.max(0.5, (now - previous.at) / 1000) : 0
    if (previous && seconds > 0) {
      var firstRate = Math.max(0, (first - previous.first) / seconds)
      var secondRate = Math.max(0, (second - previous.second) / seconds)
      if (kind === "network") {
        networkRxRate = firstRate; networkTxRate = secondRate
        if (trackMetricHistory()) {
          rxHistory = Model.append(rxHistory, firstRate, historySize)
          txHistory = Model.append(txHistory, secondRate, historySize)
        }
      } else {
        diskReadRate = firstRate; diskWriteRate = secondRate
        if (trackMetricHistory()) {
          readHistory = Model.append(readHistory, firstRate, historySize)
          writeHistory = Model.append(writeHistory, secondRate, historySize)
        }
      }
      touchBarMetricSnapshot(kind)
    }
    var next = { first: first, second: second, at: now }
    if (kind === "network") previousNetwork = next
    else previousDisk = next
    if (previous && seconds > 0) notifyTooltipRefresh()
  }

  function parseMounts(raw) {
    var result = []
    var lines = String(raw || "").trim().split("\n")
    for (var index = 1; index < lines.length; index++) {
      var fields = lines[index].trim().split(/\s+/)
      if (fields.length < 5 || fields[0].indexOf("/dev/") !== 0) continue
      result.push({
        source: fields[0],
        mount: fields[1],
        usedBytes: Number(fields[2]) || 0,
        sizeBytes: Number(fields[3]) || 0,
        percent: fields[4]
      })
    }
    mounts = result
    notifyTooltipRefresh()
    touchBarMetricSnapshot("storage")
  }

  function parsePressure(raw) {
    var next = Object.assign({}, pressureStats)
    var lines = String(raw || "").trim().split("\n")
    for (var index = 0; index < lines.length; index++) {
      var parts = lines[index].trim().split(/\s+/)
      if (parts.length < 2) continue
      var kind = parts[0]
      var values = ({})
      for (var tokenIndex = 1; tokenIndex < parts.length; tokenIndex++) {
        var pair = parts[tokenIndex].split("=")
        if (pair.length !== 2) continue
        values[pair[0]] = Number(pair[1])
      }
      next[kind] = values
    }
    pressureStats = next
  }

  function primaryStorage() {
    for (var index = 0; index < mounts.length; index++) {
      if (mounts[index].mount === storageMount) return mounts[index]
    }
    for (var rootIndex = 0; rootIndex < mounts.length; rootIndex++) {
      if (mounts[rootIndex].mount === "/") return mounts[rootIndex]
    }
    return mounts.length ? mounts[0] : null
  }

  function diskCountLabel() {
    var n = diskDevices.length
    return n ? n + (n === 1 ? " physical disk" : " physical disks") : "No physical disk counter"
  }

  function diskDeviceLabel() {
    return diskDevices.length ? diskDevices.join(", ") : "No physical disk counter"
  }

  function otherStorageCount() {
    var primary = primaryStorage()
    var sources = []
    for (var index = 0; index < mounts.length; index++) {
      var source = String(mounts[index].source || "")
      if (source && sources.indexOf(source) === -1) sources.push(source)
    }
    return primary && sources.length > 1 ? sources.length - 1 : 0
  }

  function parseGpuDiscovery(raw) {
    var result = []
    var lines = String(raw || "").split("\n")
    for (var index = 0; index < lines.length; index++) {
      var match = lines[index].match(/^([0-9a-fA-F:.]+)\s+(?:VGA compatible controller|3D controller|Display controller).*?\[([0-9a-fA-F]{4}:[0-9a-fA-F]{4})\]/)
      if (!match) continue
      var pciId = match[2].toLowerCase()
      var vendorId = pciId.split(":")[0]
      var vendor = vendorId === "10de" ? "NVIDIA" : vendorId === "1002" ? "AMD" : vendorId === "8086" ? "Intel" : "GPU"
      var marker = lines[index].indexOf("]: ")
      var name = (marker >= 0 ? lines[index].slice(marker + 3) : lines[index])
        .replace(/\s*\[[0-9a-fA-F]{4}:[0-9a-fA-F]{4}\].*$/, "")
      var shortName = name.match(/\[([^\]]+)\]/)
      if (shortName) name = shortName[1]
      result.push({ bdf: normalizeBdf(match[1]), pciId: pciId, vendor: vendor, displayName: name })
    }
    availableGpus = result
    updateSelectedGpuMetrics()
    refreshGpuHwmonBatch()
    if (opened || barShows("gpu")) refreshSelectedGpuMetrics()
    maybeSetupIntelGpu()
  }

  function hasIntelGpu() {
    for (var index = 0; index < availableGpus.length; index++) {
      if (String(availableGpus[index].vendor) === "Intel") return true
    }
    return false
  }

  function maybeSetupIntelGpu() {
    if (!opened || !hasIntelGpu()) return
    if (intelGpuTopState === "ok") return
    if (intelGpuSetupCheckProc.running) return
    runBounded(intelGpuSetupCheckProc, "intelGpuSetupCheckProc", 1, 32, ["/usr/bin/test", "-x", "/usr/bin/intel_gpu_top"])
  }

  function parseIntelGpuSetupCheck(exitCode) {
    if (exitCode === 0) {
      if (intelGpuTopState === "missing") intelGpuTopState = ""
      return
    }
    intelGpuTopState = "missing"
  }

  function gpuNeedsFdInfo() {
    for (var index = 0; index < availableGpus.length; index++) {
      var vendor = String(availableGpus[index].vendor || "")
      if (vendor === "Intel" || vendor === "AMD") return true
    }
    return false
  }

  function displayGpuUsage(percent, fdinfoDerived) {
    return GpuLogic.displayGpuUsage(percent, fdinfoDerived)
  }

  function gpuEngineUsagePercent(deltaNs, intervalMs) {
    return GpuLogic.gpuEngineUsagePercent(deltaNs, intervalMs)
  }

  function maxGpuEngineUsage(current, previous, intervalMs) {
    return GpuLogic.maxGpuEngineUsage(current, previous, intervalMs)
  }

  function addGpuEngineTotal(map, key, engine, nanoseconds) {
    GpuLogic.addGpuEngineTotal(map, key, engine, nanoseconds)
  }

  function refreshIntelGpuTopOnly() {
    if (!opened || !selectedGpuBdf || !availableGpus.length) return
    var selected = availableGpus[selectedGpuIndex]
    if (!selected || String(selected.vendor) !== "Intel" || intelGpuTopProc.running) return
    if (intelGpuTopState === "missing") return
    if (!isFixedPciBdf(selectedGpuBdf)) return
    var now = Date.now()
    var gpuPollGap = opened ? pollInterval : backgroundPollInterval
    if (now - lastIntelGpuTopAt < gpuPollGap * 0.85) return
    var sampleMs = Math.min(1000, Math.max(500, Math.round(pollInterval * 0.5)))
    lastIntelGpuTopAt = now
    intelGpuTopBdf = selectedGpuBdf
    runBounded(intelGpuTopProc, "intelGpuTopProc", intelGpuTopTimeoutSec, capIntelGpu, [
      "/usr/bin/intel_gpu_top",
      "-s", String(sampleMs),
      "-n", "1",
      "-J",
      "-d", "pci:slot=" + selectedGpuBdf
    ])
  }

  function refreshSelectedGpuMetrics() {
    if (!selectedGpuBdf) return
    var selected = availableGpus[selectedGpuIndex]
    if (!selected) return
    refreshGpuHwmonBatch()
    var wantFdInfo = gpuNeedsFdInfo()
      && (expandedModule === "gpu" || barShows("gpu") || gpuFdInfoPollTick % 2 === 0)
    if (wantFdInfo && !gpuFdInfoProc.running && isSafeUsername(currentUser)) {
      gpuFdInfoPollTick += 1
      runBoundedShell(gpuFdInfoProc, "gpuFdInfoProc", gpuFdInfoTimeoutSec, capGpuFdInfo,
        "for dev in /sys/bus/pci/devices/*; do "
        + "  [ -f \"$dev/gpu_busy_percent\" ] || continue; "
        + "  val=$(/usr/bin/cat \"$dev/gpu_busy_percent\" 2>/dev/null) || continue; "
        + "  /usr/bin/printf '__BUSY__\\t%s\\t%s\\n' \"$(/usr/bin/basename \"$dev\")\" \"$val\"; "
        + "done; "
        + "/usr/bin/find /proc -maxdepth 3 -user " + currentUser + " -path '/proc/[0-9]*/fdinfo/*' -type f "
        + "-exec /usr/bin/grep -s -H -E '^(drm-client-id:|drm-pdev:|drm-resident-system|drm-engine-)' {} + 2>/dev/null; "
        + "/usr/bin/printf '__GPU__\\t%s\\n' \"$(/usr/bin/date +%s%3N)\"")
    }
    if (String(selected.vendor) === "NVIDIA") {
      runBounded(nvidiaProc, "nvidiaProc", 6, capSmall, ["/usr/bin/nvidia-smi", "--query-gpu=pci.bus_id,utilization.gpu,temperature.gpu,memory.used,memory.total", "--format=csv,noheader,nounits"])
      // Per-process GPU use (graphics and compute) for the process list;
      // only needed while the dashboard is open.
      if (opened)
        runBounded(nvidiaProcessProc, "nvidiaProcessProc", 6, capProcfs, ["/usr/bin/nvidia-smi", "pmon", "-c", "1", "-s", "um"])
      return
    }
    if (String(selected.vendor) === "AMD" && isFixedPciBdf(selectedGpuBdf)) {
      runBounded(gpuSensorFindProc, "gpuSensorFindProc", 2, capSmall, [
        "/usr/bin/find", "/sys/bus/pci/devices/" + selectedGpuBdf + "/hwmon",
        "-maxdepth", "3", "-type", "f", "-name", "temp*_input", "-print", "-quit"
      ])
      var usedPath = gpuSysfsFile(selectedGpuBdf, "mem_info_vram_used")
      var totalPath = gpuSysfsFile(selectedGpuBdf, "mem_info_vram_total")
      if (usedPath) runBounded(gpuVramUsedProc, "gpuVramUsedProc", 1, 64, ["/usr/bin/cat", usedPath])
      if (totalPath) runBounded(gpuVramTotalProc, "gpuVramTotalProc", 1, 64, ["/usr/bin/cat", totalPath])
    }
  }

  function updateGpuMetric(bdf, values) {
    var key = normalizeBdf(bdf)
    if (!key) return
    var next = Object.assign({}, gpuMetricsByBdf)
    next[key] = Object.assign({}, next[key] || {}, values)
    gpuMetricsByBdf = next
    updateSelectedGpuMetrics()
  }

  function parseIntelGpuTopError(raw) {
    var err = String(raw || "").toLowerCase()
    if (err.indexOf("permission denied") >= 0 || err.indexOf("failed to initialize pmu") >= 0)
      intelGpuTopState = "denied"
  }

  function parseIntelGpuTop(raw) {
    var text = String(raw || "").trim()
    var bdf = normalizeBdf(intelGpuTopBdf)
    if (intelGpuTopState === "denied") return
    if (!text || !bdf) return
    try {
      var sample = GpuLogic.parseIntelGpuTopSample(text)
      if (!sample) {
        warnParseFailure("intel_gpu_top", "no sample")
        return
      }
      var maxBusy = GpuLogic.intelGpuTopUsage(sample)
      if (maxBusy < 0) {
        warnParseFailure("intel_gpu_top", "no engine data")
        return
      }
      intelGpuTopState = "ok"
      updateGpuMetric(bdf, { usage: displayGpuUsage(maxBusy, false) })
    } catch (error) {
      warnParseFailure("intel_gpu_top", error)
    }
  }

  function parseNvidia(raw) {
    try {
      var lines = String(raw || "").trim().split("\n")
      for (var index = 0; index < lines.length; index++) {
        var values = lines[index].split(",")
        if (values.length < 5) continue
        var bdf = normalizeBdf(values[0].trim())
        var metric = {
          usage: displayGpuUsage(metricOrUnknown(values[1].trim()), false),
          temperature: metricOrUnknown(values[2].trim()),
          vramUsedBytes: metricOrUnknown(values[3].trim()) * 1048576,
          vramTotalBytes: metricOrUnknown(values[4].trim()) * 1048576
        }
        updateGpuMetric(bdf, metric)
      }
    } catch (error) {
      warnParseFailure("nvidia-smi", error)
    }
  }

  function parseGpuFdInfo(raw) {
    try {
      var lines = String(raw || "").split("\n")
      var intervalMs = 0
      var activeFile = ""
      var activePid = ""
      var activeBdf = ""
      var clientId = ""
      var enginesByPid = ({})
      var sharedByBdf = ({})
      var sharedByPid = ({})
      var seenMemoryClients = ({})
      var seenProcessMemory = ({})
      var seenProcessEngines = ({})

      for (var index = 0; index < lines.length; index++) {
        var line = lines[index]
        if (!line) continue
        if (line.indexOf("__GPU__\t") === 0) {
          var sample = line.split("\t")
          var sampleEndMs = Number(sample[1]) || 0
          if (previousGpuSampleEndMs > 0 && sampleEndMs > previousGpuSampleEndMs)
            intervalMs = sampleEndMs - previousGpuSampleEndMs
          if (sampleEndMs > 0) previousGpuSampleEndMs = sampleEndMs
          continue
        }
        if (line.indexOf("__BUSY__\t") === 0) {
          var busy = line.split("\t")
          var busyBdf = normalizeBdf(busy[1])
          var busyUsage = Number(busy[2])
          if (busyBdf && isFinite(busyUsage))
            updateGpuMetric(busyBdf, { usage: displayGpuUsage(busyUsage, false) })
          continue
        }

        var source = line.match(/^(\/proc\/(\d+)\/fdinfo\/[^:]+):(.*)$/)
        if (!source) continue
        if (source[1] !== activeFile) {
          activeFile = source[1]
          activePid = source[2]
          activeBdf = ""
          clientId = ""
        }
        line = source[3]
        var client = line.match(/^drm-client-id:\s+(\d+)$/)
        if (client) {
          clientId = client[1]
          activeBdf = ""
          continue
        }
        var pdev = line.match(/^drm-pdev:\s+(.+)$/)
        if (pdev) { activeBdf = normalizeBdf(pdev[1].trim()); continue }
        if (!activeBdf) continue

        var memory = line.match(/^drm-resident-system\d*:\s+([0-9.]+)(?:\s+(KiB|MiB|GiB))?$/)
        if (memory) {
          var scale = memory[2] === "GiB" ? 1073741824 : memory[2] === "MiB" ? 1048576 : memory[2] === "KiB" ? 1024 : 1
          var memoryKey = activeBdf + ":" + clientId
          if (!seenMemoryClients[memoryKey]) {
            sharedByBdf[activeBdf] = (sharedByBdf[activeBdf] || 0) + Number(memory[1]) * scale
            seenMemoryClients[memoryKey] = true
          }
          var processMemoryKey = activePid + ":" + memoryKey
          if (!seenProcessMemory[processMemoryKey]) {
            sharedByPid[activePid] = (sharedByPid[activePid] || 0) + Number(memory[1]) * scale
            seenProcessMemory[processMemoryKey] = true
          }
          continue
        }

        var engine = line.match(/^drm-engine-([^:]+):\s+(\d+)\s+ns$/)
        if (!engine) continue
        var engineName = String(engine[1])
        var engineNs = Number(engine[2]) || 0
        var engineKey = activeBdf + ":" + clientId + ":" + engineName
        var processEngineKey = activePid + ":" + engineKey
        if (!seenProcessEngines[processEngineKey]) {
          addGpuEngineTotal(enginesByPid, activePid, engineName, engineNs)
          seenProcessEngines[processEngineKey] = true
        }
      }

      for (var bdf in sharedByBdf)
        updateGpuMetric(bdf, { sharedMemoryBytes: sharedByBdf[bdf] })

      var nextPreviousPid = ({})
      var nextProcessMetrics = ({})
      var allPids = ({})
      for (var sharedPid in sharedByPid) allPids[sharedPid] = true
      for (var enginePid in enginesByPid) allPids[enginePid] = true
      for (var pid in allPids) {
        var processUsage = intervalMs >= 500
          ? maxGpuEngineUsage(enginesByPid[pid], previousGpuEnginesByPid[pid], intervalMs)
          : -1
        processUsage = displayGpuUsage(processUsage, true)
        var previousMetric = processGpuMetricsByPid[pid]
        nextProcessMetrics[pid] = ({})
        if (sharedByPid[pid] !== undefined) nextProcessMetrics[pid].sharedMemoryBytes = sharedByPid[pid]
        if (processUsage >= 0) nextProcessMetrics[pid].usage = processUsage
        else if (previousMetric && previousMetric.usage >= 0) nextProcessMetrics[pid].usage = previousMetric.usage
        nextPreviousPid[pid] = enginesByPid[pid] || ({})
      }
      processGpuMetricsByPid = nextProcessMetrics
      previousGpuEnginesByPid = nextPreviousPid
    } catch (error) {
      warnParseFailure("gpu fdinfo", error)
    }
  }

  function processGpuDetails(pid) {
    var metric = processGpuMetricsByPid[String(pid)]
    if (!metric) return ""
    var details = []
    if (metric.vramUsedBytes > 0) details.push("GPU VRAM " + Model.formatBytes(metric.vramUsedBytes))
    if (metric.sharedMemoryBytes >= 0) details.push("GPU shared " + Model.formatBytes(metric.sharedMemoryBytes))
    if (metric.usage >= 0) details.push(Math.round(metric.usage) + "% GPU active")
    return details.join(" · ")
  }

  // Parses `nvidia-smi pmon -s um`: a "# gpu pid type sm mem ... fb ..."
  // header, a units line, then one row per process using the GPU. Columns
  // vary by driver version, so they are found by name. "-" means no sample.
  function parseNvidiaProcesses(raw) {
    try {
      var next = ({})
      var lines = String(raw || "").split("\n")
      var columns = null
      for (var index = 0; index < lines.length; index++) {
        var line = lines[index].trim()
        if (!line) continue
        if (line[0] === "#") {
          if (!columns) {
            var names = line.slice(1).trim().split(/\s+/)
            if (names.indexOf("pid") >= 0) columns = names
          }
          continue
        }
        if (!columns) continue
        var values = line.split(/\s+/)
        var pid = String(Number(values[columns.indexOf("pid")]) || "")
        if (!pid) continue
        var smIndex = columns.indexOf("sm")
        var fbIndex = columns.indexOf("fb")
        var sm = smIndex >= 0 ? Number(values[smIndex]) : NaN
        var fbMiB = fbIndex >= 0 ? Number(values[fbIndex]) : NaN
        next[pid] = {
          usage: isFinite(sm) ? sm : 0,
          vramUsedBytes: isFinite(fbMiB) ? fbMiB * 1048576 : 0
        }
      }
      processGpuMetricsByPid = next
    } catch (error) {
      warnParseFailure("nvidia-smi pmon", error)
    }
  }

  // GPU use per process row (groups add up their members). Usage is a
  // share of the whole GPU; -1 means the process is not using the GPU.
  function processGpuUsage(process) {
    if (!process) return -1
    if (process.isGroup) return process.gpuUsage
    var metric = processGpuMetricsByPid[String(process.pid)]
    return metric && metric.usage >= 0 ? metric.usage : -1
  }

  function processGpuMemoryBytes(process) {
    if (!process) return 0
    if (process.isGroup) return process.gpuMemoryBytes
    var metric = processGpuMetricsByPid[String(process.pid)]
    if (!metric) return 0
    return metric.vramUsedBytes > 0 ? metric.vramUsedBytes : Math.max(0, Number(metric.sharedMemoryBytes) || 0)
  }

  function processGpuLabel(process) {
    var usage = processGpuUsage(process)
    if (usage < 0) return processGpuMemoryBytes(process) > 0 ? "0%" : ""
    return Math.round(usage) + "%"
  }

  function processMemoryKB(process) {
    if (!process) return 0
    if (process.isGroup)
      return processMemoryMode === "pss" && process.pssKB > 0 ? process.pssKB : process.memoryEstimateKB
    if (processMemoryMode === "rss") return Number(process.rssKB || process.memoryKB) || 0
    if (processMemoryMode === "pss") return Number(process.pssKB || process.rssKB || process.memoryKB) || 0
    return Number(process.memoryKB || process.pssKB || process.rssKB) || 0
  }

  // Group memory in RSS mode (or before PSS arrives) is an estimate: each
  // member's private memory, plus shared memory counted once.
  function processMemoryIsEstimate(process) {
    return !!process && process.isGroup && !(processMemoryMode === "pss" && process.pssKB > 0)
  }

  function processMemoryText(process) {
    return (processMemoryIsEstimate(process) ? "≈" : "") + Model.formatMemory(processMemoryKB(process))
  }

  function processMemoryLabel(process) {
    if (processMemoryMode === "rss") return "RSS"
    if (processMemoryMode === "pss") return "PSS"
    return String(process && process.memoryCalculation || "rss") === "pss" ? "PSS" : "RSS"
  }

  // Collected values are per core; scale them for display.
  function processCpuScaled(value) {
    var cpu = Number(value) || 0
    return processCpuScale === "machine" ? cpu / Math.max(1, processCoreCount) : cpu
  }

  function processCpuPercent(process) {
    processMetricsEpoch
    return processCpuScaled(process && process.cpu)
  }

  function processCpuLabel(process) {
    return processCpuPercent(process).toFixed(1) + "%"
  }

  // Red means real pressure in the scale shown: most of the machine, or
  // (per core) one process pegging a core.
  function processCpuUrgent(process) {
    if (!process) return false
    if (processCpuScale === "core" && process.isGroup) return usageIsUrgent(process.cpuMax)
    return usageIsUrgent(processCpuPercent(process))
  }

  function toggleProcessCpuScale() {
    persistSettings({ processCpuScale: processCpuScale === "machine" ? "core" : "machine" })
  }

  // `ps comm` is limited to 15 characters on Linux. When it was cut short
  // and the program's file name continues it, show the file name instead
  // (gpu-screen-reco -> gpu-screen-recorder). Otherwise keep comm, which
  // carries names such as "Isolated Web Co" that the binary path lacks.
  function computeProcessDisplayName(command, fullCommand) {
    var comm = String(command || "")
    var token = String(fullCommand || "").trim().split(/\s+/)[0] || ""
    if (token.indexOf("/") === 0) token = token.slice(token.lastIndexOf("/") + 1)
    if (token.length > 1 && token[0] === "[" && token[token.length - 1] === "]") token = token.slice(1, -1)
    if (!comm) return token || "unknown"
    if (comm.length >= 15 && token.length > comm.length && token.indexOf(comm) === 0) return token
    return comm
  }

  function processDisplayName(process) {
    if (!process) return "unknown"
    if (process.displayName) return process.displayName
    return computeProcessDisplayName(process.command, process.fullCommand)
  }

  function processTreeShortSuffix(process) {
    var cmd = String(process && process.fullCommand || process.command || "").trim()
    if (!cmd) return ""
    var token = cmd.split(/\s+/)[0]
    if (token.indexOf("/") === 0) {
      var slash = token.lastIndexOf("/")
      if (slash >= 0) token = token.slice(slash + 1)
    }
    if (token.length > 1 && token[0] === "[" && token[token.length - 1] === "]")
      token = token.slice(1, -1)
    var name = processDisplayName(process)
    if (!token || token === name) return ""
    return " (" + token + ")"
  }

  function processTreeDirectChildren(parentPid) {
    var children = []
    for (var index = 0; index < processes.length; index++) {
      if (String(processes[index].ppid || "") === String(parentPid || ""))
        children.push(processes[index])
    }
    return sortProcessArray(children)
  }

  function cycleProcessMemoryMode() {
    var modes = ["rss", "pss"]
    var index = modes.indexOf(processMemoryMode)
    processMemoryMode = modes[(index + 1) % modes.length]
  }

  function gpuDisplayValue() {
    if (gpuUsage < 0) {
      var selected = availableGpus[selectedGpuIndex]
      if (selected && String(selected.vendor) === "Intel") {
        if (intelGpuTopState === "missing") return "Install intel-gpu-tools"
        if (intelGpuTopState === "denied") return "PMU access needed"
        return "…"
      }
      return "Activity unavailable"
    }
    return Math.round(gpuUsage) + "% active"
  }

  function gpuIntelSetupHint() {
    if (intelGpuTopState === "missing")
      return "Install intel-gpu-tools to enable Intel GPU usage. This plugin does not install packages."
    if (intelGpuTopState === "denied")
      return "Intel GPU usage needs CAP_PERFMON on /usr/bin/intel_gpu_top. This plugin does not change capabilities."
    return ""
  }

  function gpuMemoryPercent() {
    var total = gpuVramTotalBytes > 0 ? gpuVramTotalBytes
      : gpuUsesSharedMemory ? totalMemoryKB * 1024 : 0
    var used = gpuVramTotalBytes > 0 ? gpuVramUsedBytes : gpuSharedMemoryBytes
    return total > 0 && used >= 0 ? Math.max(0, Math.min(100, used * 100 / total)) : 0
  }

  function gpuDetails() {
    var values = []
    var intelHint = gpuIntelSetupHint()
    if (intelHint) values.push(intelHint)
    if (gpuTemperature >= 0) values.push(Math.round(gpuTemperature) + "°C")
    if (gpuVramTotalBytes > 0) values.push("VRAM " + Model.formatBytes(gpuVramUsedBytes) + " / " + Model.formatBytes(gpuVramTotalBytes))
    else if (gpuUsesSharedMemory) values.push(gpuSharedMemoryBytes >= 0 ? "Shared " + Model.formatBytes(gpuSharedMemoryBytes) + " / " + Model.formatMemory(totalMemoryKB) + " RAM" : "Integrated · shared system memory")
    else values.push("VRAM not reported by driver")
    return values.join(" · ")
  }

  function sortProcessArray(list) {
    var key = processSort
    var ascending = processSortAscending
    list.sort(function(left, right) {
      var a
      var b
      if (key === "name") {
        a = left.sortName || processDisplayName(left).toLowerCase()
        b = right.sortName || processDisplayName(right).toLowerCase()
        if (a === b) return ascending ? left.pid - right.pid : right.pid - left.pid
        return (a < b) === ascending ? -1 : 1
      }
      if (key === "gpu") {
        // Usage first; video memory breaks ties, so GPU users rank above
        // processes that are not using it at all.
        a = processGpuUsage(left)
        b = processGpuUsage(right)
        if (a === b) {
          a = processGpuMemoryBytes(left)
          b = processGpuMemoryBytes(right)
        }
        return ascending ? a - b : b - a
      }
      a = key === "memory" ? processMemoryKB(left) : Number(key === "pid" ? (left.sortPid || left.pid) : left.cpu) || 0
      b = key === "memory" ? processMemoryKB(right) : Number(key === "pid" ? (right.sortPid || right.pid) : right.cpu) || 0
      return ascending ? a - b : b - a
    })
    return list
  }

  function collectFilteredProcesses() {
    var result = []
    var source = processes || []
    var search = String(root.processSearch || "").toLowerCase()
    for (var index = 0; index < source.length; index++) {
      var process = source[index]
      if (!process) continue
      if (processFilter === "user" && process.username !== currentUser) continue
      if (processFilter === "system" && process.username === currentUser) continue
      if (search
        && String(process.sortName || root.processDisplayName(process).toLowerCase()).indexOf(search) === -1
        && String(process.command || "").toLowerCase().indexOf(search) === -1
        && String(process.fullCommand || "").toLowerCase().indexOf(search) === -1
        && String(process.pid || "").indexOf(search) === -1) continue
      result.push(process)
    }
    return result
  }

  function processListView() {
    return processListSection.listView
  }

  function captureProcessScroll(fromUserMovement) {
    var list = processListView()
    if (!list || processListRestoringScroll) return
    var y = list.contentY
    var origin = list.originY
    if (y <= origin + processScrollTopThreshold) {
      if (!processListScrollLocked) return
      if (!fromUserMovement && processScrollContentY > origin + processScrollUnlockThreshold) return
      processListScrollLocked = false
      processScrollAnchorPid = ""
      processScrollContentY = 0
      return
    }
    processListScrollLocked = true
    processScrollContentY = y
    saveProcessScrollAnchor()
  }

  function scrollProcessListToTop() {
    var list = processListView()
    if (!list) return
    processListRestoringScroll = true
    list.contentY = list.originY
    processListScrollLocked = false
    processScrollAnchorPid = ""
    processScrollContentY = 0
    Qt.callLater(function() { root.processListRestoringScroll = false })
  }

  function scrollProcessListToBottom() {
    var list = processListView()
    if (!list || list.count <= 0) return
    processListRestoringScroll = true
    list.positionViewAtIndex(list.count - 1, ListView.End)
    processListScrollLocked = true
    Qt.callLater(function() {
      root.captureProcessScroll(true)
      root.processListRestoringScroll = false
    })
  }

  function saveProcessScrollAnchor() {
    var list = processListView()
    if (!list) return
    var idx = list.indexAt(2, list.contentY + 4)
    if (idx < 0) idx = 0
    if (idx < filteredProcesses.length)
      processScrollAnchorPid = String(filteredProcesses[idx].pid || "")
  }

  function scheduleProcessScrollRestore() {
    if (!processListScrollLocked) return
    Qt.callLater(function() {
      root.restoreProcessScroll()
      Qt.callLater(function() {
        if (root.processListScrollLocked) root.restoreProcessScroll()
      })
    })
  }

  function restoreProcessScroll() {
    if (!processListScrollLocked) return
    var list = processListView()
    if (!list) return
    processListRestoringScroll = true
    var restored = false
    if (processScrollAnchorPid) {
      for (var index = 0; index < filteredProcesses.length; index++) {
        if (String(filteredProcesses[index].pid || "") !== processScrollAnchorPid) continue
        list.positionViewAtIndex(index, ListView.Beginning)
        restored = true
        break
      }
    }
    if (!restored && processScrollContentY > list.originY) {
      var maximumY = Math.max(list.originY, list.contentHeight - list.height)
      list.contentY = Math.max(list.originY, Math.min(processScrollContentY, maximumY))
    }
    Qt.callLater(function() {
      var current = root.processListView()
      if (current) processScrollContentY = current.contentY
      root.processListRestoringScroll = false
    })
  }

  function processListSameOrder(current, desired) {
    if (!current || !desired || current.length !== desired.length) return false
    for (var index = 0; index < current.length; index++) {
      if (String(current[index].pid) !== String(desired[index].pid)) return false
    }
    return true
  }

  function rebuildProcesses() {
    var source = processes || []
    var filtered = collectFilteredProcesses()
    var desired = sortProcessArray(processGroupByName ? groupProcessesByName(filtered) : filtered.slice())

    var nextCountLabel = desired.length === source.length
      ? "PROCESSES (" + source.length + ")"
      : "PROCESSES (" + desired.length + " of " + source.length + ")"
    if (nextCountLabel !== processCountLabel) processCountLabel = nextCountLabel

    filteredProcesses = desired
    if (processSlots.length !== desired.length) {
      var slots = []
      for (var slot = 0; slot < desired.length; slot++) slots.push(slot)
      processSlots = slots
    }
  }

  // Processes sharing a display name become one row once there are two or
  // more of them. A single process stays a plain row.
  function groupProcessesByName(list) {
    var byName = ({})
    var order = []
    for (var index = 0; index < list.length; index++) {
      var proc = list[index]
      var name = processDisplayName(proc)
      if (!byName[name]) {
        byName[name] = []
        order.push(name)
      }
      byName[name].push(proc)
    }
    var result = []
    for (var orderIndex = 0; orderIndex < order.length; orderIndex++) {
      var members = byName[order[orderIndex]]
      if (members.length === 1) {
        result.push(members[0])
        continue
      }
      var cpu = 0
      var cpuMax = 0
      var rss = 0
      var privateKB = 0
      var sharedMax = 0
      var pss = 0
      var pssComplete = true
      var minPid = 0
      var gpuUsage = -1
      var gpuMemoryBytes = 0
      for (var memberIndex = 0; memberIndex < members.length; memberIndex++) {
        var member = members[memberIndex]
        var memberCpu = Number(member.cpu) || 0
        var memberRss = Number(member.rssKB) || 0
        var memberShared = Math.min(memberRss, Number(member.sharedKB) || 0)
        cpu += memberCpu
        cpuMax = Math.max(cpuMax, memberCpu)
        rss += memberRss
        privateKB += memberRss - memberShared
        sharedMax = Math.max(sharedMax, memberShared)
        if (member.pssKB > 0) pss += member.pssKB
        else pssComplete = false
        if (!minPid || member.pid < minPid) minPid = member.pid
        var memberGpu = processGpuUsage(member)
        if (memberGpu >= 0) gpuUsage = Math.max(0, gpuUsage) + memberGpu
        gpuMemoryBytes += processGpuMemoryBytes(member)
      }
      var name = order[orderIndex]
      result.push({
        isGroup: true,
        pid: "group:" + name,
        sortPid: minPid,
        displayName: name,
        sortName: members[0].sortName || name.toLowerCase(),
        command: name,
        fullCommand: "",
        username: members[0].username,
        count: members.length,
        members: sortProcessArray(members.slice()),
        cpu: cpu,
        cpuMax: cpuMax,
        rssKB: rss,
        memoryEstimateKB: privateKB + sharedMax,
        gpuUsage: gpuUsage,
        gpuMemoryBytes: gpuMemoryBytes,
        pssKB: pssComplete ? pss : 0
      })
    }
    return result
  }

  function setProcessGroupByName(enabled) {
    persistSettings({ processGroupByName: !!enabled })
  }

  // Refreshes that land while the list is being scrolled wait until the
  // scroll ends, so rows do not change under the pointer.
  function rebuildProcessesFromRefresh() {
    var list = processListView()
    if (list && list.moving) {
      processRebuildPending = true
      return
    }
    processRebuildPending = false
    rebuildProcesses()
  }

  function flushPendingProcessRebuild() {
    if (!processRebuildPending) return
    processRebuildPending = false
    rebuildProcesses()
  }

  function processByPid(pid) {
    var wanted = String(pid || "")
    for (var index = 0; index < processes.length; index++) {
      if (String(processes[index].pid || "") === wanted) return processes[index]
    }
    return null
  }

  function processTreeRows(pid) {
    var root = processByPid(pid)
    if (!root) return []

    function buildNode(proc) {
      var kids = processTreeDirectChildren(proc.pid)
      var nodes = []
      for (var index = 0; index < kids.length; index++)
        nodes.push(buildNode(kids[index]))
      return { entry: proc, children: nodes }
    }

    var ordered = []
    function collectPrefixes(node, isLast, header, depth) {
      var proc = node.entry
      var hasChildren = node.children.length > 0
      var branch = (isLast && !hasChildren) ? "\u2514\u2500" : "\u251C\u2500"
      ordered.push({ process: proc, prefix: header + branch })
      for (var childIndex = 0; childIndex < node.children.length; childIndex++) {
        var childHeader = depth === 0
          ? (isLast ? "" : "\u2502  ")
          : header + (isLast ? "   " : "\u2502  ")
        collectPrefixes(
          node.children[childIndex],
          childIndex === node.children.length - 1,
          childHeader,
          depth + 1)
      }
    }

    collectPrefixes(buildNode(root), true, "", 0)
    return ordered
  }

  function processTreeLine(row) {
    if (!row || !row.process) return ""
    return String(row.prefix || "")
      + String(row.process.pid || "")
      + " "
      + processDisplayName(row.process)
      + processTreeShortSuffix(row.process)
  }

  function processTreePadRight(text, width) {
    var value = String(text || "")
    while (value.length < width) value += " "
    return value
  }

  function processTreePadLeft(text, width) {
    var value = String(text || "")
    while (value.length < width) value = " " + value
    return value
  }

  function processTreeStats(proc) {
    var cpu = processCpuPercent(proc).toFixed(1) + "%"
    var mem = Model.formatMemory(processMemoryKB(proc))
    return processTreePadLeft(cpu, 6) + "  " + processTreePadLeft(mem, 8)
  }

  function processTreeBlockText(pid) {
    return processTreeBlockTextFromRows(processTreeRows(pid))
  }

  function processTreeBlockTextFromRows(rows) {
    if (!rows || !rows.length) return ""
    var labels = []
    for (var labelIndex = 0; labelIndex < rows.length; labelIndex++)
      labels.push(processTreeLine(rows[labelIndex]))
    var labelWidth = 0
    for (var widthIndex = 0; widthIndex < labels.length; widthIndex++)
      if (labels[widthIndex].length > labelWidth) labelWidth = labels[widthIndex].length
    var lines = []
    for (var index = 0; index < rows.length; index++) {
      var label = processTreePadRight(labels[index], labelWidth)
      lines.push(label + "  " + processTreeStats(rows[index].process))
    }
    return lines.join("\n")
  }

  function toggleProcessTree(pid) {
    processTreePid = processTreePid === String(pid || "") ? "" : String(pid || "")
  }

  function toggleProcessSort(key) {
    if (processSort === key) processSortAscending = !processSortAscending
    else {
      processSort = key
      processSortAscending = key === "name" || key === "pid"
    }
    rebuildProcesses()
  }

  // The arrow a sort header shows: the current direction when the column is
  // sorted, otherwise the direction a click would sort it in.
  function sortArrow(key) {
    var ascending = processSort === key ? processSortAscending : (key === "name" || key === "pid")
    return ascending ? "↑" : "↓"
  }

  function processCanBeManaged(process) {
    // Match DMS: offer the action for every normal PID. The user's normal
    // process permissions still apply, and the confirmation prevents an
    // accidental terminate/force-kill.
    return !!process && Number(process.pid) > 1
  }

  function processActionTarget(process) {
    if (!processCanBeManaged(process)) return null
    if (!/^[0-9]+$/.test(String(process.starttime || ""))) return null
    return { pid: Number(process.pid), starttime: String(process.starttime) }
  }

  function requestProcessAction(process, forceKill) {
    var target = processActionTarget(process)
    if (!target) return
    pendingProcess = process
    pendingTargets = [target]
    pendingForceKill = forceKill
    confirmDialog.opened = true
  }

  function requestGroupAction(group, forceKill) {
    if (!group || !group.isGroup) return
    var targets = []
    for (var index = 0; index < group.members.length; index++) {
      var target = processActionTarget(group.members[index])
      if (target) targets.push(target)
    }
    if (!targets.length) return
    pendingProcess = group
    pendingTargets = targets
    pendingForceKill = forceKill
    confirmDialog.opened = true
  }

  function pendingActionName() {
    var process = pendingProcess
    if (!process) return "process"
    if (process.isGroup) return clipPlain(process.displayName, 128) + " ×" + pendingTargets.length
    return clipPlain(process.command || "process", 128) + " (" + process.pid + ")"
  }

  function pendingActionPrompt() {
    var process = pendingProcess
    var verb = pendingForceKill ? "Force kill" : "Terminate"
    var warning = pendingForceKill ? " Unsaved data may be lost." : ""
    if (process && process.isGroup)
      return verb + " all " + pendingTargets.length + " " + String(process.displayName) + " processes?" + warning
    return verb + " " + String(process && process.command || "this process")
      + " (PID " + String(process && process.pid || "") + ")?" + warning
  }

  function applyProcessAction() {
    var pairs = []
    var targets = pendingTargets || []
    for (var index = 0; index < targets.length; index++) {
      var pid = Number(targets[index].pid)
      var starttime = String(targets[index].starttime || "")
      if (!isFinite(pid) || pid <= 1 || !/^[0-9]+$/.test(starttime)) continue
      pairs.push(pid + ":" + starttime)
    }
    if (!pairs.length || actionProc.running) {
      confirmDialog.opened = false
      return
    }
    var sig = pendingForceKill ? "-KILL" : "-TERM"
    // Each PID is signalled only if its start time still matches, so a PID
    // reused by a new process is never hit. Prints how many were signalled;
    // exits 2 when none matched and 1 when every kill that matched failed.
    runBoundedShell(actionProc, "actionProc", 5, 256,
      "sig=" + sig + "; ok=0; failed=0; "
      + "for t in " + pairs.join(" ") + "; do "
      + "pid=${t%%:*}; want=${t##*:}; "
      + "raw=$(/usr/bin/head -c 4096 /proc/${pid}/stat 2>/dev/null) || continue; "
      + "start=$(printf '%s\\n' \"$raw\" | /usr/bin/awk '{ if (match($0, /\\) /)) { rest=substr($0, RSTART+2); split(rest, a, \" \"); print a[20]; } }'); "
      + "[ \"$start\" = \"$want\" ] || continue; "
      + "if /usr/bin/kill \"$sig\" \"$pid\"; then ok=$((ok+1)); else failed=$((failed+1)); fi; "
      + "done; "
      + "/usr/bin/printf '%s' \"$ok\"; "
      + "[ \"$ok\" -gt 0 ] && exit 0; [ \"$failed\" -gt 0 ] && exit 1; exit 2")
    actionMessage = (pendingForceKill ? "Force-killing " : "Terminating ") + pendingActionName() + "…"
    confirmDialog.opened = false
  }

  function cycleGpu() {
    if (availableGpus.length < 2) return
    selectedGpuIndex = (selectedGpuIndex + 1) % availableGpus.length
    updateSelectedGpuMetrics()
    if (opened) refreshSelectedGpuMetrics()
  }

  onProcessSearchChanged: rebuildProcesses()
  onProcessGroupByNameChanged: rebuildProcesses()
  onProcessFilterChanged: rebuildProcesses()
  onProcessMemoryModeChanged: {
    rebuildProcesses()
    refreshProcessPss(true)
  }
  onExpandedPidChanged: if (processListScrollLocked) scheduleProcessScrollRestore()
  onProcessTreePidChanged: if (processListScrollLocked) scheduleProcessScrollRestore()
  onDisplayedProcessListHeightChanged: if (processListScrollLocked) scheduleProcessScrollRestore()
  onOpenedChanged: {
    if (opened) {
      cpuIncludeCores = true
      processMemoryMode = "rss"
      processSort = defaultProcessSort
      processSortAscending = defaultProcessSort === "name" || defaultProcessSort === "pid"
      processListScrollLocked = false
      processScrollContentY = 0
      processScrollAnchorPid = ""
      processTreePid = ""
      expandedPid = ""
      previousGpuEnginesByPid = ({})
      previousGpuSampleEndMs = 0
      processCpuWarmupPending = true
      processCpuWarmupTimer.restart()
      rebuildProcesses()
      maybeSetupIntelGpu()
      refreshGpuDiscovery()
      refreshFull()
    }
  }
  Component.onCompleted: {
    barSyncPending = true
    refreshNow()
  }
  Component.onDestruction: root.stopAllMonitorProcs()

  TextMetrics { id: cpuColumnMetrics; font.family: Style.font.family; font.pixelSize: Style.font.caption; text: root.processCpuSample }
  TextMetrics { id: gpuColumnMetrics; font.family: Style.font.family; font.pixelSize: Style.font.caption; text: "100%" }
  TextMetrics { id: memColumnMetrics; font.family: Style.font.family; font.pixelSize: Style.font.caption; text: "≈1023 MiB" }
  TextMetrics { id: pidColumnMetrics; font.family: Style.font.family; font.pixelSize: Style.font.caption; text: "4194304" }

  Timer {
    interval: root.pollInterval
    running: !root.opened
    repeat: true
    triggeredOnStart: true
    onTriggered: {
      root.barSyncPending = true
      root.refreshSummary(false)
    }
  }

  Timer {
    interval: root.pollInterval
    running: root.opened
    repeat: true
    triggeredOnStart: false
    onTriggered: {
      root.barSyncPending = true
      root.refreshFull()
      root.tooltipEpoch += 1
    }
  }

  Timer {
    id: afterActionRefresh
    interval: 500
    onTriggered: if (root.opened) root.refreshFull()
  }

  Timer {
    id: deferredGpuPollTimer
    interval: 150
    repeat: false
    onTriggered: root.refreshIntelGpuTopOnly()
  }

  Timer {
    id: processCpuWarmupTimer
    interval: 400
    repeat: false
    onTriggered: {
      if (root.opened && root.processCpuWarmupPending) {
        root.processCpuWarmupPending = false
        root.refreshProcesses()
      }
    }
  }

  Timer {
    interval: 250
    running: true
    repeat: true
    onTriggered: root.reapOverdueProcs()
  }

  function collectorText(text, data, maxBytes, kind) {
    var bytes = data && data.length !== undefined ? data.length : (typeof text === "string" ? text.length : 0)
    var accepted = takeBoundedStdout(text, bytes, maxBytes)
    if (accepted === null) {
      warnParseFailure(kind, "truncated")
      return null
    }
    return accepted
  }

  Process {
    id: memInfoProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var accepted = root.collectorText(text, data, root.capProcfs, "memory")
        if (accepted !== null) root.parseMemory(accepted)
      }
    }
  }

  Process {
    id: cpuProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var accepted = root.collectorText(text, data, root.capProcfs, "cpu")
        if (accepted !== null) root.parseCpu(accepted)
      }
    }
  }

  Process {
    id: processProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var accepted = root.collectorText(text, data, root.capProcessList, "processes")
        if (accepted !== null) root.parseProcesses(accepted)
      }
    }
  }

  Process {
    id: processPssProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var accepted = root.collectorText(text, data, root.capProcfs, "process pss")
        if (accepted !== null) root.parseProcessPss(accepted)
      }
    }
  }

  Process {
    id: uptimeProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var accepted = root.collectorText(text, data, root.capSmall, "uptime")
        if (accepted !== null) root.parseUptime(accepted)
      }
    }
  }

  Process {
    id: cpuInfoProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var accepted = root.collectorText(text, data, root.capProcfs, "cpuinfo")
        if (accepted !== null) root.parseCpuInfo(accepted)
      }
    }
  }

  Process {
    id: cpuTemperatureProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var accepted = root.collectorText(text, data, root.capSensors, "sensors")
        if (accepted !== null) root.parseCpuTemperature(accepted)
      }
    }
  }

  Process {
    id: cpuTopologyProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var accepted = root.collectorText(text, data, root.capSmall, "topology")
        if (accepted !== null) root.parseCpuTopology(accepted)
      }
    }
  }

  Process {
    id: networkProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var accepted = root.collectorText(text, data, root.capProcfs, "netdev")
        if (accepted !== null) root.parseNetwork(accepted)
      }
    }
  }

  Process {
    id: networkInfoProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var accepted = root.collectorText(text, data, root.capSensors, "ip")
        if (accepted !== null) root.parseNetworkInfo(accepted)
      }
    }
  }

  Process {
    id: networkProcessProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var accepted = root.collectorText(text, data, root.capNetworkSs, "ss")
        if (accepted !== null) root.parseNetworkProcesses(accepted)
      }
    }
  }

  Process {
    id: diskProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var accepted = root.collectorText(text, data, root.capProcfs, "disk")
        if (accepted !== null) root.parseDisk(accepted)
      }
    }
  }

  Process {
    id: mountProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var accepted = root.collectorText(text, data, root.capProcfs, "mounts")
        if (accepted !== null) root.parseMounts(accepted)
      }
    }
  }

  Process {
    id: pressureProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var accepted = root.collectorText(text, data, root.capSmall, "pressure")
        if (accepted !== null) root.parsePressure(accepted)
      }
    }
  }

  Process {
    id: gpuDiscoveryProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var accepted = root.collectorText(text, data, root.capPci, "lspci")
        if (accepted !== null) root.parseGpuDiscovery(accepted)
      }
    }
  }

  Process {
    id: nvidiaProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var accepted = root.collectorText(text, data, root.capSmall, "nvidia-smi")
        if (accepted !== null) root.parseNvidia(accepted)
      }
    }
  }

  Process {
    id: nvidiaProcessProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var accepted = root.collectorText(text, data, root.capProcfs, "nvidia-apps")
        if (accepted !== null) root.parseNvidiaProcesses(accepted)
      }
    }
  }

  Process {
    id: gpuFdInfoProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var accepted = root.collectorText(text, data, root.capGpuFdInfo, "gpu-fdinfo")
        if (accepted !== null) root.parseGpuFdInfo(accepted)
      }
    }
  }

  Process {
    id: intelGpuTopProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var accepted = root.collectorText(text, data, root.capIntelGpu, "intel_gpu_top")
        if (accepted !== null) root.parseIntelGpuTop(accepted)
      }
    }
    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var accepted = root.collectorText(text, data, root.capSmall, "intel_gpu_top-err")
        if (accepted !== null) root.parseIntelGpuTopError(accepted)
      }
    }
  }

  Process {
    id: intelGpuSetupCheckProc
    onExited: function(exitCode) { root.parseIntelGpuSetupCheck(exitCode) }
  }

  Process {
    id: gpuSensorFindProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var accepted = root.collectorText(text, data, root.capSmall, "gpu-hwmon-find")
        if (accepted === null) return
        var path = String(accepted).trim().split("\n")[0]
        if (!root.isSafeGpuHwmonTempPath(path, root.selectedGpuBdf)) return
        root.runBounded(gpuTemperatureProc, "gpuTemperatureProc", 1, 64, ["/usr/bin/cat", path])
      }
    }
  }

  Process {
    id: gpuHwmonBatchProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var accepted = root.collectorText(text, data, root.capSmall, "gpu-hwmon")
        if (accepted !== null) root.parseGpuHwmonBatch(accepted)
      }
    }
  }

  Process {
    id: gpuTemperatureProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var accepted = root.collectorText(text, data, 64, "gpu-temp")
        if (accepted === null) return
        var milliCelsius = root.metricOrUnknown(accepted)
        if (milliCelsius >= 0) root.updateGpuMetric(root.selectedGpuBdf, { temperature: milliCelsius / 1000 })
      }
    }
  }

  Process {
    id: gpuVramUsedProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var accepted = root.collectorText(text, data, 64, "gpu-vram-used")
        if (accepted !== null) root.updateGpuMetric(root.selectedGpuBdf, { vramUsedBytes: root.metricOrUnknown(accepted) })
      }
    }
  }

  Process {
    id: gpuVramTotalProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var accepted = root.collectorText(text, data, 64, "gpu-vram-total")
        if (accepted !== null) root.updateGpuMetric(root.selectedGpuBdf, { vramTotalBytes: root.metricOrUnknown(accepted) })
      }
    }
  }

  Process {
    id: actionProc
    stdout: StdioCollector { id: actionOutput; waitForEnd: true }
    stderr: StdioCollector { id: actionError; waitForEnd: true }
    onExited: function(exitCode) {
      var process = root.pendingProcess
      var name = root.pendingActionName()
      var signalled = Number(String(actionOutput.text || "").trim()) || 0
      if (exitCode === 0 && process && process.isGroup && signalled < root.pendingTargets.length)
        root.actionMessage = (root.pendingForceKill ? "Force-killed " : "Terminated ") + signalled + " of " + name
      else if (exitCode === 0)
        root.actionMessage = (root.pendingForceKill ? "Force-killed " : "Terminated ") + name
      else if (exitCode === 2)
        root.actionMessage = "Process identity changed; not signalling a reused PID"
      else
        root.actionMessage = "Could not manage process: " + root.clipPlain(actionError.text || "permission denied", 160)
      root.pendingProcess = null
      root.pendingTargets = []
      root.pendingForceKill = false
      afterActionRefresh.restart()
    }
  }

  Ui.KeyboardPanel {
    id: popup
    anchorItem: root.anchorItem
    bar: root.bar
    owner: root.barIdentity
    open: root.opened
    focusTarget: processListSection.searchInput
    contentWidth: fittedContentWidth(Style.space(540), Style.space(600))
    // Keep the card height stable. The splitter reallocates this fixed space
    // between the module grid and the process list.
    contentHeight: cappedContentHeight(Style.space(714) + root.processRowStride)

    Flickable {
      id: dashboardScroll
      anchors.fill: parent
      contentWidth: width
      contentHeight: dashboard.height
      clip: true
      interactive: false
      boundsBehavior: Flickable.StopAtBounds

      Item {
        id: dashboard
        width: dashboardScroll.width
        implicitHeight: dashboardColumn.implicitHeight
        height: Math.max(implicitHeight, dashboardScroll.height)

      ColumnLayout {
        id: dashboardColumn
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: Style.spacing.sm

        // Header. Its text starts where the tile text does and its last
        // icon ends where the tiles' corner icons do, so the header and
        // the grid share one set of edges.
        RowLayout {
          Layout.fillWidth: true
          Layout.leftMargin: Style.spacing.sm
          Layout.rightMargin: Style.spacing.xxs
          Layout.bottomMargin: Style.spacing.xxs
          spacing: Style.spacing.xxs

          ColumnLayout {
            Layout.fillWidth: true
            spacing: 1
            // The panel's title: one step above the tile headings, below
            // the tile values, so the readings stay the loudest thing.
            Text {
              Layout.fillWidth: true
              text: root.cpuModelShort() || "Vitals"
              color: root.barForeground
              font.family: Style.font.family
              font.pixelSize: Style.font.body
              font.weight: Font.DemiBold
              elide: Text.ElideRight
            }
            Text {
              text: root.uptime || "Collecting system data…"
              color: root.mutedText
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
            }
          }

          Ui.Button {
            visible: root.availableGpus.length > 1
            text: "GPU: " + root.gpuName
            fontSize: Style.font.caption
            tooltipText: "Switch monitored GPU"
            onClicked: root.cycleGpu()
          }
          Ui.Button {
            id: pollButton
            // Same caret as the tiles' expandable headings.
            text: root.pollIntervalShortLabel(root.pollInterval) + " ⌄"
            fontSize: Style.font.caption
            horizontalPadding: Style.spacing.xs
            verticalPadding: Style.spacing.xs
            foreground: root.mutedText
            selected: pollMenu.opened
            tooltipText: "Update interval"
            onClicked: pollMenu.opened ? pollMenu.close() : pollMenu.open()

            Popup {
              id: pollMenu
              parent: pollButton
              x: pollButton.width - width
              y: pollButton.height + Style.spacing.xxs
              width: Style.space(96)
              padding: Style.spacing.xxs
              modal: false
              focus: true
              closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutsideParent
              background: Ui.BorderSurface {
                color: Color.background
                borderSpec: Border.flat(Util.alpha(root.barForeground, 0.2), 1)
                radius: Style.cornerRadius
              }
              contentItem: Column {
                Repeater {
                  model: root.pollIntervalChoices
                  Ui.Button {
                    required property var modelData
                    width: pollMenu.availableWidth
                    leftAlign: true
                    text: root.pollIntervalShortLabel(modelData)
                    fontSize: Style.font.caption
                    selected: root.pollInterval === modelData
                    onClicked: {
                      root.setPollInterval(modelData)
                      pollMenu.close()
                    }
                  }
                }
              }
            }
          }
          Ui.Button {
            iconText: "󰑐"
            iconSize: Style.font.body
            horizontalPadding: Style.spacing.xs
            verticalPadding: Style.spacing.xs
            foreground: root.mutedText
            tooltipText: "Refresh now"
            onClicked: root.refreshNow()
          }
        }


        MetricTiles {
          root: root
          Layout.fillWidth: true
        }

        ProcessList {
          id: processListSection
          root: root
          Layout.fillWidth: true
        }
      }

      }
    }

    Ui.ConfirmDialog {
      id: confirmDialog
      anchors.fill: parent
      message: root.pendingActionPrompt()
      confirmText: root.pendingForceKill ? "Force kill" : "Terminate"
      onCanceled: {
        root.pendingProcess = null
        root.pendingTargets = []
        root.pendingForceKill = false
        opened = false
      }
      onConfirmed: root.applyProcessAction()
    }
  }
}
