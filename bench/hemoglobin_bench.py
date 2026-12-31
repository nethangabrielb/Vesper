#!/usr/bin/env python3
"""
Vesper 0.2.0 — Project Hemoglobin Reproducible Benchmark Suite
Zero third-party dependencies (Python 3.10+ stdlib + Win32 ctypes).
Uses isolated disposable profiles & synthetic fixtures only.

Subcommands / Modes:
  python hemoglobin_bench.py --exe <path-to-Vesper.exe> --out <results.json> [--golden-dir <dir>] [--compare <baseline.json>] [--quick]
"""
import argparse
import ctypes
import ctypes.wintypes as w
import hashlib
import json
import os
import shutil
import statistics
import subprocess
import sys
import tempfile
import time

# ---------------------------------------------------------------------------
# Win32 API bindings (64-bit safe explicit argtypes/restypes)
# ---------------------------------------------------------------------------
k32 = ctypes.WinDLL('kernel32', use_last_error=True)
psapi = ctypes.WinDLL('psapi', use_last_error=True)
user32 = ctypes.WinDLL('user32', use_last_error=True)
dwmapi = ctypes.WinDLL('dwmapi', use_last_error=True)

PROCESS_QUERY_INFORMATION = 0x0400
PROCESS_VM_READ = 0x0010
MEM_COMMIT = 0x1000
MEM_IMAGE = 0x1000000
MEM_MAPPED = 0x40000
MEM_PRIVATE = 0x20000
PAGE_WRITECOMBINE = 0x400
DWMWA_CLOAKED = 14
SW_MINIMIZE = 6
SW_RESTORE = 9

class PMC_EX(ctypes.Structure):
    _fields_ = [
        ('cb', w.DWORD), ('PageFaultCount', w.DWORD),
        ('PeakWorkingSetSize', ctypes.c_size_t), ('WorkingSetSize', ctypes.c_size_t),
        ('QuotaPeakPagedPoolUsage', ctypes.c_size_t), ('QuotaPagedPoolUsage', ctypes.c_size_t),
        ('QuotaPeakNonPagedPoolUsage', ctypes.c_size_t), ('QuotaNonPagedPoolUsage', ctypes.c_size_t),
        ('PagefileUsage', ctypes.c_size_t), ('PeakPagefileUsage', ctypes.c_size_t),
        ('PrivateUsage', ctypes.c_size_t),
    ]

class MBI(ctypes.Structure):
    _fields_ = [
        ('BaseAddress', ctypes.c_void_p), ('AllocationBase', ctypes.c_void_p),
        ('AllocationProtect', w.DWORD), ('PartitionId', w.WORD), ('_pad', w.WORD),
        ('RegionSize', ctypes.c_size_t), ('State', w.DWORD),
        ('Protect', w.DWORD), ('Type', w.DWORD),
    ]

class WS_EX_BLOCK(ctypes.Structure):
    _fields_ = [('VirtualAddress', ctypes.c_void_p), ('VirtualAttributes', ctypes.c_size_t)]

class FILETIME(ctypes.Structure):
    _fields_ = [('dwLowDateTime', w.DWORD), ('dwHighDateTime', w.DWORD)]

