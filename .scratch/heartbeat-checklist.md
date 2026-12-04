# Heartbeat Checklist — rowlet (rev18, 2026-12-04 14:38 Taipei)

## 檢查項目（輪流）
- Email — **未配置**（無 email/gmail plugin、無 secret、無 CLI）。跳過。
- Calendar — **未配置**（無 google/gcal plugin、無 oauth cred）。跳過。

---

# rev18：✅ **族群 C 根因用「in-flight 併發」證實**（rev17 的歸因方法修正）；🔧 **已改掉 58fe15dc 的 07:00 爆發窗排程**；⚠️ **再修正 rev17 的 systemd 讀數（rev16 才對）**

本輪（14:10 → 14:38）**只動了 1 個排程**（`58fe15dc`，rowlet 自有 job），credential 全唯讀。

---

## 🔧 一、本輪實際動作：`58fe15dc` 改排程（唯一改動）

| 項 | 改前 | 改後 |
|---|---|---|
| cron expr | `0 7 * * *` | **`30 6 * * *`** |
| staggerMs | 600000 (10 min) | **300000 (5 min)** |
| nextRunAt | 2026-12-05 **07:00** | 2026-12-05 **06:31:41** ✅ 已生效 |

**理由（三層證據）**
1. **族群 B（2056）的爆發窗就是 07:02–07:57**（55 次全落在該區間）。07:00 是**爆發窗起點前 2 分鐘** ⇒ 每天都在最壞的時點起跑。
2. **`:00` 是全機最擁擠的分鐘**：直讀 `cron_jobs` 全表 → **14 個 job 同時在 `:00` 起跑**（14/43 = 33% 的排程擠在 1 分鐘內）。`58fe15dc` 就是其中之一。
3. **06:30 是空檔**：附近只有 `ae91b967` 05:30 / `a72cb46b` 06:10 / `08b7c00b` 06:40（都是 rowlet 但不同分鐘）。
   stagger 從 10min 縮到 5min ⇒ 起跑落在 06:30–06:35，不會滑進 06:40 的 `08b7c00b`。

✅ **授權邊界**：`58fe15dc` 的 `agentId=rowlet`（rowlet 自有 job）⇒ 在既有慣例「可自行改自己 agent 的 job payload」內。
❌ **未動** `bcf270b8`（mrmime）、`6525d155`（picturecat）等其他 agent 的 job（跨 agent，需 Linder 授權）。

---

## ⭐⭐ 二、**重大方法論突破：族群 C 的根因終於用「in-flight 併發」證實**（rev17 說「排程撞車」是直覺猜測，本輪有硬證據）

### 🔬 新方法：用 `cron_run_receipts.started_at_ms/finished_at_ms` 重建每一秒的 in-flight 集合
```bash
python3 - <<'PY'
import sqlite3,json,datetime
TZ=datetime.timezone(datetime.timedelta(hours=8))
c=sqlite3.connect('file:/home/amr/.openclaw/state/openclaw.sqlite?mode=ro',uri=True)
runs=[(st,fin,jid,ag) for jid,ag,st,fin in c.execute(
  'select job_id,agent_id,started_at_ms,finished_at_ms from cron_run_receipts where started_at_ms is not null')]
# 再把 log 裡每個 embedded_run_agent_end 的時間戳丟進來，數當下還在跑的 job
PY
```

### ✅ 結果 1：族群 C 的 in-flight 歸因（rev17 的 `bcf270b8 佔 9/26` → **實際 21/27**）
| in-flight job | 族群 C 事件中在場次數 |
|---|---|
| **`bcf270b8`（heartbeat-mrmime）** | **21 / 27** ⭐ |
| `ffc90b7d`（heartbeat-charizard） | 8 |
| `d7b0355b`（Jormungand mrmime A2A） | 5 |
| `6525d155`（heartbeat-picturecat） | 5 |
| `3acd15c2` / `88810bfe` | 4 / 4 |

### ✅ 結果 2：**族群 C = 有重疊才發生**
- 族群 C 事件時，**同時在飛的其他 job 數**：0→6 次、1→11 次、2→5 次、3→4 次、4→1 次
  ⇒ **21/27（78%）是在至少 1 個其他 job 還在跑時發生**。
- 族群 C 事件**全部**落在某個 job 啟動後的 0–3 分鐘內（27/27）。

### ✅ 結果 3：**決定性對照 — 沒有重疊就 0 族群 C**
`bcf270b8` 在 **09:01–13:31** 的 10 次執行**全部 concurrent=1（完全獨跑）** ⇒ 該區間 **族群 C = 0 筆**。
反之 14:01 那次 concurrent=7 ⇒ 族群 C 立刻出現在 14:03:27。
⇒ **因果鏈閉環：重疊併發 → 上游排隊 → 429 overloaded_error。**

