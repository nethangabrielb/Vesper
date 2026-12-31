# Changelog

All notable changes to Vesper are documented in this file.

## [0.2.0] — Project Hemoglobin (2026-12-31)

Comprehensive native performance and architecture release preserving Hardware Direct3D 12, full ClearType, Glass/Mica, Blood `0.0.27`, all 12 subsystems, Crimson Studio visuals, and full AI coding harness compatibility.

### Memory & GPU Architecture
- **Unified Dynamic Glyph Atlas:** Replaced fixed `2048×2048` R8 (`12 MiB`) + ClearType RGBA (`48 MiB`) dual atlases with a single dynamic `512 → 1024 → 2048` `R8G8B8A8_UNORM` atlas using hardware D3D12 SRV component swizzle (`A→R`) for grayscale text (`-47.7 MiB` Private WS on default hardware window).
- **Transient GPU Upload Strip & Lean Frame Rings:** Reduced `RING_COUNT` and `SWAPCHAIN_BUFFERS` from `3` to `2`, switched per-slot instance/staging buffers to dynamic growth, and replaced persistent `20 MiB` WC atlas upload buffers with a reusable `256 KiB` strip (`GPU WC WS: 24.27 → 1.96 MiB`, `-91.9%`).
- **Opaque HWND Flip + Dirty-Rect Present:** Opaque windows now bind directly to `UI_WIN_SURFACE_HWND` (`FLIP_SEQUENTIAL`, `DXGI_ALPHA_MODE_IGNORE`) with `Present1` `DirtyRects` and scissor/partial clear, reserving DirectComposition for Glass/Mica modes.
- **Minimized Resource Eviction:** Minimizing Vesper for 5 seconds triggers `ID3D12Device::Evict` + `SetProcessWorkingSetSizeEx(-1, -1)` + cache trims, cutting resident Working Set to **`2.76 MiB`** live (`0.56 MiB` headless/demo) with instant restore via `MakeResident`.
- **Lazy Alt-Screen & Heap Trimming:** Deferred `256 KiB` VT `alt` screen allocation until alt-screen entry (`Screen.new_lazy`, reset on `RIS`) and added `std.mem.trim_heap()` on pane/tab close.
- **Lazy UI Automation:** Fixed eager `uiautomationcore.dll` load on Frame 1 (`uia_api_if_loaded()`); UIA now attaches strictly on demand when an assistive technology client connects.

### Input Latency, Rendering & Startup
- **Eliminated Pre-Echo Double-Present + DXGI `ALLOW_TEARING`:** Forwarding keystrokes no longer triggers a wasted `input_dirty` frame ahead of shell echo, and urgent keystroke echo / Command Palette frames bypass VSync via one-shot `DXGI_PRESENT_ALLOW_TEARING` (`live keystroke p50: 53.90 → 26.15 ms`, `17.01 ms` min, `36.49 ms` p95).
- **`ID3D12PipelineLibrary` On-Disk PSO Cache + Overlapped WSL2 Pre-Spawn:** Caches compiled D3D12 pipeline states to `%LOCALAPPDATA%\Vesper\pso_v1.cache` (auto-invalidated by adapter ID, driver version, and shader/root-signature hash) and overlaps initial `wsl.exe` launch with D3D12 initialization — cutting cold live WSL2 startup from **`1,087.4 → 513.0 ms` p50 (`2.0×` faster than Windows Terminal)**.
- **Single-Frame Command Palette (`Artery`):** Cached workspace/project index (`vs_invalidate_project_cache`) eliminates synchronous NTFS disk scans and double-presents on `Ctrl+Shift+P` (`33.76 ms` p50 / `21.54 ms` min / `56.13 ms` p95 — `1.87×` faster p50 and `3.28×` faster p95 than Windows Terminal).
- **L1 Pre-Baked ASCII Monospace Fast-Path:** DirectWrite shaping fast-path for standard printable ASCII runs with automatic ligature-pair fallback (`-40.0%` text CPU time: `855 → 513 µs`).
- **Retained Chrome Memoization:** Memoized unchanged titlebar, tab bar, side rail, panel, and status bar subtrees via `begin_memo`/`end_memo`, eliminated spurious `EV_MOVE` dirtying, and swept `syntax.blood` hot loops to `[u8]` slice views.
- **Bundled Static JetBrains Mono Fonts:** Ships SIL OFL 1.1 `JetBrainsMono-{Regular,Bold,Italic,BoldItalic}.ttf` loaded privately into the app's DirectWrite collection (`0` missing-font scans, true italic rendering).
- **Single-Instance Warm Launcher (`P1-9`):** Overlapped user-scoped named-pipe IPC opens subsequent windows in `~128 ms` (`0.35 ms` raw IPC, zero extra threads, zero polling) with `--isolated` / `VESPER_ISOLATED=1` opt-out.
- **Startup Cleanup:** Removed blocking pre-uncloak `DwmFlush()` and replaced double-window restore with direct startup layout restore (`vs_startup_restore_direct`).

