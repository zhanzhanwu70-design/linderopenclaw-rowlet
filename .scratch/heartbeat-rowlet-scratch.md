# Heartbeat Checklist — rowlet (rev20, 2026-12-04 15:52 Taipei)

## 檢查項目（輪流）
- Email — **未配置**（無 email/gmail plugin、無 secret、無 CLI）。跳過。
- Calendar — **未配置**（無 google/gcal plugin、無 oauth cred）。跳過。

---

# rev20：🔴 **再修正 rev19**（小時級互斥說法錯）；✅ **族群A/B 與族群C 的真正分界＝「前 10 分鐘內有無 rate_limit」**；✅ **retry storm 是族群A 的爆發機制**

本輪 **無 config 改動、credential 全唯讀**；唯一動作＝**修正方法論 + 找出正確的判別式**。

---

## 🔴 一、rev19 的「族群C 幾乎全落在配額充足時段」**不成立**（小時級統計誤導）

rev19 用「每小時 rate_limit 數 vs overloaded 數」推論兩族互斥。本輪用**更精細的時間窗**複驗：

| 判別式 | 族群C 落在「rate_limit=0」的比例 |
|---|---|
| 小時級（rev19 用） | 16/29 = 55% ❌ **弱** |
| 前 30 分鐘 | 17/29 = 59% |
| **前 10 分鐘** | **23/29 = 79%** ✅ |
| 前 5 分鐘 | 25/29 = 86% |

⇒ **小時級統計把小時內「配額恢復後的尾巴」誤當成「配額充足時段」**。
真正的分界是**短時間窗**：C 發生時，**前 10 分鐘內幾乎沒有 rate_limit**。

**關鍵反例（推翻 rev19 互斥說）**：13/29 族群C 落在「該小時有 rate_limit」的小時（02/04/07/08 點）——
但它們的**前 10 分鐘**都是 rate_limit=0（例：08:31:06、08:33:00、08:33:58 ⇒ 前 10 分鐘 0 筆）。

---

## ✅ 二、**族群A/B vs 族群C 的正確分界（final）**

| | 族群 A / B（rate_limit_error） | **族群 C（overloaded_error）** |
|---|---|---|
| 性質 | **Token Plan 配額耗盡** | **上游伺服器容量不足** |
| 前 10 分鐘有 rate_limit? | ✅ 是 | ❌ 否（23/29 為 0） |
| 爆發形態 | **retry storm**（21 個 episode） | 孤立單發 |
| provider | minimax / minimax-portal | minimax / minimax-portal |
| model | M3 / M2.7 / M2.7-highspeed | **只有 MiniMax-M3**（29/29） |

⭐ **族群C 只發生在 MiniMax-M3**（A/B 才有 M2.7、M2.7-highspeed 的 C 事件為 0）
⇒ 推測 M2.7 走不同後端佇列/容量池，不受同一波 overloading 影響。

---

## ⭐⭐ 三、**retry storm ＝ 族群 A 的真正爆發機制**（本輪新發現，最有行動價值）

### 🔬 證據：rate_limit 事件是**密集重試群**，不是獨立失敗
- 164 筆 rate_limit 事件中，**137/163 個相鄰間隔 ≤30 秒**（median gap = **2 秒**）。
- 以 gap≤60s 切分 → **21 個 retry storm episode**：

| episode | 時間 | 筆數 | 長度 |
|---|---|---|---|
| 1 | 01:09:29–01:09:51 | 17 | 22s |
| 2 | 01:11:33–01:13:54 | 25 | 142s |
| 3 | 01:34:13–01:35:03 | 7 | 49s |
| 4 | 01:41:41–01:42:18 | 8 | 38s |
| 5 | 02:53:00–02:53:40 | 6 | 41s |
| 6 | 03:10:11–03:10:13 | 2 | 2s |
| 7 | 04:49:28–04:49:59 | 12 | 32s |
| 8 | 04:51:06–04:51:25 | 9 | 19s |
| **9** | **07:02:16–07:05:50** | **23** | **213s** |
| 10–17 | 07:08–07:41 | 各 2–7 | 1–30s |
| 18 | 07:52:02–07:52:03 | 2 | 1s |
| 19 | 07:57:04–07:57:07 | 2 | 3s |
| **20** | **08:06:00–08:07:21** | **22** | **81s** |
| 21 | 08:11:59 | 1 | 0s |