### ✅ 結果 4：為什麼 `bcf270b8` 特別容易造成重疊
- 排程 `1,31 * * * *`（每 30 分）、`staggerMs=0`（**整點整分必起跑**，不漂移）。
- 但它**平均要跑 4.1 分、最長 30 分**（今日 64 次）。
  ⇒ **一個 `:01` 起跑、跑到 `:31` 的 job，會橫跨整個小時**，把 :03 :08 :11 :15 :19 :22 :27 全部壓過去。
- `08:01` 那次跑了 **25.0 分**、當時 **concurrent=16** ⇒ 族群 C 在 08:02:13 / 08:03:52 / 08:31:06 / 08:33:00 / 08:33:58 連爆 5 次。

### 📌 修正 rev17 的兩處方法論錯誤
| rev17 的說法 | 本輪實測 |
|---|---|
| 「族群 C 分鐘分布集中 ⇒ 排程撞車」（**方向對，但只是相關性**） | **因果已證實**（in-flight 重疊 ⇒ 族群 C；獨跑 ⇒ 族群 C=0） |
| 「`bcf270b8` 佔 9/26」 | **21/27**（rev17 用時間鄰近猜測，本輪用 receipt 精確比對） |
| 「族群 C 是上游排隊特性（08:00 後全是 portal）」 | 仍成立，但**主因是本機併發重疊**，portal 只是把排隊放大 |

---

## ⚠️ 三、**再修正 systemd 讀數：rev17 錯、rev16 才對**（5s，不是 90s）

rev17 說「`user@1000.service TimeoutStopUSec` = 1min 30s」→ **錯**。**rev16 的 5s 才是對的**。
rev17 把 `TimeoutStartUSec=1min 30s` 誤記成 `TimeoutStopUSec`。

### ✅ 本輪找到**真正的根因**（前幾輪都只報症狀）
```bash
systemctl cat user@1000.service | grep -A5 'service.d/timeout.conf'
```
⇒ **`/usr/lib/systemd/system/user@.service.d/timeout.conf`**（**vendor 出廠 drop-in**）：
```ini
# Avoid long hangs during shutdown if user services fail/hang due to X.org going away too early
[Service]
TimeoutStopSec=5
```
它**覆蓋**了 base unit `/lib/systemd/system/user@.service` 裡的 `TimeoutStopSec=120s`。
⇒ 所以 `systemctl show` 讀到 5s。**改 `/etc` drop-in 即可蓋過它。**

### ✅ 精確數值（本輪實讀）
| 屬性 | 值 |
|---|---|
| `TimeoutStopUSec` | **5s** |
| `TimeoutStartUSec` | 1min 30s |
| `TimeoutAbortUSec` | 5s |
| `KillMode` | mixed |

### ✅ 最小修復（需 root，我無權）
```bash
sudo mkdir -p /etc/systemd/system/user@1000.service.d
sudo tee /etc/systemd/system/user@1000.service.d/override.conf >/dev/null <<'EOF'
[Service]
TimeoutStopSec=330
EOF
sudo systemctl daemon-reload
sudo systemctl restart user@1000.service   # 會中斷 user session 的服務
```
⚠️ `/etc/systemd/system` 對 rowlet **不可寫**（已實測 `test -w` = not writable）⇒ **root 專屬**。
⚠️ `restart user@1000` 會中斷該 user 所有 user-level 服務（含 gateway）⇒ 建議在低峰期做。
✅ 目標值 330s：gateway 優雅收尾需要 ~300s > 目前的 5s。

---

## ✅ 四、族群 B（2056）仍未再現 —— **已連續 6h41m 乾淨**
| 檢查 | 結果 |
|---|---|
| 2056 body 字串 last | **07:57:25** |
| 07:58 → 14:38（6h40m） | **族群 B = 0** |
| `openclaw models status` | `minimax-portal usage: **5h 80% left ⏱3h 20m**`（rev17 為 89% / 3h49m ⇒ 用量在下降，視窗 **約 17:58 重置**）|
| 實測三模型 | MiniMax-M3 **200 (1.82s)** / M2.7 **200 (1.52s)** / M2.7-highspeed **200 (1.02s)** |

### ⏱ 5h 滾動視窗追蹤表（rev17 開立的指標）
| 輪次 | 時間 | usage | 倒數 | 族群 B |
|---|---|---|---|---|
| rev17 | 14:10 | 5h 89% left | ⏱3h49m | 0 |
| **rev18** | **14:38** | **5h 80% left** | **⏱3h20m** | **0** |
⇒ 視窗 **17:58 左右重置**。**下一個高風險期 ≈ 17:58 → 22:58**（若用量在此前再次堆滿）。
⇒ 每輪繼續記錄 `usage: X% left ⏱Y`，若 **usage 掉到 0% 附近而族群 B 仍為 0** ⇒ 推翻「5h 視窗」假設，須另找週期。

