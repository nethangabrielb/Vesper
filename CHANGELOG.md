# Changelog

All notable changes to Vesper are documented in this file.

## [0.2.0] (2026-12-31)

Vesper: a native Windows 11 and WSL2 terminal workspace built with Blood `0.0.27`, with Hardware Direct3D 12, full ClearType, Glass/Mica, 12 subsystems, and AI coding harness support.

### Memory & GPU Architecture
- **Unified Dynamic Glyph Atlas:** One `512 → 1024 → 2048` `R8G8B8A8_UNORM` atlas, with hardware D3D12 SRV component swizzle (`A→R`) for grayscale text.
- **Transient GPU Upload Strip & Lean Frame Rings:** Two-deep frame rings and swapchain, dynamically grown instance/staging buffers, and a reusable `256 KiB` upload strip (`1.96 MiB` GPU WC working set).
- **Opaque HWND Flip + Dirty-Rect Present:** Opaque windows bind directly to `UI_WIN_SURFACE_HWND` (`FLIP_SEQUENTIAL`, `DXGI_ALPHA_MODE_IGNORE`) with `Present1` `DirtyRects` and scissor/partial clear. DirectComposition is reserved for Glass/Mica modes.
- **Minimized Resource Eviction:** Minimizing for 5 seconds triggers `ID3D12Device::Evict`, `SetProcessWorkingSetSizeEx(-1, -1)`, and cache trims, for a resident working set of **`2.76 MiB`** live (`0.56 MiB` demo) with instant restore via `MakeResident`.
- **Lazy Alt-Screen & Heap Trimming:** The `256 KiB` VT `alt` screen is allocated on alt-screen entry (`Screen.new_lazy`, reset on `RIS`), and `std.mem.trim_heap()` runs on pane/tab close.
- **Lazy UI Automation:** `uiautomationcore.dll` loads only when an assistive technology client connects.

### Input Latency, Rendering & Startup
- **Direct Keystroke Echo + DXGI `ALLOW_TEARING`:** Forwarded keystrokes draw once, on shell echo. Urgent echo and Command Palette frames bypass VSync via one-shot `DXGI_PRESENT_ALLOW_TEARING` (`26.15 ms` p50, `17.01 ms` min, `36.49 ms` p95).
- **`ID3D12PipelineLibrary` On-Disk PSO Cache + Overlapped WSL2 Pre-Spawn:** Compiled pipeline states are cached in `%LOCALAPPDATA%\Vesper\pso_v1.cache` (invalidated by adapter ID, driver version, and shader/root-signature hash), and the first `wsl.exe` launch overlaps D3D12 initialization. Cold live WSL2 startup is **`513.0 ms` p50**, `2.0×` faster than Windows Terminal.
- **Single-Frame Command Palette (`Artery`):** A cached workspace/project index keeps `Ctrl+Shift+P` free of synchronous disk scans (`33.76 ms` p50, `21.54 ms` min, `56.13 ms` p95: `1.87×` faster p50 and `3.28×` faster p95 than Windows Terminal).
- **L1 Pre-Baked ASCII Monospace Fast-Path:** DirectWrite shaping fast-path for printable ASCII runs, with automatic ligature-pair fallback (`513 µs` average text CPU time).
- **Retained Chrome Memoization:** Unchanged titlebar, tab bar, side rail, panel, and status bar subtrees are memoized via `begin_memo`/`end_memo`.
- **Bundled Static JetBrains Mono Fonts:** SIL OFL 1.1 `JetBrainsMono-{Regular,Bold,Italic,BoldItalic}.ttf`, loaded privately into the app's DirectWrite collection.
- **Single-Instance Warm Launcher:** User-scoped named-pipe IPC opens further windows in `150.3 ms` p50 (`0.35 ms` raw IPC, zero extra threads, zero polling). Opt out with `--isolated` or `VESPER_ISOLATED=1`.
- **Direct Startup Restore:** Saved layouts are restored straight into the first window (`vs_startup_restore_direct`).
- **Unified Spatial Cursor & UX Polish:** Fail-closed pointer cursor resolution (`bt_hit_region`) with declarative `Style.cursor` / `Scene.hovered_cursor()`, automatic pane hover exit cleanup, passive Studio sidebar wheel scrolling (preserving terminal keyboard focus), draggable Studio panel divider, Command Palette wheel scrolling, `Ctrl+Backspace`/`Ctrl+U` filter editing, and click-to-dismiss toasts.

### WSL2 Transport, Shell & Helpers
- **Event-Driven Windows PTY Worker:** `FILE_FLAG_OVERLAPPED` named pipes and `WaitForMultipleObjects` (`0 Hz` idle polling).
- **Event-Driven Coalesced `vesper-pty` + `--mux`:** `pidfd_open` zero-poll reaping, coalesced `64 KiB` stdin framing with optimistic immediate writes (4 syscalls per keystroke round trip), `VESPER_PTY_CLEANUP=1` marker cleanup, `exec "$bin"` shell handoff, and 3-lane priority multiplexing. 50k-line ANSI throughput is **`77.69 MiB/s`**, against Windows Terminal's `71.44 MiB/s`.
- **Zero-Subprocess Echo & Prompt:** Pure-shell `_vesper_echo_record`, cached `_vesper_project`, and cached suggestions (`0.32 ms/prompt`).
- **Vein, Clot & Pulse:** Git `fsmonitor` support, `git ls-files -z` search and marks with an O(1) `Map`, native `/proc` telemetry in `pulse.blood`, and event-driven `FindFirstChangeNotificationW` config watching.

### AI Coding Harness Compatibility
- **Context-Aware `Alt+Arrow` Routing:** Passes `Alt+Arrow` through to readline/Aider/Pi on single-pane tabs, and moves focus between panes when split.
- **Leaked Mode Hygiene:** Resets leaked Kitty keyboard flags, mouse tracking, and DEC 2026 sync output on primary screen `OSC 133;D` and `OSC 7501;state=clear`.
- **Bounded Background-Tab VT Budget:** Caps off-screen high-volume agent tabs to `2 ms / 64 KiB` per tick with zero GPU submission.

### Build & Packaging
- `build.ps1` builds with `--release --opt 3 --lto thin` (with `ld.lld` auto-detection on Linux).
- Zero-admin `install.ps1` and `uninstall.ps1`, with JetBrains Mono SIL OFL 1.1 attribution in `THIRD-PARTY-NOTICES.md`.
