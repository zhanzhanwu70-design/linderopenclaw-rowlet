#!/usr/bin/env python3
"""
rev30 標準 transcript 查詢腳本（rowlet 專用）

用途：取代每輪手寫的 transcript SQL，避免重複踩 rev29 的 schema 錯誤。

rev29 的兩個坑（此腳本已修正）：
  1. 欄位是 `created_at`（epoch 毫秒）不是 `ts`；內容在 `event_json`（JSON 字串）不是 `message` 欄。
  2. `stopReason` 有 4 種值，`toolUse` 是「呼叫工具後暫停」的中途狀態，不是成功也不是失敗。

OpenClaw 會封鎖外部 sqlite3 直接開 state 目錄下的 DB
=> 必須先 cp 到 /tmp 再用 mode=ro URI 開啟。

用法:
  python3 ~/.openclaw/workspace-rowlet/scripts/hb_transcript.py [--minutes 90] [--agent rowlet] [--providers]
"""
import argparse
import datetime
import json
import os
import shutil
import sqlite3
import sys
import tempfile

STATE = os.path.expanduser("~/.openclaw/agents")
AGENTS = ["rowlet", "charizard", "mrmime", "roaringmoon", "greninja", "gengar", "celesteela"]
TZ = datetime.timezone(datetime.timedelta(hours=8))

# stopReason 語義（rev30 修正版）
#   stop    -> 最終回覆完成（成功終點）
#   toolUse -> 呼叫工具後暫停，等待工具結果（中途狀態，非錯誤）
#   error / aborted -> 真失敗
#   None / 其他 -> 忽略
SUCCESS = {"stop"}
FAILURE = {"error", "aborted"}
IN_PROGRESS = {"toolUse"}


def copy_db(agent, tmpdir):
    src = os.path.join(STATE, agent, "agent", "openclaw-agent.sqlite")
    if not os.path.exists(src):
        return None
    dst = os.path.join(tmpdir, f"{agent}.sqlite")
    shutil.copy2(src, dst)
    return dst


def scan(agent, path, minutes, limit=400):
    con = sqlite3.connect(f"file:{path}?mode=ro", uri=True)
    cur = con.cursor()
    cut = int(
        (datetime.datetime.now(datetime.timezone.utc) - datetime.timedelta(minutes=minutes)).timestamp() * 1000
    )
    rows = cur.execute(
        """SELECT created_at, event_json FROM transcript_events
           WHERE message_role='assistant' AND created_at > ? ORDER BY created_at DESC LIMIT ?""",
        (cut, limit),
    ).fetchall()
    con.close()

    counts, providers, last = {}, {}, None
    for created_at, event_json in rows:
        try:
            event = json.loads(event_json)
        except (TypeError, ValueError):
            event = {}
        msg = event.get("message") or {}
        sr = msg.get("stopReason")
        counts[sr] = counts.get(sr, 0) + 1
        prov = msg.get("provider")
        if prov:
            providers[prov] = providers.get(prov, 0) + 1
        if last is None:
            last = (created_at, sr, prov)
    return counts, providers, last, len(rows)


def fmt_ts(ms):
    if not ms:
        return "n/a"
    return datetime.datetime.fromtimestamp(ms / 1000, TZ).strftime("%H:%M:%S")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--minutes", type=int, default=90)
    ap.add_argument("--agent", default=None, help="只查單一 agent")
    ap.add_argument("--providers", action="store_true", help="顯示實際服務通道統計")
    args = ap.parse_args()

    agents = [args.agent] if args.agent else AGENTS
    tmpdir = tempfile.mkdtemp(prefix="hb_tx_")
    try:
        grand = {}
        print(f"=== transcript stopReason 統計 (last {args.minutes} min) ===")
        for agent in agents:
            dst = copy_db(agent, tmpdir)
            if not dst:
                continue
            counts, providers, last, n = scan(agent, dst, args.minutes)
            ok = sum(v for k, v in counts.items() if k in SUCCESS)
            bad = sum(v for k, v in counts.items() if k in FAILURE)
            mid = sum(v for k, v in counts.items() if k in IN_PROGRESS)
            for k, v in counts.items():
                grand[k] = grand.get(k, 0) + v
            detail = ", ".join(f"{k}={v}" for k, v in sorted(counts.items(), key=lambda x: -x[1]))
            print(f"  {agent:12s} n={n:<4d} stop={ok:<3d} error={bad:<3d} toolUse={mid:<4d} | {detail}")
            print(f"  {'':12s} last={fmt_ts(last[0]) if last else 'n/a'}/{last[1] if last else '-'}"
                  f"/{last[2] if last else '-'}")
            if args.providers and providers:
                pstr = ", ".join(f"{k}={v}" for k, v in sorted(providers.items(), key=lambda x: -x[1]))
                print(f"  {'':12s} providers: {pstr}")

        gok = sum(v for k, v in grand.items() if k in SUCCESS)
        gbad = sum(v for k, v in grand.items() if k in FAILURE)
        gmid = sum(v for k, v in grand.items() if k in IN_PROGRESS)
        print(f"\n  GRAND TOTAL: stop={gok} error={gbad} toolUse={gmid} "
              f"| 終止成功率={gok}/{gok + gbad}" + (f" = {100.0 * gok / (gok + gbad):.1f}%" if (gok + gbad) else ""))
    finally:
        shutil.rmtree(tmpdir, ignore_errors=True)


if __name__ == "__main__":
    main()