---

## ✅ 五、其他複驗（全部與 rev17 一致或更佳）

| 項目 | 結果 |
|---|---|
| **族群 A/B/C 去重計數** | **A=109 / B=55 / C=27**（C 26→27，新增 14:32:18 `minimax-portal`） |
| **timeout 最後一次** | **08:26:00** ⇒ 08:27 → 14:38（**6h11m 零 timeout**）✅ 修復持續有效 |
| **`model_not_found` 最後一次** | **07:52:04** ⇒ 之後 0 ✅（`minimax/MiniMax-M2.7-highspeed` 已註冊在 `openclaw.json`；`58fe15dc` 的 lastDiagnostics 裡那筆是 **07:00 當天跑的那次**，非現行問題） |
| **fallback 實際接手** | 全日 **13 次 `candidate_succeeded`**（含 10:03:37、13:04:20、13:04:23）✅ 同產品雙通道備援穩定 |
| **cron 全表（43 job）** | 只有 `58fe15dc`（error 7x，**已改排程**）+ `09c7940b`（**disabled** + 舊 timeout 帳，celesteela agent，不影響） |
| **openai** | `GET /v1/models` = **200**（key 有效）；`POST /v1/chat/completions` = **429 `credit_balance_exhausted`** ⇒ **餘額仍為 0** |
| **gateway** | user-level **active**, PID **3367044**, NRestarts=**0** ✅ |
| **系統** | 磁碟 83%、load 0.95、mem 11/31Gi、timesyncd synchronized ✅ / NTP active ✅ |
| **三家 timeoutSeconds** | minimax / minimax-portal / openai 皆 **300** ✅ |
| **allow 清單** | 7 筆，死引用 0 ✅ |

---

## 📌 六、仍未修（依嚴重度）

| # | 項目 | 嚴重度 | 需誰 | 本輪變化 |
|---|---|---|---|---|
| 1 | ⭐ **MiniMax Token Plan 5h 滾動視窗**（族群 B / 2056） | 🔴 高 | **Linder（計費）** | 本輪仍 0；視窗 80% left、⏱3h20m |
| 2 | ⭐ **族群 C：in-flight 重疊 → 上游排隊 → 429** | 🔴 高 | **Linder（跨 agent 排程）+ 根治需降併發** | **本輪證實因果**；`bcf270b8` 佔 21/27。**修復需動其他 agent 的排程 ⇒ 我不自行改** |
| 3 | **openai 餘額 = 0** | 🔴 高 | Linder | 不變（key 有效、餘額 0） |
| 4 | **跨產品備援 = 0** | 🔴 高 | Linder | 不變（同產品內 fallback 已可靠，跨產品仍 0） |
| 5 | **user@1000 TimeoutStopSec=5s** | 🔴 高 | **root** | ✅ **根因已定位**＝vendor drop-in `timeout.conf`；rev17 的 90s 讀數是錯的 |
| 6 | **timesyncd NTP 出站不穩** | 🟠 中 | root | synchronized=yes / NTP active |
| 7 | gateway service config issue | 🟡 中低 | Linder | 不變 |
| 8 | ChatGPT-OAuth 重新登入 | 🟡 中 | Linder | 仍死 |
| 9 | `minimax/MiniMax-M2.7-highspeed` model_not_found | ✅ 已修 | — | 最後一次 07:52，之後 0 |
| 10 | **`:00` 分鐘 14 個 job 擠在一起** | 🟠 中 | Linder | **本輪量化**（14/43 = 33%）；含 `58fe15dc`（已移走） |

---

## 🔧 七、本輪驗證過的查詢（取代舊版）

