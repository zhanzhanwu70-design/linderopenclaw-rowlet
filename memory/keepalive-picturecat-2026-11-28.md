# Picturecat Keep-Alive 巡檢日誌（2026-11-28）

## 2026-11-28 13:02 — Picturecat Keep-Alive 第 24 輪：🟢 lane PASS、🟢 Discord 現況健康、🔴 **04:25 dreaming 又打瞎 Discord 43 分鐘且 selfheal 守門再次失手（第 5 夜）**、🔴 **06:00 DNS 超級風暴 344 筆**、🔴 **08:00–12:05 Token Plan 配額牆回歸（連續 3 輪零之後）**、🔴 **本 job 連 5 槽 error／6 槽零紀錄** <!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

> 輪號口徑：上一筆有紀錄的巡檢＝**11-27 16:02 第 17 輪**（`memory/keepalive-picturecat-2026-11-27.md`）。其後 6 槽（11-27 19:02／22:02、11-28 01:02／04:02／07:02／10:02）**全部零記憶檔** → 本輪順推為 **第 24 輪**。

### 1) Picturecat lane：PASS<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- `sessions_send` → `agent:picturecat:main` → runId **`9e571f20-59d6-4daf-bec4-f65ddcff8183`**、status=ok、回覆「pong — no active task, no recent errors, Discord inbound/outbound OK.」<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 本 job（`02eb0989`）狀態：enabled、schedule=`every 10800000ms`（3h）、anchor=`1780452122531`、sessionTarget=isolated、agentId=**None**（KA 路由空殼）、delivery.mode=**none**、payload=`agentTurn`「keep-alive test」+ model `minimax-portal/MiniMax-M3` + fallbacks `['minimax/MiniMax-M3','minimax-portal/MiniMax-M2.7']`、**無 `timeoutSeconds`**、上一輪 ce=**5**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 姊妹 job：`880b5c17 Celesteela KA` **enabled / ce=4**（agentId=celesteela、payload 已補完整巡檢步驟）、`9d8b6001 Gengar KA` **🔴 已被自動停用（enabled=false / ce=10）** → **三支 KA 只剩 2 支在跑**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 13:02 槽同時在跑：`880b5c17`（celesteela）＋ `02eb0989`（本 job）→ anchor Δ **39ms**（picturecat 1780452122531 → celesteela 1780452122603）＝ **KA 疊窗第 43 次**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

### 2) 🔴 頭號事件：**04:25 dreaming 第 5 夜打死 Discord，盲窗 43 分鐘，而 selfheal 守門再次失手**<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- `36b493db Memory Dreaming Promotion` 今日 04:25:xx 起跑 → **04:54:03 ok / dur=1,741,340ms（29.0 分鐘）**、summary=`NO_REPLY`（連續第 2 天回 NO_REPLY）、ce=0、next 11-29 04:25。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 斷線時間軸（journal 實測，04:20–06:00 共 1,973 行）：<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
  - **04:27:56** health-monitor 重啟 `discord:celesteela` ＋ `discord:mrmime`（reason=disconnected）→ **這是本場第一個症狀，簽章是 `disconnected` 不是 `startup-not-ready`**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
  - **04:28:08** 開始 event-loop starvation（`timer delayed 9267ms, likely event-loop starvation`，全窗共 **28 筆**）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
  - 04:28:41 client initialized → 04:32:29 首次 `READY wait timed out after 15000ms (attempt 1)`。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
  - **04:44:01 `channel exited: discord gateway opened but did not reach READY within 30000ms`（roaringmoon）** → 全窗唯一一次 channel exit。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
  - 05:00:26 `channels resolved` → 05:00:43 `client initialized` → **05:11:08 最後一筆 READY timeout（attempt 3）**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
  - 計數：READY timeout **203**／code=1006 **214**／channel exit 1／health-monitor 重啟 2／client initialized 11／event-loop starvation 28／`startup-not-ready` **0**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **對照 11-27：昨天同一個 04:25 槽是「全盲 48 分鐘 → selfheal 05:13 arm 重啟修好」，今天沒有重啟，靠 client 自己回來（43 分鐘）。** 差別在 **症狀簽章**：今天全窗 `startup-not-ready` = **0 筆** → `scripts/discord-selfheal.sh` 的守門（只認 `startup-not-ready`）在 04:13／04:43／05:13／05:43 每一槽都會回「discord healthy - no action」→ **自動修復機制連續第 2 天啞火**（第 22 輪已列為待決事項 #2，本輪獲得實測反證）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
  - 佐證：selfheal 今日 6 槽全 ok、全為 no action（10:13／10:43／11:13／11:43／12:13／12:43），stamp 檔 `memory/discord-selfheal-last-restart.ts` mtime 仍 **11-27 05:13**、內容 `1795727580` → **沒有誤開火，但也沒有正確開火**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **inbound 損失＝0（可觀察範圍）**：`channel_ingress_events`（複製 `state/openclaw.sqlite`＋wal＋shm 唯讀）24h **628 筆全部 completed、not_completed = 0**；盲窗 04:20–05:20 內 **0 筆**（該時段本來就無流量，凌晨桶 02h=1／04h=3／06h=1）→ **沒有可觀察的漏接，但也無法證明深夜無漏**（量測限制，見 §10）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

### 3) 🔴 第二事件：**06:00 DNS 超級風暴（344 筆 EAI_AGAIN）＋ 08:00–12:05 Token Plan 配額牆回歸**<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- **06:00–07:00 是近 24h 最惡劣的一小時**：`EAI_AGAIN` **344** 筆（其中 `gateway.discord.gg` **228**、`api.minimax.io` **54**）、Discord websocket `code=1006` **153** 筆。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
  - 但同一窗 **channel exit 0／READY timeout 0／reconnect-exhausted 0／health-monitor 0** → **純傳輸層抖動，8 個 channel 全部沒掉線，Discord 沒全盲**（與 11-27 22:38 那場同型但症狀輕）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
  - EAI_AGAIN 逐時（24h）：13h=8／14h=22／15h=4／**16h=59**／17h=6／18h=6／19h=6／20h=6／21h=4／22h=15／23h=13／00h=11／01h=4／02h=6／**03h=17**／04h=7／05h=10／**06h=332**／07h=18／**08h 之後 = 0** → 風暴在 07:xx 收束。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 🔴🔴 **配額牆（Token Plan）回歸：08:00 起、12:05 收，約 163 行**<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
  - 逐時：`Token Plan usage limit reached` 08h=**33**／09h=**40**／10h=**30**／11h=**40**／12h=**20**（**12:05:38 為最後一筆**）→ 這是**連續 3 輪「配額牆零」之後的第 4 輪破功**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
  - 簽章：HTTP 429 `rate_limit_error` / `Token Plan usage limit reached: Upgrade your Token Plan or purchase Credits for more usage. (2056)`；**不是** `overloaded_error`（本窗 overloaded = 0）、**不是** DNS、**不是** 餘額。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
  - **殺傷**：本 job 10:02 槽（dur 7,104ms）、Celesteela KA 10:02 槽（dur 7,072ms）＋ 10:07 重試（3,600ms）**同批秒死**；另有 4 支 job 的 lastError 是同一個 429 簽章（健康回報／Jormungand mrmime A2A heartbeat／clean-code研究／Celesteela KA）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
  - 3h 窗（10:02–13:02）：`Token Plan` **70** 行、`status=429` **21**、`model fallback decision` **21**（reason=rate_limit，鏈走 minimax-portal/MiniMax-M3 → minimax/MiniMax-M3 → minimax-portal/MiniMax-M2.7 → next=none）→ **三個候選同一 Token Plan，全鏈斷在同一個配額上**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
  - ✅ **12:05 之後恢復**：本輪（13:02）模型正常回應 → 配額窗已過。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **新故障型態（首次觀測到）：`lane wait exceeded`** —— 6h 窗 **8 筆**，全部集中在 **08:27–08:58**：<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
  - `lane=session:agent:roaringmoon:roaringmoon-morning-pipeline`：waitedMs=**959,843**／**1,178,619**／**902,541**（最長 **19.6 分鐘**排隊）、queueAhead=0–2。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
  - `lane=session:agent:mrmime:discord:channel:1482069603512221927`：waitedMs=**2,000,019**（**33.3 分鐘**）／**1,748,724**／162,917／134,927／133,353、queueAhead=0–2。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
  - 判讀：**08:00 槽多 job 同時起跑 × 配額牆 × DNS 尾風** → 使用者訊息在 lane 上排隊逾 30 分鐘。這是「600s 牆」的**新變種**（牆從 cron 執行層移到 lane 排隊層），**6h 內 0 筆 `job execution timed out`、0 筆 agent-runner-failure**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