### WSL2 Transport, Shell & Helpers
- **Event-Driven Windows PTY Worker:** Replaced anonymous `CreatePipe` + `Sleep(2)` polling with `FILE_FLAG_OVERLAPPED` named pipes and `WaitForMultipleObjects` (`0 Hz` idle polling).
- **Event-Driven Coalesced `vesper-pty` + `--mux`:** Added `pidfd_open` zero-poll reaping, coalesced `64 KiB` stdin framing reads + optimistic immediate PTY/stdout writes (cutting keystroke round-trip syscalls from 9 → 4 and boosting 50k-line ANSI throughput to **`77.69 MiB/s`**, faster than Windows Terminal's `71.44 MiB/s`), `VESPER_PTY_CLEANUP=1` marker cleanup + `exec "$bin"` shell handoff (`-1` idle `bash` process per tab), and 3-lane priority multiplexing (`vesper-pty --mux`).
- **Zero-Subprocess Echo & Prompt (`153×` Faster):** Replaced per-prompt `finish.sh` / `echo.sh` subprocess forks with pure-shell `_vesper_echo_record`, cached `_vesper_project`, and cached suggestions (`49.02 → 0.32 ms/prompt`).
- **Faster Vein, Clot & Pulse:** Pruned 4 unused `vesper-bridge` deps, enabled Git `fsmonitor`, switched Vein search/marks to `git ls-files -z` + O(1) `Map`, implemented native `/proc` telemetry in `pulse.blood`, and added event-driven `FindFirstChangeNotificationW` config watching.

### AI Coding Harness Compatibility
- **Context-Aware `Alt+Arrow` Routing:** Passes `Alt+Arrow` through to readline/Aider/Pi on single-pane tabs while preserving split-pane focus navigation when split.
- **Leaked Mode Hygiene:** Automatically resets leaked Kitty keyboard flags, mouse tracking, and DEC 2026 sync output on primary screen `OSC 133;D` and `OSC 7501;state=clear`.
- **Bounded Background-Tab VT Budget:** Caps off-screen high-volume agent tabs to `2 ms / 64 KiB` per tick with zero GPU submission.

### Build & Packaging
- Upgraded `build.ps1` to `--release --opt 3 --lto thin` (with `ld.lld` auto-detection on Linux).
- Added zero-admin `install.ps1` and `uninstall.ps1` scripts and bundled JetBrains Mono SIL OFL 1.1 attribution in `THIRD-PARTY-NOTICES.md`.

---

## [0.1.0] — Initial Release (2026-12-30)

- Initial standalone Windows 11 + WSL2 native Blood `0.0.27` terminal workspace featuring Heart, Cortex, Plasma, Studio, Artery, Vein, Clot, Echo, Pulse, Stasis, Marrow, and optional approval-gated MCP Relay.
