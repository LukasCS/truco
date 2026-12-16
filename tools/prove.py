#!/usr/bin/env python3
"""Re-measures the numbers stated in the README.

Usage: python tools/prove.py [matches]   (default 1000)
Plays computer matches with fixed seeds and prints the results.
"""
import json
import subprocess
import sys
from pathlib import Path

# Windows: npm and npx are .cmd files that subprocess finds only by full path, and program
# output is UTF-8 while Python reads it as the Windows code page by default.
if sys.platform == "win32":
    import shutil as _shutil
    _subprocess_run = subprocess.run
    _subprocess_popen = subprocess.Popen

    def _win_args(cmd, kw):
        if isinstance(cmd, (list, tuple)) and cmd and not kw.get("shell"):
            found = _shutil.which(str(cmd[0]))
            if found:
                cmd = [found, *cmd[1:]]
        if kw.get("text") or kw.get("universal_newlines"):
            kw.setdefault("encoding", "utf-8")
            kw.setdefault("errors", "replace")
        return cmd, kw

    def _run(cmd, *args, **kw):
        cmd, kw = _win_args(cmd, kw)
        return _subprocess_run(cmd, *args, **kw)

    class _Popen(_subprocess_popen):
        def __init__(self, cmd, *args, **kw):
            cmd, kw = _win_args(cmd, kw)
            super().__init__(cmd, *args, **kw)

    subprocess.run = _run
    subprocess.Popen = _Popen


ROOT = Path(__file__).resolve().parent.parent
n = sys.argv[1] if len(sys.argv) > 1 else "1000"
out = subprocess.run(["dart", "run", "tool/simulate.dart", n], cwd=ROOT, capture_output=True, text=True, check=True).stdout
data = json.loads(out[out.index("{"):])
for key in ["smart_vs_random", "smart_vs_smart", "smart_vs_random_no_flor_flor_negra"]:
    r = data[key]
    print(f"{key}: {r['matches']} matches, wins {r['wins'][0]}-{r['wins'][1]}, "
          f"{r['hands']} hands, {r['actions']} moves, {r['rule_violations']} rule errors")
print(f"heuristic player win rate against random moves: {data['smart_win_rate_vs_random']:.1%}")
print(f"time: {data['seconds']} s")
sys.exit(0 if all(data[k]["rule_violations"] == 0 for k in ["smart_vs_random", "smart_vs_smart"]) else 1)