### 4) Fleet：54 jobs / 45 enabled / 9 disabled — ok 21 / **error 15** / skipped 8 / none 1<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 紅單 15 支（enabled 且 lastRunStatus=error），**根因三分**：<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

| job | id | ce | 最後 dur | 根因簽章 |
|---|---|---|---|---|
| Picturecat Keep-Alive（本 job）| 02eb0989 | 5 | 7,104ms | rate_limit（Token Plan）|
| clean-code研究 | 89e2cfe7 | 5 | 3,253ms | 429 Token Plan |
| Celesteela Keep-Alive | 880b5c17 | 4 | 3,600ms | 429 Token Plan |
| 健康回報 | 13ac4b5a | 4 | 4,535ms | 429 Token Plan |
| Jormungand mrmime Codex A2A heartbeat | d7b0355b | 4 | 4,833ms | 429 Token Plan |
| 每日論文討論 | 58fe15dc | 4 | 330,435ms | DNS lookup |
| BBC News Morning Discussion | 88810bfe | 3 | 419,153ms | DNS lookup |
| rowlet-ut-veteran-cpc-maintenance-noon | 08b7c00b | 4 | 67,036ms | network connection error |
| PTCGP Meta Analysis（每日記錄）| 09c7940b | 1 | 1,197,592ms | DNS lookup |
| 每日資安建議 | 911eee45 | 1 | 902,688ms | DNS lookup |
| 每日模型排行前十 | 5b7c1082 | 1 | 592,411ms | DNS lookup |
| Jormungand daily all-agent health | 40e09cd1 | 1 | 707,515ms | DNS lookup |
| 每日 LLM Wiki 巡讀與擴寫 | ae91b967 | 1 | 44,249ms | DNS lookup |
| 每日 Agent × 軟體開發潮流研究 | a72cb46b | 1 | 106,669ms | DNS lookup |
| PTCGP Meta 三日彙整 | 6ddc8b4c | 1 | 64,530ms | DNS lookup |

- **DNS 類 8 支、Token Plan 429 類 5 支、network 1 支** → 與 §2／§3 兩場事故一一對應，**沒有第三種新根因**。紅單 17 → **15**（對照 11-27 16:02 第 17 輪）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 🔴 **disabled 端再失 1 支齒輪**：`9d8b6001 Gengar Keep-Alive` **ce=10 → 已被系統自動停用（enabled=false）** → 三支 KA 只剩 picturecat + celesteela。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- `ca222989 OpenClaw 系統維護` 仍 disabled（ce=10，11-27 12:51 最後一輪 dur=732,484ms）→ **本輪連續第 2 輪「少一支巡檢齒輪」**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ 綠燈重點：`d4cd45bc discord-selfheal` **ok/ce=0**（10:13→12:43 六槽全 no action、dur 733–806ms）、`36b493db dreaming` ok/ce=0、`29c2d630 Gengar Cron Health Watchdog` **ok/ce=0**（12:04 dur=5,075ms，主動點名 BBC News 連 3 次失敗）、`45ccf4e9` ok、`b37129c0` ok、`c721b4e3` clean-code 自癒重試 ok。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- skipped 8 支＝heartbeat `no-route` ＋ **本輪新增 `quiet-hours`**（13:00 槽 5 支 heartbeat：`heartbeat skipped: quiet-hours`）→ 良性長態，不計紅單。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⏰ 長跑型 job（dur≥590s）9 支：備份 643,769ms ok／PTCGP Meta 1,197,592ms error／資安 902,688ms error／排行前十 592,411ms error／Jormungand 707,515ms error／**dreaming 1,741,340ms ok**／晨間情報 1,669,775ms ok／群體智能 707,591ms ok／系統維護 732,484ms error。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

### 5) 🟢 Discord 現況（巡檢當下）：8/8 connected、gateway 連續 31h49m 未重啟、inbound 正常收發<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- `openclaw channels status`（13:03）：celesteela／charizard／flaaffy／gengar／mrmime／picturecat／roaringmoon／rowlet **全部 enabled, configured, running, connected**（greninja disabled/stopped ＝預期）；transport 新鮮度 just now～1m。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 真實收發：celesteela in:1m ago／gengar in:58m／mrmime in:2h／charizard in:4h／roaringmoon in:4h／rowlet in:22h。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- Gateway：MainPID **1069355**、ActiveEnterTimestamp **11-27 05:13:52 CST**、**NRestarts=0** → 連續 **31h49m 未重啟**；`/health` **HTTP 200 in 0.72ms**；load 0.63/0.57/0.55；mem available 20GiB；disk 61%（268G/468G）；host uptime 47d18h49m。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 3h 窗 journal（435 行）簽章：**READY timeout 0／code=1006 0／channel exit 0／startup-not-ready 0／health-monitor 0／EAI_AGAIN 0／event-loop starvation 0**、code=1005 **10**（良性傳輸抖動）、`was superseded` **2**（良性）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

### 6) ✅ 第 17 輪 §9 六項交辦驗收<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
| 交辦 | 結果 |
|---|---|
| ① DNS 14h 峰值後是否再起 | 🔴 **又起，且更大**：11-28 06h **332** 筆（24h 峰值，遠超 11-27 16h 的 59）；07:xx 收束後 08h 起歸零 |
| ② gengar ce=5 → 是否再 error | 🔴 **更糟**：gengar KA 今日 10:02 槽再錯 → **ce 累到 10 → 被自動停用**（enabled=false）|
| ③ 紅單 17 → ? | 🟡 **15**（DNS 8＋429 5＋network 1），但 **disabled 端再失 1 支**（gengar KA）|
| ④ openai 餘額是否補 | ❌ **未補**：24h 內 openai 429 僅 1 筆（11-27 14h）；`model fallback decision: probe_cooldown_candidate … reason=billing next=none`（11-27 15:19）仍在 → **`openai/*` 全 Auth=no，跨廠 fallback 仍為 0** |
| ⑤ 本 job 13:02 槽是否留紀錄 | ✅ **本檔即為紀錄**；且 11-27 19:02 以來 6 槽零紀錄之謎本輪解開 → 見 §7 |
| ⑥ 16:13 selfheal 槽 | ✅ **全數 no action**（10:13→12:43 六槽），stamp 停在 11-27 05:13 → **Discord 健康時守門不誤開火** |

### 7) 🔴 本 job 自身：**5 槽連敗（ce=5）＋ 6 槽零紀錄，且「status=ok 卻零紀錄」第 1 例**<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 收據序列（`openclaw cron runs --id 02eb0989…`）：<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

| 槽 | 結果 | dur | 簽章 |
|---|---|---|---|
| 11-27 16:02 | error | 1,038,259ms | DNS lookup（**報告寫完才死在投遞**）|
| 11-27 19:02 | error ×2 | 408,329＋393,727ms | network connection error → DNS lookup |
| 11-27 22:02 | **ok** | 510,982ms | 回覆是**工具呼叫 echo 垃圾字串**（開頭即 `]<invoke …exec…<command>python3 - <<'PY'`）→ **零記憶檔** |
| 11-28 01:02 | error | 58,705ms | DNS lookup |
| 11-28 04:02 | error ×2 | 117,630＋169,284ms | network connection error → DNS lookup |
| 11-28 07:02 | error | 296,684ms | DNS lookup |
| 11-28 10:02 | error | 7,104ms | 429 Token Plan（cause=rate_limit）|
| 11-28 13:02 | **本輪** | — | ✅ 執行中 |

- ⭐ **「status=ok ≠ 有紀錄」第 1 例**：11-27 22:02 那輪 job 狀態是 **ok**，但回覆是一串未執行的工具呼叫字串、且沒有寫任何記憶檔 → **第 17 輪之後連續 6 槽沒有留下巡檢紀錄**（19:02／22:02／01:02／04:02／07:02／10:02）。這比紅單本身更值得修：**紅單會被系統看見，零紀錄不會**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ 本輪（13:02）模型正常、lane 正常 → **證明 payload 的 agentTurn 能跑**，壞掉的是「槽位時機 × 網路/配額」，不是機制本身。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

