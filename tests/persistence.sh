#!/usr/bin/env bash
# Usage: bash tests/persistence.sh /absolute/path/to/vesper-bridge
set -euo pipefail
[[ $# == 1 && $1 == /* && -x $1 ]] || exit 2
root=$(cd -- "${BASH_SOURCE[0]%/*}/.." && pwd)
work=$(mktemp -d /tmp/vesper-pty.XXXXXXXX)
export TMUX_TMPDIR=$work HOME=$work PATH=/usr/bin:/bin
unset TMUX TMUX_PANE
cleanup() {
    tmux kill-server 2>/dev/null || :
    rm -rf -- "$work"
}
trap cleanup EXIT
cd "$work"
mkdir shell
cp "$root/shell/"{launch.sh,paths.sh,bridge.sh,bashrc,prompt.sh,run.sh,finish.sh,echo.sh} shell/
ln -s -- "$1" vesper-bridge
mkdir -p '.local/bin' '.local/share/pnpm' 'project one' 'project two'
cat >.local/bin/codex <<'AGENT'
#!/bin/bash
[[ -t 0 && -t 1 && $# == 2 && $1 == '$(false) *' && -z $2 ]] || exit 90
printf '\033]2;Agent session\007agent-ready\n'
IFS= read -r value || exit 91
printf 'agent-received:%s\n' "$value"
exit 23
AGENT
chmod +x .local/bin/codex
ln -s /usr/bin/printf .local/share/pnpm/vesper-test-print

env -i PATH="$PATH" HOME="$work" TMUX_TMPDIR="$work" SHELL=/bin/bash TERM=xterm-256color LANG=C.UTF-8 \
    HISTFILE=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_CEILING_DIRECTORIES=/tmp python3 - <<'PY'
import contextlib, fcntl, os, pathlib, pty, secrets, select, struct, subprocess, termios, time

home = pathlib.Path.cwd()
launch = ['/bin/bash', str(home/'shell/launch.sh'), 'bash', '1', '0', '0']
prompt = b'\033]133;B\007'
title_reset = b'\033]2;Vesper\007'

def command(*args):
    return subprocess.check_output(args, timeout=3, text=True).rstrip('\n')

def tmux(*args):
    return command('tmux', *args)

def until(check):
    end = time.monotonic() + 5
    while not check():
        if time.monotonic() >= end:
            raise AssertionError('condition timed out: ' + str(check))
        time.sleep(.03)

@contextlib.contextmanager
def pane(*args, disconnect=False):
    key = f'{os.getpid()}-{secrets.randbits(48)}'
    base = pathlib.Path(f'/tmp/vesper-{os.getuid()}/{key}')
    pid, fd = pty.fork()
    if pid == 0:
        fcntl.ioctl(0, termios.TIOCSWINSZ, struct.pack('HHHH', 30, 120, 0, 0))
        os.execv(launch[0], [*launch, key, *args])
    def send(text):
        os.write(fd, (text+'\n').encode())
    def expect(token):
        data = bytearray()
        end = time.monotonic() + 5
        while token not in data:
            if not select.select([fd], [], [], max(0, end-time.monotonic()))[0]:
                raise AssertionError((token, data[-800:]))
            data.extend(os.read(fd, 4096))
        return data
    def bridge(action='studio.home'):
        return command('/bin/bash', str(home/'shell/bridge.sh'), key, action, '', '')
    def cwd(path):
        out = bridge()
        assert out.startswith(f'vesper1\t{path}\t'), out
    try:
        yield send, expect, bridge, cwd
        if disconnect:
            os.close(fd)
            fd = None
        else:
            send('exit 0')
        status = []
        def exited():
            child, code = os.waitpid(pid, os.WNOHANG)
            if child:
                status.append(code)
            return child
        until(exited)
        if not disconnect:
            assert status == [0], status
        assert not list(base.parent.glob(base.name + '.*')), 'pane context leaked'
    finally:
        if fd is not None:
            os.close(fd)

with pane('shell') as (send, expect, bridge, cwd):
    expect(prompt)
    cwd(home)
    send("cd 'project one'")
    expect(prompt)
    cwd(home/'project one')
    assert '\thost.launch\tcodex' in bridge('cortex.discover')
    # Type the same command in an ordinary PTY, with no dotfile supplying PATH.
    send("vesper-test-print '%s-%s\\n' pnpm ready")
    assert b'pnpm-ready' in expect(prompt)
    send("codex '$(false) *' ''")
    expect(b'agent-ready')
    send('from shell')
    result = expect(prompt)
    assert b'agent-received:from shell' in result and title_reset in result, result

with pane('agent', 'codex', '$(false) *', '') as (send, expect, bridge, cwd):
    expect(b'agent-ready')
    send('literal $input')
    result = expect(prompt)
    assert b'agent-received:literal $input' in result and b'\033]133;D;23\007' in result and title_reset in result, result
    send("cd 'project two'")
    expect(prompt)
    cwd(home/'project two')

assert subprocess.run([*launch, '1-1', 'persist', 'bad:name']).returncode == 2
assert not list(home.glob('tmux-*')), 'tmux started without opt-in'
for attempt in range(3):
    with pane('persist', 'vesper_test', disconnect=attempt == 1) as (send, expect, bridge, cwd):
        expect(b'\033[?1049h')
        until(lambda: tmux('list-clients', '-F', '#{session_name}') == 'vesper_test')
        if not attempt:
            shell_pid = tmux('display-message', '-p', '#{pane_pid}')
            send("export sentinel=survived; cd 'project one'")
            until(lambda: tmux('display-message', '-p', '#{pane_current_path}') == str(home/'project one'))
        else:
            assert shell_pid == tmux('display-message', '-p', '#{pane_pid}')
            send(f'printf "reattached{attempt}:%s\\n" "$sentinel"')
            until(lambda: f'reattached{attempt}:survived' in tmux('capture-pane', '-p'))
        cwd(home/'project one')
        if attempt != 1:  # Otherwise close the PTY without a cooperative detach.
            tmux('detach-client', '-s', 'vesper_test')
            expect(prompt)
            cwd(home)
    until(lambda: tmux('list-sessions', '-F', '#{session_name}:#{session_attached}') == 'vesper_test:0')
print('PASS: shell context and cleanup, direct agent stdin and return, tmux detach and reattach')
PY