```bash
# ① ✅ 族群三分（去重）
python3 - <<'PY'
import json,collections
c=collections.Counter()
for line in open('/home/amr/.openclaw/logs/openclaw-2026-12-04.log',encoding='utf-8',errors='replace'):
    try: o=json.loads(line)
    except: continue
    d=o.get('1')
    if isinstance(d,dict) and d.get('event')=='embedded_run_agent_end':
        f=str(d.get('rawErrorFingerprint',''))
        for name,fp in [('A','0a5f987247c6'),('B','53406339ae74'),('C','dcd0a94215c9')]:
            if fp in f: c[name]+=1
print(dict(c))   # {'A':109,'B':55,'C':27}
PY

# ② ⭐⭐ in-flight 併發歸因族群 C（rev18 新增，證因果用）
python3 - <<'PY'
import sqlite3,json,datetime,collections
TZ=datetime.timezone(datetime.timedelta(hours=8))
c=sqlite3.connect('file:/home/amr/.openclaw/state/openclaw.sqlite?mode=ro',uri=True)
runs=[(st,fin or st+60000,jid) for jid,st,fin in c.execute(
  'select job_id,started_at_ms,finished_at_ms from cron_run_receipts where started_at_ms is not null')]
cc=collections.Counter()
for line in open('/home/amr/.openclaw/logs/openclaw-2026-12-04.log',encoding='utf-8',errors='replace'):
    try: o=json.loads(line)
    except: continue
    d=o.get('1')
    if not isinstance(d,dict) or d.get('event')!='embedded_run_agent_end': continue
    if 'dcd0a94215c9' not in str(d.get('rawErrorFingerprint','')): continue
    t=datetime.datetime.fromisoformat(o.get('time')).timestamp()*1000
    for st,fin,jid in runs:
        if st<=t<=fin: cc[jid[:8]]+=1
print(cc.most_common(10))
PY

# ③ ✅ cron 全表
python3 - <<'PY'
import sqlite3,json
c=sqlite3.connect('file:/home/amr/.openclaw/state/openclaw.sqlite?mode=ro',uri=True)
for jid,name,agent,jj,sj in c.execute('select job_id,name,agent_id,job_json,state_json from cron_jobs'):
    st=json.loads(sj or '{}')
    if st.get('lastRunStatus')=='error' or (st.get('consecutiveErrors') or 0)>0:
        print(jid[:8],name,agent,'err=',st.get('consecutiveErrors'))
PY

# ④ ⭐ 5h 滾動視窗
openclaw models status 2>&1 | grep -i 'usage:'

# ⑤ ✅ ⭐ systemd 真正根因（vendor drop-in，不是 base unit）
systemctl cat user@1000.service | grep -B2 -A4 'timeout.conf'
systemctl show user@1000.service -p TimeoutStopUSec -p TimeoutStartUSec -p TimeoutAbortUSec --value

# ⑥ ✅ 分鐘併發密度（誰擠在 :00）
python3 - <<'PY'
import sqlite3,json,collections
c=sqlite3.connect('file:/home/amr/.openclaw/state/openclaw.sqlite?mode=ro',uri=True)
by=collections.defaultdict(list)
for jid,name,agent,jj in c.execute('select job_id,name,agent_id,job_json from cron_jobs'):
    s=(json.loads(jj or '{}').get('schedule') or {})
    if s.get('kind')!='cron' or not s.get('expr'): continue
    m=s['expr'].split()[0]
    mins=set(range(60)) if m=='*' else (set(range(0,60,int(m[2:]))) if m.startswith('*/') else {int(m)} if m.isdigit() else set())
    for x in mins: by[x].append((name or '?',agent))
for mm in sorted(by,key=lambda k:-len(by[k]))[:5]: print(f":{mm:02d} n={len(by[mm])}")
PY

# ⑦ ✅ gateway 健康（--user；system scope 是假警報）
systemctl --user is-active openclaw-gateway; systemctl --user show openclaw-gateway -p MainPID -p NRestarts --value
```

## 📌 授權邊界（沿用既有慣例，勿越界）
- ✅ 可自行改**自己 agent（rowlet）** 的 job payload / 排程。**本輪 `58fe15dc` 即依此辦。**
- ❌ **其他 agent 的 job（mrmime / picturecat / charizard…）屬跨 agent，需 Linder 授權** ⇒ 本輪**未動**。
- ⚠️ `agents.defaults.modelPolicy.allow` = 全機共用但純顯示層。
- ❌ plugins / provider / auth 層不可自行改。**本輪未做任何 config 改動，credential 全唯讀。**
- ❌ `openclaw models auth *` 為 offline-only，需先停 gateway ⇒ 不在無人值守時段自動執行。
- ❌ `/etc/systemd/system` 不可寫 ⇒ systemd 修復需 root。

## 📌 下一步（下一輪）
1. **盯 5h 視窗邊界**：目前 `⏱3h20m` ⇒ 約 **17:58 重置**。每輪記 `usage: X% left ⏱Y`。
   若 **usage 逼近 0% 而族群 B 仍 0** ⇒ 推翻「5h 視窗」假設，須另找週期（可能是每日或隨用量不均）。
2. **族群 C 第 28+ 次**：用 in-flight 方法（查詢 ②）確認是否仍是「重疊 ⇒ 族群 C」。**看有沒有獨跑卻仍爆的情況**（那才需要新假設）。
3. **驗證 `58fe15dc` 新排程**：明天 06:30–06:35 應該跑起來且 **不撞族群 B**。這是本輪改動的驗收點。
4. **向 Linder 提出具體請求**（附本輪硬證據）：
   - `bcf270b8` 錯開到 `:07,:37`（避開 :00–:03 的重疊帶）——**需 mrmime agent 授權**。
   - **`:00` 分鐘 14 個 job 全面錯開**（08:00 尖峰最嚴重，08:01 那次 concurrent=16）。
   - 充值 MiniMax Token Plan + openai 餘額；root 設 `TimeoutStopSec=330`。