### 8) 邊界（本次刻意沒動）<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- **零改動**：未改任何 cron（排程／payload／model／fallback／timeout／agentId／enabled 全未動）、未改 `scripts/discord-selfheal.sh` 守門、未改 config/provider/model/channel、**未碰憑證（含 openai 餘額與被標 disabled 的 auth profile）**、未重啟 gateway（Discord 健康 → 無須）、未改 DNS/網路設定、未 force-run 任何 job、未重新啟用被自動停用的 `9d8b6001`／`ca222989`。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 探測全唯讀：`sessions_send`（picturecat）、`openclaw channels status`、`openclaw cron list --all --json`、`openclaw cron runs --id`（×4）、`openclaw tasks list`、`openclaw models list`、`journalctl --user`（3h／6h／24h 多窗逐項計數）、`systemctl --user show`、`curl /health`、`resolvectl status`＋`getent`×3、`channel_ingress_events`（複製 DB＋wal＋shm 後唯讀查詢）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- **對外寫入**：因 delivery.mode=none（最終回覆只進 run log），沿用歷輪做法把巡檢摘要貼到 Discord 團隊頻道（rowlet 帳號）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

### 9) 給 Linder 的待決事項（第 24 輪）<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
1. **【最高・延續・第 18 輪】DNS 架構根因**：`resolvectl status enp43s0` **Current Scopes: none**（已複驗）→ DNS 100% 靠 Wi-Fi `wlp0s20f3`（1.1.1.1 + 路由器 192.168.1.1）＋ tailscale0。**11-28 06h 單小時 332 筆 EAI_AGAIN**（gateway.discord.gg 228 / api.minimax.io 54）＋ 今日 8 支 DNS 紅單 ＝ 根因仍在發作。修法：給有線介面也配 DNS scope，或把 1.1.1.1/8.8.8.8 設為全域 DNS。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
2. **【最高・新・本輪最實錘】selfheal 守門只認 `startup-not-ready`，認不出 `disconnected`**：今日 04:25 dreaming 造成的 43 分鐘盲窗**全程 `startup-not-ready` = 0 筆**，首個症狀是 health-monitor 的 `restarting (reason: disconnected)` → selfheal 六槽全部「no action」，靠 Discord client 自己回來。**建議守門改為「`startup-not-ready` **或** enabled 帳號出現 `disconnected` 且連續 ≥2 次才 arm」**（30 分鐘防風暴 stamp 已在腳本內）。⚠️ 這會放寬「自動重啟 gateway」的觸發條件，屬邊界外動作，**我不在無人值守時自行放寬** → 等你點頭。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
3. **【最高・延續】跨廠 fallback 仍為 0**：`openai/*` 全 **Auth=no**，帳戶 billing 已耗盡（`reason=billing next=none`）→ MiniMax Token Plan 一開牆，三個候選同時死（今日 08:00–12:05 即是如此）。需要**第二廠可用餘額**（**我不碰憑證**）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
4. **【高・新】配額牆的時段會變**：連續 3 輪「零配額牆」後，今日 **08:00–12:05（4 小時）** 出現 163 行 Token Plan 429 → 排避時段不能只照 09–13 點那套舊表，需把 08:00–12:00 視為高風險帶。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
5. **【高・延續・第 6 輪】本 job payload 仍是空殼**：message 只有 `keep-alive test`（15 字元）、`agentId=None`（跑在 rowlet lane）、**無 `timeoutSeconds`**、delivery=none。**這是 6 槽零紀錄的直接原因**：payload 沒有規定「先寫記憶檔再回覆」的順序，於是 DNS/配額一炸就整段蒸發。修法（**改 job 需你點頭**）：<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
   - `openclaw cron edit 02eb0989-891b-43fe-8a6e-dbcb059a4124 --message "<五步巡檢 + 檔名 memory/keepalive-picturecat-YYYY-MM-DD.md + 先寫檔再回覆>" --timeout 1800`
   - 若要讓它回報到團隊頻道，另需 `delivery.mode` 與 `agentId`（目前 none/None）。
6. **【中・新】`lane wait exceeded` 是新故障型態**：08:27–08:58 共 8 筆，roaringmoon morning-pipeline 排隊最長 **19.6 分鐘**、mrmime Discord lane 最長 **33.3 分鐘** → 這是「600s 牆」從 cron 執行層移到 lane 排隊層的變種，**目前無任何 watchdog 看得到它**（`29c2d630` 只看 cron receipt）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
7. **【中・延續】兩支齒輪已被自動停用**：`9d8b6001 Gengar KA`（ce=10，**本輪新停用**）與 `ca222989 OpenClaw 系統維護`（ce=10）→ fleet 的巡檢覆蓋面正在縮小；是否重新啟用（ce 歸零後）或改成降頻＋容忍失敗？<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
8. **【中・延續】三支 KA anchor 疊窗第 43 次**（picturecat 1780452122531 / gengar …570 / celesteela …603，Δ 39ms / 33ms）→ 每次主機抖動就是同批紅單。建議拉開 ≥15 分鐘（改 anchor 需你點頭）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
9. **【低・延續】dreaming 回 NO_REPLY 連 2 天**（11-27、11-28 皆 summary=`NO_REPLY`）→ 04:25 那槽的報告內容是否真的沒寫出來，值得查一次 dreaming 的輸出。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

### 10) 量測備忘（本輪新增）<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- **Discord 兩種失明要分開讀**：`startup-not-ready`（client 從未起來）vs `disconnected`（起來過、又掉）→ **selfheal 只抓前者**。今日 04:25 那場屬後者 → 自動修復啞火。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- `channel_ingress_events` 沒有 `created_at`，用 `received_at`（epoch ms）；唯讀查詢＝複製 db＋wal＋shm 到 /tmp 再 `mode=ro`＋`PRAGMA query_only=ON`。凌晨時段 inbound 稀疏 → **「0 筆」無法證明「0 漏接」**，只能證明「無可觀察損失」。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- **`lane wait exceeded` 的欄位**：`waitedMs`（實際排隊等待）、`queueAhead`（前面排幾個）、`activeAhead`（同時活躍數）→ 判讀 lane 飽和要看 waitedMs，不是看 job dur。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- `openclaw cron list --all --json` 的 enabled 桶要分口徑：ok 21／error 15／skipped 8／none 1；disabled 9 支另有 3 支帶 error（gengar KA ce=10、系統維護 ce=10、tmp-openai-probe ce=2）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- restricted automation-run session 中 `automations get/list` 對本 job 回 not found／空清單（已知限制）→ 一律用 `openclaw cron list --all --json` / `openclaw cron runs --id <完整 UUID>`。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- `openclaw cron runs` 的陣列是**新到舊**（`runs[:n]` 才是最近幾輪）；`cause` 欄位只在部分 run 有值（rate_limit／timeout），DNS 類失敗的 cause 常為 null → 判根因要看 `error`/`summary` 字串。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

### 11) 下一輪（11-28 16:02）請確認<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
1. ⭐ **配額牆是否再起**（今日 08:00–12:05 → 16:02 是否又有 Token Plan 429；逐時筆數）。
2. ⭐ **DNS 是否再起**（11-28 08h 之後歸零 → 16:02 窗內 EAI_AGAIN 筆數＋逐時）。
3. ⭐ **selfheal 守門缺口**：若 16:02 前 Discord 再現 `disconnected` 而非 `startup-not-ready` → 待決事項 #2 升級為最急（自癒已連 2 天啞火）。
4. **本 job 16:02 槽是否留紀錄**（有紀錄＝payload 空殼至少沒炸；無紀錄＝ce 將來到 6，接近自動停用門檻 10）。
5. **gengar KA（已停用）與 系統維護（已停用）是否維持停用**、fleet 齒輪是否再少。
6. **lane wait exceeded 是否再現**（08:27–08:58 那 8 筆是否有後續同型）。
7. **12:05 之後 provider 是否穩定**（本輪正常回應，須確認不是短暫回彈）。

