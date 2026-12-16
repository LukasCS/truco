#!/usr/bin/env python3
"""One command that builds Truco and checks that it really works.

Usage: python tools/see_it_run.py [--update-site]

Checks: code analysis, all tests, 200 computer matches with no rule errors,
a release web build, and the static site served over HTTP the way GitHub
Pages serves it. Exit code 0 means every check passed.
"""
import functools
import http.server
import json
import os
import re
import shutil
import socketserver
import subprocess
import sys
import tempfile
import threading
import urllib.request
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
FLUTTER = shutil.which("flutter")
results = []


def check(name, ok, detail=""):
    results.append(ok)
    print(f"[{'PASS' if ok else 'FAIL'}] {name}" + (f" - {detail}" if detail else ""), flush=True)
    return ok


def run(cmd, timeout=900, stdout_only=False):
    p = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, timeout=timeout)
    return p.returncode, p.stdout if stdout_only else p.stdout + p.stderr


def main():
    if not check("flutter is installed", FLUTTER is not None, FLUTTER or "flutter not on PATH"):
        return 1
    _, out = run([FLUTTER, "--version"])
    check("flutter version", True, out.strip().splitlines()[0])

    code, out = run([FLUTTER, "analyze"])
    check("flutter analyze finds no issues", code == 0 and "No issues found" in out)

    code, out = run([FLUTTER, "test"])
    counts = re.findall(r"\+(\d+): All tests passed", out)
    check("all tests pass", code == 0 and bool(counts), f"{counts[0]} tests" if counts else out[-300:])

    code, out = run(["dart", "run", "tool/simulate.dart", "200"], stdout_only=True)
    try:
        data = json.loads(out[out.index("{"):])
        bad = sum(v["rule_violations"] for v in data.values() if isinstance(v, dict))
        check("600 computer matches, no rule errors", code == 0 and bad == 0,
              f"heuristic player beat random moves {data['smart_vs_random']['wins'][0]} of 200")
    except ValueError:
        check("600 computer matches, no rule errors", False, out[-300:])

    code, out = run([FLUTTER, "build", "web", "--release", "--no-web-resources-cdn", "--base-href", "/truco/"])
    built = ROOT / "build" / "web"
    check("release web build", code == 0 and (built / "main.dart.js").exists())
    if "--update-site" in sys.argv and code == 0:
        shutil.rmtree(ROOT / "site", ignore_errors=True)
        shutil.copytree(built, ROOT / "site")
        check("copied the build into site/", True)

    site = ROOT / "site"
    check("site/ has the web build", (site / "index.html").exists() and (site / "main.dart.js").exists())
    js = (site / "main.dart.js").read_text(encoding="utf-8", errors="replace")
    check("site/ contains the game (title and online code format)", "Truco chileno" in js and "TRUCO1:" in js)
    index = (site / "index.html").read_text(encoding="utf-8")
    check("site/index.html is set for https://lukascs.github.io/truco/", '<base href="/truco/">' in index)
    if shutil.which("node"):
        code, out = run(["node", "--check", str(site / "main.dart.js")])
        check("main.dart.js is valid JavaScript (node --check)", code == 0, out.strip()[:200])

    # Serve the folder at /truco/ like GitHub Pages and fetch the files a browser loads first.
    with tempfile.TemporaryDirectory() as tmp:
        try:
            os.symlink(site, Path(tmp) / "truco")
        except OSError:
            # Windows allows symbolic links only with Developer Mode or administrator rights: copy instead.
            shutil.copytree(site, Path(tmp) / "truco")
        handler = functools.partial(http.server.SimpleHTTPRequestHandler, directory=tmp)
        handler.log_message = lambda *a: None
        with socketserver.TCPServer(("127.0.0.1", 0), handler) as httpd:
            port = httpd.server_address[1]
            threading.Thread(target=httpd.serve_forever, daemon=True).start()
            for path in ["", "flutter_bootstrap.js", "main.dart.js", "canvaskit/canvaskit.wasm",
                         "assets/fonts/Roboto-Regular.ttf", "manifest.json"]:
                url = f"http://127.0.0.1:{port}/truco/{path}"
                try:
                    with urllib.request.urlopen(url, timeout=10) as r:
                        size = len(r.read())
                        check(f"static server returns /truco/{path}", r.status == 200 and size > 0, f"{size} bytes")
                except Exception as e:  # noqa: BLE001
                    check(f"static server returns /truco/{path}", False, str(e))
            httpd.shutdown()

    passed = sum(results)
    print(f"\n{passed} of {len(results)} checks passed")
    return 0 if all(results) else 1


if __name__ == "__main__":
    sys.exit(main())
