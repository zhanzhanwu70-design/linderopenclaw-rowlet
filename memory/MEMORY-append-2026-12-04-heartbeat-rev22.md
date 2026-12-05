# MEMORY-append-2026-12-04-heartbeat-rev22

**2026-12-04 16:52 Taipei — Heartbeat rev22（rowlet）**

詳見 `.scratch/heartbeat-rowlet-scratch.md`（rev22）。

---

## 🔴 1. 推翻 rev21 的「單一根因 job = heartbeat-mrmime」

rev21 主張族群C 的根因是 `bcf270b8`（mrmime, cron `1,31`）。**本輪用 C#32/C#33 兩個新事件直接推翻**：

| 新 C 事件 | 同時 in-flight 的 job | mrmime 在場？ |
|---|---|---|
| 16:32:40 | `heartbeat-roaringmoon`(16:30:42起) + `Celesteela Keep-Alive`(16:31:07起) | ❌ 不在場 |
| 16:33:45 | 同上 | ❌ 不在場 |

⇒ 這兩筆的 in-flight 集合**完全沒有 mrmime**。rev21 的富集測試雖算對（LIFT 3.38×），
但那是**相關性不是因果**——mrmime 只是因為 cron `1,31` + ±5min stagger **剛好覆蓋整個 C 窗口**而「陪跑」。

⚠️ **rev19 早已指出「in-flight 重疊非必要條件」，rev21 卻又把它推回單一根因 = 同一個錯誤換個說法再犯。**

## ✅✅ 2. 真正的判別式＝**並發度（concurrency）**，不是 job 身分

| concurrency | 分鐘數 | C 事件 | P(C\|conc) |
|---|---|---|---|
| 0 | 526 | 0 | **0.00%** |
| 1 | 279 | 9 | 3.23% |
| **2** | **113** | **15** | **13.27%** ⭐ |
| 3 | 42 | 5 | 11.90% |
| **4** | **19** | **4** | **21.05%** ⭐ |
| 5 | 17 | **0** | 0.00% |
| 6+ | 10 | **0** | 0.00% |

- avg concurrency 全時段 0.85；在 C 事件時 **2.12**（2.5×）
- **P(C | conc≥2) = 11.94% vs 低併發 1.12% ⇒ LIFT 10.67×**
- ⭐⭐ **conc ≥5 時 C 一次都沒發生過**（27 個高併發分鐘、0 筆 C）
  ⇒ **不是「越多人越多錯」，而是「恰好 2–4 個並發」才會觸發**（上游對單一長流有容忍度，對多流同時打才觸發併發保護）

**「mature」版本**（只算已跑 ≥120s、真正在燒 token 的 in-flight job）：
mature=0 → 1.52%、**mature=2 → 14.55%**（最高）、mature=3 → 13.33%、mature=4+ → **0.00%**

## ✅✅ 3. C 窗口（:01-03/:31-33）的真正來源＝**stagger（±5min）**，不是 cron 本身

rev21 的「6 分鐘窗口」現象**是真的**（本輪再驗 **33/33 = 100%**），但**解釋錯了**：

- 全機 job 啟動 mod30 分佈：mod30=0（`:00/:30`）**530 次 (22.9%)** ＝ 最擁擠時段
- **`staggerMs=300000`（±5 分鐘）讓排在 `:00` 的 job 可跑到 `:01`–`:05`、排在 `:30` 的可跑到 `:31`–`:35`**
  ⇒ **所有 `:00`/`:30` 家族 job，stagger 後都會掃到 C 窗口邊緣**

**13 個曝險 job（cron±stagger 可踩進 C 窗口）**：
`heartbeat-mrmime`(1,31 +5m→全中)、`Celesteela Keep-Alive`(29,59 +5m→全中)、
`heartbeat-roaringmoon`(27,57 +5m→1,2,31,32)、`heartbeat-rowlet`(8,38 +5m→3,33)、
`每日論文討論`(30 6 +5m→31,32,33)、`Rowlet 轉錄監控`(*/5 +5m→全，但 kind=command 無 LLM 呼叫，無害)、
`OpenClaw 系統維護`(0 * +5m)、`Jormungand A2A`(0 */6 +5m)、`Gengar Cron Health Watchdog`(0 */2 +5m)、
`每日模型排行前十`(0 23 +5m)、`晨間情報 pipeline`(0 8 +5m)、`群體智能架構研究`(0 8 +15m)、`clean-code研究`(0 9 +15m)

