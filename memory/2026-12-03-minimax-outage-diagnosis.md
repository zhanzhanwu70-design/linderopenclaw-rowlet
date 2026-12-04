# MiniMax 12-03 事故診斷（完整證據集）

> 這份檔案是 `memory/2026-12-03.md` 的**備份副本**。
> 原因：`每日 Agent × 軟體開發潮流研究` 這個 cron job 會**覆寫**（而非追加）`memory/2026-12-03.md`，
> 導致 12-03 當天寫入的診斷記錄遺失（1072 行 → 被覆寫成 902 行）。
> 結論已同步進 `MEMORY.md`（1153 行，未受影響）。
> 本檔案為 append-only 的證據保存，日後請勿覆寫。


## 17:30 補充：Node streaming 實測 + dispatcher 機制分析

### Node + undici streaming 實測（6 次，MiniMax-M3，max_tokens=4000，長文生成）
```
run1 ERR UND_ERR_CONNECT_TIMEOUT at=10529ms hdrAt=0 firstChunk=null
run2 status=200 hdrAt=11858ms firstChunk=11859ms maxGap=14503ms chunks=2008 tot=111466ms
run3 ERR UND_ERR_CONNECT_TIMEOUT at=10491ms hdrAt=0 firstChunk=null
run4 status=200 hdrAt=14259ms firstChunk=14260ms maxGap=15320ms chunks=2027 tot=78989ms
run5 status=200 hdrAt=24875ms firstChunk=24876ms maxGap=24876ms chunks=2271 tot=98616ms
run6 status=200 hdrAt=11723ms firstChunk=11724ms maxGap=11724ms chunks=1738 tot=90625ms
```
→ **streaming 成功 4/6（67%），失敗 2/6 全部是 CONNECT_TIMEOUT 而非 socket error。**

### 兩種明確不同的失敗類別（此前被混為一談）
| 類別 | 錯誤 | 時點 | 性質 |
|---|---|---|---|
| A. 連線建立失敗 | `UND_ERR_CONNECT_TIMEOUT` | **~10.5s** | undici 預設 connect timeout 10s。TCP 連不上 Akamai edge。curl 不會發生（curl connect timeout 不同）。|
| B. 連線中途被切 | `UND_ERR_SOCKET` / `ECONNRESET` / `Empty reply` / `SSL_read: unexpected eof` | **44-74s**（長尾 330s）| server 端 hold 住不吐資料後關閉連線。|

**A 類的 10.5s 是 undici 硬編碼預設，不是 OpenClaw 設定**：
- `dist/undici-global-dispatcher-CcWZ-Ufy.mjs`：`createHttp1Agent({connect:u, bodyTimeout:n, headersTimeout:n})`
  → **只設定了 bodyTimeout/headersTimeout，沒有傳 `connectTimeout`**，因此 undici 用預設 10s。
- `connect:u` 來自 `resolveEnvHttpProxyAgentOptions()` 的 connect 選項（僅 proxy 情境）。
- `HTTP1_ONLY_DISPATCHER_OPTIONS = Object.freeze({allowH2:false})` — 確認無 config knob 可開 H2。
- `ensureGlobalUndiciDispatcherStreamTimeouts(e)`：`timeoutMs ?? 18e5` (180s)，`Math.max(DEFAULT_UNDICI_STREAM_TIMEOUT_MS, ...)`。
- **文件與 config 中沒有 provider 層的 `connectTimeout` 設定項**（docs 只有 MCP / Discord voice 的 connectTimeoutMs，無關）。
→ **要治 A 類必須 patch dist 或改用 `createHttp1Agent({connect:{timeout:...}})`**，無 config 開關。

### OpenClaw 的 anthropic-messages 路徑本來就用 streaming
- `dist/provider-stream-Dv9bHG_N.mjs` 用 `streamSimple` / `streamWithPayloadPatch`，走 SSE。
- `dist/provider-transport-dispatcher-pool-CTaarERb.mjs`：`new PinnedDispatcherPool` + `fetchWithProviderHttpGuard`。
→ 所以「改成 streaming」這個緩解**對 OpenClaw 已無效**（它本來就在 stream）。真正的問題是
  **B 類：SSE 之間的 gap（實測 maxGap 14.5-24.9s）以及 A 類的 10s connect timeout**。

