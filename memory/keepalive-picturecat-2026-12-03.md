# Picturecat Keep-Alive 巡檢日誌（cron 02eb0989）

job: `02eb0989-891b-43fe-8a6e-dbcb059a4124` — Picturecat Keep-Alive（每 3h，agentId=null，實際跑在 rowlet lane）

## 2026-12-03 22:02 — Picturecat Keep-Alive 第 38 輪：🔴 lane RED（第 5 次連敗）、🔴 Discord picturecat + rowlet 於 21:58 被 health-monitor 重啟後「running 但 disconnected」、🔴 greninja Discord 22:04:49 terminal disconnect（401 Unauthorized，憑證層問題）、🔴 provider 層仍全面劣化

> 本輪與前例最大的差異：**本 job 的工具面被縮到只剩 read / write / memory_get / memory_search**（Code Mode 內 `tools` 物件不存在、`catalog` 只有 4 個來源、沒有 shell / sessions_send / automations 工具）。
> 因此本輪**無法**做跨 lane ping（`sessions_send`）、**無法**跑 `openclaw cron list`、**無法** curl 探測。
> 改以 **直接讀 gateway JSONL 日誌檔**（`/home/amr/.openclaw/logs/openclaw-2026-12-03.log`，`read` 工具可逐行 offset 分頁）取得全部量測，這是本輪的主要方法學改變。

### 0) 本 job 自身狀態
- 本輪 runId `5c976a73-cd91-4f66-aee4-8d725d83cba4`、sessionId `57b6af3b-89fe-4c18-ba9a-e812efa5602d`，22:02:04 起跑。
- **22:03:06 / 22:04:32 兩次 model-fetch 失敗**：
  `provider=minimax api=anthropic-messages model=MiniMax-M3 elapsedMs=61289 causeCode=UND_ERR_SOCKET`（requestNumber=1）
  `elapsedMs=42956 causeCode=UND_ERR_SOCKET`（requestNumber=3）
  本 job 自己就是 provider 劣化的受害者，與 11-30 scratch 的 RED 徵狀一致。
- 21:32 的 `cron list` 快照顯示本 job `error (5x)`，**consecutiveErrors=5**，19:02 槽為第 5 次連敗。
- 21:04:43 出現 `cron: job updated`（jobId=02eb0989），今日有人或某流程改過本 job 設定（推測是補 timeoutSeconds；本輪無工具可驗證）。

### 1) Picturecat lane 狀態（只能從 log 反推，非直接 ping）
- `agent:picturecat:main` 仍有活動：runId `4f27c7ff-20c8-4d28-9cb5-7ec2b0590754`，21:56:02 `milestone=tool_execution_started totalMs=172142`，lane session 活著。
- 但 22:03:27 同一 session 的 model-fetch 亦 `UND_ERR_SOCKET elapsedMs=38918`，lane 內部同樣被 provider 打死。
- 21:12:44 `agent:picturecat:main` 有一則 Discord 訊息（messageId `381496e3-ca58-4b6d-9de6-a925438a4617`）最終 **outcome=error duration=9,243,239ms**，錯誤訊息為
  `The AI service reported a billing problem. Check your account's credit balance and usage limits before trying again.`
  這是 **OpenAI 額度錯誤（insufficient_quota）經 fallback 鏈浮到上層**，證實 fallback 鏈末端是壞的。

### 2) Discord 傳輸層：picturecat 與 rowlet 同時掉線（本輪頭號新發現）
gateway status 快照逐時比較（同一 log 檔內 5 份 dump）：

| 時間 | picturecat | rowlet | greninja |
|---|---|---|---|
| 21:04:49 | connected | connected | error: Failed to resolve Discord application id (aborted) / stopped / health:not-running |
| 21:13:03 | connected | connected | 同上 |
| 21:34:49 | connected | connected | running / disconnected |
| 21:43:03 | connected | connected | error: aborted / stopped / health:not-running |
| **22:04:26** | **error:startup-not-ready, running, disconnected, health:disconnected** | **error:startup-not-ready, running, disconnected, health:disconnected** | running / disconnected |

