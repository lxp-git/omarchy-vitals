# Vitals

Omarchy bar system monitor. Pin CPU, memory, network, and more side by side, then click the bar to open the dashboard.

Based on [niraletter/vitals](https://github.com/niraletter/vitals). This plugin is a drop-in replacement for the original `vitals` bar slot (`clonedFrom`). Enabling it swaps that slot and keeps the existing position and settings. It does not overwrite files under `/usr/share/omarchy` or the original plugin checkout. Removing it puts the original widget back.

![preview](preview.png)

## Install

```bash
omarchy plugin add https://github.com/lxp-git/omarchy-vitals.git --enable
```

You do not need to remove `vitals` yourself if it is already on the bar.

Restart the shell if the bar does not pick it up:

```bash
omarchy restart shell
```

## What this fork changes

| | Original | This fork |
| :--- | :--- | :--- |
| **Bar** | One pinned metric | Several at once, reserved-width slots |
| **Network / disk** | Down or read only | Down + up, read + write |
| **Hover preview** | Always on | Off by default (`barTooltip: true` to restore) |
| **Middle-click tile** | Replaces the pin | Toggles that metric on the bar |

## Configuration

Edit the `lxp.vitals` entry in `~/.config/omarchy/shell.json`:

```json
{
  "id": "lxp.vitals",
  "barMetric": "cpu",
  "barMetrics": ["cpu", "memory", "network"],
  "barTooltip": false,
  "cpuCoreViewMode": "bar",
  "gpuGraphEnabled": true,
  "moduleGraphEnabled": {
    "cpu": false,
    "memory": false
  },
  "moduleGridHeight": 300,
  "processListHeight": 255,
  "pollIntervalMs": 3000,
  "storageMount": "/"
}
```

**Options:**
- `barMetrics`: metrics to show on the bar (`cpu`, `memory`, `network`, `disk`, `gpu`, `storage`). Middle-click a dashboard tile to toggle one.
- `barMetric`: fallback when `barMetrics` is missing (original single-pin configs still work).
- `barTooltip`: `false` (default) hides the hover preview. Set `true` to show it. The preview prefers IPv4 so a long IPv6 address does not stretch the bubble.
- `cpuCoreViewMode`: `bar`, `fill`, or `spark`
- `pollIntervalMs`: 500–15000 ms (default 3000)
- `processCpuScale`: `"machine"` (default) shows process CPU as a share of the whole machine, matching the CPU tile. `"core"` shows a share of one core, like `top`. Also switched from the CPU column header on hover.
- `processGroupByName`: `true` shows processes with the same name as one row (default `false`). Also toggled with **Group by name** above the process list.
- `storageMount`: mount point the storage metric reports, e.g. `"/home"` (default `"/"`). Falls back to `/` when that mount is not found. You can also pick it from the dashboard: hover the storage tile, click the disk icon, then click a mount.

## Controls

| Context | Action | Result |
| :--- | :--- | :--- |
| **Bar** | Left-click | Open/close dashboard |
| | Middle-click | Refresh |
| **Dashboard** | Left-click tile | Expand/collapse |
| | Hover a tile | Shows its actions: pin to bar (stays visible while pinned; at least one stays pinned), show/hide graph, and on storage, choose the mount |
| | Hover per-core load | Shows a button to switch the core view (bars, fill, graph) |
| | Hover CPU / memory column header | Shows a switch: CPU per machine or per core, memory RSS or PSS |
| | Expand a process | Terminate, force kill, or show its process tree |
| | Middle- / right-click tile | Shortcuts for pin and graph (storage: mount list) |
| | Click the interval (e.g. **0.5 s ▾**) | Choose how often the dashboard updates |
| | Click **↻** | Refresh now |

Process list, GPU switching, and layout split follow the original plugin.

### Grouping processes

**Group by name** turns processes that share a name into one row, such as `clang++  ×32`, with their combined CPU and memory. Expand a group to see each process, terminate one, or terminate or force kill them all.

Adding up RSS would count shared libraries once per process. In RSS mode a group's memory is shown as `≈`: each process's private memory plus the largest shared amount once, which lands close to the PSS total. Switch the memory column to PSS (hover its header) for an exact total.

## Updating and removing

```bash
omarchy plugin update lxp.vitals
omarchy plugin disable lxp.vitals
omarchy plugin enable lxp.vitals
omarchy plugin remove lxp.vitals --yes
```

Disabling or removing this plugin restores the original `vitals` widget to the same bar slot when that plugin is still installed.

## Dependencies

- [Omarchy](https://omarchy.org/) with Quickshell
- Standard Linux procfs/sysfs (`/proc`, `/sys`)
- Optional: `/usr/bin/nvidia-smi` or `/usr/bin/intel_gpu_top` (`intel-gpu-tools`) for GPU details

No extra packages, D-Bus services, or privileged helpers. Optional Intel GPU usage reads `/usr/bin/intel_gpu_top` only. This plugin does not install packages or change file capabilities. External tools run from `/usr/bin` in a cleared environment and a dedicated process group, with timeouts, output caps, and TERM then KILL teardown.

## License

MIT. Original work by [niraletter](https://github.com/niraletter/vitals).