### 修正先前的錯誤建議
- ❌ 「建議把 provider 請求改成 streaming」→ **錯，OpenClaw 已在 stream**。
- ✅ 真正的可執行項：延長 undici `connectTimeout`（治 A 類 10.5s 失敗）、
  `bodyTimeout/headersTimeout` 目前已是 180s（夠用，B 類不是本地 timeout 造成的）。

### openclaw.json 現況（未修改）
- `models.providers.minimax`: baseUrl `https://api.minimax.io/anthropic/v1`, api `anthropic-messages`,
  models `[MiniMax-M2.7, MiniMax-M3]`, timeoutSeconds **300**
- `models.providers.minimax-portal`: 同 baseUrl, models `[MiniMax-M2.7, MiniMax-M2.7-highspeed, MiniMax-M3]`, timeoutSeconds **300**
- 沒有任何 undici/dispatcher 相關設定項。

## 18:00 最終定案：兩類失敗，根因分離

### 關鍵新證據（curl 12 次連續健康檢查，同時段）
```
curl1  200 connect=12.03s ttfb=18.78s total=26.57s
curl2  200 connect=13.18s ttfb=14.87s total=24.91s
curl3  200 connect=11.52s ttfb=12.56s total=17.30s
curl4  200 connect= 5.60s ttfb= 6.60s total=15.39s
curl5  200 connect=11.57s ttfb=19.74s total=25.09s
curl6  200 connect=12.42s ttfb=20.80s total=28.27s
curl7  200 connect=11.49s ttfb=15.42s total=22.98s
curl8  200 connect= 3.40s ttfb= 6.13s total=11.38s
curl9  200 connect= 1.31s ttfb= 2.26s total= 4.83s
curl10 200 connect= 0.88s ttfb= 4.84s total= 6.98s
curl11 200 connect= 1.22s ttfb= 4.61s total=10.72s
curl12 200 connect= 5.25s ttfb= 6.96s total=13.51s
```
12/12 HTTP 200，但 **TCP connect 高達 12.03s / 13.18s / 11.52s / 12.42s**。

### ★ 決定性推論：undici 的 10 秒 connect deadline 殺掉了本來能成功的連線
- `node_modules/undici/lib/core/connect.js:75` → `timeout = timeout == null ? 10e3 : timeout`（預設 10 秒，**硬編碼**）。
- OpenClaw 從未傳入 `connectTimeout`：
  - `dist/ssrf-BzkUH7oD.mjs` → `createPinnedDispatcher(e,t,n,r,i)`：
    `createHttp1Agent({bodyTimeout:i, headersTimeout:i, connect: withPinnedLookup(a, t?.connect)}, r)`
  - `dist/fetch-guard-B_7-F5Lc.mjs` → `createPolicyDispatcherWithoutPinnedDns`：
    `createHttp1Agent({bodyTimeout:n, headersTimeout:n, connect:e?.connect}, t)`
  - `dist/undici-global-dispatcher-CcWZ-Ufy.mjs` → `createHttp1Agent({connect:u, bodyTimeout:n, headersTimeout:n})`
  - **三條路徑都只設 bodyTimeout/headersTimeout，沒有 connectTimeout** → 一律用 undici 預設 10s。
- **實測對照**：同一時段 curl connect 12-13s 全部成功；node 相同請求在 10.5s 被殺 → `UND_ERR_CONNECT_TIMEOUT at=10529ms / 10491ms`。
- **這就是 curl 成功、OpenClaw 失敗的根本差異**，不是 TLS 指紋、不是 HTTP 版本、不是 IP family。

