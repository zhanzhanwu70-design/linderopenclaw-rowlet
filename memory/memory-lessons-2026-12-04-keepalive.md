# MEMORY 補充段 — Picturecat Keep-Alive 巡檢：失敗型別分流 + fallback 層級的正確讀法（2026-12-04 10:02，第 41 輪）

> 來源：cron `02eb0989` 第 41 輪（Picturecat Keep-Alive，10:02 台北）實測。
> 完整證據見 `memory/keepalive-picturecat-2026-12-04.md`（第 39/40/41 輪）。
> 本段是「可泛化」的教訓抽出；原始量測留在 keep-alive 日誌。

<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## ⭐⭐⭐ 同一個「provider 壞掉」底下至少有三種互斥型別，必須用「指紋 + elapsed 區間」分流

| 型 | 判別簽章 | elapsed | 性質 | 本地可修 |
|---|---|---|---|---|
| **T-quota（2056 族群）** | `status=429` + `providerErrorType=rate_limit_error` + `rawErrorFingerprint=sha256:53406339ae74` | **fast 357–2,590ms** | **per-account 累計用量視窗**，跨 provider 同桶、視窗重置自動恢復（今日 07:02:16→07:57:07） | ❌ 只能排避 |
| **T-idle（本地計時器）** | `LlmIdleTimeoutError elapsedMs=89,9xx / 90,000` | 精準 90s | 本地閒置計時器殺掉 | ✅ 調 provider `timeoutSeconds` |
| **T-socket（對端切）** | `UND_ERR_SOCKET` / `ECONNRESET` / `read ETIMEDOUT` | 44–74s（長尾 330s） | MiniMax/Akamai 端 hold 住不吐資料後切 | ❌ 只能重試 / 換廠 |

⚠️ **同一天同一支 job 可以連續撞到不同型別**（12-04：01:02 撞 T-idle → 04:02 全綠 → 07:02 撞 T-quota → 10:02 GREEN）。
⇒ **不可用「上一輪綠」推論「這一輪也綠」，也不可用單一簽章推論整日病因。**
⇒ 報告時要寫「哪一型、哪個指紋、哪個時間窗」，不要只寫「provider 掛了」。

## ⭐⭐⭐ 「同廠 fallback 生效」≠「跨廠冗餘存在」——兩者必須分開報

2026-12-04 10:02:03 首次實測到**同廠 fallback 真的救回來**：
`minimax-portal/MiniMax-M3` attempt 1 失敗 → `fallbackStepToModel=minimax/MiniMax-M3` → **成功並跑完整輪巡檢**。

但三跳 MiniMax 共用同一 baseUrl `https://api.minimax.io/anthropic/v1`，只在「**通道層**壞（portal OAuth vs x-api-key）」時有互補價值，
**對「配額層」故障完全無效**。

反證＝同一日 07:03:02 picturecat heartbeat 走完 4 跳：
`minimax/MiniMax-M3`(429) → `minimax/MiniMax-M2.7`(429) → `minimax/MiniMax-M2.7-highspeed`(429)
→ `openai/gpt-5.4-mini` **402 `credit_balance_exhausted`** → **`fallbackStepFinalOutcome=chain_exhausted`**

⇒ **同廠 fallback 只擋通道故障；擋配額故障只有跨廠 key。**
⇒ 報告 GREEN 必須寫明是哪一種成因（04:02 = provider 直接健康；10:02 = portal 通道失效後被同廠 x-api-key 救回），
不可混寫成「provider 已恢復、不用管」。

## ⭐⭐ 「provider `timeoutSeconds` 90 → 300」的修法已生效（2026-12-04 10:02 直接讀 config 確認）

直接讀 `~/.openclaw/openclaw.json`（1,114 行）現況：
- `models.providers.openai / minimax / minimax-portal` 的 `timeoutSeconds` 皆 = **300**（minimax 兩家原為 **90** → 已修）。
- `agents.defaults.timeoutSeconds` = **30000**（單位＝**秒**＝8.3 小時，**不是** 30 秒 —— 見 12-03 rev A 的釐清）。
- `agents.defaults.model.primary` = `minimax-portal/MiniMax-M3`；
  `fallbacks` = **`minimax/MiniMax-M3` → `minimax-portal/MiniMax-M2.7`**（舊的含 `openai/gpt-5.4-mini` 的 4 跳鏈已不在 defaults）。
