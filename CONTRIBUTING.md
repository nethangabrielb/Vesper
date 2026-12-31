# Contributing to Vesper

Thank you for your interest in Vesper!

## Toolchain Requirement

Vesper `0.2.0` is pinned to **Blood `0.0.27`** (`workspace.blood`) on both Windows (x64) and Linux (WSL2 x64), alongside:
- Windows: MSVC Build Tools, Windows 10/11 SDK, and LLVM `clang`
- WSL2 (Ubuntu): `gcc`, `clang`, `ld.lld`, `git`, `bash`, `python3`, `tmux`

## Building & Testing

1. **Typecheck & lint all 8 packages:**
   ```powershell
   blood check bridge guestpty hostpulse relay pty ui.terminal vt bterm
   blood lint bridge guestpty hostpulse relay pty ui.terminal vt bterm
   ```
2. **Run Windows unit tests (965 tests):**
   ```powershell
   blood test vt pty ui.terminal bterm
   ```
3. **Build full Windows + WSL2 release bundle:**
   ```powershell
   .\build.ps1 -WindowsBlood <win-blood-0.0.27> -LinuxBlood <linux-blood-0.0.27> -OutputDir .\out\Vesper-dev
   ```
4. **Run WSL2 Linux integration workflows:**
   ```bash
   bash tests/files.sh /path/to/vesper-bridge
   bash tests/git.sh /path/to/vesper-bridge
   bash tests/signals.sh /path/to/vesper-bridge
   bash tests/persistence.sh /path/to/vesper-bridge
   bash tests/workload.sh /path/to/vesper-bridge
   ```

## Engineering Guidelines

- Preserve Hardware Direct3D 12 + ClearType visual fidelity and all 12 subsystems.
- Never weaken existing unit or integration test assertions.
- Back performance changes with measured before/after data from `bench/hemoglobin_bench.py`.
- Keep hot paths allocation-free and idle paths strictly event-driven (`0 Hz` polling).
