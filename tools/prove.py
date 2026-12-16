#!/usr/bin/env python3
"""Re-measures the numbers stated in the README.

Usage: python tools/prove.py [matches]   (default 1000)
Plays computer matches with fixed seeds and prints the results.
"""
import json
import subprocess
import sys
from pathlib import Path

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
