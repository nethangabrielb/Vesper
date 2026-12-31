#!/usr/bin/env python3
"""
Deterministic Harness-Lab-inspired Mock Agent & Synthetic Repo Generator for Project Hemoglobin.
Produces zero paid API calls and uses isolated temp directories only.

Modes:
  python mock_agent.py stream [--mode inline|alt] [--tokens-per-sec 120] [--duration 15]
  python mock_agent.py flood [--mb 50]
  python mock_agent.py unicode [--mb 10]
  python mock_agent.py gen-repo --dir <path> [--tracked 20000] [--ignored 30000]
"""
import argparse
import os
import sys
import time

SPINNERS = ['⠋', '⠙', '⠹', '⠸', '⠼', '⠴', '⠦', '⠧', '⠇', '⠏']
SYNC_START = '\x1b[?2026h'
SYNC_END = '\x1b[?2026l'

def osc7501(state: str, msg: str = ''):
    extra = f':msg={msg}' if msg else ''
    return f'\x1b]7501;state={state}:app=mock-agent{extra}\x1b\\'

def run_stream(mode: str, tps: float, duration: float):
    w = sys.stdout.write
    flush = sys.stdout.flush
    if mode == 'alt':
        w('\x1b[?1049h\x1b[?25l')
    w(osc7501('working', 'streaming-tokens'))
    flush()
    t0 = time.perf_counter()
    tok = 0
    interval = 1.0 / max(tps, 1.0)
    try:
        while time.perf_counter() - t0 < duration:
            spin = SPINNERS[tok % len(SPINNERS)]
            if mode == 'alt':
                w(SYNC_START)
                w(f'\x1b[1;1H\x1b[1;31m{spin} MockAgent (alt-screen)\x1b[0m  tokens={tok}  \x1b[K')
                row = 3 + (tok % 22)
                w(f'\x1b[{row};1H\x1b[38;2;220;220;230mfn step_{tok:05d}(x: u64) -> u64 {{ x + {tok % 97} }} // diff +1 -0\x1b[0m\x1b[K')
                w(SYNC_END)
            else:
                w(SYNC_START)
                if tok % 24 == 0:
                    w(f'\r\n\x1b[38;2;214;62;82m{spin} [turn {tok // 24}]\x1b[0m ```blood\r\n')
                w(f'tok_{tok:04d} ')
                if tok % 12 == 11:
                    w('\r\n')
                w(SYNC_END)
            flush()
            tok += 1
            next_t = t0 + tok * interval
            sleep_s = next_t - time.perf_counter()
            if sleep_s > 0:
                time.sleep(sleep_s)
    finally:
        w(osc7501('done', f'emitted-{tok}-tokens'))
        if mode == 'alt':
            w('\x1b[?25h\x1b[?1049l')
        flush()

def run_flood(mb: int):
    line = ('\x1b[38;2;200;80;90m0123456789abcdef\x1b[0m ' * 4 + '\r\n').encode('ascii')
    target = mb * 1024 * 1024
    chunk = line * 256
    written = 0
    out = sys.stdout.buffer
    while written < target:
        out.write(chunk)
        written += len(chunk)
    out.flush()

def run_unicode(mb: int):
    line = '┌─ ⠋ 测试 🚀 café naïve 👨‍👩‍👧‍👦 ──█▓▒░──► alpha beta gamma ─┐\r\n'.encode('utf-8')
    target = mb * 1024 * 1024
    chunk = line * 128
    written = 0
    out = sys.stdout.buffer
    while written < target:
        out.write(chunk)
        written += len(chunk)
    out.flush()

def gen_repo(root: str, tracked: int, ignored: int):
    os.makedirs(root, exist_ok=True)
    with open(os.path.join(root, '.gitignore'), 'w') as f:
        f.write('node_modules/\ntarget/\ndist/\n')
    for base, count in [('src', tracked), ('node_modules', ignored)]:
        per_dir = 200
        for i in range(count):
            d = os.path.join(root, base, f'pkg_{i // per_dir:03d}')
            if i % per_dir == 0:
                os.makedirs(d, exist_ok=True)
            with open(os.path.join(d, f'mod_{i:05d}.blood'), 'w') as f:
                f.write(f'// synthetic file {i}\npub fn f_{i}() -> u64 {{ {i}u64 }}\n')
    print(f'Generated synthetic repo at {root}: tracked={tracked}, ignored={ignored}')

def main():
    ap = argparse.ArgumentParser()
    sub = ap.add_subparsers(dest='cmd', required=True)
    s1 = sub.add_parser('stream')
    s1.add_argument('--mode', choices=['inline', 'alt'], default='inline')
    s1.add_argument('--tokens-per-sec', type=float, default=120.0)
    s1.add_argument('--duration', type=float, default=10.0)
    s2 = sub.add_parser('flood')
    s2.add_argument('--mb', type=int, default=50)
    s3 = sub.add_parser('unicode')
    s3.add_argument('--mb', type=int, default=10)
    s4 = sub.add_parser('gen-repo')
    s4.add_argument('--dir', required=True)
    s4.add_argument('--tracked', type=int, default=20000)
    s4.add_argument('--ignored', type=int, default=30000)
    args = ap.parse_args()
    if args.cmd == 'stream':
        run_stream(args.mode, args.tokens_per_sec, args.duration)
    elif args.cmd == 'flood':
        run_flood(args.mb)
    elif args.cmd == 'unicode':
        run_unicode(args.mb)
    elif args.cmd == 'gen-repo':
        gen_repo(args.dir, args.tracked, args.ignored)

if __name__ == '__main__':
    main()