### 12) 對外投遞記錄（第 24 輪唯一外部寫入）<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 因 delivery.mode=none（最終回覆只進 run log），用 rowlet 帳號把巡檢摘要貼到 Discord 團隊頻道 `1482363974119854234` → **messageId `1576101803651760161`、deliveryStatus `sent`**（同時再次實證 REST outbound 活）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 紀錄檔：`memory/keepalive-picturecat-2026-11-28.md`（本檔，第 24 輪）＋ `memory/2026-11-28.md`（當日摘要）＋ `MEMORY.md`（新增一節「selfheal 守門的兩種失明簽章 ＋ status=ok ≠ 有紀錄」）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## 2026-11-28 16:02 — Picturecat Keep-Alive 第 25 輪：🟢 lane PASS、🟢 **DNS 連續 8 小時歸零**、🟢 **本 job ce 5→0 歸零**、🟡 **配額牆低量回歸（14:34／15:33）**、🟡 **`lane wait exceeded` 午後再 4 筆（第 2 次確認）**、🔴 **新故障型態 #3：「prepared model runtime plugin generation was superseded」42 筆（charizard 25／mrmime 8／picturecat 4）**、🔴 **09:39 gengar 又簽 `disconnected`（selfheal 守門照樣抓不到）** <!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
> 輪號口徑：上一筆有紀錄的巡檢＝**11-28 13:02 第 24 輪**（同一檔上一節）→ 本輪＝**第 25 輪**。本輪**有留紀錄**（記憶檔本節 + Discord 摘要）。

### 1) Picturecat lane：PASS<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- `sessions_send` → `agent:picturecat:main` → runId **`55b688fd-14a6-4779-bbc3-4ec590ac83ce`**、status=ok、回覆「pong — 無進行中的任務、最近無錯誤，Discord inbound/outbound 正常。」<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 本 job（`02eb0989`）：enabled、schedule=`every 10800000ms`（3h）、anchor=`1780452122531`、sessionTarget=isolated、agentId=**None**、delivery.mode=**none**、payload=`agentTurn`「keep-alive test」＋model `minimax-portal/MiniMax-M3` ＋fallbacks `['minimax/MiniMax-M3','minimax-portal/MiniMax-M2.7']`、**無 `timeoutSeconds`**（ Celesteela KA 有 1800）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **本 job ce 5 → 0**：13:02 槽 status=ok／dur=**285,430ms（4.8 分鐘）** → 連續錯誤計數清零（13:02 前 ce=5，且該槽前是 6 槽零紀錄）。本輪 16:02 槽 running 中。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

### 2) 🔴 新故障型態 #3（本輪最實錘，**第 24 輪漏報**）：「prepared model runtime plugin generation was superseded for <agent>」<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 簽章：`[diagnostic] lane task error: lane=… durationMs=4~6 error="prepared model runtime plugin generation was superseded for /home/amr/.openclaw/agents/<agent>/agent"` → 隨即 `[model-fallback/decision] reason=unknown next=…`（**注意 reason 不是 rate_limit，是 unknown**）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 今日計數：**42 行**（32 筆 lane task error ＋ 10 筆 fallback decision）。逐時：**07h 2／08h 22／13h 2／15h 16**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 受傷 agent：**charizard 25／mrmime 8／picturecat 4／roaringmoon 3／rowlet 2**（含 fallback 行）→ 第一次出現時在 07:06（picturecat）、08:14（charizard）、13h（2 筆）、15:48（charizard）、15:53（mrmime）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **第 24 輪（13:02）漏報**：07h／08h 的 24 筆當時已在檔案裡，那輪卻只列了 DNS/429/lane wait 三種簽章 → **「只數已知簽章」會漏掉新故障型態**。本輪起把 lane task error 依訊息做 histogram（不靠已知關鍵字）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 量測限制：**每次都是 durationMs 4–6 的瞬間秒殺**，不留下 provider 層簽章 → 從 journal 看像「無聲蒸發」。真正的失效點在 agent plugin runtime 的 prepared-generation 被覆寫（誰觸發覆寫本輪未證實；`~/.openclaw/agents/<agent>/agent` 的寫入者待查）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

### 3) 🟡 配額牆**低量回歸**（第 24 輪說「12:05 後恢復」不夠樂觀）<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- **14:34:16** `minimax-portal/MiniMax-M3` status=429（elapsedMs=**179,175**）→ 該 run 以「⚠️ API rate limit reached」結束 → **Celesteela KA 14:34 槽 error（dur=976,459ms＝16.3 分鐘、cause=rate_limit）** → KA 的 ce 由 4 升到 **6**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- **15:33:51 / 15:33:57** 兩筆 429（elapsedMs=**165,814／141,889** ≈ 等了 2.5 分鐘才拿到 429）→ 兩個 embedded agent run 直接死。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- **14:10:49** `openai/gpt-5.4-nano` status=429 → `reason=billing next=none` → **跨廠 fallback 仍為 0**（openai 帳戶餘額耗盡，我不碰憑證）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 逐時 Token Plan 簽章：08h 33／09h 40／10h 30／11h 40／12h 20／**13h 0／14h 1／15h 0（但 15h 有 2 筆 status=429 換了錯誤格式）** → **牆沒關，只是變成低量、不同錯誤外觀**。判讀要用 `status=429` + `rate limit reached` 字串兩種簽章一起抓。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

### 4) 🟡 `lane wait exceeded` **第 2 次確認**（昨日新發現型態，午後再現）<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 15:43:59 `session:agent:mrmime:discord:channel:1482069603512221927` waitedMs=**120,744**（2.0 分鐘）<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 15:48:04 `session:agent:roaringmoon:roaringmoon-morning-pipeline` waitedMs=**611,048**（10.2 分鐘）<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 15:52:56 同 lane waitedMs=**292,603**（4.9 分鐘）／15:57:37 同 lane waitedMs=**279,950**（4.7 分鐘）<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 今日合計 **12 筆**（08h 8 筆 ＋ 15h 4 筆）→ **同一對 lane、跨時段重現 → 屬結構性飽和，不是單次事件**。仍無 watchdog 看得見（`29c2d630` 只看 cron receipt）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

### 5) 🔴 selfheal 守門缺口**再添反證**：09:39 gengar 簽 `disconnected`<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- `09:39:13 [health-monitor] [discord:gengar] health-monitor: restarting (reason: disconnected)` → 今日 `disconnected` 共 **19** 筆（04h 18 ＋ 09h 1），`startup-not-ready` 全天仍 **0**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 這次**不在 dreaming 04:25 窗內** → 證明「`disconnected` 簽章」不只 dreaming 會產生；`scripts/discord-selfheal.sh` 的守門（只認 `startup-not-ready`）**在一般時段也不會開火** → 待決事項 #2 從「dreaming 專屬」升級為「常態缺口」。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ 但本次**沒有實際失明**：gengar channel 現況 connected（in:2h ago / out:2h ago），Discord 整體 8/8 connected。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

### 6) 🟢 DNS：連續 8 小時歸零（架構根因仍在）<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- `EAI_AGAIN` 逐時：00h 11／01h 4／02h 6／03h 17／04h 7／05h 10／**06h 332**／07h 18／**08h 起至 16h 全 0** → **08:00–16:02 共 8 小時零 DNS 故障**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 紅單上的 9 支 DNS 錯全是**舊帳**（最後執行 11-27 11:19 → 11-28 07:00，都在風暴窗內）：PTCGP Meta 三日彙整／每日資安建議／每日模型排行／Jormungand health／LLM Wiki 巡讀／Agent 潮流研究／每日論文討論（ce=4）／BBC News（ce=3）／PTCGP Meta Analysis。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **根因未除**：`resolvectl status enp43s0` **Current Scopes: none**（已複驗）→ DNS 仍 100% 靠 Wi-Fi `wlp0s20f3`（1.1.1.1 ＋ 路由器）＋ tailscale0 → **風暴可隨時再起**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

### 7) Fleet：54 jobs / 46 enabled / 8 disabled — ok 26 / **error 14** / skipped 5 / none 1<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **齒輪回補一支**：`ca222989 OpenClaw 系統維護` **已重新啟用**（enabled=true、ce=0、15:04 ok／52,655ms、next 16:04）→ enabled 由 45 回 **46**（上輪第 24 輪為 45/9）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 🔴 `9d8b6001 Gengar Keep-Alive` 仍 **disabled（ce=10）**、最後一輪 07:02 error／341,583ms → **三支 KA 只剩 picturecat＋celesteela 在跑**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 紅單 14 支（enabled 且 lastRunStatus=error）：**DNS 9**（舊帳）／**Token Plan 429 1**（clean-code研究 ce=5）／**timeout 2**（heartbeat-roaringmoon ce=3 dur=600,028ms；heartbeat-charizard ce=1 dur=538,024ms）／**superseded 推論 2**（charizard/mrmime lane 連鎖）＋ 其他。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 🔴 **Celesteela KA ce=6**（上輪 4）→ 距自動停用門檻 10 還有 4 輪；本輪 16:02 槽與本 job **同秒起跑**（anchor Δ **72ms**）→ KA 疊窗第 **44** 次。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 其他訊號：`heartbeat-celesteela` 回「heartbeat skipped: no-route」；`openclaw tasks list` → 6562 background tasks／0 queued／8 running／**2474 issues**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