### 🔥 關鍵因果鏈：**quota exhausted → client retries → retry storm 佔用上游 → 上游 overloaded**
**族群C 的 6 個「例外」中，4 個直接落在 rate_limit episode 的時間跨度內**：

| 族群C 事件 | 所在 episode | episode 筆數 |
|---|---|---|
| 07:02:46 | 07:02:16–07:05:50 | 23 |
| 07:03:03 | 同上 | 23 |
| 07:03:41 | 同上 | 23 |
| 07:33:23 | 07:33:01–07:33:26 | 4 |

（另外 07:01:31 / 07:01:39 / 08:02:13 / 08:03:52 緊鄰 episode 邊界 ±60s）

### ⇒ **族群C = 上游 overloaded，多半是「自己人的 retry storm」造成的**
這解釋了為什麼：
- C 事件**不需** in-flight 重疊就能發生（rev19 已推翻 rev18）。
- C 事件**集中在 07:00–08:00**（族群 A/B 的重災區）——不是巧合，是**因果**。
- C 事件的 **gap_since_last_job_start 中位數 ≈ 40s**，且 `prev_gap_between_starts` 多為 60/120s（等間隔排程）⇒ **起跑後第一個請求就撞上 overloaded**。

### ⚠️ **重試退避（backoff）可能不足** —— 這是本機唯一可控的著力點
retry storm 間隔只有 **0.2–5 秒**，遠短於上游需要冷卻的時間。
⇒ **若能把 rate_limit 的重試間隔拉長（exponential backoff），可直接消滅 retry storm，
並連帶消除由它造成的族群C。** 這比「充值」更根本，且是純本機設定。

---

## ✅ 四、族群 B（2056）仍未再現 — **連續 7h55m 乾淨**

| 輪次 | 時間 | 5h usage | 倒數 | 族群B |
|---|---|---|---|---|
| rev17 | 14:10 | 89% left | ⏱3h49m | 0 |
| rev18 | 14:38 | 80% left | ⏱3h20m | 0 |
| rev19 | 15:13 | 75% left | ⏱2h44m | 0 |
| **rev20** | **15:52** | **69% left** | **⏱2h16m** | **0** |

族群B last = **07:57:07**；07:58 → 15:52 = **7h55m 零族群B**。視窗約 **17:58 重置** ⇒ 下一高風險期 ≈ 17:58→22:58。
⚠️ usage 從 89%→69% **持續下降**（用量在累積中），若 17:58 前掉到 0% 而族群B 仍 0 ⇒ 推翻 5h 視窗假設。

---

## ✅ 五、其他複驗（本輪）

| 項目 | 結果 |
|---|---|
| **族群計數** | **A=109 / B=55 / C=29**（C 28→29，新增 **15:32:06** `minimax-portal` M3） |
| **timeout** | 66 筆，最後 **08:26:00** ⇒ 08:27→15:52 = **7h26m 零 timeout** ✅ |
| **model_not_found** | 最後 **07:52:04** ⇒ 之後 0 ✅ |
| **fallback** | `candidate_succeeded` **13 次**（不變）✅ 同產品內 fallback 有效 |
| **cron 全表（43 job）** | 仍只有 `58fe15dc`（rowlet 自有，err=7，**排程已改** `30 6 * * *` stagger 300000，next **2026-12-05 06:31:41** ✅）+ `09c7940b`（celesteela，disabled，next=None） |
| **openai** | `/v1/models` 200 但 `/v1/chat/completions` 429 `credit_balance_exhausted` ⇒ 餘額 0（不變） |
| **gateway** | user-level **active**，PID **3367044**，NRestarts=**0** ✅ |
| **系統** | 磁碟 83%、load 0.60、mem 11/31Gi ✅ |
| **三家 timeoutSeconds** | 皆 300 ✅ |

---

