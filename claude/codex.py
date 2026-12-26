#!/usr/bin/env python3
# The conversation of one `codex exec` run, read from Codex's own record.
#   codex.py SINCE_MS  ->  {"id", "prompt", "replies": [...], "steps": n, "done": bool}
import glob, json, os, sys, time
from datetime import datetime

since = float(sys.argv[1]) / 1000
found = []
for days in (0, 1):
    day = time.strftime("%Y/%m/%d", time.localtime(since + days * 86400))
    for path in glob.glob((os.environ.get("CODEX_HOME") or os.path.expanduser("~/.codex")) + "/sessions/" + day + "/rollout-*.jsonl"):
        try:
            with open(path, encoding="utf-8") as f:
                meta = json.loads(f.readline())["payload"]
            start = datetime.fromisoformat(meta["timestamp"].replace("Z", "+00:00")).timestamp()
        except (OSError, ValueError, KeyError):
            continue
        # The first run that began once the command did.
        if meta.get("originator") == "codex_exec" and since - 3 <= start <= since + 120:
            found.append((start, path, meta.get("id", "")))

out = {}
if found:
    _, path, name = min(found)
    out = {"id": name, "prompt": "", "replies": [], "steps": 0, "done": False}
    with open(path, encoding="utf-8") as f:
        for line in f:
            try:
                o = json.loads(line)
            except ValueError:
                continue
            p = o.get("payload") or {}
            kind = p.get("type")
            if kind in ("custom_tool_call", "function_call"):
                out["steps"] += 1
            elif kind == "task_complete":
                out["done"] = True
            elif kind == "message" and p.get("role") in ("user", "assistant"):
                text = "".join(c.get("text", "") for c in p.get("content") or []).strip()
                if p["role"] == "assistant" and text:
                    out["replies"].append(text[:6000])
                elif text and not text.startswith("<") and not out["prompt"]:
                    out["prompt"] = text[:12000]
    out["replies"] = out["replies"][-20:]
json.dump(out, sys.stdout, ensure_ascii=False)