k32.OpenProcess.argtypes = [w.DWORD, w.BOOL, w.DWORD]
k32.OpenProcess.restype = w.HANDLE
k32.CloseHandle.argtypes = [w.HANDLE]
k32.CloseHandle.restype = w.BOOL
k32.VirtualQueryEx.argtypes = [w.HANDLE, ctypes.c_void_p, ctypes.POINTER(MBI), ctypes.c_size_t]
k32.VirtualQueryEx.restype = ctypes.c_size_t
k32.GetProcessTimes.argtypes = [w.HANDLE, ctypes.POINTER(FILETIME), ctypes.POINTER(FILETIME), ctypes.POINTER(FILETIME), ctypes.POINTER(FILETIME)]
k32.GetProcessTimes.restype = w.BOOL
k32.GetProcessHandleCount.argtypes = [w.HANDLE, ctypes.POINTER(w.DWORD)]
k32.GetProcessHandleCount.restype = w.BOOL
psapi.GetProcessMemoryInfo.argtypes = [w.HANDLE, ctypes.POINTER(PMC_EX), w.DWORD]
psapi.GetProcessMemoryInfo.restype = w.BOOL
psapi.QueryWorkingSetEx.argtypes = [w.HANDLE, ctypes.c_void_p, w.DWORD]
psapi.QueryWorkingSetEx.restype = w.BOOL
psapi.EnumProcessModulesEx.argtypes = [w.HANDLE, ctypes.c_void_p, w.DWORD, ctypes.POINTER(w.DWORD), w.DWORD]
psapi.EnumProcessModulesEx.restype = w.BOOL
psapi.GetModuleFileNameExW.argtypes = [w.HANDLE, ctypes.c_void_p, w.LPWSTR, w.DWORD]
psapi.GetModuleFileNameExW.restype = w.DWORD
dwmapi.DwmGetWindowAttribute.argtypes = [w.HWND, w.DWORD, ctypes.c_void_p, w.DWORD]
dwmapi.DwmGetWindowAttribute.restype = w.LONG
user32.ShowWindow.argtypes = [w.HWND, ctypes.c_int]
user32.ShowWindow.restype = w.BOOL

WNDENUMPROC = ctypes.WINFUNCTYPE(w.BOOL, w.HWND, w.LPARAM)

def find_main_hwnd(pid: int):
    found = None
    def cb(hwnd, lp):
        nonlocal found
        p = w.DWORD()
        user32.GetWindowThreadProcessId(hwnd, ctypes.byref(p))
        if p.value == pid:
            cls = ctypes.create_unicode_buffer(64)
            user32.GetClassNameW(hwnd, cls, 64)
            if cls.value == 'BloodUiWindowClass':
                found = hwnd
                return False
        return True
    user32.EnumWindows(WNDENUMPROC(cb), 0)
    return found

def is_cloaked(hwnd) -> bool:
    val = w.DWORD(0)
    hr = dwmapi.DwmGetWindowAttribute(hwnd, DWMWA_CLOAKED, ctypes.byref(val), ctypes.sizeof(val))
    return (hr == 0) and (val.value != 0)

def ft_to_sec(ft: FILETIME) -> float:
    return ((ft.dwHighDateTime << 32) | ft.dwLowDateTime) * 1e-7

def get_cpu_time_sec(pid: int) -> float:
    h = k32.OpenProcess(PROCESS_QUERY_INFORMATION, False, pid)
    if not h:
        return 0.0
    try:
        c, e, k, u = FILETIME(), FILETIME(), FILETIME(), FILETIME()
        if k32.GetProcessTimes(h, ctypes.byref(c), ctypes.byref(e), ctypes.byref(k), ctypes.byref(u)):
            return ft_to_sec(k) + ft_to_sec(u)
        return 0.0
    finally:
        k32.CloseHandle(h)

