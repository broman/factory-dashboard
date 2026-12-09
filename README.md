# Factory Operations Dashboard

A modular CC:Tweaked factory dashboard for Craftoria, Advanced Peripherals, and Applied Energistics 2. It renders local ME Bridge telemetry on the computer terminal and attached monitors.

## Features

- ME network status, internal AE energy buffer, and item, fluid, and chemical storage utilization.
- Active jobs and allocated memory from busy virtual crafting CPUs, including Advanced AE Quantum Computer CPUs. Reported coprocessors are summed without assuming unique physical resources.
- Configurable resource watchlist. Ingots show stored quantities; fluids and chemicals also show net change per minute and estimated depletion time.
- Five-second polling and five-minute linear regression using actual elapsed times. Trends require 60 seconds of valid history.
- Responsive layouts, automatic monitor text scale, and pagination only when needed. Touch or terminal arrow keys navigate pages; multiple pages also rotate automatically.
- Protected peripheral calls and explicit unavailable measurements. No machine control or bulk item/cell queries.

Fluid and chemical quantities use buckets. Crafting memory uses bytes. The energy display covers AE2's internal buffer, **not Applied Flux FE**. Net inventory changes do not measure gross production or consumption. Depletion estimates extrapolate the observed trend; crafting progress and completion times are not inferred.

## Requirements

In-game:

- CC:Tweaked computer with a locally accessible Advanced Peripherals ME Bridge.
- Optional advanced monitors connected directly or through a peripheral network.

Development host:

- Python 3, Lua 5.2, and `luac5.2`.
- Direct filesystem access to the designated ComputerCraft computer directory.

Tested integration versions: CC:Tweaked 1.120.2, Advanced Peripherals 0.8.1a, AE2 19.2.17, and Advanced AE 1.6.12 on Minecraft 1.21.1.

## Configure and test

Edit `src/config.lua` for resources and display settings.

```sh
lua5.2 tests/run.lua
luac5.2 -p src/*.lua src/lib/*.lua
```

The tests cover numeric units, irregular sampling, rolling history, missing measurements, crafting totals, responsive rendering, clipping, and full-screen layout.

## Deploy

Identify the computer using its in-game `id` command. Its directory is normally `<world>/computercraft/computer/<ID>`.

```sh
./deploy.py --target /path/to/world/computercraft/computer/0 --dry-run
./deploy.py --target /path/to/world/computercraft/computer/0
```

For repeated deployments, copy `deploy.example.json` to `deploy.local.json` and set the target there, or set `FACTORY_COMPUTER_DIR`. Command-line `--target` takes precedence. Local settings are ignored by Git.

Deployment validates syntax, runs tests, backs up the entire computer directory to `backups/`, and writes application files atomically. It installs `startup.lua` and modules under `/factory`. Existing unrelated programs are preserved; an unrelated `/factory` directory is rejected. The startup entry is replaced only after its backup and after all modules are written. `last-deployment.json` records the backup path and deployed hashes.

No Minecraft restart is required. On the designated computer, stop the current application with Ctrl+T, then run:

```text
factory/verify
reboot
```

This restarts only that ComputerCraft computer. Host filesystem edits are visible to new file reads, but already loaded Lua modules need the application restarted.

`/factory/verification.json` confirms filesystem/peripheral access. `/factory/runtime.json` records the latest real snapshot and measurement errors. These diagnostics and backups are excluded from Git.

## Rollback

Stop the dashboard. Use the backup referenced in `last-deployment.json` to restore the preceding `startup.lua` and application files. If no startup entry existed before installation, remove only the one installed by this application. Leave unrelated programs untouched. Restart only the computer application afterward.

## Source layout

| File | Responsibility |
| --- | --- |
| `src/startup.lua` | Computer entry point |
| `src/config.lua` | Watchlist and configuration |
| `src/dashboard.lua` | Collection schedule and events |
| `src/lib/me.lua` | Protected ME Bridge integration |
| `src/lib/history.lua` | Rolling regression |
| `src/lib/format.lua` | Numerical formatting |
| `src/lib/display.lua` | Terminal and monitor layouts |
| `src/lib/telemetry.lua` | Versioned local snapshot envelope |
| `src/verify.lua` | In-game deployment verification |
| `deploy.py` | Validated deployment and backup |

The `factory.telemetry` v1 envelope reserves an extension point for future collectors. Distributed networking and remote control are not implemented.
