<div align="center">

# Vesper

**Ultra-fast, lightweight native Windows 11 & WSL2 terminal workspace written in [Blood](https://github.com/anomalyco/blood).**

**[Landing Page](https://nethangabrielb.github.io/Vesper/)** · **[v0.2.0 Release](https://github.com/nethangabrielb/Vesper/releases/tag/v0.2.0)** · **[Benchmarks](docs/BENCHMARKS.md)**

[![Platform](https://img.shields.io/badge/platform-Windows%2011%20x64%20%2B%20WSL2-0078D6?style=flat-square)](#installation)
[![Blood Toolchain](https://img.shields.io/badge/Blood-0.0.27%20(pre--1.0)-B91C1C?style=flat-square)](#toolchain-compatibility-notice)
[![Runtime Size](https://img.shields.io/badge/runtime-11.4%20MiB%20%7C%205.6%20MiB%20ZIP-16A34A?style=flat-square)](#measured-benchmarks--competitor-comparison)
[![Idle Memory](https://img.shields.io/badge/idle%20RAM-34.9%20MiB%20Private%20WS-16A34A?style=flat-square)](#measured-benchmarks--competitor-comparison)
[![Minimized RAM](https://img.shields.io/badge/minimized-2.76%20MiB%20WS-16A34A?style=flat-square)](#measured-benchmarks--competitor-comparison)
[![Cold Startup](https://img.shields.io/badge/cold%20start-513%20ms%20(2x%20vs%20WT)-16A34A?style=flat-square)](#measured-benchmarks--competitor-comparison)
[![ANSI Throughput](https://img.shields.io/badge/ANSI%20throughput-77.7%20MiB%2Fs-16A34A?style=flat-square)](#measured-benchmarks--competitor-comparison)
[![Prompt Overhead](https://img.shields.io/badge/prompt%20%2B%20echo-0.32%20ms-16A34A?style=flat-square)](#measured-benchmarks--competitor-comparison)
[![License: MIT](https://img.shields.io/badge/license-MIT-2563EB?style=flat-square)](LICENSE)

*Hardware Direct3D 12 + ClearType rendering, direct Linux PTY over WSL2, Crimson Studio workspaces, interactive Git, file preview, privacy-preserving command history, resource telemetry, approval-gated MCP relay, and first-class AI coding harness support — in an 11.4 MiB native runtime with 513 ms cold start, 0.00% idle CPU, 2.76 MiB minimized RAM, and zero Electron.*

</div>

---

> [!WARNING]
> **Toolchain Compatibility Notice (Blood `0.0.27`):**  
> Vesper `0.2.0` is built, linted, and verified specifically with **Blood `0.0.27`** (pinned in [`workspace.blood`](workspace.blood) and [`build.ps1`](build.ps1)). Because Blood is pre-1.0 and actively evolving, other Blood versions may require language or `ui` package updates.

---

## Visual Tour

All screenshots below are real 2× frames rendered directly by Vesper `0.2.0`'s native Direct3D 12 + DirectWrite engine with the bundled **JetBrains Mono** static font family (`Vesper.exe --demo --screenshot`):

![Vesper 0.2.0 Terminal](docs/screenshots/terminal.png)

<details>
<summary><strong>More views: Split Panes, Artery Command Palette, and Marrow Settings</strong></summary>

#### Split Panes & Multi-Tab Workspaces (`Studio`)
![Vesper Split Panes](docs/screenshots/splits.png)

#### Universal Command Palette (`Artery` — `Ctrl+Shift+P`)
![Vesper Command Palette](docs/screenshots/palette.png)

#### Live Configuration & Appearance (`Marrow`)
![Vesper Settings](docs/screenshots/settings.png)

</details>

---

## Complete Feature Set — 12 Native Subsystems, Zero Browser Engine

Vesper is a standalone native Windows executable paired with Blood-native Windows and WSL2 Linux helpers — **not** an Electron app, browser wrapper, or shell theme.

### 1. Heart — Native Terminal Engine & Direct3D 12 Renderer
- **Hardware D3D12 + DirectWrite ClearType:** Crisp subpixel-antialiased text, optional Windows 11 Glass/Mica translucency, and direct opaque `UI_WIN_SURFACE_HWND` (`FLIP_SEQUENTIAL`, `DXGI_ALPHA_MODE_IGNORE`) rendering when opaque.
- **Unified Dynamic Glyph Atlas:** Single `512 → 1024 → 2048` `R8G8B8A8_UNORM` atlas with hardware D3D12 SRV `A→R` swizzle for grayscale glyphs and a `256 KiB` reusable upload strip (no fixed 60 MiB dual atlases).
- **Ultra-Low-Latency Frame Pipeline:** `ID3D12PipelineLibrary` on-disk PSO cache, L1 pre-baked 95-glyph ASCII monospace fast-path with automatic ligature fallback (`-40%` text CPU), `Present1` dirty-rect submission, one-shot `DXGI_PRESENT_ALLOW_TEARING` for urgent keystrokes and Command Palette, and retained chrome subtree memoization.
- **Complete VT500 / Modern Terminal Rendering:** SIMD VT parser, 24-bit truecolor + ANSI 16/256, curly/double/dotted/dashed colored underlines, procedural cell art (box drawing, block elements, Powerline, Braille sparklines), full Unicode + CJK + color emoji, Kitty graphics / inline image rendering, lazy `alt` screen allocation, and idle **Zstd cold scrollback compression**.
- **Minimized Resource Eviction:** Minimizing Vesper for 5 seconds evicts pageable GPU residency (`ID3D12Device::Evict`) and trims the working set to **`2.76 MiB`** live (`0.56 MiB` demo) with instant `MakeResident` restore.
- **Lazy UI Automation:** Native Windows UIA COM provider attaches on demand only when an assistive technology client connects (`uiautomationcore.dll` never loads at idle startup).

### 2. Cortex — First-Class AI Coding Harness Host
- **Native Launcher & Session Support:** Built-in discovery and launch workflows for **`omp`**, **`pi`**, **`opencode`**, **`claude`**, **`codex`**, **`agy`**, **`gemini`**, and **`aider`** (including Claude Code & Codex session resume).
- **Full Agent Protocol Fidelity:** DEC 2026 synchronized output pre-scan, CSI-u / Kitty keyboard protocol, `Shift+Enter`, `Ctrl+J`, 256 KiB bracketed paste integrity, SGR mouse reporting, `OSC 7501` agent activity & notification states, and clean shell return.
- **Agent-Safe Input & Isolation:** Context-aware `Alt+Arrow` routing (passes through to readline/Aider/Pi on single-pane tabs; navigates split panes when split), automatic `OSC 133;D` & `OSC 7501;state=clear` leaked-mode reset after crashes, and bounded `2 ms / 64 KiB` background-tab VT budgets with zero off-screen GPU submits.

### 3. Plasma — Crimson Design System & Typography
- **Curated Dark & Light Themes:** Crimson, Blood Dark, Blood Light, Ayu Dark/Mirage, Catppuccin (Frappe/Macchiato/Mocha), Dracula, Everforest, Flexoki, GitHub Dark, Gruvbox Dark, Kanagawa Dragon, and more.
- **Bundled Static JetBrains Mono (`SIL OFL 1.1`):** `Regular`, `Bold`, `Italic`, and `BoldItalic` TTFs ship inside the runtime and load privately into Vesper's DirectWrite collection with true italic rendering and ligature support — zero system font installation needed.
- **Visual Controls:** Adjustable background opacity, translucent Glass/Mica toggle, inactive pane dimming, custom cursor shapes (`bar`, `block`, `underline`), and live HLSL shader reload.

### 4. Studio — Workspaces, Tabs, Panes & Modes
- **Multi-Window, Multi-Tab & Split Panes:** Horizontal/vertical splits, pane zoom, per-pane working-directory tracking, and single-instance warm window handoff (`~150 ms` new window; opt out via `--isolated` or `VESPER_ISOLATED=1`).
- **Focused Ergonomics:** **Studio**, **Focus**, **Zen**, **Void**, and global-hotkey **Quick Terminal** modes.
- **Navigation & Terminal Productivity:** Find-in-scrollback (`Ctrl+Shift+F`), shell prompt jumping (`Ctrl+Shift+Up/Down`), clickable `OSC 8` hyperlinks and `file:line` paths, copy-on-select, and optional **`tmux`-backed persistent sessions** (detach/reattach across restarts).

### 5. Artery — Universal Command Palette (`Ctrl+Shift+P`)
- **Single-Frame Instant Open (`33.8 ms` p50):** Cached workspace/project indexing and fuzzy search over commands, tabs, panes, projects, AI agents, Git actions, and settings with zero synchronous disk stalls.

### 6. Vein — File Explorer & Syntax-Highlighted Previews
- **Fast Repository Navigation:** `.gitignore`-aware fuzzy file search via `git ls-files -z` (with bounded fallback walker), O(1) Git status badges, and paginated directory browsing.
- **Safe File Operations & Rich Previews:** Confirmation-gated create, mkdir, rename, move, and delete; symlink refusal; binary detection; inline PNG/image preview; and syntax-highlighted code viewer.

### 7. Clot — Interactive Git Integration
- **Full Local & Remote Workflow:** Status overview, staged/unstaged/untracked diffs, stage/unstage, commit, branch list/create/switch, worktree creation (auto-`cd` into new worktree), stash create/list/show/apply, commit history & inspection, fetch/pull/push, conflict inspection/resolution, and native Git `fsmonitor` compatibility.

### 8. Echo — Privacy-Preserving Command History & Suggestions
- **Zero-Subprocess Prompt Hooks (`0.32 ms/prompt`):** Pure-shell command recording and cached per-project inline suggestions across **Bash**, **Zsh**, and **Fish** (`153×` faster than `0.1.0`).
- **Privacy & Security by Design:** Strict `0700` dir / `0600` file permissions, symlink refusal, leading-space and control-character command exclusion, pinned favorites, fuzzy search, and automatic 2 MiB log rotation.

### 9. Pulse — Windows & WSL2 Resource Telemetry
- **Dual-Side Live Monitoring:** Native zero-subprocess Linux `/proc` overview (CPU, memory, disk, network, load, tasks), foreground pane CPU & RSS isolation (`pulse.pane`), cached-delta Windows host CPU/memory stats (`vesper-pulse.exe`), top process search, and confirmation-gated process termination.

### 10. Stasis — Workspace Persistence & Recovery
- **Atomic Layout Persistence:** Save and restore multi-tab/multi-pane workspaces, named project layouts, and direct zero-throwaway startup recovery.

### 11. Marrow — Configuration & Live Settings
- **Visual Settings + TOML Hot-Reload:** Interactive Appearance, Text, Terminal, Behavior, and Shortcuts tabs backed by TOML configuration with event-driven `FindFirstChangeNotificationW` live reload (0 Hz polling), Ghostty config detection, and full CLI options (`--demo`, `--ws`, `--cmd`, `--dir`, `--config`, `--light`/`--dark`, `--cols`/`--rows`, `--screenshot`, `--isolated`, `--version`).

### 12. Native WSL2 Transport & Approval-Gated MCP Relay
- **Event-Driven Direct Linux PTY (`vesper-pty`):** Overlapped Win32 named pipes (`WaitForMultipleObjects`, `0 Hz` idle), Linux `pidfd_open` zero-poll reaping, coalesced 64 KiB framing with optimistic immediate writes (4 syscalls/keystroke), `exec "$bin"` shell handoff (`-1` idle `bash` process per tab), `vesper-pty --mux` 3-lane priority multiplexer, ConPTY fallback mode, and remote WebSocket PTY (`--ws` with `--auth-env`).
- **Optional MCP Server (`vesper-relay.exe`):** Exposes `open_tab`, `inspect_workspace`, `git_diff`, `create_worktree`, `navigate_file`, and `attention` over stdio MCP — **every single request requires individual human approval inside Vesper within 60 seconds**.

---

## Measured Benchmarks & Competitor Comparison

> **Measurement discipline:** Every local figure below was measured directly on **Windows 11 x64 (`Build 26300`)**, **Intel Core i5-13420H (12 threads)**, **Intel UHD Graphics + NVIDIA GeForce RTX 4050 Laptop GPU**, **WSL2 Ubuntu (`6.18.58.1-microsoft-standard-WSL2`)**. Local same-machine measurements and external published competitor benchmarks are strictly separated. Full trial-by-trial tables, per-process breakdowns, and reproduction commands are in [**docs/BENCHMARKS.md**](docs/BENCHMARKS.md).

### 1. Live Same-Machine Head-to-Head (Windows 11 + WSL2 Ubuntu)

Measured live on this exact same laptop against the same warm **Ubuntu WSL2** distro (`Vesper 0.2.0`, `Vesper 0.1.0`, `Windows Terminal`, `WezTerm 20261223 nightly`, `Rio v0.6.1`, and `Alacritty v0.17.0` — see [docs/BENCHMARKS.md](docs/BENCHMARKS.md) for the complete 7-terminal dataset including `conhost.exe` and per-process breakdowns):

| Benchmark (Live Ubuntu WSL2 Shell) | **Vesper 0.2.0** | Vesper 0.1.0 | **Windows Terminal** | **WezTerm `20261223`** | **Rio `v0.6.1`** | **Alacritty `v0.17.0`** |
|---|---:|---:|---:|---:|---:|---:|
| **50,000-Line 256-Color ANSI Throughput** | **`57.1 ms` (`77.7 MiB/s`)** | `76.2 ms` (`58.2 MiB/s`) | `62.1 ms` (`71.4 MiB/s`) | `72.0 ms` (`61.6 MiB/s`) | `287.3 ms` (`15.4 MiB/s`) | — |
| **Minimized (6.5 s) RAM** *(Main WS / PrivWS)* | **`2.76` / `1.98 MiB`** | `160.4` / `87.8 MiB` | `115.5` / `38.1 MiB` | `94.6` / `50.9 MiB` | `209.1` / `129.1 MiB` | `106.6` / `73.4 MiB` |
| **Minimized (6.5 s) Full Tree** *(incl. WSL)* | **`53.99` / `8.55 MiB`** | `211.6` / `94.4 MiB` | `170.5` / `45.5 MiB` | `150.0` / `58.4 MiB` | `261.3` / `135.8 MiB` | `161.9` / `80.9 MiB` |
| **Command Palette `Ctrl+Shift+P`** (`p50` / `p95`)* | **`33.8` / `56.1 ms`** | `34.8` / `65.0 ms` | `63.0` / `184.3 ms` | `40.7` / `100.4 ms` | N/A | N/A |
| **Cold Startup** (`p50` / `min`) | **`513.0` / `497.6 ms`** | `1,087.4` / `985.8 ms` | `1,032.0` / `938.5 ms` | `803.4` / `695.6 ms` | `1,206.6` / `1,158.3 ms` | `383.0` / `362.6 ms` *(single pane)* |
| **Warm New Window** (`P1-9` IPC) | **`150.3 ms`** (`0.35 ms` IPC) | Cold only | *(new host)* | Mux / daemon | Cold only | `alacritty msg` |
| **Idle Private Working Set** *(Main / Full Tree)* | **`34.94` / `41.51 MiB`** | `84.35` / `90.91 MiB` | `28.10` / `35.37 MiB` | `38.35` / `45.77 MiB` | `129.89` / `136.50 MiB` | `45.21` / `52.57 MiB` |
| **Idle CPU** *(4 s, 12 logical cores)* | **`0.0000%`** | `0.0651%` | `0.0000%` | `0.0000%` | `0.0325%` | `0.0000%` |
| **Disk Footprint** *(Complete Runtime / ZIP)* | **`11.4` / `5.6 MiB`** *(incl. fonts)* | `9.3` / `4.6 MiB` | OS built-in | `191.9` / `67.5 MiB` | `24.1` / `12.0 MiB` | `5.7 MiB` *(no tabs/tools)* |
| **Bash Prompt + Echo** (`HISTORY=1 SUGGEST=1`) | **`0.32 ms/prompt`** | `49.02 ms/prompt` | N/A | N/A | N/A | N/A |

*\*Desktop `BitBlt` palette latency includes probe cadence (`9.1–15.1 ms`). Vesper `0.2.0` cold startup uses its `163 KiB` on-disk `ID3D12PipelineLibrary` PSO cache (`n=5`: `497.6–526.6 ms`; first-ever uncached launch: `884.9 ms`).*

**Why Vesper 0.2.0 stands out:**
- **#1 in colored ANSI streaming (`77.7 MiB/s`):** Faster than **Windows Terminal (`71.4 MiB/s`)**, **WezTerm (`61.6 MiB/s`)**, **Rio (`15.4 MiB/s`, `5.03×` faster)**, and **legacy `conhost` (`8.0 MiB/s`, `9.67×` faster)**.
- **#1 in minimized memory (`2.76 MiB` WS / `1.98 MiB` Private WS):** **34.3× lighter than WezTerm**, **38.6× lighter than Alacritty**, **41.8× lighter than Windows Terminal**, and **75.8× lighter than Rio**.
- **#1 in Command Palette responsiveness (`33.8 ms` p50 / `56.1 ms` p95):** **1.87× faster median / 3.28× faster p95 than Windows Terminal** and faster than **WezTerm (`40.7 / 100.4 ms`)**.
- **Lowest idle Private WS of every cross-platform GPU terminal tested (`34.94 MiB`):** Lighter than **WezTerm (`38.35 MiB`)**, **Alacritty (`45.21 MiB`)**, and **Rio (`129.89 MiB`, `3.7×` lighter)** — while bundling all 12 workspace subsystems — and lighter Total WS than Windows Terminal (`100.29` vs `102.64 MiB`).
- **1.57×–2.35× faster cold startup than WezTerm, Windows Terminal, and Rio (`513.0 ms` p50)** plus **`150.3 ms`** warm second windows and **`0.0000%` idle CPU**.
- **51.5% lower live keystroke latency vs Vesper `0.1.0`** (`53.9 → 26.2 ms` p50, `17.0 ms` min, `36.5 ms` p95 — **1.59× faster than WezTerm** `41.6 ms` and faster than **Rio** `28.3 ms`).
- **16.8× smaller disk footprint than WezTerm (`11.4` vs `191.9 MiB`) and 2.1× smaller than Rio (`24.1 MiB`),** even with 4 static JetBrains Mono TTFs bundled.

### 2. Project Hemoglobin (`0.1.0` → `0.2.0`) Controlled Engine Suite (`bench/hemoglobin_bench.py`)

Measured under isolated deterministic `--demo` scenes (`n=5` runs, eliminating WSL/shell variance):

| Controlled Scenario / Microbenchmark | Vesper `0.1.0` | **Vesper `0.2.0`** | Improvement |
|---|---:|---:|---:|
| `Vesper.exe` Binary Size (`--opt 3 --lto thin`) | `7.24 MiB` | `7.71 MiB` | `<15 MB` target met |
| `hw_default_100x30` **Private WS** | `90.71 MiB` | **`43.06 MiB`** | **`-52.5%` (`-47.65 MiB`)** |
| `hw_default_100x30` Total WS / Private Commit | `173.82` / `216.46 MiB` | **`118.08` / `146.66 MiB`** | **`-55.74` / `-69.80 MiB`** |
| `hw_default_100x30` GPU WC Upload Commit / WS | `31.79` / `24.27 MiB` | **`10.76` / `1.96 MiB`** | **`-66.2%` / `-91.9%`** |
| `hw_small_40x10` Total WS / Private WS | `156.30` / `87.74 MiB` | **`103.58` / `38.34 MiB`** | **`-52.72` / `-49.40 MiB`** |
| `hw_large_180x50` Total WS / PrivWS / Commit | `203.84` / `95.29` / `243.97 MiB` | **`133.14` / `41.17` / `154.18 MiB`** | **`-70.70` / `-54.12` / `-89.79 MiB`** |
| `hw_minimized_6s` Total WS / Private WS | `174.36` / `90.70 MiB` | **`0.56` / `0.49 MiB`** | **`-99.7%` (`-173.80 MiB`)** |
| `warp_100x30` Total WS / PrivWS / Commit | `66.70` / `28.86` / `125.12 MiB` | **`58.69` / `25.61` / `55.22 MiB`** | **`-8.01` / `-3.25` / `-69.90 MiB`** |
| Cold `windowed_hw` HWND ready (`p50`) | `103.4 ms` | **`51.8 ms`** | **`-50.0%`** |
| Cold `windowed_hw` uncloaked (`p50` / `min`) | `2,356.7` / `804.2 ms` | **`684.7` / `661.4 ms`** | **`-1,672.0` / `-142.8 ms`** |
| Cold `windowed_warp` uncloaked (`p50` / `min`) | `269.8` / `203.6 ms` | **`230.9` / `153.2 ms`** | **`-38.9` / `-50.5 ms`** |
| `headless_hw` (`p50` / `min`) | `677.3` / `554.6 ms` | **`544.9` / `527.4 ms`** | **`-132.4 ms`** |
| `headless_warp` (`p50` / `min`) | `987.2` / `966.6 ms` | **`245.0` / `235.0 ms`** | **`4.03× faster`** |
| Single-Instance Warm IPC (`spawn + pipe + wake`, `n=5`) | N/A | **`36.55 ms` min / `40.16 ms` p50** (`0.35 ms` send) | **`<75 ms` warm target met** |
| DirectWrite ASCII text CPU (`smoke_win`) | `855 µs` avg | **`513 µs` avg** | **`-40.0%`** |
| `uiautomationcore.dll` loaded at startup | Yes | **No** *(lazy COM attach)* | **Zero idle UIA overhead** |
| Linux helper processes per idle WSL2 tab | 3 (`pty` + `launch.sh` + shell) | **2** (`pty` + shell via `exec`) | **`-1` bash process/tab** |

### 3. Cross-Ecosystem Competitor Comparison (Local + Upstream/External)

> **Note:** Entries marked *(local)* were measured on this Windows 11 laptop above; entries marked *(upstream / external)* reflect verified upstream source code and published cross-platform benchmarks (see [docs/BENCHMARKS.md](docs/BENCHMARKS.md) for primary sources) and are **not** claimed as same-machine Windows measurements.

| Terminal | Language & Renderer | Idle RAM | Minimized GPU Eviction | Warm / Daemon Launch | Scrollback Compression | Native WSL2 Workspace (Git / Files / Echo / Pulse) |
|---|---|---:|---|---|---|---|
| **Vesper 0.2.0** *(local)* | **Blood 0.0.27** · Native D3D12 + DirectWrite ClearType | **`34.9 MiB` PrivWS** (`100.3 MiB` Total WS)* | **Yes (`2.76 MiB` WS / `0.56 MiB` demo)** | **Yes** (`150.3 ms` window / `0.35 ms` IPC) | **Zstd cold pages** + lazy alt-screen | **Built-in** (Direct WSL PTY + muxd, Vein, Clot, Echo, Pulse, Cortex, MCP) |
| **Windows Terminal** *(local)* | C++ / WinUI · D3D11 AtlasEngine | `28.1 MiB` PrivWS (`102.6 MiB` Total WS) | No (`115.5 MiB` WS) | Shared window option | VirtualAlloc commit-on-demand | Tabs/splits/palette only |
| **Alacritty `v0.17.0`** *(local)* | Rust · OpenGL 3.3 | `45.2 MiB` PrivWS (`78.3 MiB` Total WS) | No (`106.6 MiB` WS) | `alacritty msg create-window` | Ring buffer (uncompressed) | Minimalist single-pane terminal |
| **WezTerm `20261223`** *(local)* | Rust · `wgpu` / OpenGL | `38.4 MiB` PrivWS (`78.9 MiB` Total WS; `191.9 MiB` disk) | No (`94.6 MiB` WS) | `wezterm-mux-server` | `ClusteredLine` packing | Built-in mux & Lua scripting |
| **Rio `v0.6.1`** *(local)* | Rust · Sugarloaf (`wgpu`) | `129.9 MiB` PrivWS (`209.8 MiB` Total WS) | No (`209.1 MiB` WS) | Multi-window | LZ4 compressed scrollback | Tabs/splits only |
| **Ghostty** *(upstream)* | Zig · Metal / OpenGL *(Linux/macOS; Windows WIP)* | ~30–65 MiB *(macOS/Linux)* | Yes (`releaseGpuResources`) | Single-process multi-window | Background LZ4 pages | Native tabs/splits only |
| **Kitty** *(upstream)* | Python + C · OpenGL 3.3 *(Linux/macOS)* | ~80–100 MiB *(Python + GL)* | No | `--single-instance` C launcher | On-demand history buffer | Kittens ecosystem (not native Windows) |
| **Foot** *(upstream)* | C · CPU Pixman *(Wayland Linux only)* | ~43 MiB *(no GPU driver)* | N/A | `foot --server` + `footclient` | `madvise(MADV_DONTNEED)` | Minimalist Wayland terminal (Linux only) |
| **Hyper / Tabby** *(external)* | TypeScript · Electron / Chromium | ~250–450+ MiB *(multi-process Chromium)* | No | Cold Electron boot | Uncompressed JS buffer | Plugin-based (high RAM & latency tax) |
| **Warp** *(external)* | Rust GPU UI + Cloud services | ~180–350+ MiB | No | Single-process | Block-based buffer | Cloud/account-centric blocks |

*\*On Optimus dual-GPU Windows laptops (Intel UHD + NVIDIA RTX), ~63–65 MiB of any HW Direct3D process's Total Working Set consists of shared system/Intel/NVIDIA driver images (`igc64.dll`, `nvwgf2umx.dll`, `nvgpucomp64.dll`), verified identically in standalone D3D11 and D3D12 probes. On software WARP, Vesper 0.2.0 sits at `58.7 MiB` Total WS / `25.6 MiB` Private WS.*

### 4. AI Coding Harness Host Efficiency

Independent [Harness Lab](https://leonardcser.github.io/harness-lab/resources/) benchmarks show modern coding agents consume **103–727 MiB** of guest RAM and emit heavy terminal diff loads (`pi`, `omp`, `opencode`, `claude`, `codex`). Vesper `0.2.0` keeps host multiplicative overhead near zero via DEC 2026 sync pre-scan, `77.69 MiB/s` ANSI streaming, bounded `2 ms / 64 KiB` background-tab VT budgets with zero background GPU submits, full CSI-u / `Shift+Enter` / `Ctrl+J` / `Alt+Arrow` / `OSC 7501` fidelity, and automatic leaked-mode reset on `OSC 133;D`.

---

## Installation

### Prerequisites
- **Windows 11 x64** (or Windows 10 21H2+ x64)
- **WSL2** with Ubuntu (or another Linux distro; ConPTY compatibility mode is also supported)

### Quick Install (No Admin Required)
1. Download **`Vesper-0.2.0-windows-x64-portable.zip`** and **`SHA256SUMS.txt`** from the [Releases](https://github.com/nethangabrielb/Vesper/releases) page.
2. Verify the SHA-256 checksum:
   ```powershell
   Get-FileHash .\Vesper-0.2.0-windows-x64-portable.zip -Algorithm SHA256
   ```
3. Extract the ZIP and either run **`Vesper.exe`** directly (portable mode), or install per-user with Desktop & Start Menu shortcuts:
   ```powershell
   powershell -ExecutionPolicy Bypass -File .\install.ps1
   ```
4. To uninstall later (preserves your config unless `-PurgeConfig` is passed):
   ```powershell
   powershell -ExecutionPolicy Bypass -File "$env:LOCALAPPDATA\Programs\Vesper\uninstall.ps1"
   ```

> [!NOTE]
> Release binaries are unsigned, so Windows SmartScreen may prompt on first run. Verify your download against `SHA256SUMS.txt` before running.

---

## Building from Source

Requires **Blood `0.0.27`** on both Windows and inside WSL2 (`Ubuntu`), plus MSVC Build Tools / Windows 10+ SDK / LLVM `clang` on Windows and `gcc` / `ld.lld` in WSL2:

```powershell
.\build.ps1 `
  -WindowsBlood C:\path\to\blood-0.0.27\bin\blood.exe `
  -LinuxBlood /path/to/blood-0.0.27/blood `
  -Distro Ubuntu `
  -OutputDir .\out\Vesper-0.2.0
```

`build.ps1` compiles all five release binaries (`Vesper.exe`, `vesper-pulse.exe`, `vesper-relay.exe`, `vesper-bridge`, `vesper-pty`) with `--release --opt 3 --lto thin`, normalizes shell script line endings to LF, and bundles `install.ps1`, `uninstall.ps1`, license notices, and the 4 static JetBrains Mono TTFs.

---

## Verification Coverage

Every release build passes:
- **965 / 965** Windows Blood unit tests (`blood test vt pty ui.terminal bterm`)
- **0 errors, 0 warnings** on `blood check` & `blood lint` across all 8 workspace packages
- **Native C23 D3D12 & Win32 Shell smoke suites** (`-Wall -Wextra -Werror`, WARP + Hardware D3D12 + `pso_v1.cache` write/reload, `d3d12_errs=0`, `handles_delta=0`, lazy UIA COM attach)
- **5 WSL2 Linux integration workflows** (`tests/files.sh`, `tests/git.sh`, `tests/signals.sh`, `tests/persistence.sh`, `tests/workload.sh`), plus coalesced `vesper-pty` multi-frame + mid-stream resize, bit-exact **256 KiB paste**, `exec` shell handoff, `--mux` verification, and Bash prompt+Echo overhead checks
- **Headless 2× D3D12 visual parity checks** (`--demo --screenshot` across `terminal`, `splits`, `palette`, `settings`)

---

## License & Third-Party Notices

Vesper is licensed under the [MIT License](LICENSE). Bundled **JetBrains Mono** static fonts are licensed under the **SIL Open Font License 1.1**. See [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md) and [UNICODE-LICENSE.txt](UNICODE-LICENSE.txt) for complete attributions.