### 兩類失敗的最終分類
| 類別 | 錯誤 | 觸發 | 性質 | 可否本地修 |
|---|---|---|---|---|
| **A. connect 被本地 10s deadline 殺** | `UND_ERR_CONNECT_TIMEOUT` (~10.5s) | TCP connect 需 11-13s | **OpenClaw/undici 客戶端 bug** | ✅ 傳入 `connectTimeout` 即可（需 patch dist 或改上游）|
| **B. server 端 hold 住不吐資料後切連線** | `UND_ERR_SOCKET` / `ECONNRESET` / `Empty reply` / `SSL_read: unexpected eof` (44-74s，長尾 330s) | 供應商端容量不足 | **MiniMax/Akamai 端** | ❌ 本地無法修，只能重試/降載 |

### live log 額外證據（供應商端也在回錯誤碼）
- `status=429 elapsedMs=150011 dispatcher=reused`（provider=minimax）
- `status=503 elapsedMs=155614 contentType=text/html`（Akamai 錯誤頁，非 JSON）
- `error ... causeCode=ECONNRESET elapsedMs=45230`（minimax-portal, MiniMax-M2.7）
- `error ... causeCode=UND_ERR_SOCKET elapsedMs=21797 / 21647`
→ 供應商端明確回 429/503，證實 MiniMax 側容量飽和。

### 已確認「無效」的做法（別再試）
- 改 provider `timeoutSeconds`（300→600/900）：只影響 B 類的本地等待上限，救不了 A 類（10s 就死），也救不了供應商端。
- 改 `allowH2`：`HTTP1_ONLY_DISPATCHER_OPTIONS` 硬編碼，無 config knob；且 node:http2 同樣慢 → 協定不是變因。
- 換 edge IP / 強制 IPv4 / 換 headers：實測無改善。
- 「把 provider 改成 streaming」：**OpenClaw 本來就用 `streamSimple` 走 SSE**，無此選項。

### 唯一有實證的本地修法（需 Linder 授權才動）
在 `createHttp1Agent` 傳入 `connectTimeout`（例如 30s），位置：
- `dist/ssrf-BzkUH7oD.mjs` `createPinnedDispatcher`（provider 實際走的路徑）
- 或 `dist/undici-runtime-YYbrbIJY.mjs` 的 `createHttp1Agent` 封裝（一次改到全部）
風險：patch dist 會在 OpenClaw 升級時被覆蓋；且需重啟 gateway 生效。
替代方案（無需 patch）：設定 `models.providers.minimax.baseUrl` 指向其他 region/endpoint — 需 Linder 確認 MiniMax 是否有其他可用 baseUrl。

### 教訓（新增）
1. **「curl 能用、OpenClaw 不能用」不代表伺服器壞** —— 先比對 **client-side deadline**：curl 預設 connect timeout 無上限（或遠大於），
   undici 預設 10s。凡是「10.5s / 10.0s 整」出現的錯誤，都是本地 deadline，不是網路抖動。
2. **對齊 client 行為再比對**：curl 與 node 的差異要拆成「connect / TLS / TTFB / body」四段，
   `curl -w '%{time_connect} %{time_starttransfer}'` 是最快切分手段。
3. **供應商回 429/503 + text/html** = 對方服務降級，應先走「降載 + 重試 + 換 provider」而非改本地 timeout。

## 18:40 最終確認：connect/tls/ttfb 三段拆分（決定性）

### node: split connect vs TLS vs TTFB（6x，同時段）
```
#1 connect=9201ms  tls=9201ms  hdrAt=42470ms status=200
#2 CLOSED nohdr at=32431ms              <-- connect 花了 32.4s
#3 connect=52ms    tls=52ms    hdrAt=31418ms status=200
#4 connect=15636ms tls=15636ms hdrAt=49566ms status=200   <-- connect 花了 15.6s
#5 connect=4576ms  tls=4576ms  hdrAt=56267ms status=200
#6 connect=9347ms  tls=9347ms  hdrAt=28290ms status=200
```

### curl: split TLS handshake vs TTFB（10x）
```
#1 connect=14.31s  -> SSL_read: unexpected eof   (server 中途切)
#2 connect=16.54s  -> curl (28) timed out 120s, 0 bytes received
#3 connect= 2.27s  tls= 6.01s  ttfb= 6.01s tot=33.95s  200
#4 connect=15.98s  tls=26.47s  ttfb=26.47s tot=63.42s  200
#5 connect=20.49s  tls=21.15s  ttfb=21.15s tot=42.65s  200
#6 connect= 4.37s  tls= 6.69s  ttfb= 6.69s tot=40.50s  200
```

