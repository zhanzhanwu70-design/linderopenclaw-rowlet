#!/usr/bin/env bash
# sec-intake-guard.sh — 資安基線快照 + 模型/權重 intake 閘門（唯讀、不需 root）
#
# 背景（2026-11-29 威脅）:
#   - GGUF 供應鏈投毒：Hugging Face 5 個惡意 GGUF（chat template 內藏指令，
#     讓 agent 下載並執行 RAT），掃描 3,273,389 repos / 2,428 downloads。
#   - 勒索軟體 11 月創高（Q3 2,830 victims / 117 brands），入口＝遠端支援工具
#     （ScreenConnect / 假 help desk）→ 本機 AnyDesk 7070 + x11vnc 5900 曝露需盤點。
#
# 用法: bash scripts/sec-intake-guard.sh [--write]
#   （預設只印；--write 才更新 baseline 檔 state/sec-baseline.json）
set -uo pipefail
WS="$HOME/.openclaw/workspace-rowlet"
STATE="$WS/state/sec-baseline.json"
WRITE=0
[ "${1:-}" = "--write" ] && WRITE=1

echo "=== 模型/權重 intake 閘門 (GGUF 投毒 TTP) ==="
SCAN_DIRS=("$HOME/.cache/huggingface" "$HOME/llm-wiki" "$HOME/.openclaw" "/opt" "$HOME/models")
FOUND=0
for d in "${SCAN_DIRS[@]}"; do
  [ -d "$d" ] || continue
  while IFS= read -r f; do
    [ -z "$f" ] && continue
    FOUND=$((FOUND+1))
    SZ=$(stat -c %s "$f" 2>/dev/null)
    SHA=$(sha256sum "$f" 2>/dev/null | cut -c1-16)
    echo "  [model] $f  (${SZ} bytes, sha256:${SHA}…)"
  done < <(find "$d" -maxdepth 6 \( -iname '*.gguf' -o -iname '*.ggml' -o -iname '*.safetensors' \) -type f -size +1M 2>/dev/null | head -20)
done
[ "$FOUND" -eq 0 ] && echo "  [OK] 掃描區內未發現 GGUF/GGML/safetensors 權重檔 → 未曝險"

echo ""
echo "=== 權重檔內容掃描（chat template 指令注入 / 隱藏 RAT 指標）==="
PAT='curl[[:space:]]|wget[[:space:]]|powershell|Invoke-WebRequest|IEX[ (]|%TEMP%|\\TEMP\\|d\.exe|ollie|FromBase64String|downloadstring|bash[[:space:]]+-c'
HITS=0
for d in "${SCAN_DIRS[@]}"; do
  [ -d "$d" ] || continue
  while IFS= read -r f; do
    [ -z "$f" ] && continue
    OUT=$(LC_ALL=C grep -a -o -m5 -E "$PAT" "$f" 2>/dev/null | sort -u | tr '\n' ' ')
    if [ -n "$OUT" ]; then
      echo "  [!!] $f → $OUT"
      HITS=$((HITS+1))
    fi
  done < <(find "$d" -maxdepth 6 \( -iname '*.gguf' -o -iname '*.ggml' \) -type f -size +1M 2>/dev/null | head -20)
done
[ "$HITS" -eq 0 ] && echo "  [OK] 未命中已知 RAT/指令注入特徵"

echo ""
echo "=== 遠端存取面盤點（勒索軟體入口向量）==="
if command -v ss >/dev/null 2>&1; then
  ss -tlnp 2>/dev/null | grep -E ':(5900|7070|3389|22)\b' | sed 's/^/  /' || echo "  [OK] 無 5900/7070/3389 監聽"
fi
for p in x11vnc anydesk; do
  if pgrep -x "$p" >/dev/null 2>&1; then
    echo "  [!!] $p 執行中: $(pgrep -x "$p" | tr '\n' ' ')"
  fi
done
[ -f /etc/x11vnc.pass ] && echo "  [i] /etc/x11vnc.pass mode=$(stat -c %a /etc/x11vnc.pass) size=$(stat -c %s /etc/x11vnc.pass)"

echo ""
echo "=== openclaw audit 計數（漂移偵測）==="
AUD_FILE=$(mktemp /tmp/oc-audit-XXXXXX.json)
timeout 220 openclaw security audit --deep --json > "$AUD_FILE" 2>/dev/null
if [ -s "$AUD_FILE" ] && python3 -c "import json;json.load(open('$AUD_FILE'))" 2>/dev/null; then
  C=$(python3 -c "import json;d=json.load(open('$AUD_FILE'));s=d.get('summary',{});print(s.get('critical',0),s.get('warn',0),s.get('info',0))" 2>/dev/null)
  echo "  critical/warn/info = ${C:-解析失敗}"
else
  echo "  [i] audit 無輸出或解析失敗"
fi

echo ""
echo "=== 防火牆狀態（未啟用 = 曝露面無阻擋）==="
UFWCONF=/etc/ufw/ufw.conf
if [ -f "$UFWCONF" ]; then
  EN=$(grep -E '^ENABLED' "$UFWCONF" | cut -d= -f2)
  echo "  ufw.service=$(systemctl is-active ufw 2>/dev/null)  ufw.conf ENABLED=${EN:-?}"
  [ "${EN:-no}" = "no" ] && echo "  [!!] ufw 規則從未生效（service 跑著但沒 enable）→ 所有對外 port 皆無過濾"
fi

SNAP=$(python3 - "$AUD_FILE" <<'PY' 2>/dev/null
import json,sys
try:
    d=json.load(open(sys.argv[1]))
except Exception:
    print("{}"); raise SystemExit
s=d.get('summary',{})
crit=[f.get('title','') for f in d.get('findings',[]) if f.get('severity')=='critical']
print(json.dumps({"critical":s.get('critical',0),"warn":s.get('warn',0),"info":s.get('info',0),"crit_titles":sorted(crit)}))
PY
)

if [ "$WRITE" -eq 1 ] && [ -n "$SNAP" ] && [ "$SNAP" != "{}" ]; then
  mkdir -p "$(dirname "$STATE")"
  PREV=""
  [ -f "$STATE" ] && PREV=$(python3 -c "import json;d=json.load(open('$STATE'));print(d.get('critical'),d.get('warn'),d.get('info'))" 2>/dev/null)
  NOW=$(printf '%s' "$SNAP" | python3 -c "import json,sys;d=json.load(sys.stdin);print(d['critical'],d['warn'],d['info'])" 2>/dev/null)
  if [ -n "$PREV" ] && [ "$PREV" != "$NOW" ]; then
    echo "  [DRIFT] audit 計數變化: $PREV → $NOW（新增 critical 需逐條驗真偽）"
  else
    echo "  [OK] audit 計數與上次一致（$NOW）"
  fi
  printf '%s' "$SNAP" > "$STATE"
  echo "  已寫入 baseline: $STATE"
else
  echo "  （加 --write 才更新 baseline）"
fi
echo "=== 完 $(date '+%F %T %Z') ==="