## 📌 六、仍未修（依嚴重度；本輪**沒有新增**可自行修項目）

| # | 項目 | 嚴重度 | 需誰 | 本輪變化 |
|---|---|---|---|---|
| 1 | **MiniMax Token Plan 5h 滾動配額**（族群 A/B / 2056） | 🔴 高 | **Linder（計費）** | 本輪仍 0；視窗 69% left ⏱2h16m |
| 2 | **跨產品備援 = 0**（openai 餘額 0 → 無跨產品逃生） | 🔴 高 | Linder | 不變 |
| 3 | **retry storm 退避不足 → 族群C 上游 overloaded** | 🔴 高 | **Linder（config 層）** | ⭐ **本輪新定位：根因＝本機 retry storm（137/163 間隔≤30s, median 2s）** |
| 4 | **user@1000 TimeoutStopSec=5s**（vendor drop-in `/usr/lib/systemd/system/user@.service.d/timeout.conf`） | 🔴 高 | **root** | 不變 |
| 5 | `bcf270b8` 錯開到 :07,:37 | 🟡 中 | Linder（跨 agent） | 不變 |
| 6 | ChatGPT-OAuth 重新登入 | 🟡 中 | Linder | 不變 |
| 7 | `:00` 分鐘 14 個 job 擁擠 | 🟠 中 | Linder | 不變 |
| 8 | timesyncd NTP 出站不穩 | 🟠 中 | root | 不變 |

---

## 🔧 七、本輪驗證過的查詢

```bash
# ① ✅⭐ 最優判別式掃描：找 C 事件的 rate_limit 回看窗
python3 - <<'PY'
import json,datetime
rows=[]
for line in open('/home/amr/.openclaw/logs/openclaw-2026-12-04.log',encoding='utf-8',errors='replace'):
    try: o=json.loads(line)
    except: continue
    d=o.get('1')
    if not isinstance(d,dict) or d.get('event')!='embedded_run_agent_end' or not d.get('isError'): continue
    rows.append((o['time'],d.get('providerErrorType'),str(d.get('rawErrorFingerprint',''))))
rows.sort()
rl=[datetime.datetime.fromisoformat(t) for t,et,fp in rows if et=='rate_limit_error']
C=[datetime.datetime.fromisoformat(t) for t,et,fp in rows if 'dcd0a94215c9' in fp]
for W in (5,10,15,30,60,120):
    z=sum(1 for n in C if sum(1 for x in rl if n-datetime.timedelta(minutes=W)<=x<=n)==0)
    print(f'  W={W:>3}min : {z}/{len(C)} C 事件前 W 分鐘內 rate_limit=0')
PY

# ② ✅⭐ retry storm episode 切分（gap<=60s）—— 族群A 的爆發機制
python3 - <<'PY'
import json,datetime
rows=[]
for line in open('/home/amr/.openclaw/logs/openclaw-2026-12-04.log',encoding='utf-8',errors='replace'):
    try: o=json.loads(line)
    except: continue
    d=o.get('1')
    if not isinstance(d,dict) or d.get('event')!='embedded_run_agent_end' or not d.get('isError'): continue
    rows.append((o['time'],d.get('providerErrorType'),str(d.get('rawErrorFingerprint',''))))
rows.sort()
rl=[(t,datetime.datetime.fromisoformat(t)) for t,et,fp in rows if et=='rate_limit_error']
eps=[];cur=[rl[0]]
for i in range(1,len(rl)):
    if (rl[i][1]-rl[i-1][1]).total_seconds()<=60: cur.append(rl[i])
    else: eps.append(cur);cur=[rl[i]]
eps.append(cur)
for e in eps: print(f'  {e[0][0][11:19]}->{e[-1][0][11:19]} n={len(e)} dur={(e[-1][1]-e[0][1]).total_seconds():.0f}s')
print('episodes',len(eps),'rl events',len(rl))
PY

# ③ ✅ 族群C 的 in-flight（rev19 推翻 rev18 的關鍵，本輪複驗）
python3 - <<'PY'
import sqlite3,json,datetime
c=sqlite3.connect('file:/home/amr/.openclaw/state/openclaw.sqlite?mode=ro',uri=True)
runs=[(st,fin or st+60000,jid) for jid,st,fin in c.execute(
  'select job_id,started_at_ms,finished_at_ms from cron_run_receipts where started_at_ms is not null')]
for line in open('/home/amr/.openclaw/logs/openclaw-2026-12-04.log',encoding='utf-8',errors='replace'):
    try: o=json.loads(line)
    except: continue
    d=o.get('1')
    if not isinstance(d,dict) or d.get('event')!='embedded_run_agent_end' or not d.get('isError'): continue
    if d.get('providerErrorType')!='overloaded_error': continue
    t=datetime.datetime.fromisoformat(o['time']).timestamp()*1000
    print(o['time'][11:19],'in-flight=',len([j for st,fin,j in runs if st<=t<=fin]))
PY

# ④ ✅ 5h 滾動視窗
openclaw models status 2>&1 | grep -i 'usage:'

# ⑤ ✅ systemd 真正根因（vendor drop-in，不是 base unit）
systemctl cat user@1000.service | grep -B2 -A4 'timeout.conf'
systemctl show user@1000.service -p TimeoutStopUSec -p TimeoutStartUSec -p TimeoutAbortUSec --value

# ⑥ ✅ cron 全表異常 + 58fe15dc 排程確認
python3 - <<'PY'
import sqlite3,json,datetime
c=sqlite3.connect('file:/home/amr/.openclaw/state/openclaw.sqlite?mode=ro',uri=True)
tot=0
for jid,name,agent,sj in c.execute('select job_id,name,agent_id,state_json from cron_jobs'):
    tot+=1
    st=json.loads(sj or '{}')
    if st.get('lastRunStatus')=='error' or (st.get('consecutiveErrors') or 0)>0:
        print(jid[:8],name,agent,'err=',st.get('consecutiveErrors'),'next=',st.get('nextRunAtMs'))
print('total',tot)
PY

# ⑦ ✅ gateway 健康（--user；system scope 是假警報）
systemctl --user is-active openclaw-gateway; systemctl --user show openclaw-gateway -p MainPID -p NRestarts --value
```

