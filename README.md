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

### Moving from `lxp.vitals`

Version 1.2.0 changed the plugin ID from `lxp.vitals` to `xuanping.vitals`. An updated copy of the old one no longer matches its bar entry and disappears, so remove it and install again:

```bash
omarchy plugin remove lxp.vitals --yes
omarchy plugin add https://github.com/lxp-git/omarchy-vitals.git --enable
```

Settings kept under the `lxp.vitals` entry in `shell.json` need to be copied to the new one.

## What this fork changes

| | Original | This fork |
| :--- | :--- | :--- |
| **Bar** | One pinned metric | Several at once, reserved-width slots |
| **Network / disk** | Down or read only | Down + up, read + write |
| **Hover preview** | Always on | Off by default (`barTooltip: true` to restore) |
| **Middle-click tile** | Replaces the pin | Toggles that metric on the bar |

## Configuration

Edit the `xuanping.vitals` entry in `~/.config/omarchy/shell.json`:

```json
{
  "id": "xuanping.vitals",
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
  "pollIntervalMs": 3000
}
```

**Options:**
- `barMetrics`: metrics to show on the bar (`cpu`, `memory`, `network`, `disk`, `gpu`, `storage`). Middle-click a dashboard tile to toggle one.
- `barMetric`: fallback when `barMetrics` is missing (original single-pin configs still work).
- `barTooltip`: `false` (default) hides the hover preview. Set `true` to show it. The preview prefers IPv4 so a long IPv6 address does not stretch the bubble.
- `cpuCoreViewMode`: `bar`, `fill`, or `spark`
- `pollIntervalMs`: 500–15000 ms (default 3000)

## Controls

| Context | Action | Result |
| :--- | :--- | :--- |
| **Bar** | Left-click | Open/close dashboard |
| | Middle-click | Refresh |
| **Dashboard** | Left-click tile | Expand/collapse |
| | Middle-click tile | Pin or unpin on the bar (at least one stays) |
| | Right-click tile | Toggle sparkline (CPU, memory, network, disk, GPU) |
| | Click **−** / **+** | Slow down or speed up polling |
| | Click **↻** | Refresh now |

Process list, GPU switching, and layout split follow the original plugin.

## Updating and removing

```bash
omarchy plugin update xuanping.vitals
omarchy plugin disable xuanping.vitals
omarchy plugin enable xuanping.vitals
omarchy plugin remove xuanping.vitals --yes
```

Disabling or removing this plugin restores the original `vitals` widget to the same bar slot when that plugin is still installed.

## Dependencies

- [Omarchy](https://omarchy.org/) with Quickshell
- Standard Linux procfs/sysfs (`/proc`, `/sys`)
- Linux 6.9 and util-linux 2.42 or newer (`getino`, `kill`) to end a process; Omarchy ships both
- Optional: `/usr/bin/nvidia-smi` or `/usr/bin/intel_gpu_top` (`intel-gpu-tools`) for GPU details

No extra packages, D-Bus services, or privileged helpers. Optional Intel GPU usage reads `/usr/bin/intel_gpu_top` only. This plugin does not install packages or change file capabilities. External tools run from `/usr/bin` in a cleared environment and a dedicated process group, with timeouts, output caps, and TERM then KILL teardown.

## License

MIT. Original work by [niraletter](https://github.com/niraletter/vitals).
