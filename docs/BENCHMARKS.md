# Vesper 0.2.0 — Benchmarks & Competitor Comparison

This document records the measured performance of **Vesper 0.2.0 (Project Hemoglobin)** against **Vesper 0.1.0**, **Windows Terminal + WSL2**, **legacy `conhost.exe` + `wsl.exe`**, and cross-ecosystem terminal emulators.

---

## 1. Test Machine & Methodology

- **OS:** Windows 11 x64 (`Build 26300`)
- **CPU:** Intel Core i5-13420H (12 logical threads)
- **GPUs:** Intel UHD Graphics (`0x8086:0xA7A8`, primary iGPU) + NVIDIA GeForce RTX 4050 Laptop GPU (`0x10DE:0x28A1`, Optimus)
- **Display:** 1920×1080 @ 144 Hz, 1.0× DPI
- **WSL2 Distro:** Ubuntu (`6.18.58.1-microsoft-standard-WSL2`), warmed (`wsl.exe -d Ubuntu --exec true`) prior to every live trial
- **Toolchain:** Blood `0.0.27` (`--release --opt 3 --lto thin`), LLVM `clang` + `ld.lld`
- **Memory Accounting:**
  - **Total WS (`WorkingSetSize`)**: All resident physical pages, including OS/driver shared DLL images (`MEM_IMAGE`) and DWM/DXGI surfaces (`MEM_MAPPED`).
  - **Private WS**: Exclusively private resident pages computed via `QueryWorkingSet` (`!Shared`), matching Windows Task Manager's *Memory (active private working set)* column.
  - **Private Commit (`PrivateUsage`)**: Total committed virtual pages including GPU write-combined (WC) allocations and paged-out heap.
  - **Full Tree**: Recursively sums all descendant Windows processes (`wsl.exe`, `wslhost.exe`, `OpenConsole.exe`, `conhost.exe`) alongside the terminal host process.
- **Latency Accounting:** Live desktop-composited pixel changes captured via `BitBlt` from desktop DC (`GetDC(NULL)`) after synthetic `SendInput`. The capture loop's own per-frame cadence (`probe_ms`, ~11–15 ms) is reported explicitly alongside every latency measurement and never subtracted to inflate results.

---

## 2. Live Head-to-Head on Windows 11 + WSL2 Ubuntu (7 Terminals)

All seven hosts were launched into a live interactive Ubuntu `bash` session on this exact same machine (`bench_vs_wsl2.py`, `bench_v020_final.py`, `bench_competitors.py`). Temporary portable competitor binaries (`Alacritty v0.17.0`, `WezTerm 20261223-231546-5bd1a6af` nightly, `Rio v0.6.1`) were tested with empty default configs and removed immediately after benchmarking. *(Note: WezTerm's `20240203` stable release exited with `0xC0000409` on Windows 11 Build 26300, so WezTerm's `20261223` Windows nightly build was benchmarked instead.)*

### 2.1 Startup, Memory, Minimized Footprint & Idle CPU