## 📌 授權邊界（沿用既有慣例，勿越界）
- ✅ 可自行改**自己 agent（rowlet）** 的 job payload / 排程（rev18 已改 `58fe15dc`）。
- ❌ **其他 agent 的 job（mrmime / picturecat / charizard / celesteela…）屬跨 agent，需 Linder 授權** ⇒ 本輪**未動**。
- ⚠️ `agents.defaults.modelPolicy.allow` = 全機共用但純顯示層。
- ❌ plugins / provider / auth 層不可自行改。**本輪未做任何 config 改動，credential 全唯讀。**
- ❌ `openclaw models auth *` 為 offline-only，需先停 gateway ⇒ 不在無人值守時段自動執行。
- ❌ `/etc/systemd/system` 不可寫 ⇒ systemd 修復需 root。
- ⚠️ **retry backoff 屬 config 層**（provider retry policy）⇒ 需 Linder 授權，本輪**未動**。

## 📌 下一步（下一輪）
1. **族群C 第 30+ 次**：用查詢 ①（**前 10 分鐘 rate_limit=0**）確認判別式；若出現「前 10 分鐘 rate_limit>0 且非 episode 內」則推翻。
2. **族群B 觀察至 17:58 視窗重置**：若重置後 05:00–08:00 再爆 ⇒ 5h 視窗假設成立。
3. **明早 06:30–06:35 驗收 `58fe15dc`**：確認能跑且不撞族群B。
4. **向 Linder 提報（附硬證據）**：
   - ①**提高 rate_limit 重試退避間隔**（現況 median 2s ⇒ 拉長到 30–60s 級距），以消滅 retry storm 與其衍生的族群C ⭐ 新
   - ②充值 MiniMax Token Plan + openai 餘額
   - ③root 設 `TimeoutStopSec=330`
   - ④`bcf270b8` 錯開到 :07,:37
   - ⑤`:00` 的 14 個 job 全面錯開
   - ⑥重新登入 ChatGPT-OAuth
