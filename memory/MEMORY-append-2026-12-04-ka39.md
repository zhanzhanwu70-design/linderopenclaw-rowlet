
## 2026-12-04 01:11 補充：Picturecat KA 第 39 輪 — 🔴 lane RED 第 6 連敗，但 🔴→🟢 傳輸層已自癒；provider 層症狀換型（LlmIdleTimeoutError）

- 巡檢檔：`memory/keepalive-picturecat-2026-12-04.md`（第 39 輪，01:02 槽，runId `df356ddc`）

- ⭐⭐ **「傳輸層 RED」與「provider 層 RED」必須分開判，且會互相逆轉**：12-03 22:04 時 Discord picturecat + rowlet 是 `running but disconnected`（需人工 restart channel）；**12-04 01:09 同一份 status dump 已是 8/9 connected、picturecat `in:49m ago`** → 全自動自癒，**不需要人工介入**。反過來，lane 仍是 RED（6525d155 heartbeat `UND_ERR_SOCKET`）→ 結論是「lane 紅 ≠ Discord 壞」。**每輪必須重新取 status dump，不可沿用前輪的層級判定。**

- ⭐⭐ **provider 劣化有兩種指紋，本輪換型**：
  (a) **B 型／socket 切斷**：`UND_ERR_SOCKET`（elapsed 74–90s），連線被對端切。
  (b) **C 型／idle timeout（新增）**：`LlmIdleTimeoutError elapsedMs≈90,000` — 連線**建立成功但一直不吐資料**，本地 90s 閒置計時器殺掉。典型 requestNumber 連續遞增（request 3 → 7 都是 90s 超時），**同一次 turn 內反覆重試同樣症狀**。
  另有 `status=503 elapsedMs=246,725 contentType=text/html`（**246 秒**才回 Akamai 錯誤頁）→ 這是 provider 端 hold 住不放，本地無解。
  → **實務**：`connectTimeout: 45000` 只修 A 型（10s connect deadline），**對 C 型與 503-hold 完全無效**——修 provider 通道只能換廠商。

- ⭐⭐ **`openai/*` fallback 的失效指紋會變，必須每輪重測**：12-03 是 `insufficient_quota`（額度用完），12-04 00:37 變成 `code=EAI_AGAIN elapsedMs=20,023`（**DNS 解析失敗**）。→ 「補 OpenAI 餘額」與「換真跨廠 fallback」是**兩件不同的事**；fallback 鏈壞掉時**兩個原因要同時排**，否則補了額額仍會死在 DNS。

- ⭐⭐ **沒有 shell 時，gateway 的 JSONL log 就是唯一的一手巡檢面**（第 2 輪同型驗證）：
  - `openclaw channels status` / `cron list` 的**輸出會被 gateway 寫進 log**（"Gateway reachable." + 帳號清單／"ID Declaration Name Schedule" 表格）→ 沒有 shell 也能取到 Discord 快照與 fleet 表格。
  - 但 `~/.openclaw/cron/jobs.json`（log 裡的 `storeKey`）**磁碟上不存在** → 沒有 shell 就完全拿不到 cron state，只能靠 log 裡個別 job 的結束訊息拼湊。
  - 單次 `read` 約 50KB 上限，用 `offset`+`limit` 手動 stride（每輪 +300~500），以每行 `time` 欄校正時鐘。
  - 本輪工具面只剩 `read/write/memory_get/memory_search`（無 exec / sessions_send / cron / automations）→ **工具面縮水本身就是一級故障訊號**（連 2 輪，需回報給 owner）。

- 🟡 **greninja Discord 連 2 輪同一簽章**：`Failed to resolve Discord application id: Discord API /oauth2/applications/@me failed (401): 401: Unauthorized` → 帳號已 `disabled`。**重啟 channel 與 gateway 都無效，必須人工換 token**——這是目前唯一「本機可立即修」的一項。
- 🟡 **selfheal `d4cd45bc` 連續第 16 天盲**：expr 只覆蓋 0-3,5-23 小時，**04xx 沒有槽** → dreaming（04:25）風暴永遠無法自癒。修法是加 4 點的 expr。
- ✅ 記錄落點：`memory/keepalive-picturecat-2026-12-04.md`（專檔）+ `memory/2026-12-04.md`（每日摘要，只放指標）。每日檔仍可能被 `a72cb46b`/`58fe15dc` 覆寫，專檔才是權威。
<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