### 8) 🟢 現況健康（無失明）<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 8 個 enabled Discord channel 全部 running, connected（greninja disabled）；gateway pid **1069355**、ActiveEnter 11-27 05:13:52 → **連續 34h48m 未重啟、NRestarts=0**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- selfheal `d4cd45bc` 最新一槽 ok →「discord healthy (no startup-not-ready) - no action」；stamp 檔仍 `1795727580`（11-27 05:13）→ **健康時不誤開火**（連續第 4 天）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- inbound 24h **715 筆全 completed、not_completed=0**；13:00–16:05 窗內 **146 筆** → 無可觀察漏接。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 雜訊（不影響）：16:01／16:02 各 4 行 `Skipping invalid skill`（`~/.openclaw/skills/rosclaw/extensions/openclaw-plugin/skills/{check-status,navigate-to,pick-object,take-photo}`）→ rosclaw 擴充的 skill 缺 description，長期噪音。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

### 9) 邊界（本次刻意沒動）<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- **零改動**：未改任何 cron（排程／payload／model／fallback／timeout／agentId／enabled 全未動）、未改 `scripts/discord-selfheal.sh` 守門、未改 config/provider/model/channel、**未碰憑證**（含 openai 餘額與被標 disabled 的 auth profile）、未重啟 gateway（Discord 健康 → 無須）、未改 DNS/網路設定、未 force-run 任何 job、未重新啟用被自動停用的 `9d8b6001`、未動 `ca222989` 的重新啟用（那是別人做的，我只記錄）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 探測全唯讀：`sessions_send`（picturecat）、`openclaw channels status`、`openclaw cron list --all --json`、`openclaw cron runs --id`（本 job／Celesteela KA）、`openclaw tasks list`、`journalctl --user -u openclaw-gateway.service`（00:00–16:05 全量逐時簽章計數）、`systemctl --user show`、`resolvectl status`、`channel_ingress_events`（複製 db＋wal＋shm 後唯讀查詢）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- **對外寫入**：因 delivery.mode=none（最終回覆只進 run log），沿用歷輪做法把巡檢摘要貼到 Discord 團隊頻道（rowlet 帳號）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

### 10) 給 Linder 的待決事項（第 25 輪）<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
1. **【最高・延續・第 19 輪】DNS 架構根因**：有線 `enp43s0` 仍 `Current Scopes: none` → 今日 08:00 後雖歸零，但 06:00 那場 344 筆 EAI_AGAIN 的結構性原因沒變。修法：給有線也配 DNS scope，或把 1.1.1.1/8.8.8.8 設為全域 DNS。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
2. **【最高・延續・第 3 輪】selfheal 守門只認 `startup-not-ready`**：本輪新增 09:39 gengar `disconnected` 反證 → **這是常態缺口，不再只是 dreaming 專屬**。建議守門改為「`startup-not-ready` **或** enabled 帳號出現 `disconnected` 且連續 ≥2 次才 arm」。⚠️ 會放寬自動重啟 gateway 的觸發條件，**無人值守時我自行放寬屬越界** → 等你點頭。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
3. **【最高・新】`superseded` 新型態要不要立 watchdog**（本輪第 2 節）：42 筆/日、charizard 為主，且是 durationMs 4–6 的瞬間秒殺。建議在 `29c2d630` 旁加一支只讀觀察器（數 `lane task error` 且訊息含 `superseded`），**先觀察不動作**；真要修得查誰在覆寫 `~/.openclaw/agents/<agent>/agent` 的 prepared generation。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
4. **【最高・延續】跨廠 fallback 仍為 0**：`openai/*` 全 Auth=no（billing 耗盡）→ 需要第二廠可用餘額（**我不碰憑證**）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
5. **【高・延續・第 7 輪】本 job payload 仍是空殼**：message 只有 `keep-alive test`、agentId=None、**無 timeoutSeconds**、delivery=none → 6 槽零紀錄的直接原因。修法（**改 job 需你點頭**）：`openclaw cron edit 02eb0989-891b-43fe-8a6e-dbcb059a4124 --message "<五步巡檢 + 檔名 memory/keepalive-picturecat-YYYY-MM-DD.md + 先寫檔再回覆>" --timeout 1800`<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
6. **【高・延續】配額牆時段會飄**（08:00–12:05 主窗 ＋ 14:34／15:33 低量回歸）→ 排避不能只照舊表；建議把 08:00–16:00 視為高風險帶。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
7. **【高・新】`lane wait exceeded` 已是結構性問題**（今日 12 筆、最長 33.3 分鐘 morning＋10.2 分鐘）→ 現有 watchdog 看不到 lane 排隊層。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
8. **【中・延續】`9d8b6001 Gengar Keep-Alive` 仍停用（ce=10）**；`ca222989 系統維護` 本輪已自行恢復（ce=0）→ 三支 KA 仍只跑 2 支。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
9. **【中・延續】KA anchor 疊窗第 44 次**（picturecat …531／celesteela …603，Δ 72ms，16:02 同秒起跑）→ 建議拉開 ≥15 分鐘（改 anchor 需你點頭）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
10. **【低・延續】Celesteela KA ce=6**，再 4 輪就會自動停用 → 若不想讓三支 KA 只剩一支，需在上次之前處置。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
11. **【低・新】rosclaw 擴充 4 支 skill 缺 description**，每次 agent 啟動都刷 4 行 skip 噪音 → 可補 description 消除。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

### 11) 下一輪（11-28 19:02）請確認<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
1. ⭐ **配額牆是否再起**（14:34／15:33 低量回歸後，19:02 前是否又有 429／`rate limit reached`；逐時筆數與兩種錯誤外觀分開數）。
2. ⭐ **DNS 是否再起**（08:00 起連續 8 小時歸零 → 19:02 窗內 EAI_AGAIN 筆數＋逐時）。
3. ⭐ **`superseded` 是否持續**（42 筆/日；若 19:02 窗再 >5 筆 → 升為第 3 號待決事項並統計受傷 agent 分布）。
4. ⭐ **selfheal 守門缺口**（若 19:02 前再出現 `disconnected` → 待決事項 #2 已是第 3 輪連續反證）。
5. **`lane wait exceeded`**（午後 4 筆是否續；兩條 lane 的 waitedMs 峰值）。
6. **本 job 16:02 槽是否留紀錄**（本輪已留 ✅ → 連續 2 槽有紀錄；ce 是否維持 0）。
7. **Celesteela KA ce 是否到 7／8**（距自動停用 10 的剩餘步數）＋ **Gengar KA 是否仍停用**。

### 12) 量測備忘（本輪新增）<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **journal 的「lane task error」要做訊息 histogram，不能只抓已知關鍵字** → 本輪靠這招抓到前兩輪都漏報的 `superseded` 型態。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **429 有兩種外觀**：`Token Plan usage limit reached (2056)`（openai-completions 路徑）與 `⚠️ API rate limit reached`（anthropic-messages 路徑）→ 只數前者會漏掉後者（15h 就是這樣漏的）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- `model fallback decision` 的 **reason 欄會出現 `unknown`**（`superseded` 型態就是 unknown，不是 rate_limit）→ 看到 unknown 要回頭看上一行的 lane task error 全文。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- **cron receipt 的 `cause` 欄不可靠**：Celesteela KA 13:06 槽 cause=None 但摘要寫「🧰 Process failed」；而 14:34 槽 cause=rate_limit → 兩者都要讀。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- `openclaw cron runs --id` 必須給**完整 UUID**（8 碼前綴會回 Automation not found）；完整 UUID 要從 `cron list --all --json` 取。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- `openclaw cron list --all --json` 的 enabled 桶口徑：ok 26／error 14／skipped 5／none 1（54 total、46 enabled、8 disabled）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- `channel_ingress_events` 唯讀查詢流程照舊（複製 db＋wal＋shm → `mode=ro` ＋ `PRAGMA query_only=ON` → 以 `received_at` 計時）；24h 715 筆全 completed。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