**全機 60 分鐘「可被觸及數」**：最擁擠 `:13 :15 :20 :43 :45 :50 :54`（各 7 個 job）；
**最稀疏 `:37 :38 :39`（各僅 4 個）**；C 窗口 `:01-03/:31-33` 各 5 個。**沒有完全安全的分鐘。**

### ✅ 定案機制
> 多個 job 的 **cron base 分鐘 + ±5min stagger** 讓它們在**同一段 3 分鐘內集體湧入**同一上游 provider；
> 當該區間恰好有 **2–4 個長流同時 in-flight**，MiniMax M3 就回 `overloaded_error`。
> **不是配額問題，是上游對併發流的容量反應。**

## 🔴 4. 推翻「同步起跑風暴」說（對照組）
`starts_in_60s ≥1` LIFT 僅 **1.67×**；`≥2` LIFT 0.58×；`≥3` LIFT 0.00×。
⇒ **要看「持續並發」，不是「同時起跑」。**

---

## 🔧 5. 本輪實際動作：改 3 個 rowlet 自有 job 的排程

用 `openclaw cron edit --cron`（不直接動檔案，gateway 自動重算 nextRunAt）：

| job | ID | 改前 | 改後 | nextRunAt |
|---|---|---|---|---|
| `每日論文討論` | 58fe15dc | `30 6 * * *` +stag5m | **`24 6 * * *`** | 2026-12-05 06:24:00 |
| `每日 Agent × 軟體開發潮流研究` | a72cb46b | `10 6 * * *` | **`16 6 * * *`** | 2026-12-05 06:16:00 |
| `heartbeat-rowlet` | d82f78e3 | `8,38 * * * *` +stag5m | **`14,44 * * * *`** | 2026-12-04 17:14:00 |

### ⚠️ 副作用（如實記錄）
**`openclaw cron edit --cron` 會清掉原本的 `staggerMs`**（patch 語意）。
本次 3 個 job 反而因此受益（stagger 正是把 job 推進 C 窗口的元兇，去掉後曝露＝0）。
但**未來任何 `--cron` 編輯都必須重新檢查 stagger 是否需要保留**，不可假設 patch 會保留。

### ✅ 改動後 rowlet 自有 job 的 C 窗口曝露
`每日論文討論`→[]、`每日 LLM Wiki`→[]、`每日 Agent × 軟體`→[]、`heartbeat-rowlet`→[]、
`rowlet-ut-...-noon`→[]；`Rowlet 轉錄監控`→[1,2,3,31,32,33] 但 **kind=command、median 1.21s、零 LLM 呼叫 ⇒ 無害，不動**。
⇒ **rowlet 自有且會打 LLM 的 job，現已 100% 避開 C 窗口。**

### ❌ 未動（跨 agent，需 Linder）
mrmime / roaringmoon / celesteela / charizard / gengar 的所有 job 一律**未動**。

---

## ✅ 6. 其他複驗

- 族群計數 **A=109 / B=55 / C=33**（新增 16:32:40 + 16:33:45）；**C 的 model 33/33 = MiniMax-M3**
- **族群B last 08:11:59 ⇒ 8h38m 零**
- **5h usage 54% left ⏱1h9m**（視窗約 18:00 重置）
- **model_not_found 72 次，最後 07:52:04 ⇒ 9 小時零** ✅
  ⭐ 根因確認：`minimax/MiniMax-M2.7-highspeed` 未註冊進 `providers["minimax"].models[]`
- **fallback `candidate_succeeded` 15 次**（rev21 13，+2）
- ⭐ **timeout 族群仍為 0**（最後 08:26:00）：日誌 16:04:53 / 16:06:01 / 16:38:57 三筆含 "timeout" 字串者，
  **均非 `embedded_run_agent_end` 錯誤事件**（無 providerErrorType）⇒ 非 timeout 族群
