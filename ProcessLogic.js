.pragma library

var PROCESS_SCAN_LIMIT = 400
var MAX_ARGS_LENGTH = 512

function instantProcessCpuPercent(pid, utime, stime, deltaSystem, coreCount, previousProcessCpu) {
  var jiffies = (Number(utime) || 0) + (Number(stime) || 0)
  var key = String(pid)
  var previous = previousProcessCpu[key]
  if (deltaSystem > 0 && previous) {
    var deltaProc = jiffies - previous.jiffies
    var cpu = previous.cpu || 0
    if (deltaProc >= 0)
      cpu = 100 * Math.max(1, coreCount) * deltaProc / deltaSystem
    previousProcessCpu[key] = { jiffies: jiffies, cpu: cpu }
    return { cpu: Math.max(0, cpu), previousProcessCpu: previousProcessCpu }
  }
  if (!previous)
    previousProcessCpu[key] = { jiffies: jiffies, cpu: 0 }
  return {
    cpu: previous ? Math.max(0, Number(previous.cpu) || 0) : 0,
    previousProcessCpu: previousProcessCpu
  }
}

// Fields per row: pid, ppid, user, utime, stime, starttime, rss, sharedKB,
// comm, args. sharedKB is resident memory that can be shared with other
// processes (file-backed and shmem pages, from /proc/<pid>/statm).
// PSS is not read here: it makes the kernel walk every process's memory map
// (hundreds of ms per call). buildProcessPssScript reads it separately.
function buildProcessRefreshScript(limit) {
  var maxRows = Math.max(64, Number(limit) || PROCESS_SCAN_LIMIT)
  return ""
    + "cpu_total=$(/usr/bin/awk '/^cpu / { s=0; for (i=2; i<=NF; i++) s+=$i; print s; exit }' /proc/stat); "
    + "core_count=$(/usr/bin/grep -c '^cpu[0-9]' /proc/stat); "
    + "/usr/bin/printf '__CPU__\\t%s\\t%s\\n' \"$cpu_total\" \"${core_count:-1}\"; "
    + "/usr/bin/ps -eo pid=,ppid=,user:64=,rss=,comm=,args= --delimiter $'\\t' --no-headers --sort=-rss | /usr/bin/head -n " + maxRows + " | "
    + "/usr/bin/awk -F '\\t' -v page_kb=$(( $(/usr/bin/getconf PAGESIZE) / 1024 )) '"
    + "function read_shared(pid,   f, line, b) {"
    + "  f=\"/proc/\" pid \"/statm\";"
    + "  if ((getline line < f) <= 0) { close(f); return 0 }"
    + "  close(f); split(line, b, \" \"); return b[3] * page_kb"
    + "}"
    + "function read_stat(pid) {"
    + "  f=\"/proc/\" pid \"/stat\";"
    + "  if ((getline line < f) <= 0) { close(f); return 0 }"
    + "  close(f);"
    + "  if (match(line, /\\) /) == 0) return 0;"
    + "  rest=substr(line, RSTART+2); n=split(rest, a, \" \"); if (n < 20) return 0;"
    + "  utime=a[12]; stime=a[13]; starttime=a[20]; return 1"
    + "}"
    + "{"
    + "  pid=$1; if (pid == \"\") next;"
    + "  if (!read_stat(pid)) next;"
    + "  args=$6; for (i=7; i<=NF; i++) args=args \" \" $i;"
    + "  if (length(args) > " + MAX_ARGS_LENGTH + ") args=substr(args, 1, " + MAX_ARGS_LENGTH + ");"
    + "  printf \"%s\\t%s\\t%s\\t%s\\t%s\\t%s\\t%s\\t%s\\t%s\\t%s\\n\", pid, $2, $3, utime, stime, starttime, $4, read_shared(pid), $5, args"
    + "}'"
}

// Prints "pid<TAB>pssKB" for the largest processes by RSS.
function buildProcessPssScript(limit) {
  var maxRows = Math.max(64, Number(limit) || PROCESS_SCAN_LIMIT)
  return ""
    + "/usr/bin/ps -eo pid= --no-headers --sort=-rss | /usr/bin/head -n " + maxRows + " | "
    + "/usr/bin/awk '{"
    + "  f=\"/proc/\" $1 \"/smaps_rollup\"; pss=\"\";"
    + "  while ((getline line < f) > 0) if (line ~ /^Pss:/) { split(line, a, \" \"); pss=a[2]; break }"
    + "  close(f);"
    + "  if (pss != \"\") printf \"%s\\t%s\\n\", $1, pss"
    + "}'"
}

function compareProcesses(left, right, sortKey, ascending) {
  if (sortKey === "name") {
    var leftName = String(left.command || "").toLowerCase()
    var rightName = String(right.command || "").toLowerCase()
    if (leftName !== rightName) return ascending ? (leftName < rightName ? -1 : 1) : (leftName > rightName ? -1 : 1)
    return ascending ? left.pid - right.pid : right.pid - left.pid
  }
  if (sortKey === "cpu") {
    var cpuDelta = (Number(right.cpu) || 0) - (Number(left.cpu) || 0)
    if (cpuDelta !== 0) return ascending ? -cpuDelta : cpuDelta
    return (Number(right.memoryKB) || 0) - (Number(left.memoryKB) || 0)
  }
  if (sortKey === "pid") {
    if (left.pid === right.pid) return 0
    return ascending ? left.pid - right.pid : right.pid - left.pid
  }
  var memoryDelta = (Number(right.memoryKB) || 0) - (Number(left.memoryKB) || 0)
  if (memoryDelta !== 0) return ascending ? -memoryDelta : memoryDelta
  return (Number(right.cpu) || 0) - (Number(left.cpu) || 0)
}