### ★ 三個決定性結論
1. **`connect == tls` 每一筆都成立**（9201==9201、52==52、15636==15636、4576==4576、9347==9347）
   → TLS 握手相對 TCP connect 幾乎 0ms。**延遲 100% 發生在 TCP connect 階段**，
   即 Akamai edge 接受 TCP 連線本身就慢。TLS 指紋假說徹底出局。
2. **node connect 超過 10s 的兩筆（32.4s、15.6s）就是 UND_ERR_CONNECT_TIMEOUT 的來源**
   → 與 undici `timeout == null ? 10e3 : timeout` 完全吻合。curl 沒有這個上限，
   所以 curl 在 connect=20.49s 時照樣成功。
3. **curl 的 connect 本身最高 20.49s**（#5），遠超 undici 的 10s →
   **任何 timeout=10s 的客戶端都會在 MiniMax 目前的負載下失敗**。
   這解釋了「curl 12/12 成功、node 大量失敗」的全部觀察。

### A 類修正的驗證預測
傳入 `connectTimeout: 30000` 後，node 的 connect=32431ms 那一筆仍會失敗（32.4s > 30s），
但 connect=15636ms 那一筆會成功。建議設 **45s**（涵蓋觀察到的 32.4s）以提高存活率。

### curl #1/#2 的失敗屬 B 類（供應商端）
- #1 `SSL_read: unexpected eof`：connect 14.3s 後 server 中途切斷 → B 類
- #2 `curl (28) 120s 0 bytes received`：server hold 住 120s 不吐資料 → B 類
→ curl 也會被 B 類打中，只是 curl 沒有 10s connect deadline 所以 A 類免疫。

### 補充（18:40）：connect/tls/ttfb 三段拆分證明
- **每一筆 `connect == tls`**（9201==9201、52==52、15636==15636、4576==4576、9347==9347）
  → 延遲 100% 在 TCP connect 階段，TLS 握手額外 ~0ms。TLS 指紋假說徹底出局。
- node connect 值：`9201ms, 32431ms, 52ms, 15636ms, 4576ms, 9347ms`
  → 其中 32.4s 與 15.6s 兩筆 **超過 undici 的 10s 上限** = UND_ERR_CONNECT_TIMEOUT 的來源。
- curl connect 最高 `20.49s`（同時段還成功）→ **任何 10s connect deadline 的客戶端在 MiniMax 現況下都會失敗**。
- **修正建議值：`connectTimeout: 45000`**（非 30s）—— 觀察到最慢 connect=32.4s，30s 仍會漏掉。

## 19:28 即時健康檢查（降級是否仍在進行）
```
--- MiniMax-M3 ---   (curl, anthropic-messages, max_tokens=16)
  #1 http=200 ttfb=3.50s  total=10.91s
  #2 http=200 ttfb=6.49s  total=14.71s
  #3 http=200 ttfb=11.16s total=12.30s
--- MiniMax-M2.7 ---
  #1 http=200 ttfb=2.54s  total= 6.41s
  #2 http=200 ttfb=1.64s  total= 7.74s
  #3 http=200 ttfb=8.05s  total=12.79s
--- openai gpt-5.4-mini ---
  http=429  insufficient_quota  "You have no credits remaining"
```
- MiniMax 6/6 成功，但 **TTFB 已回到 1.6–11.2s**（接近 10s deadline 邊緣）→ 降級「緩解中但未解除」。
- OpenAI 仍 429，**無跨供應商備援**。

## heartbeat-rowlet 超時分析（19:13 失敗）
- 錯誤：`cron: job execution timed out (last phase: model-call-started)`，lastDurationMs=1199181（20 分鐘）
- `retryCategory: "timeout"`，backoffMs=30000 → 自動重試中，無需手動介入
- 失敗通知 `lastFailureNotificationDeliveryStatus: not-delivered`；
  另有 run 回報 `Session event has no original external delivery route`（isolated session 沒有外部投遞路由）