- cron 41 job 僅 2 個 error：`58fe15dc`(rowlet, err=7)、`09c7940b`(celesteela, err=7, disabled)
- ⚠️ **58fe15dc 的 `consecutiveErrors=7` 是歷史殘留**：12-04 07:00 那次確實失敗（Token Plan 2056），
  但計數器未歸零；receipt status=error 且 error_text 明確 ⇒ 需人工觸發一次成功執行才能清零，不影響新排程
- **openai**：/v1/models **401**（rev21 為 200，狀態退化）；chat/completions 429 credit_balance_exhausted；
  且 provider auth 被標記「temporarily disabled after a provider auth/billing failure」
- gateway PID 3367044 NRestarts=0 ✅；`user@1000` TimeoutStart·AbortUSec=**5s**（330 未設，需 root）🔴；
  磁碟 83% / load 0.51 / mem 11/31Gi ✅

---

## 📌 7. 待 Linder（重排後優先序）

1. ⭐⭐**全機 stagger 治理**：`:00`/`:30` 家族 ±5min stagger 收斂，或把 `:01-03`/`:31-33` 設為禁入窗口（已有 13 個曝險 job 清單）
2. ⭐⭐**全機 in-flight semaphore，限制同時長流 ≤2**（conc 2–4 高危、conc≥5 反而 0 筆 ⇒ 需「限制併發」而非「增加併發」）
3. 充值 MiniMax Token Plan + 恢復 openai（401/429，跨產品備援目前＝0）
4. root 設 `TimeoutStopSec=330` + `TimeoutStartUSec/AbortUSec`（現 5s）
5. `minimax/MiniMax-M2.7-highspeed` 註冊進 `providers[].models[]`（消除 model_not_found）
6. 重新登入 ChatGPT-OAuth
7. ⬇️ **降級**：`bcf270b8` 排程 `1,31`→`7,37` 與 timeout 縮短（C 非 mrmime 專屬，單改只覆蓋部分窗口）

---

## 🧠 8. 方法論教訓

1. ⭐⭐ **相關性 ≠ 因果，富集 LIFT 會系統性高估「陪跑者」**：LIFT 高的 job 可能只是排程覆蓋了熱區，**不代表是它造成的**。
   **驗證因果必須找「該 job 缺席但事件仍發生」的反例。**
2. ⭐⭐ **「必要條件」與「充分條件」要分開驗**：rev19 就發現 in-flight 重疊非必要，rev21 卻又用同一套邏輯推回單一根因。
   **同一個錯誤換個說法再犯 ⇒ 每輪都要重新列反例清單。**
3. ⭐⭐ **「同時起跑」與「持續並發」是兩個不同的量**：前者 LIFT 1.67×（弱）、後者 LIFT 10.67×（強）。量錯了方向就錯。
4. ⭐ **連續量的效應可能是非單調的**：conc≥5 反而 0 筆 C ⇒ 假設「越多越糟」會導出錯誤處置（增加併發）。
   **必須看完整分佈，不能只看 >=某門檻。**
5. ⭐ **分佈的成因可能在「排程參數」而非「排程時刻」**：`staggerMs` 讓 `:00` 家族的 job 灑進 `:01-:05`，
   只看 cron 表會完全錯過。**記得把 stagger 算進可達分鐘集合。**
6. ⭐ **`openclaw cron edit --cron` 會覆蓋 staggerMs**（patch 語意）⇒ 改完必須重算「可達分鐘集合」。
7. ⭐ **CLI 報的 job id 前綴可能對不上完整 id**（我誤用 `a72cb46b-4d21-…` 報 not found）⇒ 一律先 `openclaw cron list --json` 取完整 id。
8. ⭐ **陳舊的 `consecutiveErrors` 計數器會誤導**：要交叉比對 receipt 的 status/error_text 與實際時間戳。
9. ⭐ **日誌字串搜尋會誤判**：「timeout」字樣可能來自非錯誤事件 ⇒ 必須過濾 `event == embedded_run_agent_end` 且 `isError`。