- **21:58:56** health-monitor 先動 picturecat（`starting account (reason: health-monitor)`、`delaying provider startup 60s`、21:59:56 `starting provider`），rowlet 幾乎同時（21:58:56，22:00:16 `starting provider`）。
- 從 22:00:16 起至 22:09（log 尾端）**兩個帳號完全沒有再送出任何事件**，重啟後從未完成連線，判定為卡在 startup。
- 22:04:26 的 status 明確警告：`discord picturecat: Channel reports running, but the runtime is disconnected. (restart the channel or gateway)`，rowlet 同款。
- **本輪 Discord 不是全綠，是 7/9 connected；picturecat + rowlet + greninja 三個 disconnected。**
  （與 11-30 scratch 寫的「channels 8/8 connected」是不同時點，不可直接比較。）

### 3) greninja Discord：terminal disconnect（401 Unauthorized）
- 20:00 到 22:05 共 **23 次 `[greninja] channel exited`**、23 次 `starting provider`、auto-restart 從 1/10 一路推到 **10/10**。
- 失敗樣態兩種：
  - `Failed to resolve Discord application id: This operation was aborted`（DNS/timeout 型）
  - `Discord API /oauth2/applications/@me failed (401): 401: Unauthorized`（憑證無效）
- **22:04:49 `[greninja] auto-restart skipped, terminal disconnect`**，已放棄自動重啟，**需要人工換 token**。
- 這是**與 provider 劣化完全無關**的第三類故障：**Discord 憑證層**。重啟 channel 不會解決，必須重發 token。

### 4) provider 層（MiniMax）仍全面劣化
- 20:47-22:04 窗（3,011 行）：`UND_ERR_SOCKET=102`、`ECONNRESET=78`、`UND_ERR_CONNECT_TIMEOUT=4`、`503=23`、`502=4`、**成功 2xx = 0**。
- 22:05-22:09 窗（258 行）：`UND_ERR_SOCKET=9`、`ECONNRESET=0`、`503=5`、**成功 2xx = 0**，仍在壞且沒有緩解跡象。
- 今日 19:35 統計 `model-call-started` 逾時 **219 筆**，橫跨 rowlet / roaringmoon / charizard / celesteela / picturecat / gengar / mrmime 共 7 個 agent。
- 今日定案（18:00/18:40 實測）仍成立：
  - **A 類**（本地 undici 預設 10s connect deadline 殺掉本來能成功的連線），需傳 `connectTimeout`（建議 45s）。
  - **B 類**（MiniMax/Akamai 端 hold 住不吐資料後切連線，44-74s，長尾 330s），本地無解。
  - fallback 鏈前三名全是 MiniMax（同 baseUrl），是假 fallback；唯一跨廠商的 `openai/gpt-5.4-mini` 為 `insufficient_quota`。
- 本輪實測另見 `failoverReason=server_error`（MiniMax-M2.7）與 `failoverReason=timeout`（MiniMax-M3），fallback 有在切換，但切去同一家。

### 5) Fleet 快照（21:32 的 cron list，54 支）
- ok=22、error=**11**（6 支 ce=5、3 支 ce=4、2 支 ce=6）、running=8、skipped=2、disabled=7、unknown=4。
- 紅單清單（去重 11 支）：
  `6525d155` Heartbeat (picturecat)、`02eb0989` Picturecat Keep-Alive、`d7b0355b` Jormungand mrmime Codex A2A、
  `ae91b967` 每日 LLM Wiki 巡讀與擴寫、`a72cb46b` 每日 Agent × 軟體開發潮流研究、`08b7c00b` rowlet-ut-veteran-cpc-maintenance-noon、
  `58fe15dc` 每日論文討論、`45ccf4e9` 晨間情報 pipeline、`b37129c0` 群體智能架構研究。
