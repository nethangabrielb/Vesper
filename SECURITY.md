# Security Policy

## Architecture & Trust Boundaries

Vesper is a local-only native terminal workspace for Windows and WSL2:

- **Zero Telemetry / Zero Cloud:** Vesper makes no background network requests. Network access is used only if you explicitly attach to a remote `--ws` PTY endpoint.
- **No Shell Evaluation of User Argv:** `shell/launch.sh` and `vesper-bridge` pass arguments positionally without `eval` or shell interpolation.
- **Approval-Gated MCP Relay:** When `vesper-relay.exe` is enabled, every workspace, Git, file-navigation, or attention request requires explicit individual human approval in the Vesper UI within 60 seconds.
- **Strict Local State Permissions:** Echo command history (`~/.local/state/vesper/history` and `favorites`) enforces `0700` directory / `0600` file permissions, refuses symlinks, ignores commands starting with whitespace or control characters, and caps entries to `2048` bytes.
- **Symlink & Path-Traversal Defenses:** Vein refuses symlink previews and path escapes; Clot restricts Git remote operations and validates branch/path inputs; `vesper-pty` validates pane keys and kernel identity markers (`/tmp/vesper-$UID/`).
- **Per-User Zero-Admin Install:** Vesper runs as `asInvoker` with no administrator privileges and no kernel drivers.

## Reporting a Vulnerability

Please report security issues privately via GitHub Security Advisories on the repository rather than opening a public issue. Include reproduction steps, affected version (`Vesper.exe --version`), and WSL2 distro details.