### 13) 對外投遞記錄（第 25 輪唯一外部寫入）<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 因 delivery.mode=none（最終回覆只進 run log），用 rowlet 帳號把巡檢摘要貼到 Discord 團隊頻道 `1482363974119854234` → **messageId `1576146826015543356`、deliveryStatus `sent`**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 紀錄檔：`memory/keepalive-picturecat-2026-11-28.md`（本檔，第 25 輪，第 1–13 節）＋ `memory/2026-11-28.md`（當日摘要）＋ `MEMORY.md`（新增一節「新型態 #3 superseded ＋ 兩種 429 外觀 ＋ disconnected 缺口升級為常態」）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## 2026-11-28 22:02 — Picturecat Keep-Alive 第 26 輪：🟢 lane PASS、🟢 **DNS 連 14 小時歸零**、🟢 **紅單 14→9 且 9 支全是舊帳（07:07 後零新紅單）**、🟡 **本 job 19:02 槽＝降級輪第 2 例（status=ok 卻零紀錄）**、🟡 **配額牆 16:00–18:00 主窗已退（3h 窗僅 21:01/21:03 兩筆）**、🟡 **429 elapsed 首次跌破 1 分鐘（61.2s）**、🔴 **superseded 連續第 3 輪確認（24h 85 行，mrmime/charizard 為主）** <!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
> 輪號口徑：上一筆有紀錄的巡檢＝**11-28 16:02 第 25 輪**（同一檔上一節）。中間的 **19:02 槽 status=ok 但 dur=9,386ms ＝ 降級輪、零巡檢、零記憶檔** → 本輪＝**第 26 輪**（本檔同日第 3 節）。

### 1) Picturecat lane：PASS<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- `sessions_send` → `agent:picturecat:main` → runId **`0c2d906a-5a14-47c1-9324-06b465a62cc6`**、status=ok、回覆「pong — 無進行中任務，近 3 小時無錯誤，Discord inbound/outbound 正常。」<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 本 job（`02eb0989`）：enabled、schedule=`every 10800000ms`（3h）、anchor=`1780452122531`、sessionTarget=isolated、agentId=**None**、delivery.mode=**none**、payload=`agentTurn`「keep-alive test」＋model `minimax-portal/MiniMax-M3` ＋fallbacks `['minimax/MiniMax-M3','minimax-portal/MiniMax-M2.7']`、**無 `timeoutSeconds`**、**ce=0**（連 2 槽維持 0）、`runningAtMs=1795874526660`（本槽執行中）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 姊妹 job：`880b5c17 Celesteela KA` **enabled / ce=0**（19:04 槽 ok／dur=147,006ms＝完整巡檢，**ce 由 6 歸零**）、`9d8b6001 Gengar KA` **仍 disabled（ce=10）** → 三支 KA 仍只跑 2 支。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ 另有 3 支 KA 是**長期 disabled**（非故障）：`1b2165f9 Charizard KA`、`ee14ba4c Rowlet KA`、`ee3def26 RoaringMoon KA`（皆 enabled=false、ce=0、nextRun=None）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- KA anchor：picturecat `1780452122531` ↔ celesteela `1780452122603`（Δ **72ms**）；19:02 槽實際起跑 19:02:02.623 / 19:02:04.639（Δ 2.0s）→ **疊窗第 45 次**（窗口實際分離但 anchor 仍重疊）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

### 2) 🟡 **降級輪第 2 例：19:02 槽 status=ok 卻零巡檢、零記憶檔**<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- receipt：`status=ok`、**dur=9,386ms**（< 30s 門檻）、summary＝「**Keep-alive: OK** 🌿🦉 … run id `20fc90cc`… **6s duration, no errors** … Gateway uptime 1d 13h; … Model path healthy … **5h window 92% left** … Nothing failed, nothing needed fixing.」<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **降級輪自報的數字不可信**：summary 稱「Gateway uptime 1d 13h」（≈37h），實測 = **40h49m**（11-27 05:13:52 → 22:03）→ 降級輪的巡檢數值必須自己複驗。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **唯一有價值的資訊**：「5h window 92% left」＝ MiniMax Token Plan 的 5 小時滾動配額在 19:02 尚有 92% → 佐證 16:00–18:00 配額牆已退。（來源同樣是降級輪，但此數字與 journal 429 逐時一致，可交叉採信。）<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **「status=ok ≠ 有紀錄」第 2 例**（第 1 例＝11-27 22:02）→ 今日兩次（19:02、11-27 22:02）都發生在 **payload 仍是空殼**時。**根因仍是 payload 沒規定「先寫記憶檔再回覆」**（待決事項 #5）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

### 3) 🟢 Fleet 紅單 **14 → 9**，且 **9 支全是舊帳（07:07 之後零新紅單）**<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 總量：54 jobs / **46 enabled** / 8 disabled；enabled 桶＝ok **30**／error **9**／skipped 6／none 1。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 紅單 9 支（含根因與最後失敗時間）：<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

| job | id | ce | 最後失敗 | 根因 |
|---|---|---|---|---|
| clean-code研究 | 89e2cfe7 | 5 | 11-28 09:45 | rate_limit（Token Plan）|
| rowlet-ut-veteran-cpc-maintenance-noon | 08b7c00b | 4 | 11-28 07:07 | network connection error（cause=timeout）|
| 每日論文討論 | 58fe15dc | 4 | 11-28 07:05 | DNS lookup |
| BBC News Morning Discussion | 88810bfe | 3 | 11-28 07:07 | DNS lookup |
| 每日模型排行前十 | 5b7c1082 | 1 | 11-27 23:12 | DNS lookup |
| Jormungand daily all-agent health | 40e09cd1 | 1 | 11-28 03:11 | DNS lookup |
| 每日 LLM Wiki 巡讀與擴寫 | ae91b967 | 1 | 11-28 05:30 | DNS lookup |
| 每日 Agent × 軟體開發潮流研究 | a72cb46b | 1 | 11-28 06:11 | DNS lookup |
| PTCGP Meta 三日彙整 | 6ddc8b4c | 1 | 11-27 11:21 | DNS lookup |

- ⭐ **新口徑：紅單要分 stale 與 live**（看 `lastRunAtMs` 落在哪個事故窗，不看 ce 大小）：本輪 9 支紅單的最後失敗時間全落在 **11-27 11:21 → 11-28 09:45** 這段事故期（DNS 06:00 風暴＋08:00–18:00 配額牆）→ **全部 stale**；**07:07 之後（含 07:07 那兩支）都沒有再新增紅單**。→ 判斷「今天還在壞嗎」不能只看 ce 累積值，要看**最後失敗時間**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 🟢 **已自行恢復的綠燈**：`ca222989 OpenClaw 系統維護` 21:04 ok／55,720ms／ce=0、`29c2d630 Gengar Cron Health Watchdog` 20:04 ok／5,026ms、`911eee45 每日資安建議` 21:00 ok／**954,118ms**／ce=0、`13ac4b5a 健康回報` 20:05 ok、`09c7940b PTCGP Meta Analysis` 20:05 ok／946,021ms、`b37129c0`、`45ccf4e9`、`36b493db dreaming` ok／1,741,340ms、`d4cd45bc selfheal` ok／767ms、`bcf270b8 heartbeat-mrmime` 22:01 ok、`ffc90b7d heartbeat-charizard` 21:54 ok／23,155ms。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- skipped 6 支＝heartbeat `no-route`／`quiet-hours`（21:38–21:59 六支全 skipped、dur 261–516ms）→ 良性長態。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 🔴 **跨廠 fallback 仍為 0**（`openclaw models list` 直接可讀）：**6 個 `openai/*` 模型 Auth 全 = no**、**7 個 `minimax*` 全 = yes** → 本 job 的三格 fallback（minimax-portal/MiniMax-M3 → minimax/MiniMax-M3 → minimax-portal/MiniMax-M2.7）**同一廠同一 Token Plan**。⭐ **這比 grep journal 的 `reason=billing` 更快、更權威**（本輪首次改用此法）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