- job: id=d82f78e3-b0d3-4213-9567-39289edaa2c1，sessionTarget=isolated，sessionKey=agent:rowlet:main
  - 每 30 分鐘（everyMs=1800000），activeHours 14:00→09:00 Asia/Taipei
  - timeoutSeconds=1200（20 分鐘）
  - model=minimax/MiniMax-M3，fallbacks=[MiniMax-M2.7, MiniMax-M2.7-highspeed, openai/gpt-5.4-mini]

### ★ 排程層獨立設計弱點（本次新發現）
fallback 鏈前三名 **全部是 MiniMax**（同一供應商、同一 baseUrl、同一 Akamai edge），
所以 MiniMax 全面降級時 fallback **完全無效** —— 三個都撞同一個 TCP connect 慢 / socket reset。
唯一不同供應商的 `openai/gpt-5.4-mini` 又卡在額度不足。
→ 建議：fallback 鏈需要跨供應商，或在 provider 層實作跨供應商 failover。
   這與 `connectTimeout` patch 是**獨立的兩件事**。

## 19:35 ★ 全面性證據：全機隊 16 個 cron job 遭同一模型呼叫逾時
`grep -ac 'model-call-started' logs/openclaw-2026-12-03.log` = **219**

依 jobName 統計：
```
  12  heartbeat-celesteela
   7  Picturecat Keep-Alive
   6  heartbeat-rowlet
   4  每日 LLM Wiki 巡讀與擴寫
   4  heartbeat-charizard
   3  群體智能架構研究
   3  Jormungand mrmime Codex A2A heartbeat
   2  Celesteela Keep-Alive
   2  Jormungand daily all-agent health
   2  heartbeat-roaringmoon
   1  heartbeat-gengar / heartbeat-picturecat / push-llm-wiki / 健康回報 / 晨間情報 pipeline
   1  每日 Agent × 軟體開發潮流研究 / 每日論文討論 / clean-code研究
   1  rowlet-ut-veteran-cpc-maintenance-noon
   1  46242a4c-915b-4f97-9163-5fd924f1f81e
```
→ **跨 5 個 agent（rowlet / roaringmoon / charizard / celesteela / picturecat / gengar / mrmime）**
  全部在 `model-call-started` 階段逾時。**這是共用供應商層級的故障，不是任何單一 agent 的問題。**
→ 每個 agent 各自重試 = 各自撞同一個 MiniMax edge → 互相競爭，**加重供應商負載**（正回饋迴圈）。

### 全機隊層級教訓（寫入 MEMORY.md）
1. **所有 agent 共用同一 MiniMax baseUrl → 共用同一故障域。**
   fallback 鏈必須**跨供應商**才有意義；同供應商多模型 fallback = 假 fallback。
2. **每 agent 獨立 30s backoff 重試會放大風暴**（N 個 agent × M 個 model × 重試 = 對單一 edge 的乘載）。
   降級期應考慮全域 jitter + 指數退避上限。
3. **`model-call-started` 是 OpenClaw 的 phase marker** —— cron timeout 發生在此階段
   代表排程器本身正常，純粹是模型回應沒有回來。排查 cron 失敗時先看這個 phase。
4. `openclaw cron show <name>` 會回 `cron job not found: heartbeat-rowlet`；
   **必須用 jobId**（如 `d82f78e3-b0d3-4213-9567-39289edaa2c1`）而非 name。
5. cron store 不在 `/home/amr/.openclaw/cron/jobs.json`（不存在）；用 `openclaw cron show <jobId>`。

## 2026-12-04 00:15 補充：15:38–15:58Z 失敗窗口逐條證據

