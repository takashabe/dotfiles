#!/usr/bin/env python3
"""Collect recent Claude Code sessions, the git state of the worktrees they touched, and the user's PRs.

Usage:
  collect.py [--since YYYY-MM-DD] [--days N]   overview of every session in the period
  collect.py --session <id-prefix> [--tail N]  last N turns of one session
"""
import argparse
import datetime as dt
import glob
import json
import os
import subprocess
from collections import defaultdict

PROJECTS = os.path.expanduser("~/.claude/projects")
SKILL_MARK = "dev-recap"


def sh(args, cwd=None):
    try:
        r = subprocess.run(args, cwd=cwd, capture_output=True, text=True, timeout=60)
    except (OSError, subprocess.TimeoutExpired):
        return None
    return r.stdout.strip() if r.returncode == 0 else None


def local(ts):
    if not ts:
        return ""
    t = dt.datetime.fromisoformat(ts.replace("Z", "+00:00")).astimezone()
    return t.strftime("%m-%d %H:%M")


def text_of(content):
    if isinstance(content, str):
        return content
    return " ".join(
        x.get("text", "") for x in content or [] if isinstance(x, dict) and x.get("type") == "text"
    )


def turns(path):
    """Yield (kind, ts, text, record) for main-chain user prompts and assistant texts."""
    for line in open(path, errors="ignore"):
        try:
            d = json.loads(line)
        except json.JSONDecodeError:
            continue
        if d.get("isSidechain"):
            continue
        t = d.get("type")
        if t in ("custom-title", "summary"):
            yield ("title", None, d.get("customTitle") or d.get("summary"), d)
            continue
        if t not in ("user", "assistant"):
            continue
        content = d.get("message", {}).get("content")
        if d.get("isMeta"):
            txt = text_of(content)
            if txt.startswith("Base directory for this skill: "):
                yield ("U", d.get("timestamp"), txt, d)
            continue
        if t == "user":
            if isinstance(content, list) and any(
                isinstance(x, dict) and x.get("type") == "tool_result" for x in content
            ):
                continue
            txt = text_of(content).strip()
            if txt.startswith("<command-name>"):
                name = txt.split("<command-name>")[1].split("</command-name>")[0]
                yield ("U", d.get("timestamp"), name, d)
            elif txt and not txt.startswith("<"):
                yield ("U", d.get("timestamp"), txt, d)
        elif isinstance(content, list):
            txt = text_of(content).strip()
            if txt:
                yield ("A", d.get("timestamp"), txt, d)


def one(s, n):
    s = " ".join((s or "").split())
    if s.startswith("Base directory for this skill: "):
        s = "[skill " + s.split()[5].rstrip("/").rsplit("/", 1)[-1] + "]"
    return s if len(s) <= n else s[:n] + "…"