| Metric | **Vesper 0.2.0** | Vesper 0.1.0 | **Windows Terminal** | **Alacritty `v0.17.0`** | **WezTerm `20261223`** | **Rio `v0.6.1`** | Legacy `conhost` |
|---|---:|---:|---:|---:|---:|---:|---:|
| Disk Footprint (Runtime / ZIP) | **`11.39` / `5.62 MiB`** | `9.32` / `4.60 MiB` | OS built-in | `5.72 MiB` exe | `191.87` / `67.45 MiB` | `24.07` / `11.98 MiB` | OS built-in |
| Cold Uncloaked `min / p50 / max` (`n=5`) | **`497.6 / 513.0 / 526.6 ms`** | `985.8 / 1,087.4 / 1,464.8 ms` | `938.5 / 1,032.0 / 1,236.3 ms` | **`362.6 / 383.0 / 398.5 ms`** | `695.6 / 803.4 / 897.6 ms` | `1,158.3 / 1,206.6 / 1,263.7 ms` | *(delegated)* |
| First-Ever Uncached Launch | `884.9 ms` | — | — | `936.5 ms` | `1,154.1 ms` | `1,198.9 ms` | — |
| Warm 2nd Window (Single-Instance `n=3`) | **`133.6 / 150.3 / 158.3 ms`** | Cold only | *(new host)* | `alacritty msg` | Mux/daemon | Cold only | Cold only |
| Idle Main — Total WS | `100.29 MiB` | `156.41 MiB` | `102.64 MiB` | `78.29 MiB` | `78.90 MiB` | `209.79 MiB` | `15.77 MiB` |
| Idle Main — **Private WS** | **`34.94 MiB`** | `84.35 MiB` | `28.10 MiB` | `45.21 MiB` | `38.35 MiB` | `129.89 MiB` | `1.64 MiB` |
| Idle Main — Shared WS | `65.32 MiB` | `72.02 MiB` | `74.50 MiB` | `33.04 MiB` | `40.52 MiB` | `79.86 MiB` | `14.10 MiB` |
| Idle Main — Private Commit | `128.88 MiB` | `202.79 MiB` | `75.78 MiB` | `90.40 MiB` | `96.66 MiB` | `505.53 MiB` | `2.30 MiB` |
| Idle Full Tree — Total WS | `151.52 MiB` | `207.58 MiB` | `157.54 MiB` | `133.47 MiB` | `134.23 MiB` | `261.83 MiB` | `59.69 MiB` |
| Idle Full Tree — **Private WS** | **`41.51 MiB`** | `90.91 MiB` | `35.37 MiB` | `52.57 MiB` | `45.77 MiB` | `136.50 MiB` | `7.44 MiB` |
| **Minimized (6.5 s) Main — WS / PrivWS** | **`2.76` / `1.98 MiB`** | `160.44` / `87.80 MiB` | `115.48` / `38.11 MiB` | `106.58` / `73.39 MiB` | `94.60` / `50.88 MiB` | `209.11` / `129.09 MiB` | `21.66` / `7.48 MiB` |
| **Minimized (6.5 s) Tree — WS / PrivWS** | **`53.99` / `8.55 MiB`** | `211.61` / `94.36 MiB` | `170.48` / `45.46 MiB` | `161.91` / `80.94 MiB` | `150.04` / `58.38 MiB` | `261.27` / `135.81 MiB` | `65.41` / `13.15 MiB` |
| Idle CPU (4 s window, 12 logical cores) | **`0.0000%`** | `0.0651%` | **`0.0000%`** | **`0.0000%`** | **`0.0000%`** | `0.0325%` | **`0.0000%`** |

### 2.2 Latency, Throughput & Shell Integration

| Metric | **Vesper 0.2.0** | Vesper 0.1.0 | **Windows Terminal** | **Alacritty `v0.17.0`** | **WezTerm `20261223`** | **Rio `v0.6.1`** | Legacy `conhost` |
|---|---:|---:|---:|---:|---:|---:|---:|
| Desktop `BitBlt` Probe Cost (`probe_ms`) | `11.37 ms` | `15.09 ms` | `13.36 ms` | `7.25 ms` | `9.10 ms` | `7.48 ms` | `11.07 ms` |
| Live Keystroke `min / p50 / p95` | **`17.0 / 26.2 / 36.5 ms`** | `38.9 / 53.9 / 66.3 ms` | `13.2 / 21.4 / 36.1 ms` | **`10.8 / 13.3 / 19.9 ms`** | `30.5 / 41.6 / 47.5 ms` | `15.0 / 28.3 / 34.3 ms` | `9.3 / 14.8 / 29.4 ms` |
| Command Palette `Ctrl+Shift+P` `min / p50 / p95` | **`21.5 / 33.8 / 56.1 ms`** | `27.6 / 34.8 / 65.0 ms` | `41.7 / 63.0 / 184.3 ms` | N/A | `31.9 / 40.7 / 100.4 ms` | N/A | N/A |
| 50,000-Line 256-Color ANSI (`4.43 MiB`) Wall Time | **`57.08 ms`** | `76.20 ms` | `62.07 ms` | *(not captured)* | `72.02 ms` | `287.30 ms` | `551.86 ms` |
| 50,000-Line 256-Color ANSI Throughput | **`77.69 MiB/s`** | `58.20 MiB/s` | `71.44 MiB/s` | *(not captured)* | `61.57 MiB/s` | `15.44 MiB/s` | `8.04 MiB/s` |
| Bash Prompt + Echo (`50` cmds, `HISTORY=1 SUGGEST=1`) | **`0.32 ms/prompt`** (`16 ms`) | `49.02 ms/prompt` (`2,451 ms`) | N/A | N/A | N/A | N/A | N/A |