### 4) 🟡 配額牆：**16:00–18:00 是今日第二個主窗，19:00 後只剩零星**<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- `Token Plan usage limit reached` 逐時（24h）：08h 33／09h 40／10h 30／11h 40／12h 20／**13h 0**／14h 1／**15h 0**／**16h 44**／**17h 110**／**18h 起 0** → 今日共 318 行。第 25 輪只看到「14:34／15:33 低量」，**漏了 16:00–18:00 這個更大的主窗（154 行）**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- `status=429` 逐時：…12h 6／14h 2／15h 2／**16h 20**／**17h 37**／18h 1／**19h 0／20h 0**／21h 2。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **本輪 3h 窗（19:02–22:03）只有 2 筆 429**，且是**另一種外觀**（anthropic-messages 路徑 `⚠️ API rate limit reached`，非 2056）：<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
  - **21:01:14** status=429、**elapsedMs=61,205**、dispatcher=reused → 隨即 `[discord] embedded run agent end … isError=true`<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
  - **21:03:45** status=429、**elapsedMs=139,796**、dispatcher=new → 同 runId `40582cf7` 再失敗一次<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
  - 歸屬：**21:00 槽的 `911eee45 每日資安建議`**（同窗 journal 有 `[cron:911eee45…]` 清理行）→ 該 job **最終 ok／dur=954,118ms／ce=0** → **又一次「真 429 ≠ 硬失敗」**（同模型 retry 或換 dispatcher 救回，判紅燈必須看 job 狀態）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **429 elapsed 首次跌破 1 分鐘**：elapsedMs **61,205**（前幾輪 130.0s／139.8s／141.9s／158.1s／179.2s）→ MiniMax 限流恢復在變快，但仍落在 1–2.6 分鐘帶。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **「配額牆結束」敘事會被下輪打破**（第 6 輪實踐）→ 本輪只寫「16:00–18:00 主窗已退、21:00 僅零星 2 筆」，不寫「已恢復」。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

### 5) 🔴 `superseded` 新型態：**連續第 3 輪確認，24h 85 行、3h 11 行**<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 簽章：`[diagnostic] lane task error: lane=… durationMs=4~20 error="prepared model runtime plugin generation was superseded for /home/amr/.openclaw/agents/<agent>/agent"` → 隨即 `[model-fallback/decision] decision=candidate_failed reason=unknown`。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 24h `lane task error` histogram（**依訊息做 histogram，不靠已知關鍵字**）：rate_limit 187／network 64／DNS 44／**superseded 60**（mrmime 24／charizard 24／picturecat 8／roaringmoon 4）／All models failed 21／aborted 20／Auth profile 16。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 3h 窗：**8 筆 lane task error（mrmime 6／picturecat 2）＋ 11 行含 fallback decision**；逐時 08h 22／15h 16／16h 14／21h 9／22h 2 → **已跨 24 小時持續發生**，不再是單日雜訊。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 本輪 **21:16:01–21:16:03 同一秒內連爆 5 筆**（lane=cron-nested ＋ lane=session:agent:mrmime:main:heartbeat 成對出現、durationMs 4–20ms）→ 仍是**瞬間秒殺、無 provider 層簽章**，從 journal 看像「無聲蒸發」；受傷最深的是 mrmime heartbeat lane。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

### 6) 🟡 `lane wait exceeded`：3h 窗歸零，但 24h 峰值再創<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 24h **17 筆**（08h 8／15h 4／16h 5），本輪 3h 窗 **0 筆**（19:00–22:03 無 lane 排隊飽和）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 峰值：`mrmime` Discord lane **waitedMs=2,000,019（33.3 分）**、`roaringmoon morning-pipeline` **1,877,939（31.3 分）**、1,768,829／1,765,510／1,644,048／1,178,619／959,843／902,541… → **同一對 lane 連續第 3 輪飽和**，仍是「cron 執行層無紅單、lane 排隊層塞住」的盲區（無 watchdog 看得見）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

### 7) 🟢 Discord 現況：**19:02–22:03 零症狀**，8/8 connected，gateway 連 40h49m 未重啟<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- `openclaw channels status`（22:03）：celesteela／charizard／flaaffy／gengar／mrmime／picturecat／roaringmoon／rowlet **全部 enabled, configured, running, connected**（greninja disabled/stopped ＝預期）；transport 全部 ≤1m。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 真實收發：celesteela in:8m ago／gengar in:2h／mrmime in:47m／charizard in:13h／roaringmoon in:6h／rowlet in:6h。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- Gateway：MainPID **1069355**、ActiveEnter **11-27 05:13:52 CST**、**NRestarts=0** → 連續 **40h49m 未重啟**；`/health` **HTTP 200 in 0.93ms**；load 0.39/0.45/0.45；mem available 20GiB；disk 61%（269G/468G）；host uptime 48d3h49m。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 3h 窗（420 行）簽章：**READY timeout 0／channel exit 0／startup-not-ready 0／disconnected 0／health-monitor 0／EAI_AGAIN 0／event-loop starvation 0／host timing gap 0**；良性傳輸抖動 `Gateway reconnect scheduled` 11、`websocket closed` 11、`code=1005` 11（**code=1006 = 0**）→ 完全健康。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 24h 回顧：`READY wait timed out` 208（**全部落在 dreaming 04:25–05:11 窗**）、`channel exited` 1、`reason: disconnected` 5（04h 3／09h 1／23h 1）、`startup-not-ready` **0** → **selfheal 守門缺口第 4 輪維持**（今日無新 `disconnected`）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **selfheal `d4cd45bc` 21:43 ok／767ms**、「discord healthy - no action」；stamp 檔 `memory/discord-selfheal-last-restart.ts` 仍 **11-27 05:13 / 1795727580** → **連續第 5 天不誤開火**（也再次沒有正確開火）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **inbound 24h 712 筆全部 completed、not_completed=0**；3h 窗 **177 筆**（19h 23／20h 89／21h 65）→ 無可觀察漏接。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

### 8) 🟢 DNS：**連續 14 小時歸零**，但架構根因未除<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- `EAI_AGAIN` 逐時（24h）：11-27 22h 13／23h 13／00h 11／01h 4／02h 6／03h 17／04h 7／05h 10／**06h 332（峰值）**／07h 18／**08h–22h 全 0** → **08:00 → 22:03 共 14 小時零 DNS 故障**（第 25 輪是 8 小時）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **根因未除**：`resolvectl status enp43s0` **Current Scopes: none**（本輪再複驗）→ DNS 仍 100% 靠 Wi-Fi `wlp0s20f3` ＋ tailscale0 → **風暴可隨時再起**（第 25 輪 §11-2 連續 3 輪未解）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

### 9) 邊界（本次刻意沒動）<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- **零改動**：未改任何 cron（排程／payload／model／fallback／timeout／agentId／enabled 全未動）、未改 `scripts/discord-selfheal.sh` 守門、未改 config/provider/model/channel、**未碰憑證**（含 openai 餘額與被標 disabled 的 auth profile）、未重啟 gateway（Discord 健康 → 無須）、未改 DNS 設定、未 force-run 任何 job、未重新啟用 `9d8b6001`／`1b2165f9`／`ee14ba4c`／`ee3def26`、未動 `ca222989` 的自行恢復（我只記錄）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 探測全唯讀：`sessions_send`（picturecat）、`openclaw channels status`、`openclaw cron list --all --json`、`openclaw cron runs --id`（本 job／Celesteela KA／紅單 9 支）、`openclaw models list`、`journalctl --user -u openclaw-gateway`（3h／24h 逐項簽章＋lane task error histogram）、`systemctl --user show`、`curl /health`、`resolvectl status`、`channel_ingress_events`（複製 db＋wal＋shm 後唯讀查詢）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- **對外寫入**：因 delivery.mode=none（最終回覆只進 run log），沿用歷輪做法把巡檢摘要貼到 Discord 團隊頻道（rowlet 帳號）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