- 同快照對照：**Gengar Keep-Alive = ok、Celesteela Keep-Alive = ok、Heartbeat (gengar) = ok**，只有 picturecat 這支 KA 是紅的。
- 本 job 在該快照為 `error (5x)`、`in 24m`、`3h ago`，19:02 槽確認失敗。

### 6) 其他 agent 的 timeout 觀測（佐證 timeoutSeconds 已被套用）
- `heartbeat-picturecat`（6525d155）21:05:36 `durationMs=900049`，900s（15 分鐘）timeout 已生效。
- `heartbeat-mrmime`（bcf270b8）21:42:00 `durationMs=1200051`，1200s（20 分鐘）。
- `heartbeat-roaringmoon`（3acd15c2）ce 2 到 3，backoff 60s 到 300s，`retryCategory=timeout`。
- **今日的 timeoutSeconds 建議確實被執行了**（heartbeat 類）。本 job 21:04:43 的 `cron: job updated` 推測同批。

### 7) 本輪方法學收穫（無 shell / 無 sessions_send 也能做完整巡檢）
1. **`read` 工具可以直接讀 gateway JSONL 日誌**（`/home/amr/.openclaw/logs/openclaw-YYYY-MM-DD.log`），用 `offset` 加 `limit` 逐行分頁。
   踩坑：單次 `read` 受 **約 51,000 bytes** 硬上限；`continuation.offset` 回傳的值在某些情況下**不會前進**（會卡在同一 offset）。
   解法：改用 **手動 stride**（每次 offset 加 300）並用 `time` 欄位去重與校正，不要只信 `continuation`。
   每行是 JSON 字串（`{"0":..,"1":..,"_meta":..}`），時間在 `"time"` 欄，**可用 offset 直接換算成時鐘**（本輪實測：offset 28000 約 16:15、40000 約 21:00、42557 約 22:04）。
2. **`openclaw cron list` 的輸出會被 gateway 寫進 log**（`Gateway reachable.` 加 `ID Declaration Name Schedule...` 表格，以及 `res ok cron.list ... bytes=118250`），所以**沒 shell 也能拿到 fleet 表格**。
3. **gateway status dump 每 8 到 10 分鐘會落一份**到 log（`Gateway reachable. - Discord <account>: enabled, configured, ...`），這是免費的 Discord 連線健康時間軸，比記憶體狀態可靠。
4. **Code Mode 裡 `tools` 全域不存在**（今日 08:0x 檔已記過一次），要用 `catalog.search()` 拿 callable；本輪 `catalog.search("exec")` 回空陣列，實際可用只有 `read/write/memory_get/memory_search` 加 `exec/wait` 本身。
   **「工具面被縮水」本身就是一級故障訊號，應寫進巡檢報告**（本 job 的 Code Mode 連續 5 次 `failurePhase=guest/bridge` 失敗）。

### 8) 待 Linder 決策（本輪未執行任何設定變更）
1. **greninja Discord token 需人工更換**（22:04:49 已 terminal disconnect，401 Unauthorized）。這是唯一「本機可立即修」的一項。
2. **picturecat / rowlet Discord 卡在 startup**（21:58 health-monitor 重啟後未再連上），需人工 restart the channel or gateway（status dump 已明示）。
3. 補 OpenAI 餘額 或 加 Anthropic / Gemini key，建立**真跨廠商 fallback**（最高優先，根治 timeout 連鎖）。
4. patch `createHttp1Agent` 傳入 `connectTimeout: 45000`（修 A 類 10s deadline）。
5. 給所有 keep-alive / heartbeat 類 job 設 `timeoutSeconds`（heartbeat 已套用，KA 類待確認）。

---
紀錄檔：`memory/keepalive-picturecat-2026-12-03.md`（本檔）。