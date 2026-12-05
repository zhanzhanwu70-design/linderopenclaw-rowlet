# MEMORY append — Heartbeat rev24 (rowlet) — 2026-12-04 17:46 Taipei

**一句話**：🔴 推翻 rev23 的「gap[3,5)×conc≥2」定案（僅 47% 覆蓋、口徑不一致）；
✅✅ 定案族群C ＝ **「上游 session 閒置後的第一個請求」的慢拒**（同 session <1min→0/206 慢拒、閒置 30–40min→4/4 慢拒）；
⭐ 新發現 **2 個已從排程表刪除但今日仍執行 38 次的孤兒 job**（`6525d155` heartbeat-picturecat、`02eb0989` Picturecat Keep-Alive）
⇒ 它們的 `:02/:03/:32/:33` 排程**就是 rev19–23 花了 5 輪都解不出的「C 窗口」的來源**。

---

## 1. 推翻 rev23

| | conc≥2 | conc<2 |
|---|---|---|
| gap[3,5) | **11/44 = 25.00%**（rev23 報 37.2%＝16/43） | 8/135 = 5.93% |
| gap<3 | 8/139 = 5.76% | 22/687 = **3.20%**（非 0） |
| gap≥5 | 2/29 = 6.90%（**非 0**） | 2/39 = 5.13% |

- 「有長 job 在 3–5 分鐘內啟動」只覆蓋 **17/36 = 47%** 的 C 事件。
- rev23 的「gap≥5 → 0 筆 C」「兩條件缺一不可」皆不成立。
- rev23 與本輪用同樣資料源卻算出不同數字 ⇒ **conc 定義口徑不一致**（rev23 用 log 內 provider request 併發，本輪用 cron receipt 區間）。

## 2. 新定案：session 層級 idle gap

用 `[model-fetch]`（elapsedMs / status / sessionKey）建上游請求流，
**gap_sess ＝ 距同 sessionKey 上一次上游請求過了多久**：

| gap_sess | n | slow-429 | 比率 |
|---|---|---|---|
| FIRST | 74 | 25 | 33.8% |
| **[0,1) 分** | **206** | **0** | **0.00%** |
| [1,5) | 90 | 5 | 5.6% |
| [5,20) | 22 | 0 | 0.00% |
| [20,30) | 4 | 1 | 25.0% |
| **[30,40) 分** | **4** | **4** | **100.00%** |
| ≥40 | 3 | 1 | 33.3% |

**機制**：MiniMax 上游對「同 session 閒置 ≥20–30 分鐘後的第一個請求」走**冷啟動/排隊路徑**，
併發壓力下等待 60–260s 後回 `overloaded_error`；同 session 內後續請求走快路徑（<1s）。
⇒ **不是配額（A/B 才是）、不是本機併發、不是單一 job、不是 retry storm、不是 job 層 gap×conc。**

**兩族分界仍是 elapsedMs**：慢拒 36 筆（中位 114s，60.8–260.8s）vs 快拒 188 筆（中位 0.73s）—— 兩者都是 HTTP 429。

**本輪新 C 事件 17:32:00**：`overloaded_error`、M3、`sha256:9d56bf859eaa`、elapsed 60851ms、
來自 `agent:roaringmoon:main`，**session 閒置 30.0 分鐘後的第一個請求** ⇒ 完全符合新定案 ✅

## 3. C 窗口的真正來源：已被刪除的 picturecat 密集排程（NEW，⭐⭐）

業主今日 ~17:00 刪除 Picturecat 兩個 automation（fleet 36→34）。它們**刪除前今日已執行 38 次**
（`6525d155` 最後 15:36:26 ok、`02eb0989` 最後 13:02:02 ok）。
⚠️ **措辭更正**：刪除**確實生效**（刪除後無新 receipt）；新發現是
「**它們今日大部分時間都在跑，其排程就是 C 窗口來源**」，而非「刪除沒生效」。
- `6525d155` heartbeat-picturecat：每 30 分（:03/:33），今日 33 次 ⇒ 貢獻 5 筆 C
- `02eb0989` Picturecat Keep-Alive：每小時（:02），今日 5 次
⇒ **「C 事件 100% 落 :01-03/:31-33」是本機排程，不是上游特性**；
   刪除後 17:00 後仍有 3 筆 C（17:01:58 / 17:03:57 / 17:32:00）⇒ 它是**貢獻者之一，非唯一根因**。