### 10) ✅ 第 25 輪 §11 七項交辦驗收<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
| 交辦 | 結果 |
|---|---|
| ① 配額牆是否再起 | 🔴 **又起，而且是今日最大的一窗**：16h 44 ＋ 17h 110＝**154 行 Token Plan 429**（第 25 輪只看見 14:34／15:33 低量 → **漏報**）；18h 後退、21:00 僅零星 2 筆 |
| ② DNS 是否再起 | 🟢 **沒起**：08:00–22:03 連 14 小時零 EAI_AGAIN（架構根因仍在）|
| ③ superseded 是否持續 | 🔴 **持續第 3 輪**：24h 85 行（60 筆 lane task error）、3h 11 行，受傷主因 mrmime／charizard |
| ④ selfheal 守門缺口 | 🟢 **今日無新 `disconnected`**（3h 0 筆、24h 5 筆全在 dreaming 窗與 09:39）；守門**仍只認 startup-not-ready**，缺口維持第 4 輪 |
| ⑤ lane wait exceeded | 🟡 3h 窗 0 筆，但 24h 17 筆、峰值 33.3 分／31.3 分 → **結構性飽和第 3 輪確認** |
| ⑥ 本 job 19:02 槽是否留紀錄 | 🔴 **沒留**：dur=9,386ms 降級輪、status=ok、summary 只報「6s duration, no errors」→ **「status=ok ≠ 有紀錄」第 2 例** |
| ⑦ Celesteela KA ce 與 Gengar 停用 | ✅ **ce 6 → 0**（19:04 完整巡檢、dur=147,006ms）；Gengar KA **仍 disabled（ce=10）**、另 3 支 KA 為長期停用 |

### 11) 給 Linder 的待決事項（第 26 輪）<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
1. **【最高・延續・第 20 輪】DNS 架構根因**：有線 `enp43s0` 仍 `Current Scopes: none`（本輪第 3 次複驗）→ 今日 06:00 的 332 筆 EAI_AGAIN 隨時可重演，7 支 DNS 紅單就是它的產物。修法：給有線也配 DNS scope，或把 1.1.1.1/8.8.8.8 設為全域 DNS。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
2. **【最高・延續・第 4 輪】selfheal 守門只認 `startup-not-ready`**：今日無新案例，但缺口已由 3 輪實測反證維持（`disconnected` 型症狀連 2 夜發生）。建議守門改為「`startup-not-ready` **或** enabled 帳號出現 `disconnected` 且連續 ≥2 次才 arm」。⚠️ 會放寬自動重啟 gateway 的觸發條件，**無人值守時自行放寬屬越界** → 等你點頭。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
3. **【最高・延續】跨廠 fallback 仍為 0**：`openai models list` 6 個 `openai/*` **Auth 全 no**（帳戶 billing 耗盡）→ MiniMax 一開牆就三格全死（今日 08:00–12:05 ＋ 16:00–18:00 兩窗即如此）。需要**第二廠可用餘額**（**我不碰憑證**）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
4. **【最高・延續・第 8 輪】本 job payload 仍是空殼**：message 只有 `keep-alive test`、agentId=None、**無 timeoutSeconds**、delivery=none → **今日 19:02 槽再次「ok 卻零紀錄」**。修法（**改 job 需你點頭**）：`openclaw cron edit 02eb0989-891b-43fe-8a6e-dbcb059a4124 --message "<五步巡檢 + 檔名 memory/keepalive-picturecat-YYYY-MM-DD.md + 先寫檔再回覆>" --timeout 1800`<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
5. **【高・延續】配額牆時段會飄且會漏報**：今日兩窗（08:00–12:05、**16:00–18:00**）＋ 21:00 零星；第 25 輪就漏了 16–18 窗 → 排避不能只照固定時段表，建議視 **08:00–22:00 全帶為高風險**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
6. **【高・延續・第 3 輪】`superseded` 新型態該不該立觀察器**：24h 85 行、3h 11 行、21:16 一秒內連爆 5 筆，受傷主因 mrmime／charizard。建議在 `29c2d630` 旁加一支**只讀**觀察器（數 `lane task error` 且訊息含 `superseded`），先觀察不動作；真要修得查誰在覆寫 `~/.openclaw/agents/<agent>/agent` 的 prepared generation。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
7. **【高・延續・第 4 輪】`lane wait exceeded` 是結構性問題**：24h 17 筆、峰值 33.3 分／31.3 分，cron 層全綠但 lane 排隊層塞住 → 現有 watchdog 看不到。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
8. **【中・延續】KA 齒輪只剩 2 支**：`9d8b6001 Gengar KA` 停用（ce=10）、`1b2165f9 Charizard KA`／`ee14ba4c Rowlet KA`／`ee3def26 RoaringMoon KA` 長期停用 → 是否重新啟用或改成降頻＋容忍失敗？<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
9. **【中・延續】KA anchor 疊窗第 45 次**（picturecat …531／celesteela …603，Δ 72ms；19:02 實際起跑差 2.0s）→ 建議拉開 ≥15 分鐘（改 anchor 需你點頭）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
10. **【低・延續】`channel_ingress_events` 沒有 `channel` 欄**（本輪 DB_ERR）→ 過往若有腳本引用該欄位需修正。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

### 12) 量測備忘（本輪新增）<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **降級輪（dur<30s）回報的數字要自己複驗**：19:02 summary 稱「Gateway uptime 1d 13h」，實測 40h49m → 差 3.8 小時。降級輪唯一可交叉採信的數字是「5h window 92% left」（與 journal 429 逐時一致）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **紅單要分 stale / live**：口徑＝`lastRunStatus=error` 且 enabled，再依 `lastRunAtMs` 是否落在當日事故窗分層 → ce 大小只代表累積次數，不代表「現在還在壞」。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **`openclaw models list` 的 Auth 欄是跨廠 fallback 的最快判据**（本輪首用）：openai 全 no / minimax 全 yes → 一次讀完，不用 grep journal。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **429 elapsed 已進 1 分鐘內**（61,205ms）→ 「限流要等 2–2.6 分鐘」不再是定值，改寫成「1–2.6 分鐘帶」。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **`superseded` 會同秒成對爆**（lane=cron-nested 與 lane=session:agent:mrmime:main:heartbeat 各一筆、durationMs 4–20）→ 計數時別把成對算成兩個不同事件源。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **`openclaw cron runs --id` 只吃完整 UUID**（本輪 `880b5c17` 前綴 → Automation not found；完整 UUID 從 `cron list --all --json` 取）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **`channel_ingress_events` 沒有 `channel` 欄**（`no such column: channel`）→ 可用欄位只到 received_at／status。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **`reason: disconnected` 與 `startup-not-ready` 仍是兩種失明**：24h disconnected 5 筆全無 startup-not-ready 配套 → selfheal 守門（只認後者）持續啞火。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ `openclaw cron list --all --json` 本輪 enabled 桶口徑：ok 30／error 9／skipped 6／none 1（54 total、46 enabled、8 disabled）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

### 13) 下一輪（11-29 01:02）請確認<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
1. ⭐ **DNS 是否再起**（08:00 起 14 小時歸零 → 01:02 窗內 EAI_AGAIN 筆數＋逐時；06:00 那種 332 筆尖峰是否重演）。
2. ⭐ **配額牆 16–18 窗是否復發**（21:00 僅 2 筆零星 → 是否有新窗、逐時筆數、兩種錯誤外觀分開數）。
3. ⭐ **本 job 01:02 槽是否留紀錄**（19:02 降級輪後的第 2 次驗證；有紀錄＝payload 空殼至少沒炸；再降級＝ce 仍 0 但零紀錄持續累積）。
4. **紅單是否仍是 9 支 stale**（07:07 之後是否有新紅單 → 若有，代表事故仍在發生）。
5. **`superseded` 是否持續**（3h 11 行 → 01:02 窗筆數、受傷 agent 分布）。
6. **`lane wait exceeded`**（24h 17 筆、峰值 33.3 分 → 是否有新峰值或新 lane）。
7. **04:25 dreaming 槽**（11-29 04:25 起跑 → 04:27–04:56 風暴窗會不會重演，`disconnected` 型症狀是否再現 → selfheal 缺口待決事項 #2 的第 5 輪反證機會）。

### 14) 對外投遞記錄（第 26 輪唯一外部寫入）<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 因 delivery.mode=none（最終回覆只進 run log），用 rowlet 帳號把巡檢摘要貼到 Discord 團隊頻道 `1482363974119854234` → **messageId `1576237984234217503`、deliveryStatus `sent`**（同時再次實證 REST outbound 活）。
- 紀錄檔：`memory/keepalive-picturecat-2026-11-28.md`（本檔，第 26 輪，第 1–14 節）＋ `memory/2026-11-28.md`（當日摘要）＋ `MEMORY.md`（新增一節「降級輪第 2 例 ＋ 紅單 stale/live 分層 ＋ models list Auth 欄當跨廠 fallback 判据」）。