### 2.3 Per-Process Breakdown (Idle Visible Live WSL2 Shell)

- **Vesper 0.2.0 (`151.52 MiB` total / `41.51 MiB` Private WS):** `Vesper.exe` (`100.29` / `34.94 MiB`), `wsl.exe` ×2 (`21.17` / `2.97 MiB`), `wslhost.exe` (`12.75` / `1.73 MiB`), `conhost.exe` ×2 (`17.31` / `1.87 MiB`, spawned internally by `wsl.exe`).
- **Windows Terminal + WSL2 (`157.54 MiB` total / `35.37 MiB` Private WS):** `WindowsTerminal.exe` (`102.64` / `28.10 MiB`), `OpenConsole.exe` (`11.14` / `1.58 MiB`), `wsl.exe` ×2 (`21.20` / `2.92 MiB`), `wslhost.exe` (`12.68` / `1.67 MiB`), `conhost.exe` (`9.88` / `1.10 MiB`).
- **Alacritty `v0.17.0` + WSL2 (`133.47 MiB` total / `52.57 MiB` Private WS):** `Alacritty-v0.17.0-portable.exe` (`78.29` / `45.21 MiB`), `OpenConsole.exe` (`11.35` / `1.61 MiB`), `wsl.exe` ×2 (`21.23` / `2.97 MiB`), `wslhost.exe` (`12.70` / `1.68 MiB`), `conhost.exe` (`9.90` / `1.10 MiB`).
- **WezTerm `20261223` + WSL2 (`134.23 MiB` total / `45.77 MiB` Private WS):** `wezterm-gui.exe` (`78.90` / `38.35 MiB`), `OpenConsole.exe` (`11.46` / `1.63 MiB`), `wsl.exe` ×2 (`21.18` / `2.92 MiB`), `wslhost.exe` (`12.79` / `1.78 MiB`), `conhost.exe` (`9.90` / `1.09 MiB`).
- **Rio `v0.6.1` + WSL2 (`261.83 MiB` total / `136.50 MiB` Private WS):** `rio-portable-x86_64.exe` (`209.79` / `129.89 MiB`, `505.53 MiB` commit), `wsl.exe` ×2 (`21.11` / `2.84 MiB`), `wslhost.exe` (`12.72` / `1.70 MiB`), `conhost.exe` ×2 (`18.21` / `2.07 MiB`).
- **Legacy `conhost.exe` + `wsl.exe` (`59.69 MiB` total / `7.44 MiB` Private WS):** `conhost.exe` ×2 (`25.72` / `2.75 MiB`), `wsl.exe` ×2 (`21.23` / `2.97 MiB`), `wslhost.exe` (`12.74` / `1.72 MiB`).

---

## 3. Controlled Engine Benchmarks: Vesper 0.1.0 → 0.2.0 (`bench/hemoglobin_bench.py`)

Measured across isolated `--demo` scenes (`n=5` runs) eliminating WSL/shell variance:

| Scenario | `0.1.0` Baseline | `0.2.0` Release | Delta |
|---|---:|---:|---:|
| `Vesper.exe` Binary Size (`--opt 3 --lto thin`) | `7.24 MiB` | `7.71 MiB` | `+0.47 MiB` (`<15 MB` target) |
| Complete Runtime Folder (incl. 4 JetBrains Mono TTFs) | `9.32 MiB` *(no fonts)* | `11.39 MiB` *(incl. `1.06 MiB` fonts)* | `+2.07 MiB` |
| Portable ZIP Size | `4.60 MiB` *(no fonts)* | `5.61 MiB` *(incl. fonts)* | `+1.01 MiB` |
| `hw_default_100x30` Total WS | `173.82 MiB` | **`118.08 MiB`** | **`-55.74 MiB` (`-32.1%`)** |
| `hw_default_100x30` **Private WS** | `90.71 MiB` | **`43.06 MiB`** | **`-47.65 MiB` (`-52.5%`)** |
| `hw_default_100x30` Private Commit | `216.46 MiB` | **`146.66 MiB`** | **`-69.80 MiB` (`-32.2%`)** |
| `hw_default_100x30` GPU WC Upload Commit / WS | `31.79` / `24.27 MiB` | **`10.76` / `1.96 MiB`** | **`-66.2%` / `-91.9%`** |
| `hw_large_180x50` Total WS / PrivWS / Commit | `203.84` / `95.29` / `243.97 MiB` | **`133.14` / `41.17` / `154.18 MiB`** | **`-70.70` / `-54.12` / `-89.79 MiB`** |
| `hw_minimized_6s` Total WS / PrivWS | `174.36` / `90.70 MiB` | **`0.56` / `0.49 MiB`** | **`-173.80` / `-90.21 MiB` (`-99.7%`)** |
| `warp_100x30` Total WS / PrivWS / Commit | `66.70` / `28.86` / `125.12 MiB` | **`58.69` / `25.61` / `55.22 MiB`** | **`-8.01` / `-3.25` / `-69.90 MiB`** |
| Cold `windowed_hw` uncloaked `p50 / min` | `2,356.7 / 804.2 ms`* | **`684.7 / 661.4 ms`** | **`-1,672.0 / -142.8 ms`** |
| Cold `windowed_hw` HWND ready `p50` | `103.4 ms` | **`51.8 ms`** | **`-50.0%`** |
| Cold `windowed_warp` uncloaked `p50 / min` | `269.8 / 203.6 ms` | **`230.9 / 153.2 ms`** | **`-38.9 / -50.5 ms`** |
| `headless_hw` `p50 / min` | `677.3 / 554.6 ms` | **`544.9 / 527.4 ms`** | **`-132.4 ms`** |
| `headless_warp` `p50 / min` | `987.2 / 966.6 ms` | **`245.0 / 235.0 ms`** | **`4.03× faster`** |
| DirectWrite ASCII text run (`smoke_win --warp`) | `855 µs` avg | **`513 µs` avg** | **`-40.0%`** |
| `uiautomationcore.dll` loaded at startup | `true` | **`false`** | Lazy COM attach |

*\*Cold `windowed_hw` times on Optimus laptops include NVIDIA dGPU D3cold wake jitter when DXGI creates a swapchain (measured separately at `~1.1–1.6 s` even in a bare 30-line `D3D12`/`D3D11` SwapChain probe).*

---

## 4. Cross-Ecosystem Competitor Architecture & Published Benchmarks

The table below synthesizes primary-source architecture audits and published upstream benchmarks across major terminal emulators. External measurements come from their respective platforms and test rigs and are presented for architectural comparison, **not** as same-machine Windows numbers:

| Emulator | Primary Source | Renderer & Frame Pacing | Glyph Atlas & Idle RAM | Scrollback | Concurrency & Idle |
|---|---|---|---|---|---|
| **Vesper 0.2.0** | This repo | D3D12 (`FLIP_SEQUENTIAL`, `Present1` dirty rects, `ALLOW_TEARING` urgent echo, opaque `HWND` or DComp Glass, `ID3D12PipelineLibrary` PSO cache) | Unified dynamic `512→2048` RGBA8 + hardware SRV `A→R` swizzle; **`34.9 MiB` PrivWS** (`2.76 MiB` minimized) | 256 KiB slabs + **Zstd cold compression** + lazy alt-screen | Overlapped Win32 named pipes (`WaitForMultipleObjects`), `pidfd_open` `poll(-1)`, coalesced `vesper-pty`, single-instance warm launcher |
| **Windows Terminal** | [`microsoft/terminal`](https://github.com/microsoft/terminal) | D3D11 `AtlasEngine` (`FLIP_SEQUENTIAL`, `ALPHA_MODE_IGNORE`, `Present1`) | Dynamic `stb_rect_pack` atlas; **`28.1 MiB` PrivWS / `102.6 MiB` WS** *(local)* (`115.5 MiB` minimized) | `VirtualAlloc` on-demand commit | Split locked capture vs unlocked render; `WaitOnAddress` idle |
| **Ghostty** | [`ghostty-org/ghostty`](https://github.com/ghostty-org/ghostty) | Metal / OpenGL; single-slot `LatestFrame`; `releaseGpuResources()` on hide | `SharedGrid` 512×512 initial grayscale + BGRA atlases (~30–65 MiB macOS/Linux) | `mmap` pages + background **LZ4 compression** | 3-lane threads + Highway/`simdutf` VT parser |
| **Alacritty** | [`alacritty/alacritty`](https://github.com/alacritty/alacritty) | OpenGL 3.3 dual-source subpixel blend + 2-frame damage (~14–17 ms upstream) | Fixed 1024×1024 RGBA shelf pages (~32–82 MiB) | Circular ring buffer | `FairMutex<Term>` + 1 MiB PTY read-ahead |
| **WezTerm** | [`wezterm/wezterm`](https://github.com/wezterm/wezterm) | `wgpu` (DX12/Vulkan/Metal) / OpenGL (~30.8 ms upstream) | Dynamic 2D atlas + HarfBuzz cache (~110–150 MiB w/ Lua VM) | `ClusteredLine` packing | Built-in `wezterm-mux-server` |
| **Kitty** | [`kovidgoyal/kitty`](https://github.com/kovidgoyal/kitty) | OpenGL 3.3 instanced shaders (~18.3 ms upstream) | VRAM `GL_TEXTURE_2D_ARRAY` + `--single-instance` (~80–100 MiB) | On-demand `HistoryBuf` | C `child-monitor` + SIMDe 128/256-bit VT parser |
| **Rio** | [`raphamorim/rio`](https://github.com/raphamorim/rio) | Sugarloaf (`wgpu`/Metal/Vulkan) | Dynamic atlas + `TextRunCache` (~50–90 MiB) | Byte-plane + **LZ4 compression** | Platform SIMD VT parser + centralized damage |
| **Foot** | [`codeberg.org/dnkl/foot`](https://codeberg.org/dnkl/foot) | CPU Pixman + Wayland `wl_shm` (~15 ms latency upstream) | `fcft` CPU cache + `foot --server` (~43 MiB, Linux Wayland only) | Ring buffer + `MADV_DONTNEED` | Parallel `render-worker` pool |
| **Hyper / Tabby** | Electron / Chromium | Chromium compositor + xterm.js | ~250–450+ MiB across renderer/GPU/utility processes | JS buffer | Multi-process Chromium IPC |

---

## 5. Agentic Coding Harness Context (External Reference)

Independent [Harness Lab](https://leonardcser.github.io/harness-lab/resources/) benchmarks ([methodology](https://leonardcser.github.io/harness-lab/resources/methodology/)) report guest-side memory and terminal load for modern coding agents (`Nov 2026` reference run, isolated Linux container — external reference, not Vesper host metrics):

| Agent Harness | Stack & TUI Model | Start RAM | 64-Turn RAM | Terminal (`tmux`) CPU | Vesper 0.2.0 Host Optimization |
|---|---|---:|---:|---:|---|
| **codex** | Rust + Ratatui (`insert_before`, DEC 2026, CSI-u) | 124 MiB | 387 MiB | 93 ms | DEC 2026 sync pre-scan + lazy alt-screen + CSI-u clean reset |
| **pi** | Node/TS (`pi-tui` line-diff inline, DEC 2026) | 103 MiB | 194 MiB | **359 ms** | SIMD VT parser + L1 ASCII fast-path (`-40%` text CPU) + dirty-rect present |
| **omp** | Bun/TS + Rust N-API (`packages/tui`) | 232 MiB | 600 MiB | 288 ms | Bounded `2 ms / 64 KiB` background-tab VT budget; zero background renders |
| **Claude Code** | JS/TS forked Ink (alt-screen `NO_FLICKER`, DEC 2026, OSC 7501) | 187 MiB | 466 MiB | 16 ms | Native `OSC 7501` status/clear + SGR mouse + `Shift+Enter` |
| **opencode** | Bun/SolidJS + Zig OpenTUI (alt-screen, DEC 2026, OSC 7501) | 331 MiB | 727 MiB | 179 ms | Retained chrome memoization + zero-copy alt-screen diffs |
| **aider / gemini / agy** | Python Rich / Node Ink / Go native | — | — | — | Context-aware `Alt+Arrow` readline passthrough + 256 KiB bracketed paste |

---

## 6. Reproducing Benchmarks

Run the deterministic suite against any built `Vesper.exe`:

```powershell
python .\bench\hemoglobin_bench.py --exe .\out\Vesper-0.2.0\Vesper.exe --out .\bench_020.json --runs 5
```

Compare two runs side by side:

```powershell
python .\bench\hemoglobin_bench.py --exe .\out\Vesper-0.2.0\Vesper.exe --out .\bench_020.json --compare .\baseline_010.json
```

Simulate high-frequency AI agent output (DEC 2026 + Markdown/ANSI streaming + OSC 7501) inside a live WSL2 tab:

```bash
python3 ./bench/mock_agent.py --mode stream --lines 5000
```