def sample_memory_detail(pid: int) -> dict:
    h = k32.OpenProcess(PROCESS_QUERY_INFORMATION | PROCESS_VM_READ, False, pid)
    if not h:
        return {}
    try:
        pmc = PMC_EX()
        pmc.cb = ctypes.sizeof(pmc)
        psapi.GetProcessMemoryInfo(h, ctypes.byref(pmc), pmc.cb)
        hc = w.DWORD(0)
        k32.GetProcessHandleCount(h, ctypes.byref(hc))

        addr = 0
        mbi = MBI()
        priv_ws = shared_ws = img_ws = map_ws = wc_commit = wc_ws = 0
        max_addr = 0x7FFFFFFFFFFF
        batch_cap = 4096
        ws_arr = (WS_EX_BLOCK * batch_cap)()

        while addr < max_addr:
            res = k32.VirtualQueryEx(h, ctypes.c_void_p(addr), ctypes.byref(mbi), ctypes.sizeof(mbi))
            if res == 0:
                break
            reg_size = mbi.RegionSize
            if mbi.State == MEM_COMMIT:
                is_wc = (mbi.Protect & PAGE_WRITECOMBINE) != 0
                if is_wc:
                    wc_commit += reg_size
                pages = reg_size // 4096
                off = 0
                while off < pages:
                    chunk = min(batch_cap, pages - off)
                    for i in range(chunk):
                        ws_arr[i].VirtualAddress = ctypes.c_void_p(addr + (off + i) * 4096)
                        ws_arr[i].VirtualAttributes = 0
                    if psapi.QueryWorkingSetEx(h, ws_arr, chunk * ctypes.sizeof(WS_EX_BLOCK)):
                        for i in range(chunk):
                            attr = ws_arr[i].VirtualAttributes
                            if attr & 1:  # Valid
                                shared_bit = (attr >> 15) & 1
                                if shared_bit:
                                    shared_ws += 4096
                                else:
                                    priv_ws += 4096
                                if mbi.Type == MEM_IMAGE:
                                    img_ws += 4096
                                elif mbi.Type == MEM_MAPPED:
                                    map_ws += 4096
                                if is_wc:
                                    wc_ws += 4096
                    off += chunk
            addr += max(reg_size, 4096)

        mods = (ctypes.c_void_p * 512)()
        needed = w.DWORD()
        dlls = []
        if psapi.EnumProcessModulesEx(h, mods, ctypes.sizeof(mods), ctypes.byref(needed), 0x03):
            n = min(needed.value // ctypes.sizeof(ctypes.c_void_p), 512)
            buf = ctypes.create_unicode_buffer(512)
            for i in range(n):
                psapi.GetModuleFileNameExW(h, mods[i], buf, 512)
                dlls.append(os.path.basename(buf.value))

        mb = 1024.0 * 1024.0
        return {
            'total_ws_mib': round(pmc.WorkingSetSize / mb, 2),
            'private_ws_mib': round(priv_ws / mb, 2),
            'shared_ws_mib': round(shared_ws / mb, 2),
            'private_commit_mib': round(pmc.PrivateUsage / mb, 2),
            'image_ws_mib': round(img_ws / mb, 2),
            'mapped_ws_mib': round(map_ws / mb, 2),
            'wc_commit_mib': round(wc_commit / mb, 2),
            'wc_ws_mib': round(wc_ws / mb, 2),
            'handles': int(hc.value),
            'dll_count': len(set(dlls)),
            'has_uia': any(d.lower() == 'uiautomationcore.dll' for d in dlls),
            'has_nvspcap': any(d.lower() == 'nvspcap64.dll' for d in dlls),
            'has_nvwgf': any(d.lower() == 'nvwgf2umx.dll' for d in dlls),
        }
    finally:
        k32.CloseHandle(h)

def wait_for_uncloaked(p, timeout_s=6.0):
    t0 = time.perf_counter()
    hwnd = None
    t_hwnd = t_vis = t_uncl = None
    while time.perf_counter() - t0 < timeout_s:
        if p.poll() is not None:
            break
        if hwnd is None:
            hwnd = find_main_hwnd(p.pid)
            if hwnd is not None:
                t_hwnd = (time.perf_counter() - t0) * 1000.0
        if hwnd is not None:
            if t_vis is None and user32.IsWindowVisible(hwnd):
                t_vis = (time.perf_counter() - t0) * 1000.0
            if user32.IsWindowVisible(hwnd) and not is_cloaked(hwnd):
                t_uncl = (time.perf_counter() - t0) * 1000.0
                break
        time.sleep(0.001)
    return hwnd, t_hwnd, t_vis, t_uncl

def stop_proc(p):
    if p.poll() is None:
        p.terminate()
        try:
            p.wait(timeout=2.5)
        except Exception:
            p.kill()
            p.wait(timeout=2.0)

def stats_summary(vals):
    if not vals:
        return {'n': 0}
    s = sorted(vals)
    n = len(s)
    return {
        'n': n,
        'min': round(s[0], 2),
        'p50': round(statistics.median(s), 2),
        'p95': round(s[min(n - 1, int(n * 0.95))], 2),
        'max': round(s[-1], 2),
    }

def sha256_file(path):
    h = hashlib.sha256()
    with open(path, 'rb') as f:
        while True:
            b = f.read(65536)
            if not b:
                break
            h.update(b)
    return h.hexdigest()

def run_suite(exe: str, runs: int, golden_dir: str | None) -> dict:
    tmp = tempfile.mkdtemp(prefix='vesper-hemi-bench-')
    try:
        cfg_default = os.path.join(tmp, 'default.toml')
        with open(cfg_default, 'w') as f:
            f.write('vs_session_restore = false\n')

        results = {
            'exe': exe,
            'exe_size_mib': round(os.path.getsize(exe) / (1024 * 1024), 2),
            'timestamp': time.strftime('%Y-%m-%dT%H:%M:%S'),
            'cpu_count': os.cpu_count() or 1,
            'startup': {},
            'memory': {},
            'idle': {},
            'headless_screenshots': {},
        }

        # 1. Startup benchmarks (Windowed HW, Windowed WARP, Headless HW, Headless WARP)
        for label, extra_env in [
            ('windowed_hw', {}),
            ('windowed_warp', {'BLOOD_UI_FORCE_WARP': '1'}),
        ]:
            hwnds, viss, uncls = [], [], []
            env = os.environ.copy()
            env.update(extra_env)
            for _ in range(runs):
                p = subprocess.Popen([exe, '--demo', '--config', cfg_default, '--cols', '100', '--rows', '30'], env=env)
                _, th, tv, tu = wait_for_uncloaked(p, timeout_s=6.0)
                if th is not None: hwnds.append(th)
                if tv is not None: viss.append(tv)
                if tu is not None: uncls.append(tu)
                stop_proc(p)
                time.sleep(0.12)
            results['startup'][label] = {
                'hwnd_ms': stats_summary(hwnds),
                'visible_ms': stats_summary(viss),
                'uncloaked_ms': stats_summary(uncls),
            }

        for label, extra_env in [
            ('headless_hw', {}),
            ('headless_warp', {'BLOOD_UI_FORCE_WARP': '1'}),
        ]:
            shot = os.path.join(tmp, f'{label}.png')
            times = []
            env = os.environ.copy()
            env.update(extra_env)
            for _ in range(runs):
                t0 = time.perf_counter()
                subprocess.run([exe, '--demo', '--config', cfg_default, '--screenshot', shot], env=env, check=True)
                times.append((time.perf_counter() - t0) * 1000.0)
            results['startup'][label] = {'wall_ms': stats_summary(times)}

        # 2. Detailed memory matrix (HW default, CT=0, 40x10, 180x50, WARP, Minimized)
        mem_configs = [
            ('hw_default_100x30', ['--cols', '100', '--rows', '30'], {}),
            ('hw_no_ct_100x30', ['--cols', '100', '--rows', '30'], {'BLOOD_UI_CLEARTYPE': '0'}),
            ('hw_small_40x10', ['--cols', '40', '--rows', '10'], {}),
            ('hw_large_180x50', ['--cols', '180', '--rows', '50'], {}),
            ('warp_100x30', ['--cols', '100', '--rows', '30'], {'BLOOD_UI_FORCE_WARP': '1'}),
            ('warp_no_ct_100x30', ['--cols', '100', '--rows', '30'], {'BLOOD_UI_FORCE_WARP': '1', 'BLOOD_UI_CLEARTYPE': '0'}),
        ]
        for label, extra_args, extra_env in mem_configs:
            env = os.environ.copy()
            env.update(extra_env)
            p = subprocess.Popen([exe, '--demo', '--config', cfg_default] + extra_args, env=env)
            hwnd, _, _, _ = wait_for_uncloaked(p, timeout_s=6.0)
            time.sleep(0.8)
            results['memory'][label] = sample_memory_detail(p.pid)

            if label == 'hw_default_100x30' and hwnd:
                # Idle CPU visible (3s sample)
                c0 = get_cpu_time_sec(p.pid)
                t0 = time.perf_counter()
                time.sleep(3.0)
                c1 = get_cpu_time_sec(p.pid)
                dt = time.perf_counter() - t0
                results['idle']['visible_cpu_pct'] = round(((c1 - c0) / (dt * results['cpu_count'])) * 100.0, 4)

                # Minimize and measure after 6s (covering 5s minimize-evict threshold)
                user32.ShowWindow(hwnd, SW_MINIMIZE)
                time.sleep(6.0)
                results['memory']['hw_minimized_6s'] = sample_memory_detail(p.pid)
                c2 = get_cpu_time_sec(p.pid)
                t2 = time.perf_counter()
                time.sleep(3.0)
                c3 = get_cpu_time_sec(p.pid)
                dt2 = time.perf_counter() - t2
                results['idle']['minimized_cpu_pct'] = round(((c3 - c2) / (dt2 * results['cpu_count'])) * 100.0, 4)
                user32.ShowWindow(hwnd, SW_RESTORE)
                time.sleep(0.3)
            stop_proc(p)
            time.sleep(0.15)

        # 3. Headless golden visual-parity screenshots across all 4 modes
        for mode in ('terminal', 'splits', 'palette', 'settings'):
            shot_path = os.path.join(golden_dir if golden_dir else tmp, f'golden_{mode}.png')
            if golden_dir:
                os.makedirs(golden_dir, exist_ok=True)
            t0 = time.perf_counter()
            subprocess.run(
                [exe, '--demo', '--headless-mode', mode, '--screenshot', shot_path],
                check=True,
            )
            ms = round((time.perf_counter() - t0) * 1000.0, 1)
            results['headless_screenshots'][mode] = {
                'ms': ms,
                'bytes': os.path.getsize(shot_path),
                'sha256': sha256_file(shot_path),
            }

        return results
    finally:
        shutil.rmtree(tmp, ignore_errors=True)

def print_summary(res: dict, base: dict | None = None):
    print(f"\n=== Project Hemoglobin Benchmark Summary ({res['exe']}) ===")
    print(f"Binary: {res['exe_size_mib']:.2f} MiB | CPUs: {res['cpu_count']}")
    def delta(cur, old, unit=''):
        if old is None: return ''
        d = cur - old
        return f' ({d:+.2f}{unit})'

    print('\n[Startup (median ms)]')
    for k, v in res['startup'].items():
        metric_key = 'uncloaked_ms' if 'uncloaked_ms' in v else 'wall_ms'
        cur = v[metric_key].get('p50', 0)
        old = base['startup'].get(k, {}).get(metric_key, {}).get('p50') if base else None
        print(f'  {k:18s}: p50={cur:7.1f} ms | min={v[metric_key].get("min",0):6.1f} | p95={v[metric_key].get("p95",0):7.1f}{delta(cur, old, " ms")}')

    print('\n[Memory (MiB)]')
    for k, v in res['memory'].items():
        if not v: continue
        ob = base['memory'].get(k, {}) if base else {}
        print(
            f"  {k:20s}: WS={v['total_ws_mib']:6.2f}{delta(v['total_ws_mib'], ob.get('total_ws_mib'))} | "
            f"PrivWS={v['private_ws_mib']:6.2f}{delta(v['private_ws_mib'], ob.get('private_ws_mib'))} | "
            f"PrivCommit={v['private_commit_mib']:6.2f}{delta(v['private_commit_mib'], ob.get('private_commit_mib'))} | "
            f"WC={v['wc_commit_mib']:5.2f} | UIA={v['has_uia']} | Handles={v['handles']}"
        )

    print('\n[Idle CPU % (normalized across logical cores)]')
    for k, v in res['idle'].items():
        old = base['idle'].get(k) if base else None
        print(f'  {k:22s}: {v:.4f}%{delta(v, old, "%")}')

    print('\n[Headless Golden Parity]')
    for k, v in res['headless_screenshots'].items():
        old_sha = base['headless_screenshots'].get(k, {}).get('sha256') if base else None
        eq = '' if old_sha is None else (' [EXACT MATCH]' if old_sha == v['sha256'] else ' [DIFF!]')
        print(f"  {k:10s}: {v['ms']:6.1f} ms | {v['bytes']:7d} B | sha={v['sha256'][:12]}{eq}")

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--exe', required=True)
    ap.add_argument('--out', required=True)
    ap.add_argument('--runs', type=int, default=3)
    ap.add_argument('--golden-dir', default=None)
    ap.add_argument('--compare', default=None)
    args = ap.parse_args()

    res = run_suite(args.exe, args.runs, args.golden_dir)
    os.makedirs(os.path.dirname(os.path.abspath(args.out)), exist_ok=True)
    with open(args.out, 'w') as f:
        json.dump(res, f, indent=2)
    base = None
    if args.compare and os.path.exists(args.compare):
        with open(args.compare) as f:
            base = json.load(f)
    print_summary(res, base)

if __name__ == '__main__':
    main()