def overview(since):
    cut = since.timestamp()
    sessions = []
    for path in glob.glob(f"{PROJECTS}/*/*.jsonl"):
        if os.path.getmtime(path) < cut or "/-tmp/" in path:
            continue
        s = {"id": os.path.basename(path)[:-6], "title": None, "cwd": None, "branch": None,
             "first": None, "last_u": None, "last_a": None, "last_ts": None, "n": 0}
        for kind, ts, txt, d in turns(path):
            if kind == "title":
                s["title"] = txt
                continue
            s["cwd"] = d.get("cwd") or s["cwd"]
            s["branch"] = d.get("gitBranch") or s["branch"]
            s["last_ts"] = ts or s["last_ts"]
            if kind == "U":
                s["n"] += 1
                s["first"] = s["first"] or txt
                s["last_u"] = txt
            else:
                s["last_a"] = txt
        if not s["last_a"] or not s["last_ts"]:
            continue
        if dt.datetime.fromisoformat(s["last_ts"].replace("Z", "+00:00")).timestamp() < cut:
            continue
        if SKILL_MARK in (s["first"] or ""):
            continue
        sessions.append(s)
    sessions.sort(key=lambda s: s["last_ts"], reverse=True)

    print(f"# Sessions since {since:%Y-%m-%d} ({len(sessions)})\n")
    for s in sessions:
        print(f"## {local(s['last_ts'])} {s['id']} turns={s['n']}" + (f" title={s['title']}" if s["title"] else ""))
        print(f"cwd={s['cwd']} branch={s['branch']}")
        print(f"FIRST: {one(s['first'], 200)}")
        print(f"LAST_USER: {one(s['last_u'], 300)}")
        print(f"LAST_ASSISTANT: {one(s['last_a'], 400)}\n")

    repos = defaultdict(set)
    for s in sessions:
        if not s["cwd"] or not os.path.isdir(s["cwd"]):
            continue
        top = sh(["git", "-C", s["cwd"], "rev-parse", "--show-toplevel"])
        common = sh(["git", "-C", s["cwd"], "rev-parse", "--path-format=absolute", "--git-common-dir"])
        if top and common:
            repos[os.path.dirname(common)].add(top)

    print("# Worktrees touched in the period (only ones with something unfinished)\n")
    for repo, tops in sorted(repos.items()):
        for top in sorted(tops):
            dirty = sh(["git", "-C", top, "status", "--porcelain"])
            dirty_n = len(dirty.splitlines()) if dirty else 0
            branch = sh(["git", "-C", top, "branch", "--show-current"]) or "(detached)"
            ahead = sh(["git", "-C", top, "rev-list", "--count", "@{u}..HEAD"])
            unpushed = ""
            if ahead is None:
                me = sh(["git", "-C", top, "config", "user.email"]) or ""
                base = sh(["git", "-C", top, "symbolic-ref", "--short", "refs/remotes/origin/HEAD"]) or "origin/main"
                mine = sh(["git", "-C", top, "rev-list", "--count", f"--author={me}", f"{base}..HEAD"]) if me else None
                if mine and mine != "0":
                    unpushed = f"no-upstream, {mine} own commits not in {base}"
            elif ahead != "0":
                unpushed = f"{ahead} commits ahead of upstream"
            if dirty_n or unpushed:
                parts = [f"uncommitted={dirty_n}"] + ([unpushed] if unpushed else [])
                print(f"- {top} [{branch}] " + ", ".join(parts))
    print()

    print("# My PRs updated in the period\n")
    for repo in sorted(repos):
        remote = sh(["git", "-C", repo, "remote", "get-url", "origin"]) or ""
        if "github.com" not in remote:
            continue
        out = sh([
            "gh", "pr", "list", "--author", "@me", "--state", "all",
            "--search", f"updated:>={since:%Y-%m-%d}", "--limit", "50",
            "--json", "number,title,state,reviewDecision,baseRefName,headRefName,url",
            "--jq", '.[] | "- \\(.state) \\(.reviewDecision) \\(.baseRefName)<-\\(.headRefName) \\(.title) \\(.url)"',
        ], cwd=repo)
        print(f"## {repo}")
        print(out if out is not None else "(gh failed)")
        print()


def tail(prefix, n):
    paths = [p for p in glob.glob(f"{PROJECTS}/*/{prefix}*.jsonl")]
    if len(paths) != 1:
        raise SystemExit(f"session prefix {prefix!r} matched {len(paths)} files")
    rows = [(k, ts, txt) for k, ts, txt, _ in turns(paths[0]) if k != "title"]
    print(f"# {paths[0]}\n")
    for k, ts, txt in rows[-n:]:
        print(f"[{k} {local(ts)}] {one(txt, 1500 if k == 'A' else 500)}\n")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--since", help="YYYY-MM-DD (local)")
    ap.add_argument("--days", type=int, default=7)
    ap.add_argument("--session")
    ap.add_argument("--tail", type=int, default=20)
    a = ap.parse_args()
    if a.session:
        tail(a.session, a.tail)
        return
    if a.since:
        since = dt.datetime.strptime(a.since, "%Y-%m-%d")
    else:
        today = dt.datetime.now().replace(hour=0, minute=0, second=0, microsecond=0)
        since = today - dt.timedelta(days=a.days)
    overview(since)


if __name__ == "__main__":
    main()