- `modelPolicy.allow` 仍含 `minimax-portal/*` 三個別名（Round 40 建議移除，**未執行**）。
- ⚠️ **殘留舊傷**：改動是在 04:02 **之後**才套用 → 04:02:37 那筆 `LlmIdleTimeoutError elapsedMs=89967` 是舊值殘留，
  **不要誤判成新故障**。→ 教訓：看到舊簽章先確認改動生效時間。

## ⭐⭐⭐ 無 shell 輪次也能做設定層 diff：`read` 工具可直接讀 `~/.openclaw/openclaw.json`

- `read` 可讀整份 1,114 行 JSON，能直接驗 `models.providers.*.timeoutSeconds`、`agents.defaults.model.fallbacks`、
  `modelPolicy.allow`、各 agent 的 `tools.allow`。
- ⇒ **「工具面被縮水」不等於「只能盲讀 log」**。把 **config 當第一手來源、log 當事件流**，兩者交叉。
  （本輪據此確認 90→300 已生效；若只讀 log，會誤以為 90s timeout 仍在。）

## ⭐ `cron.list` 的 `bytes` 不是 job 數，要看 `returnedCount`

2026-12-04 今日六次快照：bytes 在 140KB↔**186KB** 間跳動（07:47 = 186,207 B），
但 `returnedCount` 恆為 **36** → bytes 變大是 preview payload 變長（某 job 的 lastError / diagnostics 變長），不是 job 新增。

## ⭐ 「兩個 lane 同秒撞同一路由」是併發窗，不是各自的 bug

10:02:02.989 與 10:02:03.480 兩支 cron-nested 各記一次 `model fallback decision`
（`attempt=1/total=3`、`candidateRouteOrigin=requested`），**errorHash 不同**（`f007d1641f1f` / `d6a67250f6f2`）
＝兩種錯誤字串但同型同秒 → 判讀時要合併成「同一 provider 路由在該秒集體失效」，不要算成兩個獨立故障。

## ⚠️ Discord `websocket closed code=1005` 在 2.6–2.9 秒內 `connection recovered` ＝良性自癒

12-04 09:52:22 / 10:01:57 兩次皆自癒（10:01:57.752 closed → 10:02:00.051 recovered）。
與「失明」要分開：失明簽章＝`READY wait timed out` + `channel exited` + `startup-not-ready`。
（與 MEMORY 既載「resume=true 的重連＝健康」一致，此處補上「自癒耗時 2.6–2.9s」這個基準值。）

## 🟡 greninja Discord 401：連續第 4 輪同簽章（12-03 22:04 / 12-04 01:02 / 04:02 / 10:02）

`disabled, stopped, disconnected`（401 Unauthorized / `oauth2/applications/@me`）→ **重啟無效，必須人工換 token**。
這是本 fleet 目前唯一「本機可立即修」的一項，**應列為最優先待辦**。

## 本輪待 Linder 決策（優先序）

1. ⭐⭐⭐ **補一組有效的跨廠 key（Anthropic / Gemini）** —— 07:03:02 fallback 鏈走完 4 跳全滅是最硬的證據。
2. ⭐⭐ **greninja Discord token 人工更換**（連 4 輪）。
3. ⭐⭐ **MiniMax 配額窗（2056 族群）要排避**：07:02 槽撞窗，實測視窗 07:02–07:57 ⇒ 把 07:00–08:00 的 job 往後移。
4. ⭐ **cron 側 8 個壞 job 的 `timeoutSeconds` 仍待調高**（provider 端已 300，cron 端未驗收）。
5. ⭐ **`createHttp1Agent` 傳 `connectTimeout: 45000`**（A 類 10s deadline 仍在 dist 裡，未修）。
6. ⭐ **selfheal `d4cd45bc` 排程要含 04:25**（dreaming 風暴仍無自癒；04:25 槽今日已執行、有產出）。
7. ⭐⭐ **給 KA / cron 類 job 保留 `sessions_send` + `cron` + `exec` 工具**（本 job **連續 4 輪**工具面縮水）。
8. ⭐ **`openclaw doctor`**（7 項 service config issue）＋ `taskflow-tools` 停用 ＋ 移除 `minimax-portal/*` from `modelPolicy.allow`。
9. ⭐ **celesteela Discord 403**（管理員給 ptcg bot 勾 View Channel 0x400）。

（本段不重複 12-03 事故的 A/B 類失敗分類；那部分見 `memory/2026-12-03-minimax-outage-diagnosis.md`。）