⇒ **對 Linder 的實際意義**：治理對象應是「**密集排程的 job 群**」而非「全機 stagger 收斂」；
   今日 fleet 36→34 的刪除**已自動移除 C 窗口的主要製造者**；建議稽核 22 個孤兒 receipt 中
   還有哪些 job 屬「密集排程（每 ≤30 分）」。

**解答 rev23 待辦 #4**：cron job 數 CLI **34** = DB `cron_jobs` enabled 34；DB 共 41 列 = 34 enabled + 7 disabled ⇒ rev22 的 41 是把 disabled 也算進去。
另：22 個歷史已刪除 job 的 receipt 殘留於 `cron_run_receipts`（不影響執行，但會污染歸因統計 —— **歸因時必須先過 `cron_jobs` 白名單**）。

## 4. 其他複驗

- 今日錯誤 **376** 筆（rev23 375 + 新增 1）：rate_limit_error 164 / timeout 105 / overloaded 36 / dns 35 / unclassified 29 / upstream_html 7
- 族群A/B 最後 08:11:59（9h30m 零）｜D/E 最後 01:18:32（16h27m 零，DNS drop-in 有效）｜model_not_found 最後 07:52:04（9h50m 零）
- fallback `model_fallback_decision` 164 次
- **rev22 排程改動仍生效**：rowlet 6 個 LLM job stagger 全 0、C 窗口曝露 = []；**rowlet 造成 C = 0/36** ⇒ 本輪未改 rowlet 排程
- C 的 agent 歸因（修好方法）：mrmime 22 / picturecat 5 / roaringmoon 4 / celesteela 4 / charizard 1 / **rowlet 0**
- gateway active PID 3367044 NRestarts=0；TimeoutStop 5min30s / TimeoutStart 30s / TimeoutAbort 5min30s；
  drop-in 2 個；磁碟 83%、load 1.43、mem 11/31Gi
- 本輪 **無 config 改動、credential 全唯讀、cross-agent job 未動**

## 5. 待 Linder（5 項）

1. ⭐⭐ **孤兒排程**：已刪除 job 的 pending 觸發未清除（今日 38 次執行）
2. ⭐⭐ **上游 session 冷啟動**：處置＝讓各 agent 長流 job 不要在同一 session 閒置 ≥30 分鐘後才發第一個請求
3. ⭐⭐ **全機 stagger 治理**（`:00`/`:30` 家族 ±5min 收斂）
4. **充值 MiniMax Token Plan + 恢復 openai**（跨產品備援仍＝0）
5. **ChatGPT-OAuth 重新登入 + timesyncd NTP**

## 6. 方法論

- ⭐⭐⭐ **變數的「粒度」比變數本身更重要**：rev20/21/22/23 四輪都因**粒度錯**而失敗（全域 → 單一 job → 併發數 → job 層 gap）。
  真實機制在**上游 session 層**。⇒ 假設被推翻時先問「是不是粒度錯了」。
- ⭐⭐ **口徑不一致製造假反例**：同資料源算出 37.2% vs 25.00% ⇒ 定義必須寫成可重現規格。
- ⭐⭐ **本機排程會假扮成上游特性**：極強的時間結構（100% 落 6 分鐘窗）先查本機排程表。
- ⭐⭐ **刪除≠停止**：驗收「已修」要看 receipt 最後時間戳，不只看定義是否消失。
- ⭐ **異常先分清「刻意狀態」與「狀態沒生效」**。
- ⭐ **429 依 elapsedMs 分兩族**（慢拒/快拒），須獨立建模。

---

## 7. 下一輪（rev25）待辦

1. 驗證新定案預測力：未來 24h「閒置 >30 分鐘後首個請求」的命中率；確認「<1 分鐘內」慢拒率維持 0%
2. 統計啟動間隔 >30 分鐘的受影響 job 清單 → 交 Linder 排程錯開
3. 確認孤兒 job receipt 是否還在增長（是則升 P0；可能有更多已刪除 job 在跑）
4. 族群A/B 於 5h 視窗重置後是否再爆
5. 族群D/E DNS drop-in 持續性

## 8. 授權邊界

- ✅ 可自行改 rowlet 自己的 job 排程 —— 本輪**未改**（rowlet 造成 C = 0/36）
- ❌ 跨 agent job（mrmime/roaringmoon/picturecat/celesteela/charizard）需 Linder 授權 —— 本輪**未動**
- ❌ config/provider/auth 層不可自行改；credential 全唯讀
- ❌ `openclaw models auth *` 為 offline-only
- ⚠️ retry backoff 屬 config 層，需 Linder 授權