### 供應商端（B 類）持續且更嚴重
```
07:32:58 [model-fetch] status=429 elapsedMs=202302 dispatcher=reused  sessionKey=agent:greninja:main
07:33:03 [model-fetch] status=429 elapsedMs=181457 dispatcher=new     sessionKey=agent:roaringmoon:main
07:33:20 [model-fetch] status=429 elapsedMs=126083 dispatcher=new     sessionKey=agent:rowlet:cron:02eb0989
07:37:04 [model-fetch] error elapsedMs=27998 UND_ERR_SOCKET          sessionKey=agent:gengar:cron:c29eca0f
07:39:04 [model-fetch] error elapsedMs=26093 UND_ERR_SOCKET          sessionKey=agent:charizard:main
07:41:56 [model-fetch] status=503 elapsedMs=140220 contentType=text/html  sessionKey=agent:mrmime:main
07:42:42 [model-fetch] status=502 elapsedMs=191725 contentType=text/html  sessionKey=agent:rowlet:main
07:46:54 [model-fetch] status=503 elapsedMs=190224 contentType=text/html  sessionKey=agent:celesteela:cron:46242a4c
07:47:32 [model-fetch] error elapsedMs=36346 UND_ERR_SOCKET          sessionKey=agent:celesteela:cron:46242a4c
```
- **429 elapsedMs 高達 202 秒** → 供應商在排隊 3 分鐘才回「額度滿」。
- **502 新出現**（先前只有 429/503）→ 供應商端 error page。
- 所有 `contentType=text/html` = Akamai 錯誤頁，不是 MiniMax API 的 JSON 錯誤。

### ★ 本地重啟導致的額外失敗（與供應商無關）
```
07:48:05 jobName='Picturecat Keep-Alive'      error='agent run aborted for restart | OPENCLAW_RESTART_ABORT'
07:48:05 jobName='heartbeat-celesteela'        error='agent run aborted for restart | OPENCLAW_RESTART_ABORT'
07:48:05 event=model_fallback_chain_stopped reason='caller_signal_aborted' lane='cron-nested'
```
→ **gateway 在 07:48Z 重啟**，把當時在跑的 cron 一併中止。
→ 這些**不應計入供應商故障統計**。排查時要區分 `OPENCLAW_RESTART_ABORT` 與真正的 provider error。

### Discord gateway 重連風暴（本地網路層）
- 15:00–16:00Z 共 4461 條日誌行，其中 **169 次 `gateway websocket closed`（code=1006）**
- `gateway READY wait timed out after 15000ms; reconnecting with backoff (attempt 1/2)`
- 多個 flow 同時重連 → 本地網路或 gateway 資源在抖，與 MiniMax 供應商無關但會加劇失誤歸因。

### 對照：00:00–00:09 現場健康（node 實測，OpenClaw 真實路徑）
```
node #1 status=200 hdrAt=2933ms   node #4 status=200 hdrAt=1677ms
node #2 status=200 hdrAt=2294ms   node #5 status=200 hdrAt=1688ms
node #3 status=200 hdrAt=1607ms   node #6 status=200 hdrAt=3100ms
curl #1 http=200 ttfb=6.89s conn=4.70s  total=10.41s
curl #2 http=200 ttfb=6.14s conn=1.48s  total=19.85s
curl #3 http=200 ttfb=4.41s conn=3.49s  total=15.76s
curl #4 http=200 ttfb=5.64s conn=5.53s  total= 7.97s
```
→ 故障高峰過後供應商恢復，**node 6/6 且 hdrAt 明顯改善到 1.6–3.1s**（遠低於 10s deadline）。
→ 再次證實 A 類（10s connect deadline）在**平時**無害，只在高峰時爆。

### 統計修正
- `model-call-started` timeout 總數 275（19:35 時為 219），其中
  **一部分實為 OPENCLAW_RESTART_ABORT 或本地 discord 重連，非供應商問題。**
- 小時分布（UTC）：00–03 高峰 24/20/14/6，之後 4–20 持續，**從未歸零**。

### 另發現（不屬本次事故，另案處理）
- 多個 skill frontmatter 載入失敗：`description is required` / `BAD_INDENT`（card-lookup、meta-analyzer、
  network-security-defense、prompt-injection-defense 等 17+ 個）
- 多個 plugin 缺編譯輸出：`installed plugin package requires compiled runtime output for TypeScript entry index.ts`
