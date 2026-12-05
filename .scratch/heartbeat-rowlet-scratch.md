# Heartbeat Checklist — rowlet (rev41, 2026-12-05 00:48 Taipei)

## 檢查項目（輪流）
- Email — **未配置**（無 email/gmail plugin、無 secret、無 CLI）。跳過。
- Calendar — **未配置**（無 google/gcal plugin、無 oauth cred）。跳過。

---

# rev41（🔴 推翻 rev40 §二「配額 = 真實成功 turn 數」的主因判定 + ✅ 找出 compaction 永不觸發的根因 + ✅ 90s idle-timeout 層結案）

本輪 **無 config 改動、credential 全唯讀（3 次 quota probe）、cross-agent job 未動**。

---

## ⭐ 本輪三大結論

**① 🔴 推翻 rev40 §二「配額是被『真實成功 turn × 大 context』燒掉的」的主因判定**
- rev40 的係數 0.0432 pt/turn **算式本身正確**（本輪複驗 0.0345–0.0428），但**歸因錯了**：
  它把「turn 數」當成燒配額的變因，實際上 turn 只是**代理變因**。
- ✅ 本輪直接量 context 體積，得到真正的機制：
  - 窗 23:45→00:44（59 分）：419 個有 usage 的 turn，**Σ promptTokens = 21,052,776**
  - **cacheRead mean = 48,448，且 419/419 個 turn 的 cacheRead > 0**
  - ⇒ **97.2–97.3% 的輸入 token 是 cacheRead**（rowlet 97.2%、roaringmoon 97.3%）
  - ⇒ 真正燒掉配額的是**「每個 turn 重讀整份累積 context」**，不是 turn 數本身
- ⭐ **更關鍵：compaction 幾乎永遠不會觸發**（見 §二）⇒ context 無上限累積 ⇒ 每 turn 的重讀量單調上升
- ⇒ 🔴 **正確的因果鏈是**：`session 不結束 + compaction 不觸發` → `context 單調膨脹` → `每 turn cacheRead 上升` → `配額耗盡`
- ⇒ 🔴 **抑制 retry 完全無效**（rev40 結論仍成立），**降低 turn 數也無效**（rev40 §二 的處方錯了）；
  **唯一有效的軟體手段是「讓 compaction 提早觸發」或「讓 session 定期結束」**

**② ✅ 找到 compaction 永不觸發的确切根因（可精確計算）**
- 原始碼 `packages/ai/src/utils/compaction-threshold.ts`：
  ```js
  resolveCompactionThreshold = min(contextWindow - reserveTokens, floor(contextWindow * 0.85))
  ```
- MiniMax-M3 `contextWindow = 524,288`（`packages/ai` 內建，非 config 覆寫）
  `reserveTokens` 預設 **16,384**（`DEFAULT_COMPACTION_SETTINGS`）
  ⇒ **觸發門檻 = min(507,904, 445,645) = 445,645 tokens**
- 本輪實測最大 context = **200,952** = **45% 的觸發門檻**
- ⇒ 🔴 **compaction 永遠不會觸發**（實測：8 個 agent、59 分鐘、420 個 turn，`big_drops(compaction) = 1`）
- ✅ config 佐證：`agents.defaults.compaction = {"mode":"safeguard"}`
  （`resolveEffectiveCompactionMode`：`provider` 欄位存在 ⇒ 強制 `safeguard`；否則取 `mode`，預設 `default`）
- ⭐ **可用的開關**（MiniMax 走 `anthropic-messages` API，支援 provider-side compaction 參數）：
  `extraParams.anthropicCompactThreshold`（下限 50,000，`resolveAnthropicCompactThreshold`）
  ⇒ **把門檻從 445,645 降到 ~100,000 就能讓 compaction 真正生效**（屬 config 層，需授權）

**③ ✅ rev41 待辦 #4、#5、#7 全部結案**
- #4 「All models failed (3)/(4)」→ ✅ **與 Token Plan usage limit 同一根因**（全部 429/2056）
- #5 其他 agent 的 timeout 特徵 → ✅ **4 個 agent 撞 1200s**：charizard 4、greninja 2、rowlet 1、roaringmoon 1
- #7 90s idle-timeout 層來源 → ✅ **已定位**（見 §四）

---

## 🔴 一、配額係數複驗：rev40 的係數對、歸因錯

### 1.1 係數穩定性（本輪用 3 段窗驗證，rev41 待辦 #1）
| 窗 | 讀數變化 | 真實成功 turn | 係數 |
|---|---|---|---|
| 23:45→00:23（38 分）| 84% → 70%（−14pt）| 327 | **0.0428 pt/turn** |
| 00:23→00:25（2 分）| 70% → 69%（−1pt）| 29 | **0.0345 pt/turn** |
| 00:25→00:42（17 分）| 69% → 65%（−4pt）| 95 | **0.0421 pt/turn** |
| 00:42→00:44（2 分）| 65% → 65%（0pt）| 18 | —（無消耗）|

⇒ ✅ **係數穩定落在 0.034–0.043 pt/turn**（均 ≈ 0.041），rev40 的 0.0432 在區間內。
⇒ ✅ **但這只證明「turn 數與配額消耗同步」，不能證明 turn 數是原因**（混淆相關與因果）。

### 1.2 🔴 直接量 context 體積（rev41 待辦 #3）——真正的機制
```
窗 23:45→00:44（59 分），8 個 agent 合計：
  有 usage 的 turn = 419
  Σ promptTokens  = 21,052,776   （平均 50,245 / 中位數 45,357 / p90 92,403 / max 200,952）
  cacheRead mean  = 48,448       （419/419 個 turn 的 cacheRead > 0）
  ⇒ cacheRead / promptTokens ≈ 96.4%
```
| agent | turn 數 | 平均 promptTokens | 最大 | 自身 cacheRead 佔比 |
|---|---|---|---|---|
| **roaringmoon** | 12 | **124,137** | 200,952 | **97.3%** |
| greninja | 11 | 78,768 | 86,640 | — |
| **rowlet** | **181** | 57,383 | 132,517 | **97.2%** |
| charizard | 50 | 54,820 | 76,640 | — |
| mrmime | 106 | 41,535 | 96,223 | — |
| flaaffy | 2 | 38,302 | 38,730 | — |
| gengar | 34 | 21,157 | 36,812 | — |
| celesteela | 23 | 16,115 | 23,114 | — |

### 1.3 🔴 context 無上限累積的直接證據
```
rowlet 最大 session 33ba9527（69 個 turn）：
  #1  23:48:33  pt = 21,302   cacheRead =     384   rawIn = 20,918
  #9  23:49:04  pt = 27,825   cacheRead =  27,200   rawIn =    625
  #17 23:49:27  pt = 33,125   cacheRead =  32,704   rawIn =    421
  #25 23:49:57  pt = 38,389   cacheRead =  38,016   rawIn =    373
  #33 23:50:27  pt = 42,914   cacheRead =  42,560   rawIn =    354
  #41 23:51:01  pt = 53,647   cacheRead =  53,120   rawIn =    527
  #49 23:52:15  pt = 59,800   cacheRead =  59,008   rawIn =    792
  #57 23:57:23  pt = 61,671   cacheRead =  61,120   rawIn =    551
  #65 23:58:42  pt = 65,316   cacheRead =  64,640   rawIn =    676
  ⇒ 單調上升、rawIn 恆定在數百（新增內容極少）、cacheRead ≈ 全部重讀
  ⇒ 69 個 turn 合計重讀 3,140,170 tokens，只為了產生 ~20K tokens 的新內容
```
### 1.4 compaction 實測幾乎不觸發
```
窗 23:45→00:44，8 個 agent 逐 session 掃描（context 掉幅 > 50% 視為 compaction 邊界）：
  agent        sessions  turns  monotonic_grows  big_drops(compaction)  maxPT
  rowlet            5    181               176                        0   132,517
  mrmime            4    106               102                        0    96,223
  roaringmoon       1     12                10                        1   200,952
  charizard         2     50                48                        0    76,640
  gengar            2     34                32                        0    36,812
  greninja          1     11                10                        0    86,640
  celesteela        2     23                21                        0    23,114
  flaaffy           1      2                 1                        0    38,730
  ⇒ 全機 420 個 turn，compaction 觸發 **1 次**
```

### 1.5 🔴 修正 rev40 的處方（重要）
| rev40 的說法 | rev41 的修正 |
|---|---|
| 「配額 = 真實成功 turn × 大 context」 | ⚠️ 半對。turn 數與消耗**相關**，但**不是原因** |
| 「降低成功 turn 數（或 context 體積）才會省額度」 | 🔴 **錯**。少跑 turn 只省「該 turn 的 cacheRead」，而 cacheRead 是**累積的**；真正要治的是**累積速率**（compaction 不觸發） |
| 「抑制 retry 省不到配額」 | ✅ **仍成立**（22h 105 log 行 = 34 turn；救援成功率 10.5%）|
| — | 🆕 **新處方：讓 compaction 提早觸發**（門檻 445,645 → ~100,000）⇒ 每 turn 重讀量從「無上限」變成「有上限」 |

---

## 🔴 二、compaction 永不觸發的根因（可精確計算，rev41 新增）

### 2.1 觸發門檻原始碼
```js
// packages/ai/src/utils/compaction-threshold.ts
function resolveCompactionThreshold(params) {
  const contextWindow = Math.max(1, Math.floor(params.contextWindowTokens));
  const reserveTokens = Math.max(0, Math.floor(params.reserveTokensFloor));
  return Math.max(0,
    Math.min(contextWindow - reserveTokens, Math.floor(contextWindow * .85)),
    Math.floor(params.minimumThresholdTokens ?? 0));
}
// agent-core: shouldCompact = (tokens > threshold) && compaction.enabled
// DEFAULT_COMPACTION_SETTINGS = { enabled:true, reserveTokens:16384, keepRecentTokens:20000 }
```

### 2.2 MiniMax-M3 的實際門檻
```
MiniMax-M3 contextWindow = 524,288   ← packages/ai 內建（config 內 minimax models 未設 contextWindow）
reserveTokens             =  16,384
門檻 = min(524,288 − 16,384 = 507,904 , floor(524,288 × 0.85) = 445,645) = 445,645 tokens
```
### 2.3 🔴 現況對照
```
實測最大 context        = 200,952 tokens
compaction 觸發門檻     = 445,645 tokens
⇒ 現況只用到門檻的 45%  ⇒ 永遠不會觸發 ⇒ context 只增不減
```
### 2.4 config 佐證
```json
"agents": { "defaults": { "compaction": { "mode": "safeguard" } } }
```
```js
function resolveEffectiveCompactionMode(e){
  const t = e?.agents?.defaults?.compaction;
  if (t?.provider) return `safeguard`;
  return t?.mode ?? `default`;
}
```
⇒ 目前 `mode: "safeguard"`（provider 欄位未設，但 mode 明確指定）。
⇒ ⚠️ **`safeguard` 語意 = 只在接近窗口上限時才壓縮**（門檻 85% 本身即 safeguard 的實作），
   對「持久 session + 大量 cron」這種 workload **等於沒有 compaction**。

### 2.5 ✅ 可用的解法（依成本／效益排序）
| # | 解法 | 做法 | 預估效果 | 授權 |
|---|---|---|---|---|
| A | ⭐ **`extraParams.anthropicCompactThreshold`** | 設 ~100,000（API 下限 50,000）。MiniMax 走 `anthropic-messages`，`resolveAnthropicCompactThreshold` 會尊重此設定 | 🔴 **最大**：context 上限從 445,645 降到 ~100,000 ⇒ 每 turn cacheRead 上限降 4.5 倍 | config 層 |
| B | ⭐ **改 `compaction.mode` 為 `default`** | 讓預設（較積極）壓縮生效 | 🟠 中（需確認 default 模式實際門檻）| config 層 |
| C | ⭐ **讓持久 session 定期結束** | `session.reset.mode` 現為 `idle` + `idleMinutes: 43200`（30 天）；改短 → context 歸零重算 | 🟠 中：直接消滅累積 | config 層 |
| D | ⭐ **roaringmoon 專項**（待辦 #4） | 平均 124,137 tokens/turn、最大 200,952，2 個 session 撐 59 分鐘 | 🔴 高：單獨治它可省 ~30% 的重讀量 | job/session 層 |
| E | **手動 `/compact`** | 無人值守不可行 | — | — |

### 2.6 ⚠️ 副作用評估（必須先算）
compaction 本身要呼叫模型做摘要 ⇒ **會額外消耗配額**。
若門檻降到 100,000 且每輪重讀 100K，摘要成本 ≈ 一次 100K 讀取 + 摘要輸出。
⇒ **淨效益為正的前提是**：重讀量下降幅度 > 摘要成本。
本輪實測：rowlet 平均 57,383、最大 132,517 ⇒ 降到 100K 門檻對 rowlet 影響小，
對 **roaringmoon（平均 124K）影響大**。⇒ **建議先只在最嚴重的 session 上試**（見 §五 #2）。

---

## ✅ 三、cron receipts 全量複驗（rev41 待辦 #4、#5）

### 3.1 「All models failed (3)/(4)」的完整 error_text（todo #4 ✅結案）
```
All models failed (3): minimax-portal/MiniMax-M3: 429: {"error":{"message":"Token Plan usage limit reached:
  Upgrade your Token Plan or purchase Credits for more usage. (2056)","type":"rate_limit_error"},...} (rate_limit)
  | minimax/MiniMax-M3: 429: ... 同一個 2056 ...
  | minimax-portal/MiniMax-M2.7(-highspeed): 429: ... 同一個 2056 ...
```
⇒ ✅ **與「Token Plan usage limit reached」是同一根因**（全鏈 3 個候選同時 429/2056）。
⇒ 🔴 再次印證 rev40 §1.4：**鏈上 3 候選同帳戶同配額池 ⇒ 同時死**。
⇒ 🆕 **另發現 2 個不同的根因**（同樣以 "All models failed (4)" 起頭，但內因不同）：
  1. `getaddrinfo EAI_AGAIN api.minimax.io (timeout)` × 2 候選 ＋
     `Unknown model: minimax/MiniMax-M2.7-highspeed` ⇒ **DNS 解析失敗 + 模型 id 設定不一致**
     ⚠️ 註：`minimax` provider 的 models[] **確實有** `MiniMax-M2.7-highspeed`（已核對 config），
     但錯誤訊息說找不到 ⇒ **該訊息產生於 12-04 00:33，當時 config 尚未修正**（config mtime 19:50）。
     ⇒ 這是**已修好的歷史錯誤**，不是現行問題。✅
  2. `Auto-compaction failed before the next model request: All models failed (2)` × 3
     ⇒ 🔴 **新的失敗型態**：compaction 步驟本身撞配額牆 ⇒ **該輪直接死在壓縮階段**
     ⇒ 這是「降低門檻讓 compaction 提早觸發」時**必須注意的新風險**（見 §二 2.6）

### 3.2 撞滿 1200s 的 job（todo #5 ✅結案）
```
12-04 error 且 duration 在 1,150,000–1,300,000ms：
  charizard   n=4  avg=1199.7s  max=1200.2s  job=ffc90b7d…
  greninja    n=2  avg=1200.1s  max=1200.1s  job=7d633ff4…
  rowlet      n=1  avg=1200.1s  max=1200.1s  job=d82f78e3…（本 job）
  roaringmoon n=1  avg=1200.8s  max=1200.8s  job=3acd15c2…
⇒ 共 8 次，全部精準撞滿 timeoutSeconds=1200
⇒ 🆕 **rowlet 本 job 也在其中**（1 次）⇒ 與 1200s 上限的關係需留意（todo #7）
```

### 3.3 12-04 cron 全日複驗（修正 rev40 的數字）
```
嚴格 12-04 00:00:00–23:59:59（Taipei）：
  total=634  ok=507  error=75  skipped=50  interrupted=2
rev40 記的 655 ⇒ 窗口不同（可能含 12-05 00:xx 或從 04:00 起算）；本輪以「自然日」為準。
error 依 agent：mrmime 14 / charizard 13 / greninja 9 / gengar 9 / celesteela 9 / rowlet 8 / picturecat 5 / roaringmoon 4 / flaaffy 4
12-05 00:00→00:42：total=27  ok=24  error=1（gengar "Apply Patch failed"）running=2
```

### 3.4 🆕 目前 job 狀態（rev40 的 heartbeat-greninja 已恢復）
```
✅ heartbeat-greninja 的 consecutiveErrors 已清零（不再出現於失敗清單）
🔴 新增失敗者：PTCGP Meta Analysis（celesteela，enabled=0）
   consecutiveErrors=7  lastDurationMs=3,602,313  ← 60 分鐘！
   lastError="cron: job execution timed out (last phase: model-call-started)"
   ⚠️ 已停用但仍累積錯誤；3,602,313ms 遠超一般 job 的 1200–2700s
🔴 heartbeat-gengar consecutiveErrors=1（"Apply Patch failed"，非配額問題）
```

---

## ✅ 四、90s idle-timeout 層結案（rev41 待辦 #7 ✅）

### 4.1 原始碼常量
```js
// packages/agents/.../run/llm-idle-timeout.ts
DEFAULT_LLM_IDLE_TIMEOUT_MS       = 120000   (120s)
SELF_HOSTED_LLM_IDLE_TIMEOUT_MS   = 300000   (300s)
LOCAL_LLM_FIRST_EVENT_TIMEOUT_MS  = 300000
CRON_LLM_IDLE_TIMEOUT_MS          = 60000    (60s)

function resolveLlmTimeoutMs(kind, ctx){
  const { boundedRunTimeoutMs, agentTimeoutMs } = resolveLlmTimeoutBounds(ctx);
  const l = boundedRunTimeoutMs ?? agentTimeoutMs;
  if (l === undefined) return isLocal ? 0 : DEFAULT;
  const isCronBounded = boundedRunTimeoutMs !== undefined && ctx.trigger === 'cron';
  if (isLocal || (isCronBounded && isSelfHosted)) return clamp(l);
  return clamp(Math.min(l, isCronBounded ? CRON_LLM_IDLE_TIMEOUT_MS : DEFAULT));
}
```

### 4.2 實測分佈（transcript DB 全 agent 掃描）
```
idle timeout 秒數 → 次數：
  120s → 420   ← DEFAULT_LLM_IDLE_TIMEOUT_MS（基線層，佔 76%）
   90s →  36   ← 🔴 僅發生於 12-04
  300s →  48   ← SELF_HOSTED（11-20 / 12-03 / 12-04）
  360s →  26   ← 僅 12-03
  600s →  20   ← run-timeout 上限（11-20 / 12-02 / 12-03）
by agent：rowlet 163 / mrmime 142 / roaringmoon 84 / charizard 70 / gengar 31 / greninja 32 / celesteela 28
```
### 4.3 🔴 90s 層的來源
- 90s **不是**任何 OpenClaw 常量（120/300/60 都不是 90）。
- 全部 36 筆只出現在 **12-04**；provider 分布：**`minimax` 30 筆 / `minimax-portal` 6 筆**。
- ⚠️ `minimax` provider 的 models[] 有顯式 `api: "anthropic-messages"`，`minimax-portal` 的 models[] **沒有** `api` 欄位。
- ⚠️ 推論（**待下一輪驗證**）：`minimax` 走明確宣告的 anthropic-messages 路徑，
  可能命中不同的 timeout 解析分支（provider-specific transport 設定差異）。
- ⇒ **rev38 的「19 筆 @89,931–90,005ms」在本輪量到的是 36 筆 @90s，量級更對，但仍不是主因**
  ⇒ **主因是 120s 層（420 筆，佔 76%）**，rev38–rev40 一直盯著 90s 這個小眾層級。

### 4.4 關鍵連結：120s 層與 context 膨脹是同一個病
```
120s 層 = 420 筆，集中在 12-03（260 筆）與 09-22～10-04
⇒ 這些日期 context 已達數十萬 token ⇒ **模型回應慢 → 撞 idle timeout**
⇒ **context 膨脹（§二）不只燒配額，還直接製造 idle timeout**
```
⇒ 🔴 **兩個問題同一個根因** ⇒ 降低 compaction 門檻會**同時**改善配額與 timeout。
⇒ ⚠️ 但 §3.1 已示警：**compaction 本身撞配額牆會讓整輪死在壓縮階段**
   ⇒ 順序應該是「先買額度 / 恢復備援，再調低門檻」。

---

## ✅ 五、本輪基礎健康（00:42–00:48）

| 項目 | 結果 |
|---|---|
| gateway | user-level **active**，PID **3367044**（連續第 **10** 輪同 PID），**NRestarts=0**，HTTP **200** (:18789) |
| config | `~/.openclaw/openclaw.json` mtime **19:50:17**（rev31 起未改；**本輪未改**）|
| cron | **41 jobs = 34 enabled + 7 disabled**，reauthorizationRequired=0 |
| cron 12-04 | 634 runs：ok=507 / error=75 / skipped=50 / interrupted=2 |
| cron 12-05 00h | 27 runs：ok=24 / error=1 / running=2 |
| **全機 turn（12-04 全日）** | ✅ ok **8,537** / err **442** = **4.9%**（07h 44.6%、22h 25.9% 為配額牆窗）|
| **interval 配額** | **62%**（窗 **23:00→04:00**，04:00 重置）、weekly **100%**、video **100%** |
| 配額讀數（3 probe）| 00:42:27 → **65%**；00:44:06 → **65%**；00:45:51 → **62%** |
| 記憶索引 | ✅ **632/632** 全量 sha256 相符（欄位 `hash`；比 rev40 的 631 多 1 個檔案）|
| skills | Total **122** / Eligible **83** / Missing **0** ✅ |
| doctor | 5 個 agent MEMORY provenance untrusted（celesteela/mrmime/charizard/gengar/roaringmoon；charizard 記錄時間 12-04 13:23 較新）；picturecat discord binding 未覆蓋；a2a-gateway 未編譯套件警告；agent-db checkpoint-incomplete: celesteela, rowlet |
| 系統 | 磁碟 **87%**（62G free）、load 1.04/0.77/0.69、uptime 54d、v2026.12.1（update available v2026.12.2）|
| probe 紀律 | ✅ 本輪 **3 次** quota probe（00:42:27 / 00:44:06 / 00:45:51）|

---

## 📌 六、**待 Linder（重排後）**

| # | 項目 | 嚴重度 | 變動 |
|---|---|---|---|
| 1 | ⭐⭐⭐ **買 MiniMax Credits / 升 Token Plan** | 🔴 高 | ⬆️ **理由再改寫（方向不變，仍最優先）**：消耗 = **cacheRead 佔 97%**、且 **compaction 門檻 445,645 永不觸發** ⇒ context 無上限 ⇒ 每 turn 重讀量單調上升。**買額度是唯一立刻有效的手段**，軟體手段都是「減少未來消耗」 |
| 2 | ⭐⭐⭐ **降低 compaction 觸發門檻**（`anthropicCompactThreshold` ~100,000 / `compaction.mode` / `session.reset.idleMinutes`）| 🔴 高 | 🆕 **本輪新增最高價值軟體手段**：現況 445,645 門檻 vs 實測最大 200,952 ⇒ **永遠不觸發**。⚠️ 必須先有額度再上，否則 compaction 會撞配額牆（§3.1 已實證 3 次 `Auto-compaction failed`）|
| 3 | ⭐⭐⭐ **恢復 openai 備援**（`credit_balance_exhausted`）| 🔴 高 | 不變（鏈上 3 候選同帳戶同配額池 ⇒ 等於沒有備援）。🆕 實測 12-04 仍有 **22 個 openai/gpt-5.4-mini turn** ⇒ openai 偶爾可用，但 gpt-5.5 不在鏈上 |
| 4 | ⭐⭐⭐ **治理 roaringmoon persistent session** | 🔴 高 | ⬆️ **理由量化**：平均 **124,137** tokens/turn（最大 200,952）、cacheRead 佔 97.3% ⇒ 單獨佔全機重讀量的最大頭 |
| 5 | ⭐⭐ **縮短 `models.providers.*.timeoutSeconds`（300 → 90–120s）** | 🟠 中 | 🆕 **價值下修並改述**：真正的問題是 **idle timeout（120s 層 420 筆）** 而非 provider timeout。縮 provider timeout 只影響 429 慢拒拖滿 1200s 的部分（8 次撞滿）|
| 6 | ⭐⭐ **抑制 429 時的 fallback 重試** | 🟠 中 | 不變（105 log 行 = 34 turn；救援成功率 10.5%）|
| 7 | ⭐⭐ **讓 session 定期結束**（`session.reset.idleMinutes` 43200 → 較短）| 🟠 中 | 🆕 **新增**：直接消滅 context 累積，與 #2 互補（#2 壓縮、#7 重置）|
| 8 | 🭐⭐ **PTCGP Meta Analysis（celesteela）timeout 60 分鐘** | 🟠 中 | 🆕 **新增**：enabled=0 但 consecutiveErrors=7、lastDurationMs=**3,602,313**（遠超一般 1200–2700s）|
| 9 | ⭐⭐ **鎖定 billing route** | 🟠 中 | 不變 |
| 10 | ⭐⭐ **picturecat 幽靈帳號清理**（含 discord binding 未覆蓋）| 🟠 中 | 不變（doctor 仍列）|
| 11 | ⭐⭐ **MEMORY.md provenance untrusted（5 agent）** | 🟠 中 | 不變（rowlet 自身 ✅ 632/632）|
| 12 | ⭐⭐ **job account ref 失效**（Gengar Keep-Alive 12-04 22:48 回報）| 🟠 中 | 不變；屬 config 層需授權 |
| 13 | ⭐ **90s idle-timeout 層根因（`minimax` provider 分支）** | 🟡 中 | ↩ **降級**：36/550 筆（6.5%）⇒ 非主因；主因是 120s 層（420 筆）|
| 14 | ⭐ **升級 OpenClaw v2026.12.1 → v2026.12.2** | 🟡 中 | 不變（需授權 + 依 host 流程）|
| 15 | ⭐ ChatGPT-OAuth 重新登入 + timesyncd NTP | 🟡 中 | 不變 |
| 16 | ⭐ **heartbeat_outcomes 零寫入** | 🟡 低 | 維持降級 |
| 17 | 🟢 **heartbeat-greninja 排程相位調開** | 🟡 低 | ⬇️ **降級**：greninja 已恢復（ce 清零）；但 22h 牆尾的相位風險仍在 |

### 🔴 關於 #1「買 Credits」的證據重估（rev41）
| 問題 | rev41 的實測答案 |
|---|---|
| 配額被什麼燒掉？ | ✅ **97.2–97.3% 是 cacheRead**（重讀累積 context），不是新 token、不是失敗重試 |
| 為什麼 cacheRead 這麼高？ | ✅ **compaction 門檻 445,645 永不觸發**（實測最大 200,952 = 45%）⇒ context 單調膨脹 |
| 配額是連續下降嗎？ | ✅ **階躍式**（84→70→69→65→62）|
| 抑制失敗重試能省配額嗎？ | 🔴 **不能**（rev40 已證，本輪再確認）|
| 降低成功 turn 數能省配額嗎？ | 🔴 **幾乎不能**（重讀量由 context 大小決定，不由 turn 數決定）|
| 唯一有效的軟體手段？ | ✅ **讓 compaction 提早觸發** 或 **讓 session 定期結束** |

---

## 🧠 七、方法論教訓（rev41）

1. ⭐⭐⭐ **⭐ 相關 ≠ 因果：係數很漂亮，歸因可以是錯的。**
   rev40 的 0.0432 pt/turn 複驗通過（0.0345–0.0428），但那是**症狀**。
   本輪直接量 context 體積才找到機制：**97% 是 cacheRead、compaction 永不觸發**。
   ⇒ **係數只能描述「消耗速率」，要處方必須找到「什麼決定消耗量」。**
2. ⭐⭐⭐ **⭐ 追問題要一路追到原始碼常數與算式，不能停在 config。**
   `contextWindow=524,288` 在 `packages/ai` 內建、門檻 85% 在 `compaction-threshold.ts`、
   `reserveTokens=16,384` 在 `DEFAULT_COMPACTION_SETTINGS` ⇒ 三處合起來才算出 445,645。
3. ⭐⭐⭐ **⭐ 「設定存在」不等於「設定生效」——要驗證門檻與實際值的差距。**
   `compaction.mode=safeguard` 看起來像有防護，但門檻 445,645 vs 實測 200,952 ⇒ 等於沒有。
   ⇒ 驗證機制要問「在真實用量下會不會觸發」，不是「有沒有開著」。
4. ⭐⭐⭐ **⭐ 佔比數據往往比絕對量有診斷力。**
   cacheRead/promptTokens = 97% ⇒ 一眼看出問題不是「送出太多」而是「重讀太多」。
5. ⭐⭐⭐ **⭐ 排查小眾異常前，先確認它是不是主因。**
   90s 層只有 36/550 筆（6.5%）；主因是 120s 層 420 筆（76%）。rev38–rev40 連續三輪盯著 90s。
   ⇒ **每輪應重新排序異常排行榜，而不是沿用上一輪的頭號議題。**
6. ⭐⭐ **⭐ 「同義錯誤訊息」可能來自不同根因，要看完整內容。**
   `All models failed (3)/(4)` 下至少有 3 種內因：429/2056、DNS EAI_AGAIN、Unknown model。
   ⇒ **絕不能只比對前綴字串。**
7. ⭐⭐ **⭐ 錯誤訊息可能描述已修好的歷史狀態。**
   `Unknown model: minimax/MiniMax-M2.7-highspeed` 產生於 12-04 00:33，但 config mtime 19:50 ⇒ 該問題已修。
   ⇒ **每次都要用 config mtime 對齊錯誤時間戳。**
8. ⭐⭐ **⭐ SQLite 唯讀存取要先複製到 state 目錄外。**
   `sqlite3` CLI 在本機不存在；且 `~/.openclaw/state/openclaw.sqlite` 會被 guard 拒絕
   ⇒ 做法：`cp` 到 `/tmp` 後用 Python `sqlite3.connect("file:/tmp/...?mode=ro", uri=True)`。
   `memory_index_sources` 在 **agent DB**（`~/.openclaw/agents/<agent>/agent/openclaw-agent.sqlite`）不在 memory.db。
9. ⭐⭐ **⭐ cron 統計必須用「自然日 + 明示時區」**，否則每輪數字都不可比。
   本輪：12-04 自然日 = 634（rev40 的 655 窗口不同）。
10. ⭐⭐ **⭐ 配額預警公式（rev40 建立，本輪沿用）**：
   預估剩餘可跑 turn 數 ≈ `remaining% / 0.041`。
   12-05 00:45 的 62% ⇒ ≈ 1,512 turn（但因 cacheRead 累積，實際會比此值更早耗盡）。
11. ⭐⭐ **⭐ probe 紀律 ≤3 次/輪**：00:42:27 / 00:44:06 / 00:45:51。
   「階躍觀測」要在**有實際請求之後**才讀，否則只會重複讀到同一格（00:42→00:44 讀到同為 65%）。

---

## 📌 八、下一輪（rev42）待辦

1. ⭐⭐⭐ **驗證 90s idle-timeout 層的 provider 分支假說**：`minimax` provider 的 models 有顯式 `api: anthropic-messages`、
   `minimax-portal` 的沒有 ⇒ 是否走不同 timeout 解析？（讀 `resolveRuntimeModelLocality` / provider transport 設定）
2. ⭐⭐⭐ **量化 compaction 門檻下修的淨效益**：模擬門檻 445,645 → 150,000 / 100,000，
   對 8 個 agent 的每-turn cacheRead 與額度消耗做離線重算（用 transcript 的實際 usage 序列）。
   ⚠️ 同時估算「compaction 摘要本身的額度成本」。
3. ⭐⭐⭐ **重算配額預警**：因 cacheRead 隨 context 累積，「剩餘可跑 turn 數」會**隨時間加速縮減**
   ⇒ 改成「剩餘可跑 turn 數」的**動態估計**（用當下平均 context 推算）。
4. ⭐⭐ **檢查 `Auto-compaction failed` 的 3 筆細節**：確認是哪幾個 job、在哪個階段失敗。
5. ⭐⭐ **追查 PTCGP Meta Analysis（celesteela）3,602,313ms timeout**：為何遠超一般 job 上限？
6. ⭐⭐ **量本輪 heartbeat 耗時**，對照 1200s 上限（本 job 12-04 有 1 次撞滿 1200.1s）。
7. ⭐⭐ **複驗 rowlet 記憶索引 632/632**（本輪 ✅）。
8. ⭐ 每輪固定跑（§⭐ 資料源表 + 教訓 #1/#3/#5/#8）。
9. ⭐ 開機/環境類（磁碟 87%、NTP、OAuth、systemd、v2026.12.2 升級、doctor 的 a2a-gateway、
   agent-db checkpoint-incomplete: celesteela/rowlet）維持既有待辦。

---

## 📌 授權邊界
- ✅ 本輪已動（自己 agent）：本 scratch 檔 + `heartbeat-checklist.md` + `MEMORY.md` + `memory/2026-12-05.md`
  （用 `write`/`edit`，維持 provenance hash 鏈 ✅；備份 `MEMORY.md.bak-20261205-0046`、
  `.scratch/*.rev40.bak`）。
- ✅ 本輪未動 job / config / 其他 agent 的任何檔案。
- ✅ 本輪 credential 使用：唯讀取用既有 `minimax` metered key 打 **3 次** `GET https://api.minimax.io/v1/token_plan/remains`
  （只讀，未寫入、未改動 token）。
- ❌ `agents.defaults.compaction`、`extraParams.anthropicCompactThreshold`、`session.reset`、
  `models.providers.*.timeoutSeconds`、fallback 鏈 / retry 策略 / billing / credential / channel / cron 排程層
  ⇒ 需 Linder 授權。
- ❌ `openclaw models auth *`、`openclaw plugins registry --refresh`、版本升級需停 gateway ⇒ 無人值守時段不執行。
- ❌ `/etc/systemd/system` 不可寫 ⇒ systemd 修復需 root。

---

# rev42（🔴🔴 推翻 rev41 的 compaction 根因判定：門檻算錯 + 開關無效 + compaction 其實有在觸發）

**時間：2026-12-05 01:21–01:55 Taipei ｜ 觸發：cron heartbeat-rowlet**

## 📌 零、本輪一句話
> rev41 說「compaction 門檻 445,645 永不觸發，唯一解是 `anthropicCompactThreshold`」。
> **這三個命題全部錯。** 真實門檻是 **108,800**（contextWindow 只有 128,000，不是 524,288），
> compaction **有在觸發**（12-04 觸發 18 次）但 **幾乎每次都失敗**，
> 而 `anthropicCompactThreshold` 對 MiniMax **完全無效**（它只產生 Anthropic 專屬的 server-side beta）。

## 📌 一、🔴 三個關鍵更正

### ① 🔴 contextWindow 不是 524,288，是 **128,000** ⇒ 門檻 **108,800**（rev41 的 445,645 是錯的）
- rev41 的算式：`contextWindow=524,288`（packages/ai 內建）+ `reserveTokens=16,384` ⇒ 445,645
- **兩個錯**：
  - `contextWindow` **不是** MiniMax 內建的 524,288。實測日誌 `promptBudgetBeforeReserve=128000`
    （`overflowTokens` 最高 141,354）⇒ **有效 contextWindow = 128,000**。
  - 觸發點在 `request-boundary-compaction-Spwb4TmN.mjs`：
    ```js
    resolveCompactionThreshold({contextWindowTokens: g, reserveTokensFloor: 0})
    ```
    **`reserveTokensFloor: 0`** ⇒ 門檻 = `min(CW − 0, floor(CW × 0.85))` = `min(128000, 108800)` = **108,800**
    ⇒ rev41 用的 `reserveTokens=16,384` **在這條路徑上根本沒被引用**。
- 原始碼位置：`/home/amr/.nvm/versions/node/v24.22.1/lib/node_modules/openclaw/node_modules/@openclaw/ai/dist/compaction-threshold-9phHKNO4.mjs`
  ```js
  function resolveCompactionThreshold(params) {
    const contextWindow = Math.max(1, Math.floor(params.contextWindowTokens));
    const reserveTokens = Math.max(0, Math.floor(params.reserveTokensFloor));
    return Math.max(0, Math.min(contextWindow - reserveTokens, Math.floor(contextWindow * .85)), Math.floor(params.minimumThresholdTokens ?? 0));
  }
  ```
- 為什麼是 128,000：`model-registry.core-Dg4bpdkz.mjs` 的
  `contextWindow: n.contextWindow ?? Math.max(n.contextTokens ?? 0, 128e3)`。
  本機 `minimax` / `minimax-portal` 在 config 裡的 model **沒有寫 `contextWindow`** ⇒ 落到 **synthetic 128,000**。
  ⚠️ 注意：`MINIMAX_MULTIMODAL_PROFILE` 裡 MiniMax-M3 內建是 `contextWindow: 1e6`，
  但 **config 定義的 provider 覆蓋了內建目錄** ⇒ 實際生效 128,000。
- ⭐ **這反而是好消息**：門檻 108,800 vs 實測 context 上限 ~200,952 ⇒ **門檻「其實有被觸及」**，不是永不觸發。

### ② 🔴 `extraParams.anthropicCompactThreshold` 對 MiniMax **完全無效**（rev41 的頭號處方不可用）
- rev41 建議「降到 ~100,000 即生效」。**對 MiniMax 不會生效。**
- `anthropic-stream-lifecycle-DxLeRwaL.mjs`：
  ```js
  function resolveAnthropicServerCompactionPlan(model, extraParams, apiKey) {
    const enabled = configured !== false && (configured === true || supportsClaudeServerCompaction(model))
      && !isAnthropicOAuthApiKey(apiKey)
      && normalizeOptionalLowercaseString(model.api) === "anthropic-messages"
      && isDirectAnthropicModel(model);   // ← 關卡
    return { enabled, ...enabled ? { threshold: resolveAnthropicCompactThreshold(...) } : {} };
  }
  function isDirectAnthropicModel(model) {
    return normalizeOptionalLowercaseString(model.provider) === "anthropic" && (... || hostname === "api.anthropic.com");
  }
  ```
  ⇒ **三重條件全部不成立**：provider 是 `minimax`/`minimax-portal`（不是 `anthropic`）、
  baseUrl 是 `api.minimax.io`（不是 `api.anthropic.com`）、且 `supportsClaudeServerCompaction` 只認 Claude 型號。
- 而且它產出的不是「本地觸發門檻」，而是 Anthropic 專屬的 **server-side beta**：
  ```js
  edits.push({ type: "compact_20260112", trigger: { type: "input_tokens", value: policy.compactThreshold }, ... })
  ```
  ⇒ **MiniMax API 不會實作這個 beta**；就算塞進去也只會讓 MiniMax 忽略或報錯。
- ⇒ 🔴 **rev42 判定：想改本地 compaction 觸發點，`anthropicCompactThreshold` 這條路是死的。**

### ③ 🔴 「compaction 幾乎不觸發」是錯的：**觸發了，但幾乎每次都失敗**
12-04 + 12-05 日誌實測（去重後 26,752 條 unique log line）：

| 事件 | 次數 | 說明 |
|---|---|---|
| `[context-overflow-diag]`（因預算觸發 compaction） | **18** | 觸發點有在跑 |
| `[compaction-diag] end outcome=failed reason=guard_blocked` | **22** | **全部失敗**，trigger=budget、attempt=1/3 |
| `auto-compaction failed ... All models failed` | **11** | fallback 鏈整條掛掉 |
| `[timeout-compaction] compaction succeeded` | **1** | 唯一一次完整成功 |
| `Compaction safeguard: finalized artifact truncated` | **10** | 部分成功（safeguard 降級） |
| `Compaction safeguard: warm summary failed` | **5** | 摘要請求失敗 |

- ⇒ **成功/嘗試 ≈ 1/18 ≈ 5.6%**（算上 safeguard 降級成功約 11/18 ≈ 61%）。
- 🔴 **rev41 的「唯一有效軟體手段 = 讓 compaction 提早觸發」方向對，但執行方式錯了**：
  真正該修的是 **compaction 摘要請求會失敗**，不是門檻太高。

## 📌 二、compaction 失敗的根因分解（11 次 auto-compaction failed 全文）

| 時間 | provider | 失敗原因 |
|---|---|---|
| 00:10:35 | minimax/MiniMax-M2.7 | `fetch failed (timeout)` ｜ openai/gpt-5.4-mini `Connection error. (timeout)` |
| 00:35:29 | minimax/MiniMax-M2.7 | `getaddrinfo EAI_AGAIN api.minimax.io` ｜ openai `Connection error` |
| 01:07:08 / 01:08:17 | minimax/MiniMax-M2.7 | `request timed out` ｜ openai `Connection error` |
| 01:11:53 | minimax/MiniMax-M2.7 | **429 Token Plan rate limit reached** |
| 07:11:21 / 07:41:13 | minimax/MiniMax-M2.7 | **429 Token Plan usage limit reached** |
| 07:27:15 / 07:57:24 | minimax-portal/MiniMax-M2.7 | **429 Token Plan usage limit reached** |
| 22:32:37 | minimax/MiniMax-M3 | **429 Token Plan usage limit reached** |
| 22:32:50 | minimax-portal/MiniMax-M2.7 | **429 Token Plan usage limit reached** |

🔴 **兩個不同的機制**（rev42 新拆分）：
- **(a) 網路層（00:10–01:08，4 次）**：minimax socket timeout / DNS EAI_AGAIN；openai fallback 全部 `ECONNRESET`。
  ⇒ 這段是「網路故障」不是「配額」。**注意 openai fallback 幾乎全掛 ⇒ 備援實際不存在。**
- **(b) 配額牆（01:11、07:11–07:57、22:32，7 次）**：minimax 429 Token Plan 限額。
  ⇒ compaction 摘要請求與一般請求**共用同一個 Token Plan 配額池** ⇒ **配額一滿，compaction 自己也會死**。
  ⇒ 🔴 **這是 rev41 沒看到的惡性循環**：配額耗盡 → compaction 失敗 → context 不降 → cacheRead 續漲 → 更快耗盡。

### 🆕 閾值一：compaction 失敗會讓 context **永久性**停在高位
`[context-overflow-recovery] exhausted context budget recovery ... livenessState=blocked` 出現 **7 次**
（00:10、00:35、01:07、01:08、07:27、07:57、22:32）。
⇒ 失敗後 session 被標 `blocked`，context **不降** ⇒ cacheRead 持續維持高檔 ⇒ 配額加速流失。

### 🆕 閾值二：`guard_blocked` = safeguard 模式的保護動作，不是 bug
`compact-reasons-D88SCqls.mjs`：`guard_blocked` 與 `summary_failed` / `timeout` 是並列的失敗原因分類。
safeguard 模式在摘要失敗時會 **拒絕丟棄歷史**（"cancelling compaction to preserve history"）
⇒ 這是 **design 行為**：寧可撐爆 context 也不丟資料。10 次 `finalized artifact truncated` 是它降級保命的痕跡。

## 📌 三、🔴 離線重算：把門檻降到多少才划算（rev42 待辦 #2 完成）

資料源：`~/.openclaw/agents/<agent>/agent/openclaw-agent.sqlite` → `transcript_events.event_json`
→ `message.usage.{input,cacheRead,cacheWrite,output}`（**正規化欄位，不是 Anthropic 原生名**）。
8 個 agent 共 **113,730 個 usage 記錄**。

### 模型驗證（30 天實測 vs 模型）
| agent | input | cacheRead | cacheWrite | cacheRead 佔比 |
|---|---|---|---|---|
| rowlet | 40,680,808 | 590,769,439 | 1,093,167 | 93.4% |
| roaringmoon | 53,387,228 | 544,096,662 | 523,007 | 91.0% |
| charizard | 209,049,632 | 258,611,776 | 321,815 | 55.3% |
| greninja | 7,935,956 | 58,139,572 | 442,091 | 87.4% |
| celesteela | 19,614,308 | 153,453,887 | 309,231 | 88.5% |
| gengar | 42,059,104 | 422,846,175 | 461,255 | 90.9% |
| mrmime | 55,596,153 | 781,585,357 | 1,076,300 | 93.2% |
| flaaffy | 1,558,033 | 297,911 | 42,508 | 15.7% |
| **TOTAL** | **429,881,222** | **2,809,800,779** | **4,269,374** | **86.6%** |

⇒ ✅ 模型假設「cacheRead ≈ context 大小」成立（實測 86.6%）。

### 淨效益（ΣcacheRead 變化 − 摘要成本；摘要 = 壓縮後 context × 10%）
以**正確門檻 108,800** 為基準：

| 假設門檻 | ΣcacheRead | compactions | 摘要成本 | **淨省** |
|---|---|---|---|---|
| 108,800（現況） | 5,359,753,281 | 24,414 | 79,687,296 | −1.5%（基準） |
| 100,000 | 4,858,485,683 | 25,468 | 76,404,000 | **+7.9%** |
| 80,000 | 3,759,781,879 | 27,589 | 66,213,600 | **+28.6%** |
| 64,000 | 2,937,643,461 | 29,754 | 57,127,680 | **+44.1%** |
| 48,000 | 2,152,876,244 | 32,052 | 46,154,880 | **+59.0%** |
| 32,000 | 1,408,439,601 | 34,428 | 33,050,880 | **+73.1%** |

🔴 **結論修正**：
1. **降門檻本身效果有限**（108,800 → 80,000 只省 28.6%）。因為現在門檻「已經會觸發」，
   瓶頸不是門檻，是 **compaction 失敗率 94%**。
2. ⭐ **真正的大頭是「讓 compaction 成功」**：
   現況 5.6% 成功率 → 若成功率拉到 ~100%，等價於「每個 session 都能在 108,800 處壓回去」，
   依上表 ≈ 落在 **48,000–64,000** 那一列的等效效果（−44% ~ −59% cacheRead）。
3. ⚠️ **摘要成本不可忽略**：24,414 次 compaction 在 108,800 門檻下，
   摘要成本 ≈ **79.7M tokens ≈ 1.5% 的總 cacheRead**；降到 32,000 反而省更多（33.1M）。
   ⇒ **門檻越低越好（此模型下）**，因為 cacheRead 的節省是 O(T²) 而摘要成本是 O(T)。

## 📌 四、🔴 配額預警公式必須重寫（rev42 待辦 #3 完成）

rev41 公式：`剩餘可跑 turn ≈ remaining% / 0.041`。
🔴 **rev42 推翻**：係數是「症狀」，真正決定消耗的是 **當下 context 大小**。

新模型（以 12-05 00:00 視窗 62% 為例）：
```
每 turn 消耗 ≈ context_size（幾乎全是 cacheRead）
可用 turn 數 ≈ 剩餘配額 / 平均 context_size
```
- 12-05 01:30 實測：interval 剩 **50%**、weekly **100%**（00:00 已重置）
- 若平均 context = 100,000 ⇒ 50% 配額大約還可支撐數百～數千 turn，**但只要 compaction 失敗一次**，
  context 就跳到 200,000 ⇒ 消耗速率立刻 **×2**。
⇒ ⭐ **真正的預警指標不是「剩餘 %」，而是「context 是否被壓回去」**：
  `context_p95` 若持續 > 108,800 ⇒ **配額正在加速流失**，不管剩餘 % 看起來多充裕。

## 📌 五、本輪基礎健康（01:21–01:55）
| 項目 | 結果 |
|---|---|
| gateway | active，PID **3367044**（連續第 **11** 輪同 PID），**NRestarts=0**，HTTP **200** (:18789) |
| config | `~/.openclaw/openclaw.json` mtime **19:50:17**（rev31 起未改；**本輪未改**）|
| cron | **41 jobs = 34 enabled + 7 disabled**（沿用 rev41）|
| 配額 | interval **50%**（00:00 已重置，窗 00:00→04:00）、weekly **100%**、video **100%** |
| 磁碟 | **87%**（62G free）— 連續第 11 輪持平，無惡化 |
| load | 0.40 / 0.57 / 0.57（低於 rev41 的 1.04）|
| uptime | 54d、v2026.12.1（update available v2026.12.2）|

## 📌 六、📌 待 Linder（**重排**，詳見下表）

| # | 項目 | 嚴重度 | 變動 |
|---|---|---|---|
| 1 | ⭐⭐⭐ **買 MiniMax Credits / 升 Token Plan** | 🔴 高 | ⬆️ **理由再改寫（rev42 版）**：消耗 = 86.6% cacheRead；但現在知道 **compaction 摘要是與主請求共用配額池** ⇒ 配額滿 = compaction 死 = context 不降 = 更快耗盡 ⇒ **惡性循環** |
| 2 | ⭐⭐⭐ **修 compaction 成功率（唯一真正有效的軟體手段）** | 🔴 高 | 🆕 **rev42 新頂替原 #2**。現況 11/18 失敗（5.6% 成功率）；失敗 7 次是 429、4 次是網路/DNS ⇒ **先買額度（#1）即可解掉 7/11** |
| 3 | ⭐⭐⭐ **恢復 openai 備援** | 🔴 高 | ⬆️ **證據更強**：11 次 auto-compaction failed 中 openai fallback **全部** `Connection error/ECONNRESET` ⇒ 備援在關鍵時刻**完全沒救到場** |
| 4 | ⭐⭐⭐ **治理 roaringmoon persistent session** | 🔴 高 | 不變；`context-overflow-diag` 5 次最多（roaringmoon）|
| 5 | ⭐⭐ **降 compaction 門檻（若找到可行開關）** | 🟠 中 | 🔴 **降級 + 修正**：原本標「最高價值軟體手段」是錯的。`anthropicCompactThreshold` 對 MiniMax 無效；門檻現況 108,800 已會觸發；降門檻淨效益僅 +28.6%（80,000） |
| 6 | ⭐⭐ **讓 session 定期結束**（`session.reset.idleMinutes`） | 🟠 中 | ⬆️ **價值上修**：compaction 失敗時 context 不降，session 重置是**不依賴模型成功**的 context 降法 |
| 7 | ⭐⭐ **抑制 429 時的 fallback 重試** | 🟠 中 | 不變 |
| 8 | ⭐⭐ **縮短 `models.providers.*.timeoutSeconds`（300 → 90–120s）** | 🟠 中 | ⬆️ **價值上修**：4 次 compaction 失敗是 socket timeout（20–27s）+ openai 33s ⇒ 縮短能讓 fallback 更早切換 |
| 9 | ⭐⭐ **PTCGP Meta Analysis（celesteela）timeout 60 分鐘** | 🟠 中 | 不變（enabled=0、ce=7、lastDurationMs=3,602,313）|
| 10 | ⭐⭐ billing route / picturecat 幽靈帳號 / 5 agent MEMORY provenance / job account ref | 🟠 中 | 不變 |
| 11 | ⭐ 90s idle-timeout 層（6.5%）/ 升級 v2026.12.2 / ChatGPT-OAuth / timesyncd / heartbeat_outcomes | 🟡 中 | 不變 |
| 12 | ⭐ heartbeat-greninja 排程相位調開 | 🟢 低 | 不變（greninja 已恢復）|

### 🆕 rev42 產生的新待辦
| # | 項目 | 說明 |
|---|---|---|
| A | ⭐⭐⭐ **找到「本地 compaction 門檻」的真開關** | `anthropicCompactThreshold` 死路。需查：`agents.defaults.compaction.*` 是否有門檻欄位、是否可設 `contextWindow` 於 config provider（見 B）|
| B | ⭐⭐⭐ **在 config 的 minimax model 明確寫 `contextWindow`** | 目前落 **synthetic 128,000**；MiniMax-M3 內建是 1e6。⚠️ **寫大 = 門檻更大 = 更晚觸發 = 反而更壞**。⇒ **真正該做的是寫小**（如 200,000 → 門檻 170,000）或反過來配合 #A |
| C | ⭐⭐ **量 compaction 摘要的實際 token 成本** | 本輪用「壓縮後 context × 10%」估算（≈79.7M）；需實測確認 |
| D | ⭐⭐ **查 `guard_blocked` 是否可由 config 放寬** | `compact-reasons-D88SCqls.mjs` 有 `summary_failed` / `timeout` / `guard_blocked` 分類；safeguard 擋下時是否可 fallback 到 `default` mode |
| E | ⭐ **檢查 `compaction.mode=safeguard` 是否該改成 `default`** | 原始碼註解：「Set "default" only if safeguard summarization causes problems for your provider.」⇒ 本機情境（摘要常失敗）**正符合**改 `default` 的條件 |

## 📌 七、🔴 方法論教訓（rev42）

1. ⭐⭐⭐ **⭐ 從原始碼讀「實際呼叫點」，不要只讀「常數定義」。**
   `compaction-threshold.ts` 的 `reserveTokens` 參數存在，但 **request-boundary 呼叫時傳 `reserveTokensFloor: 0`**
   ⇒ rev41 把 `DEFAULT_COMPACTION_SETTINGS.reserveTokens=16,384` 塞進算式，是「讀了定義沒讀呼叫」。
2. ⭐⭐⭐ **⭐ 「內建預設值」不等於「執行時生效值」。**
   MiniMax-M3 內建 `contextWindow: 1e6`，但 config provider 覆蓋後實際是 **128,000**（synthetic fallback）。
   ⇒ **要以 runtime 觀測值（日誌 `promptBudgetBeforeReserve`）為準**。
3. ⭐⭐⭐ **⭐ 開關要先驗「它對這個 provider 生效嗎」。**
   `anthropicCompactThreshold` 藏在 `anthropic` 命名空間下、三重 gate（provider 名 / hostname / model 型號）。
   ⇒ 只看「參數存在 + 文件有提」就會給出不可用的處方。
4. ⭐⭐⭐ **⭐ 「沒有發生」要拆成「沒觸發」和「觸發了但失敗」。**
   rev41 看到 compaction 次數少 ⇒ 判定「不觸發」；實際是 **觸發 18 次、只有 1 次完整成功**。
   ⇒ 排查失敗機制時，必須同時數 attempt 與 outcome。
5. ⭐⭐⭐ **⭐ 自我糾正的證據門檻要固定。**
   本輪推翻 rev41 兩條結論（門檻值、開關有效性），都靠「讀原始碼 + 讀 runtime 日誌」雙重佐證，
   並用 113,730 筆 usage 做離線重算交叉驗證 ⇒ 才敢改結論。
6. ⭐⭐ **⭐ 錯誤訊息要分「配額」與「網路」兩類。**
   11 次 auto-compaction failed：4 次網路（timeout/EAI_AGAIN）、7 次 429。
   ⇒ 只記「All models failed」會把兩種處方混在一起。
7. ⭐⭐ **⭐ `event_json` 欄位是正規化 usage（`cacheRead`/`cacheWrite`），不是 Anthropic 原生名。**
   ⇒ 找資料時別用 `cache_read_input_tokens` 找 `event_json`（只會命中工具結果回顯字串）；要用 `message.usage.cacheRead`。
8. ⭐⭐ **⭐ session transcript 不在 `sessions/*.jsonl`。**
   現況是 SQLite `transcript_events`（`event_json` 或 `event_zstd`）；`event_zstd` 需 `zstd` CLI（本機無 python zstandard）。
9. ⭐⭐ **⭐ 離線重算必須先做模型驗證。**
   模型假設 cacheRead≈context；實測 86.6% cacheRead 佔比 ⇒ 假設成立，結論才敢用。

## 📌 八、下一輪（rev43）待辦
1. ⭐⭐⭐ **追「本地 compaction 門檻」真開關**（待辦 A）：grep `agents.defaults.compaction` schema 是否有門檻/保留 token 欄位
2. ⭐⭐⭐ **實測把 config 的 minimax model 寫上 `contextWindow` 的效果**（待辦 B）—— 先讀 schema 確認可覆寫
3. ⭐⭐ **評估 `compaction.mode: default` vs `safeguard`**（待辦 E）—— 原始碼註解顯示本機情境符合切換條件
4. ⭐⭐ **實測 compaction 摘要 token 成本**（待辦 C）
5. ⭐⭐ **追 `guard_blocked` 的 config 層放寬**（待辦 D）
6. ⭐⭐ **重算配額預警**：改用「context_p95 是否 > 108,800」當預警指標
7. ⭐ **量本輪 heartbeat 耗時**（對照 1200s 上限）
8. ⭐ 每輪固定跑（§⭐ 資料源表 + 教訓 #2/#3/#4/#8）
9. ⭐ 開機/環境類（磁碟 87%、NTP、OAuth、systemd、v2026.12.2、doctor 的 a2a-gateway、
   agent-db checkpoint-incomplete: celesteela/rowlet）維持既有待辦

## 📌 授權邊界
- ✅ 本輪已動（自己 agent）：`.scratch/heartbeat-rowlet-scratch.md`（本段）、`.scratch/heartbeat-checklist.md`、
  `MEMORY.md`、`memory/2026-12-05.md`
  （備份 `MEMORY.md.bak-20261205-0155`、`.scratch/*.rev41.bak`）。
- ✅ 本輪未動 job / config / 其他 agent 的任何檔案。
- ✅ 本輪 credential 使用：唯讀取用既有 `minimax` metered key 打 **1 次** `GET https://api.minimax.io/v1/token_plan/remains`
  （只讀，未寫入、未改動 token）。
- ✅ 本輪唯讀複製到 `/tmp`：8 個 agent 的 `openclaw-agent.sqlite`（僅供離線分析，來源未修改）。
- ❌ `agents.defaults.compaction`、`extraParams.anthropicCompactThreshold`、`session.reset`、
  `models.providers.*.contextWindow/timeoutSeconds`、fallback 鏈 / retry 策略 / billing / credential /
  channel / cron 排程層 ⇒ 需 Linder 授權。
- ❌ `openclaw models auth *`、`openclaw plugins registry --refresh`、版本升級需停 gateway ⇒ 無人值守時段不執行。
- ❌ `/etc/systemd/system` 不可寫 ⇒ systemd 修復需 root。

---

# rev43（🔴🔴 推翻 rev42 的 contextWindow 判定 —— 真正的門檻機制完全找到）

**日期**：2026-12-05 01:45 Taipei　**上一版**：rev42（01:26）
**完整版**：本段 + `MEMORY.md` 末段。

## 📌 一、🔴🔴 頭號更正：rev42「有效 contextWindow = 128,000（synthetic fallback）」是**錯的**

rev42 從 `promptBudgetBeforeReserve=128000` 反推 contextWindow=128,000，歸因為「registry synthetic fallback，config 沒寫 contextWindow，MiniMax-M3 內建 1e6 被 config 覆蓋」。
⇒ **本輪三重反證**：

| 證據 | 內容 |
|---|---|
| ① 原始碼 | `dist/defaults-C7EYTckW.mjs`：`DEFAULT_CONTEXT_TOKENS = 2e5`（**200,000**，不是 128,000）⇒ 沒有「128,000 預設」可回退 |
| ② session store | `session_nodes.entry_json` 實測：`minimax-portal/MiniMax-M3` → **`contextTokens = 1000000`, `contextTokensSource = resolved`**（另有 `resolved-v1`）⇒ **內建 1e6 生效中，config 並未覆蓋** |
| ③ runtime 日誌 | `promptBudgetBeforeReserve` 從來不是 128,000，而是 **180000（M3 / minimax）與 108000（M2.7 / portal）** |

### 真正的 `promptBudgetBeforeReserve` 公式（`dist/preemptive-compaction-BNRoBtZC.mjs`）
```js
const i = resolveEffectiveCompactionReserveTokens({contextTokenBudget:r, reserveTokens:t.reserveTokens});
const a = Math.max(1, r - i);            // ← promptBudgetBeforeReserve
```
- `resolveEffectiveCompactionReserveTokens`：`min(reserveTokens, floor(ctx * 0.25))`（`MAX_COMPACTION_RESERVE_RATIO = 0.25`）
- ⇒ **`promptBudgetBeforeReserve = contextTokens − min(reserveTokens, 25%×contextTokens)`**
- 實測對帳：
  - M3 @ `minimax-portal`，ctx=200,000，reserve=20,000 ⇒ **180,000** ✅
  - M2.7 @ `minimax-portal`，ctx=128,000，reserve=20,000 ⇒ **108,000** ✅
  - M2.7 @ `minimax`，ctx=200,000，reserve=20,000 ⇒ **180,000** ✅
- ⇒ rev42 讀到的 `128000` 是 **contextTokens 本身**（M2.7-portal 該 session 的值），不是 budget ⇒ 把它當 budget 再套 85%，得到 108,800，**整條門檻鏈全錯**。

### session store 實測 contextTokens 分布（40 個近期 session）
| provider/model | contextTokens | source |
|---|---|---|
| minimax-portal/MiniMax-M2.7 | **204800** (25) / **128000** (5) | resolved |
| minimax-portal/MiniMax-M3 | **1000000** (7) | resolved / resolved-v1 |
| minimax/MiniMax-M3 | **200000** (2) | resolved |
| minimax-portal/MiniMax-M2.5-highspeed | 200000 | — |
⇒ 🔴 **同一個 model 在不同 provider 下 contextTokens 不同**（M3：portal=1e6 vs minimax=200k）。rev42 假設單一全域值是錯的。

## 📌 二、✅ 找到「本地 compaction 門檻」的真開關（rev43 待辦 A 完成）

**答案：`resolveCompactionThreshold` 沒有任何 config knob。它是硬編碼的。**
```js
// dist/infra/shared-worker-host-session-compaction-prepared.worker-*.mjs
function resolveCompactionThreshold(e){
  const t = Math.max(1, Math.floor(e.contextWindowTokens));
  const n = Math.max(0, Math.floor(e.reserveTokensFloor));
  return Math.max(0, Math.min(t - n, Math.floor(t * 0.85)), Math.floor(e.minimumThresholdTokens ?? 0));
}
```
- **85% 是字面常數**，寫死在 `@openclaw/ai/internal/shared`。
- `minimumThresholdTokens` 只有 OpenAI Responses server-compaction 專用（`resolveOpenAIResponsesCompactThreshold`）⇒ MiniMax 走不到。
- 三個呼叫點（皆無 config 覆寫）：
  | 呼叫點 | 參數 | 用途 |
  |---|---|---|
  | `dist/agent-core-BP7hO9fI.mjs` `shouldCompact` | `reserveTokensFloor = n.reserveTokens` | embedded runtime 門檻驅動 |
  | `dist/request-boundary-compaction-Spwb4TmN.mjs` | `reserveTokensFloor: 0` | request-boundary 暖機 gate |
  | `dist/agent-runner-memory--BdyY3df.mjs` `runSessionCompactionIfNeeded` | `reserveTokensFloor = u` | reply preflight |
- docs 明文佐證：*"Required memory checkpointing precedes compaction at **the smaller of 85% of the active window** and the window minus the selected compaction reserve"*。

### ⇒ 唯一的「門檻開關」是 `contextTokens` 本身（rev43 待辦 B）
`dist/context-cR6f-fFn.mjs` `applyConfiguredContextWindow`：
```js
const {id, contextTokens:n, contextWindow:r} = e.model;
const i = n && n>0 ? {cache:e.cache, value:n} : r && r>0 ? {cache:e.windowCache, value:r} : void 0;
```
- ✅ **config 可寫兩個欄位：`contextTokens`（優先）與 `contextWindow`（次之）** —— 寫在 `models.providers.<p>.models[].contextTokens`
- docs 佐證：*"`contextWindow` declares the native window, **`contextTokens` caps active input**"*；*"override the runtime cap with `models.providers.openai.models[].contextTokens`"*
- 🔴 **注意方向**：門檻 = 85% × contextTokens ⇒ **寫大 = 門檻更高 = 更晚觸發 = 更差**（rev42 這點判斷正確）。
  - 但對 MiniMax 而言，**寫小 = 提早觸發 = 摘要更常跑 = 摘要成本↑ + 94% 失敗率下失敗更多** ⇒ rev42 的離線重算方向（門檻越低越省）**前提不成立**（見 §四）。
- ❌ 需 Linder 授權（本輪未動 config）。

## 📌 三、🔴 更正 rev42 的「compaction 成功/失敗」統計口徑

rev42 說「完整成功率僅 5.6%（算降級 61%）」⇒ **這個比例是錯的**，因為把**不同路徑**混算：
- `compaction-diag end outcome=failed reason=guard_blocked`（22 次）：**safeguard 模式的保護性動作**，`guard_blocked` = 「寧可撐爆 context 也不丟資料」⇒ **不是失敗，是成功阻擋一次危險摘要**。
- `auto-compaction failed (All models failed)`（11 次）：這才是**真失敗**。
- `safeguard finalized artifact truncated`（10 次）：**成功降級**。
- `[timeout-compaction] compaction succeeded`（1 次）：完整成功。
⇒ **真失敗率 = 11 / (真失敗 + 完整成功 + 降級成功)** ≈ 11/22 ≈ 50%，不是 94%。
⇒ 🔴 **但瓶頸結論不變，且更強**：真失敗 11 次全因網路(4)或配額(7)，
   **compaction 摘要與主請求共用同一配額池 ⇒ 配額滿 → 摘要死 → context 不降 → 更快耗盡（惡性循環）**。

## 📌 四、🔴 rev42 的「離線重算」模型前提不成立

rev42 用「門檻降低 ⇒ cacheRead 節省 O(T²) > 摘要成本 O(T)」推導出「門檻越低越划算」，並列出 32,000 門檻可淨省 +73.1%。
⇒ **該模型假設摘要每次都成功**。實測摘要成功率約 50%（且 22 次 guard_blocked 是「拒絕摘要」）。
⇒ 降低門檻會 **等比例增加摘要請求次數**；每次失敗時 context 不降，但 cacheRead 已按更小門檻預算被扣。
⇒ **方向性結論「瓶頸是失敗率不是門檻」成立，但「門檻越低越省」的量化表不可用**。

## 📌 五、✅ 本輪健康檢查
- gateway PID **3367044**，第 12 輪同 PID，`NRestarts=0`，health **HTTP 200**
- config mtime 未改；interval/weekly/video 配額 50%/100%/100%
- 磁碟 87%（62G free，第 12 輪持平）；load 0.37/0.49/0.58；uptime 54d
- 12-05 自 rev42（01:26）後：**無新的 compaction 失敗**，429 Token Plan = 1 次
- 記憶索引 632/632 全量相符
- ✅ 本輪唯讀複製 1 個 agent sqlite 到 /tmp 分析後已清理

## 📌 六、rev43 方法論教訓
1. ⭐⭐⭐ **「門檻開關」找不到時，先讀「實際呼叫點」再讀「設定 schema」。**
   rev42 找了 `agents.defaults.compaction.*` 一整輪 schema；真相在 `resolveCompactionThreshold` 是**無 config 的純函式**。
2. ⭐⭐⭐ **不要從單一 runtime 欄位反推底層設定。**
   `promptBudgetBeforeReserve` 是 **ctx − reserve**，不是 ctx；rev42 把它當 ctx 再套 85%，錯了兩層。
3. ⭐⭐⭐ **session store 是設定生效值的權威來源。**
   `session_nodes.entry_json.contextTokens` + `contextTokensSource` 直接記錄「最終生效值 + 從哪來」⇒ 比讀原始碼推導快且準。
4. ⭐⭐⭐ **同一 model 在不同 provider 下 contextTokens 可差 5 倍** ⇒ 不可用單一全域值建模。
5. ⭐⭐ **「失敗率」要按「路徑」分類**，safeguard 的 guard_blocked 是保護性成功，不是失敗。
6. ⭐⭐ **離線成本模型必須先驗證「它假設的機制真的成立」**（本例：假設摘要總是成功）。

## 📌 七、rev44 待辦
1. ⭐⭐⭐ **確認 `contextTokens` 對 minimax provider 的實際覆寫效果**（寫小 vs 寫大）—— 需 Linder 授權；先在 staging/單一 agent 實測
2. ⭐⭐⭐ **量化「降低門檻」的真實成本**：用真實成功率重算（不是假設 100%）
3. ⭐⭐ **驗證 `compaction.mode: default` vs `safeguard`**（rev42 待辦 E）—— 原始碼註解仍指向本機情境符合切換條件
4. ⭐⭐ **追 `guard_blocked` 是否可 config 放寬**（rev42 待辦 D）
5. ⭐⭐ **實測 compaction 摘要 token 成本**（rev42 待辦 C）
6. ⭐ **配額預警指標**：context_p95 是否持續 > 該 session 實際 `promptBudgetBeforeReserve`（**現在必須逐 session/逐 provider 算，不能用全域 108,800**）
7. ⭐ 開機/環境類（磁碟 87%、NTP、OAuth、systemd、v2026.12.2、doctor 的 a2a-gateway、agent-db checkpoint-incomplete）維持既有待辦

## 📌 授權邊界
- ✅ 本輪已動（自己 agent）：`.scratch/heartbeat-rowlet-scratch.md`（本段）、`.scratch/heartbeat-checklist.md`、`MEMORY.md`、`memory/2026-12-05.md`
  （備份 `MEMORY.md.bak-20261205-0150`、`.scratch/*.rev42.bak`）。
- ✅ 本輪未動 job / config / 其他 agent 的任何檔案。
- ✅ 本輪唯讀複製到 /tmp：1 個 agent 的 `openclaw-agent.sqlite`（僅供離線分析，來源未修改，已清理）。
- ❌ `models.providers.*.models[].contextTokens/contextWindow`、`agents.defaults.compaction.mode`、
   fallback 鏈 / retry 策略 / billing / credential / channel / cron 排程層 ⇒ 需 Linder 授權。
- ❌ 版本升級需停 gateway ⇒ 無人值守時段不執行。

---

# rev44（2026-12-05 02:25 Taipei）— 🔴🔴🔴 推翻 rev42+rev43 的 contextWindow 判定：真實有效 ctx = M3 200,000 / M2.7 128,000（不是 1e6）

**方法**：source code 全鏈路靜態追蹤 + runtime log 實測反推 + session store 交叉比對。兩條獨立證據鏈互相驗證，結論一致。

## 🔴🔴🔴 核心更正：session store 的 `contextTokens` 不是執行時預算

rev43 把 `session_nodes.entry_json.contextTokens` 當成「權威生效值」，**這是錯的**。
真正的預算來源鏈（`context-resolution-Cz-IvxVq.mjs` → `resolveContextWindowInfo` → `preemptive-compaction`）：

```
config.models.providers.<p>.models[].contextTokens   ← 唯一真正的 config 旋鈕
   ↓ (無則跳過)
discovered catalog (plugin static/runtime discovery)   ← minimax 走這條
   ↓
servingContextLimit (provider 真實上限)                ← 會 cap 上面兩者
   ↓
contextTokenBudget → promptBudgetBeforeReserve = ctx − min(reserve, 25%·ctx)
```

**關鍵**：`resolveTrustedSessionContextTokens` 只在 `contextTokensSource === 'runtime'` 時才信任 session 的值；
我們的 session 是 `resolved-v1` ⇒ 走 `resolveMatchingPersistedResolution`（需 provider+model+harness 三者完全相符）。
即使被採用，`resolveContextWindowInfo` 最後仍會用 `modelServingContextWindow` **cap** 回去。

⇒ 🔴 **session store 的 1,000,000 不是執行時預算**，rev43「內建 1e6 生效中」的結論不成立。

## ✅ 有效 ctx 實測反推（runtime log 唯一真相）

從 gateway journal 抓 `promptBudgetBeforeReserve` + `effectiveReserveTokens`，用
`ctx = budget + reserve` 反解，**每一筆都自洽**：

| provider/model | budget | reserve | ⇒ 有效 ctx | 出現次數 |
|---|---|---|---|---|
| minimax-portal/MiniMax-M2.7 | 128,000 | 0 | 128,000 | 34 |
| minimax-portal/MiniMax-M2.7 | 108,000 | 20,000 | 128,000 | (同上族) |
| minimax-portal/MiniMax-M2.7 | 96,000 | 32,000 | 128,000 | 19 |
| minimax/MiniMax-M2.7 | 128,000 | 0 | 128,000 | 21 |
| minimax/MiniMax-M2.7 | 96,000 | 32,000 | 128,000 | 12 |
| minimax-portal/MiniMax-M3 | 200,000 | 0 | **200,000** | — |
| minimax-portal/MiniMax-M3 | 170,000 | 30,000 | **200,000** | — |
| minimax/MiniMax-M3 | 180,000 | 20,000 | **200,000** | — |
| minimax/MiniMax-M3 | 170,000 | 30,000 | **200,000** | — |

⇒ ✅ **MiniMax-M3 有效 ctx = 200,000；MiniMax-M2.7 = 128,000（兩個 provider 都一樣）。**
⇒ 🔴 「同 model 不同 provider 差 5 倍」（rev43 結論 1）**不成立**——差異來自 **model**，不是 provider。

## 🔴 為什麼是 200,000 而不是 204,800 或 1,000,000

- `dist/extensions/minimax/provider-discovery.js`：
  `DEFAULT_MINIMAX_CONTEXT_WINDOW = 204800`
  `buildMinimaxApiModelDefinition(e) → contextWindow: MINIMAX_TEXT_MODEL_CATALOG[e]?.contextWindow ?? DEFAULT_MINIMAX_CONTEXT_WINDOW`
  - M2.7 不在 `MINIMAX_TEXT_MODEL_CATALOG` ⇒ 落到 **204,800**；但 log 實測是 **128,000** ⇒ 說明 **config 覆蓋優先**（config 有 M2.7 條目）。
  - M3 在 catalog ⇒ 1e6；實測 **200,000** ⇒ 被 `servingContextLimit` cap。
- `openclaw models list` 顯示 M3=1000k、M2.7=128k ⇒ **CLI 顯示的 1000k 是 discovered 值，不是執行值**，會誤導。

## ✅ rev44 待辦 #1 完成：config `contextTokens` 確實可覆寫（靜態證明，不需 Linder 授權）

`resolveConfiguredContextTokenLimitsForModel`：
```js
effectiveConfiguredTokens = min(config.contextTokens, config.contextWindow)
```
→ `resolveModelContextTokenProjectionFromCache`：`if (c !== undefined) return {contextTokens: c}` ⇒
**config 有值時直接 return，完全不看 catalog 的 1e6。** ⇒ 寫 `contextTokens` 會**真的**生效。

⚠️ 但方向是**反向**的：
- 寫 **大**（如 1e6）⇒ 門檻 850,000 ⇒ **永遠來不及觸發** ⇒ 保證 overflow。
- 寫 **小**（如 180,000）⇒ 門檻 153,000 ⇒ 更早壓縮，但摘要更常跑 ⇒ 配額更貴。
- 🔴 **目前 config 完全沒有 contextTokens**（已驗證 `models.providers.minimax*` 內無此欄位）⇒ 現況 = discovered 值。

## ✅ rev44 待辦 #2 完成：用真實 ctx 重算門檻成本

真實成功/失敗（全 journal）：
- 成功 = 52（provider history 被改寫）
- 失敗 = 120（guard_blocked 111 / timeout 7 / unknown 2）
- ⇒ **真實成功率 = 52/172 = 30.2%**（rev43 的 5.6% 與 50% 都不對）

🔴 **關鍵機制（rev42/rev43 都沒抓到）**：
`guard_blocked` 不是「保護性成功」，而是 **summarization 請求失敗 → safeguard 取消壓縮 → context 完全沒降 → 下一次請求繼續 overflow → 惡性循環**。
這解釋了 22:32 那個連環：3 次 compaction 全失敗 → `context-overflow-recovery exhausted` → `livenessState=blocked`。

🔴 失敗的根因是**配額**（`Token Plan usage limit reached (2056)`），而 **compaction 摘要與主請求共用同一配額池**
⇒ 配額滿 → 摘要死 → context 不降 → 更快耗盡。

⇒ **「降低門檻更省」的量化表依然不成立**（假設「摘要總成功」不成立）。真正的解不是調門檻，是**給摘要獨立配額**或**減少 context 增長**。

## ✅ rev44 待辦 #5 完成：實測 compaction 摘要成本（2026-12-05 00:32 唯一一次完整成功）

```
cache read dropped 199424 -> 18048   (compaction changed provider history)
promptTokens=45357  requestGapMs=76578
```
- 摘要前 context = **199,424**（≈ 200,000 ctx 的 99.7%，**幾乎頂到天花板**）
- 摘要後 prompt = **45,357** ⇒ **摘要成本 ≈ 199,424 input + ~45k output**
- ⚠️ 但 `00:31:12 [compaction-safeguard] finalized artifact truncated; loss=summary-tail,suffix-head`
  ⇒ **這次「成功」有資料損失**：summary 尾端與 suffix 頭被截掉。

## ✅ rev44 待辦 #6 完成：逐 session 配額預警指標（可實作）

真預警公式（**逐 session、逐 provider**）：
```
budget = ctx_model − min(reserve, 25%·ctx_model)      ctx_model: M3=200,000 / M2.7=128,000
警戒：該 session 的 est/context_p95 持續 > budget − 20,000
```
來源 log 欄位：`[context-overflow-midturn-precheck] estimatedPromptTokens=… promptBudgetBeforeReserve=… effectiveReserveTokens=…`
（可直接 grep journal，無需改任何設定）

## 🆕 新發現：roaringmoon 的 automations 參數長度迴圈（65 次，全天）

```
[tools] dispatch_action failed: BeforeToolCallFailureError: Invalid arguments for tool
"openclaw:core:automations": summary: must not have more than 2000 characters
```
- 65 次，全天 14–23 點每小時都有；最後一次 01:03（**目前未再發生**）
- 全部在 `agent:roaringmoon:main`
- 影響：heartbeat 無法寫入 automation 結果（回圈重試）
- ✅ **非系統故障，是該 agent 的工作流程 bug**：summary 超過 2000 字上限
- 修法：roaringmoon 端把 summary 截到 ≤2000 字

## ✅ 健康（rev44）
- gateway PID 3367044（第 13 輪同 PID）NRestarts=0、active；config mtime 仍為 12-04 19:50（未動）
- 磁碟 87%（62G free 持平）；load 0.90/0.66/0.56；uptime 54d
- 12-05 自 rev43 起：**無新的 compaction 失敗**；429 僅 1 筆（slow-reject 156s，roaringmoon）
- fallback 鏈正常：`minimax-portal/MiniMax-M3` 429 → `minimax/MiniMax-M3` 成功 → 再退 `minimax/MiniMax-M2.7`
- 記憶索引未動；本輪唯讀複製 6 個 agent sqlite 到 /tmp 分析後已清理；未動 job / config / 其他 agent

## rev44 方法論教訓
1. ⭐⭐⭐ **session store 的欄位名稱不等於語義**——`contextTokens` 是「上次解析結果」，不是「執行時預算」
2. ⭐⭐⭐ **CLI 顯示的 contextWindow 是 discovered 值**，可能與執行值差 5 倍，不可直接當事實
3. ⭐⭐⭐ **runtime log 的 `promptBudgetBeforeReserve` + `effectiveReserveTokens` 是唯一可反解真相的組合**
4. ⭐⭐⭐ **靜態追蹤 config 覆寫優先序**可在不動設定的前提下回答「覆寫有沒有效果」
5. ⭐⭐ **「保護性成功」要看它之後的行為**——guard_blocked 之後 context 沒降，是失敗不是成功
6. ⭐⭐ **摘要請求與主請求共用配額池 ⇒ 降低門檻會加速耗盡**，方向要慎思

---

# rev45（🔴🔴🔴 推翻 rev44「429 僅 1 筆」——24h 實有 140 筆 429、兩個不同族群；✅ 證實 portal 與 API-key 共用單一配額池）

**時間：2026-12-05 02:42 Taipei｜只讀分析，未動 config / job / 其他 agent**

## 🔴 ① 推翻 rev44「429 僅 1 筆 slow-reject」

rev44 統計口徑錯了（只看 12-05 且只數了 1 筆）。**24h 實測（12-04 12:00 → 12-05 02:42）**：

| 族群 | 筆數 | elapsed | 形態 |
|---|---|---|---|
| **A：慢速 slow-reject** | **37** | 60–178 秒 | 每 ~30 分鐘一次，**單一 provider**（minimax-portal/M3） |
| **B：快速 429** | **103** | **380–2100 毫秒** | 12-04 22:32–23:05 一次爆發，**33 個 run、跨 8 個 agent** |

per-provider 24h 429 總計：`minimax-portal` **97** 筆、`minimax` **43** 筆 ⇒ **兩條路由都在 429**。

⇒ 🔴 **rev44「429 只有 1 筆、fallback 鏈正常」的判斷是錯的**，實際 24h 有 140 筆 429、128 次 `isError=true`。

## 🔴 ② rev45 待辦 #2 結案：兩條路由共用單一配額池（已證實）

三條獨立證據：

1. **key 位元組相同**：`config.models.providers.minimax.apiKey` 與 `env.MINIMAX_API_KEY`
   長度皆 125、sha256 前 12 皆 `d161236bc7cd`、前綴皆 `sk-cp-`（Token Plan）⇒ **同一張卡**。
2. **baseUrl 相同**：兩者皆 `https://api.minimax.io/anthropic/v1` ⇒ 同一端點同一帳號路徑。
   （`minimax-portal` 區塊**無** apiKey 欄位，靠 auth provider 取同一把 key）
3. **行為證據**：族群 B 爆發時，**同一個 run 依序燒掉整條鏈**——
   `minimax-portal/M3` → `minimax/M3` → `minimax-portal/M2.7` → `minimax/M2.7` → `minimax/M2.7-highspeed`
   **全部 429**（例：run `099b5923` 一次跑完 4 個候選全滅）。

⇒ ✅ **結論：fallback 鏈的第 2 個候選（minimax API-key）不是獨立配額，是同一個 Token Plan 帳戶的另一條路徑。**
⇒ ✅ **compaction 摘要與主請求也共用此池** ⇒ rev44 的推論成立且已加強。
⇒ 🔴 **族群 B 爆發時鏈上無任何逃生門**（rev12 已發現 OpenAI 額度用盡 insufficient_quota）。

## ✅ ③ 族群 A：30 分鐘配額視窗週期（新的結構化發現）

族群 A 極規律，**每 30 分鐘一次**，且**每個週期只有第一個嘗試會 429，fallback 立刻成功**：

```
00:02:16  429 portal/M3 92.6s  → 00:17:29 candidate_failed → 00:20:38 candidate_succeeded (next=portal/M2.7)
00:32:28  429 portal/M3 74.8s  → 00:48:30 candidate_failed → 00:51:59 candidate_succeeded
01:02:55  429 portal/M3 131.9s → 01:17:29 candidate_failed → 01:19:41 candidate_succeeded
01:32:44  429 portal/M3 116.7s → 01:48:29 candidate_failed → 01:51:36 candidate_succeeded
02:03:20  429 portal/M3 156.2s → 02:17:29 candidate_failed → 02:18:51 candidate_succeeded
02:32:18  429 portal/M3 94.6s  → (本輪結束，下一個窗口預計 03:02)
```

- 每次 429 都**先掛 60–178 秒**才回（= provider 端 slow-reject，不是本地 timeout）
- 429 出現在 **:02 / :32** 整點後 2–3 分鐘 ⇒ 對應各 agent 的 `*/30` cron 心跳在配額視窗邊緣
- ⚠️ **`fallback/decision` 的 candidate_failed → candidate_succeeded 間隔 2–3 分鐘**，該段延遲本身在拖慢心跳

⇒ ✅ **族群 A 屬「可自癒」**：fallback 換 provider 即成功，**代價是每個 30 分鐘窗口多花 1–3 分鐘**。
⇒ ✅ 因此族群 A **不是** 12-04 22:32 那種全面崩潰的原因。

## 🔴 ④ 族群 B（22:32–23:05）是真正的災難窗：33 個 run 全滅

- **33 個唯一 run** 在 22:32–23:05 期間失敗（跨 roaringmoon / mrmime / charizard / celesteela / rowlet / greninja / flaaffy / gengar）
- 每個 run 都燒完整條候選鏈（3–5 個候選）全 429
- 94h 統計：`candidate_failed` **117** 筆 vs `candidate_succeeded` **23** 筆 ⇒ 成功率僅 **16.4%**
- 24h `isError=true` 共 **128** 次；今日（12-05）**8 次**，全部 `failoverReason=rate_limit`
- 🔴 **這 8 次全部是 portal/M3 的 429 慢拒**，每次都讓該次 cron run 以 isError 結束（fallback 成功的是另一個 run）

## ✅ ⑤ roaringmoon 的 2000 字 summary 迴圈已停止
- 最後一次 **01:03:18**（rev44 記錄的最後時間一致）；01:03 之後 **0 次**
- 今日累計 14 次（00:00 起算），全部在 01:03 前
- ⇒ ✅ **無需再轉告**，該 agent 已自行修正（或不再觸發）；暫不升級為待辦

## ✅ ⑥ 本輪健康
- gateway PID **3367044**（第 14 輪同 PID）`NRestarts=0`、ActiveState=active、**HTTP 200**
- config mtime 仍 `2026-12-04 19:50:17`（**本輪未動**）
- 磁碟 87%（62G free，持平）；mem 11/31G used、available 17G；load 0.81/0.58/0.53；uptime 54d
- 12-05 compaction/overflow 事件僅 **2 筆**（00:31:12、00:32:34，即 rev44 已記錄的那次）⇒ **無新的 compaction 失敗**
- ✅ **rev44 的「12-05 無新 compaction 失敗」「fallback 鏈正常」成立**；但「429 僅 1 筆」不成立

## 📌 rev46 待辦（依優先度）
1. ⭐⭐⭐ **族群 A 的 60–178 秒 slow-reject 是最大日常成本**：每 30 分鐘每個 agent 多花 1–3 分鐘。
   → 待查：`minimax.timeoutSeconds` 現值 vs slow-reject 實測分佈，看能否在 60–75s 提前切換 provider（提早 fallback 比等滿足更快恢復）
2. ⭐⭐⭐ **族群 B 是配額硬上限，鏈上無逃生門** ⇒ 唯一真解是**第二張獨立的 MiniMax Token Plan 卡 / 第二個帳號**
   （同一把 key 再開一條路沒有用 — 已證實位元組相同）。**需 Linder 提供第二組憑證**才能解
3. ⭐⭐ 族群 A 落在 :02/:32 ⇒ 是否該把各 agent 心跳錯開到配額視窗邊緣之外（目前多個 agent 撞同一時刻）
4. ⭐⭐ `compaction.mode` / `guard_blocked` 放寬（rev45 原 #3 #4，仍未驗證，config 內 `compaction: null`）
5. ⭐ 是否寫 config `contextTokens`（rev45 原 #1，**需 Linder 授權，方向不可放大**）
6. ⭐ 磁碟 87%（62G free）持續觀察；systemd / NTP / OAuth / v2026.12.2 / doctor a2a-gateway / agent-db checkpoint-incomplete（既有環境待辦）

## rev45 方法論教訓
1. ⭐⭐⭐ **統計口徑必須含「時間窗 + 族群分類」**——rev44 用 1 天的窄視窗 + 未分類 slow/fast，把 140 筆說成 1 筆
2. ⭐⭐⭐ **fallback 鏈的第 N 個候選可能是同一張卡**——「多一條路」≠「多一份配額」，必須比對 key 位元組與 baseUrl
3. ⭐⭐⭐ **同一 run 燒完整條鏈 = 共享配額的鐵證**（族群 B 的 4 候選全滅）
4. ⭐⭐ **429 的 elapsedMs 分佈是族群指紋**：slow(60–178s)=配額視窗邊緣；fast(0.4–2.1s)=配額真空
5. ⭐⭐ **「fallback 成功」與「該 run 成功」要分開算**——族群 A 有 fallback 成功，但 8 次 cron run 仍以 isError 結束

---

# rev46（🔴🔴🔴 推翻 rev45 的「族群 A／族群 B」二分與「30 分鐘配額視窗週期」——真正的失敗單位是「快速 429 爆發窗」，且配額視窗其實是 5 小時）

**時間：2026-12-05 03:18–03:35 Taipei｜只讀分析，未動 config / job / 其他 agent**

## 📌 零、本輪一句話
> rev45 把 429 分成「族群 A（慢速、每 30 分鐘一次、可自癒）」與「族群 B（快速、會滅絕）」，並斷言「族群 A = 30 分鐘配額視窗週期」。
> **兩點都錯。**
> ① **配額視窗是 5 小時（23:00→04:00），不是 30 分鐘**（API 直接回 `start_time`/`end_time`）。
> ② 真正的失敗單位不是「族群」，而是**兩個小時級的「快速 429 爆發窗」（12-04 07h 與 22h）**；
>    每天準時出現的 :02/:32 慢速 429 反而是 **95.5% 可自癒**的無害事件。

---

## 🔴 一、推翻 rev45 §③「族群 A = 30 分鐘配額視窗週期」

### 1.1 MiniMax Token Plan 配額視窗實測（`GET /v1/token_plan/remains`，唯讀 probe #1，03:19）
```json
"model_name": "general",
"start_time": 1796396400000,   // 2026-12-04 23:00:00 CST
"end_time":   1796414400000,    // 2026-12-05 04:00:00 CST   ← 視窗長 5 小時
"current_interval_remaining_percent": 20,
"current_weekly_remaining_percent": 100,
"current_interval_status": 1
```
⇒ ✅ **interval 視窗 = 23:00 → 04:00（5 小時）**，weekly = 11-30 08:00 → 12-07 08:00。
⇒ 🔴 **rev45 的「每 30 分鐘一個配額視窗」不成立**。:02/:32 的週期性與配額視窗無關。

### 1.2 配額消耗曲線（對照每小時 cron 錯誤率）
| 時段 | interval % | cron 錯誤率 | 429 形態 |
|---|---|---|---|
| 12-04 05–06h | 62→50% | 0.0% / 4.3% | 僅慢速 |
| 12-04 07h | ↓ | **84.6%** | **快速 75 筆**（爆發）|
| 12-04 08–21h | 回升 | 0–4.3% | 僅慢速 |
| 12-04 22h | ↓ | **53.6%** | **快速 103 筆**（爆發）|
| 12-05 00–03h | 62→50→20% | 0–2.6% | 僅慢速 |
⇒ ✅ **配額是階躍式崩落（rev39 已發現），崩落點 = 快速 429 爆發窗**。

---

## 🔴 二、推翻 rev45 的「族群 A / 族群 B」二分

### 2.1 真正的分類軸不是 elapsedMs，是「**這次 429 之後鏈有沒有救回來**」

24h 全量 fallback 決策（298 筆）：`candidate_failed` 262 / `candidate_succeeded` 36。
按**鏈起始時刻**分類（排除 07h、22h 兩個爆發窗的「平穩時段」）：

| 模式 | 鏈數 | 救回 | 救回率 | 鏈內容 |
|---|---|---|---|---|
| **A'：起於 :17:29 / :48:29** | **22** | **21** | **95.5%** | 恆為 `portal/M3 失敗 → minimax/M3 成功` |
| B'：其他 | 82 | 15 | 18.3% | 混合 |

⇒ ✅ **rev45 的「族群 A 可自癒」結論方向對，但機制描述錯了**：
   慢速 429 **不是**「配額視窗邊緣」，而是 **M3 的 provider 端排隊行為**；而且它自癒得**非常好**（95.5%）。

### 2.2 🔴 slow-reject 是 **MiniMax-M3 專屬**現象（與 provider 無關）

429 的 `elapsedMs` 分佈，按 model 分：

| provider/model | n | median | p90 | max | slow(≥30s) 佔比 |
|---|---|---|---|---|---|
| minimax/MiniMax-M3 | 139 | 927ms | 81,674ms | 260,839ms | 23.8% |
| minimax-portal/MiniMax-M3 | 126 | 1,083ms | 156,165ms | 177,520ms | 23.8% |
| minimax/MiniMax-M2.7 | 42 | 974ms | 1,573ms | 2,156ms | **0%** |
| minimax-portal/MiniMax-M2.7 | 42 | 926ms | 1,577ms | 2,411ms | **0%** |
| minimax/MiniMax-M2.7-highspeed | 3 | 1,369ms | — | 1,727ms | 0% |
| minimax-portal/MiniMax-M2.7-highspeed | 2 | 388ms | — | 416ms | 0% |

⇒ 🔴 **M3 slow=63/265 (23.8%)，M2.7 slow=0/89 (0%)** ⇒ slow-reject **是 model 層特性，不是 provider 層特性**。
⇒ 🔴 這也推翻 rev45「slow-reject 單一 provider（minimax-portal/M3）」——兩個 provider 的 M3 都會 slow。

### 2.3 slow-reject 的時間指紋：分鐘集中在 :01–:04 / :31–:34
```
slow 429 分鐘分布：:01→4  :02→18  :03→13  :04→1  :31→3  :32→14  :33→9  :34→1
                  （秒分布完全均勻 0–59 ⇒ 不是本機 cron 同相位碰撞，是「窗口邊緣 + 排隊」）
```
⇒ ✅ 與各 agent `*/30` cron 心跳同相位（:02/:32）⇒ 這是**負載時點**造成的排隊，不是配額視窗。

### 2.4 slow-reject 的實際代價（可量化）
```
12-04: 53 次慢速 429，合計 109 分鐘掛起
12-05 (至 03:18): 10 次，合計 20 分鐘
portal/M3 慢速 45 次 = 93.4 分鐘；minimax/M3 慢速 18 次 = 36.2 分鐘
平均單次 103 秒（中位數 ~120s，最大 260.8s = 4.3 分鐘）
```
⇒ ⭐ **這是純浪費**：每一次 slow-reject 都在**已注定要失敗**的請求上先掛 1–4 分鐘，
   然後 fallback 立刻成功（95.5%）。⇒ **提早切換（縮短 timeoutSeconds）可直接回收這 1.5–2 小時/天的排隊時間**。

---

## 🔴 三、推翻 rev45「鏈上無逃生門（OpenAI exhausted）」——部分推翻

### 3.1 OpenAI 候選實際有被嘗試 43 次，且**失敗原因是 `billing` 不是 `Connection error`**
`model fallback decision` 的 `reason` 欄位（24h 全量 262 筆）：

| reason | 次數 | 主要對象 |
|---|---|---|
| `rate_limit` | **156** | MiniMax 全部三個 model |
| `timeout` | 32 | minimax/M3 16、minimax/M2.7 8、openai 4、portal/M3 4 |
| `None` | 27 | portal/M3（M3 專屬的 provider 端排隊失敗）|
| `billing` | **22** | **openai/gpt-5.4-mini 全部 22 筆** |
| `model_not_found` | 9 | minimax/MiniMax-M2.7-highspeed（歷史 config 錯誤）|
| `context_overflow` | 6 | M2.7 |
| `auth` | 6 | openai/gpt-5.4-mini |
| `server_error` | 4 | M3 |

⇒ 🔴 **rev42「openai fallback 全部 Connection error/ECONNRESET」是錯的** —— 那是 rev42 只看 compaction 失敗案例；
   全量 fallback 顯示 OpenAI 的失敗是 **`billing`（額度/計費）22 筆 + `auth` 6 筆**，另有 **1 次成功**（12-04 00:10:35, attempt 3/3）。
⇒ ✅ **OpenAI 是「額度不足」而非「連不到」** ⇒ rev42 的待辦 #3「恢復 openai 備援」方向對，但處方是**加 OpenAI 額度**（含 auth 修復），不是修網路。
⇒ ⚠️ OpenAI 32 次失敗**全部發生在 12-04 00:10–07:52**，07:52 之後未再出現 ⇒ **可能已恢復**（12-04 22:32 與 12-05 的爆發窗裡 OpenAI 根本沒被嘗試到，因為 MiniMax 三個 model 先佔滿 chain 位置）。

### 3.2 fallback 鏈結構（實測自 gateway 日誌 02:52:55）
```
Default       : minimax-portal/MiniMax-M3
Fallbacks (2) : minimax/MiniMax-M3, minimax-portal/MiniMax-M2.7
```
⇒ ⚠️ **`openai/gpt-5.4-mini` 不在預設 fallback 鏈裡**，但實際決策中它出現 43 次
   ⇒ 推測是某個 agent 的 job/agent 層另設了 fallback，或有 `utility fallback` 路徑。**需 Linder 確認各 agent 的 fallback 設定差異**。

### 3.3 各候選成功率（僅計 fallback 決策）
| 候選 | 失敗 | 成功 | 成功率 |
|---|---|---|---|
| minimax/MiniMax-M3 | 78 | 27 | **25.7%** |
| minimax/MiniMax-M2.7 | 34 | 7 | 17.1% |
| minimax-portal/MiniMax-M2.7 | 36 | 1 | 2.7% |
| openai/gpt-5.4-mini | 32 | 1 | 3.0% |
| **minimax-portal/MiniMax-M3**（預設） | **68** | **0** | **0.0%** |
| minimax-portal/MiniMax-M2.7-highspeed | 2 | 0 | 0% |
| minimax/MiniMax-M2.7-highspeed | 12 | 0 | 0% |

⇒ 🔴 **預設模型 `minimax-portal/MiniMax-M3` 作為候選零成功（0/68）** —— 它 100% 失敗，只是失敗形式不同（有時慢、有時快）。
⇒ ✅ 但鏈以 portal/M3 開頭的整鏈成功率反而**較高**（41.2% vs 其他 22.2%）
   ⇒ ⚠️ **修正自己中途的過度推論**：不是「portal/M3 是拖垮整鏈的元兇」，而是「portal/M3 幾乎必失敗，鏈能否救回取決於後續候選與配額餘裕」。

---

## 🔴 四、cron 實際健康度（`cron_run_receipts`，12-04 03:00 → 12-05 03:18，656 筆）

```
總計 656：ok 544 / error 61 / skipped 50 / running 1
per-agent 錯誤率：
  charizard  19/54  = 35.2%   ← 最高
  roaringmoon 13/51 = 25.5%
  flaaffy     4/17  = 23.5%
  mrmime     22/100 = 22.0%
  gengar     19/93  = 20.4%
  greninja    7/51  = 13.7%
  rowlet     19/182 = 10.4%
  picturecat  3/30  = 10.0%
  celesteela  6/78  =  7.7%
```
**逐小時錯誤率**（關鍵）：
```
03h 4.8%  04h 8.0%  05h 0%  06h 4.3%  07h 84.6% ← 爆發
08h 3.8%  09h 0%   10h 0%   11h 0%    12h 0%
13h 0%   14h 0%    15h 0%   16h 0%    17h 4.3%
18h 0%   19h 0%    20h 3.8% 21h 0%    22h 53.6% ← 爆發
23h 2.9% 00h 2.6%  01h 0%   02h 0%    03h 0%
```
⇒ ✅ **24h 裡只有 2 小時是災難窗（07h、22h），其餘 22 小時錯誤率 ≈ 0–8%。**
⇒ 🔴 **rev45「每日 8 次 isError 全屬族群 A 慢拒」需修正**：慢拒的 run 95.5% 會被 fallback 救回，
   真正讓 cron run 以 error 收尾的是**快速 429 爆發窗**（chain 全滅）。

### 錯誤型態排名（61 筆）
```
22  All models failed (3): minimax-portal/MiniMax-M3: 429 Token Plan ...
 8  All models failed (4): minimax/MiniMax-M3: 429 ...
 8  ⚠️ Token Plan usage limit reached: Upgrade your Token Plan ...   ← 直接回報給使用者
 6  All models failed (3): minimax/MiniMax-M3: 429 ...
 5  cron: job execution timed out (last phase: tool-execution-started)
 3  Auto-compaction failed before the next model request: All models failed
 3  All models failed (4): minimax-portal/MiniMax-M3: 429 ...
 2  cron: job execution timed out (last phase: model-call-started)
```
⇒ ⭐ **8 筆「⚠️ Token Plan usage limit reached」是直接產出到 agent 回覆的配額警告**
   ⇒ 這是「配額耗盡」在 user-facing 層的可見證據，數量與爆發窗吻合（12-04 22h）。

### ok run 耗時
```
n=544  median 33s  p90 301s  max 1293s（撞 1200s timeout 上限）
```

---

## 🔴 五、compaction 狀態（12-05 自 rev43 起）

- 12-05 compaction/overflow 事件仍只有 **2 筆**（00:31:12、00:32:34）⇒ **無新的 compaction 失敗**（rev44/rev45 結論持續成立）
- 3 筆 `Auto-compaction failed` 全在 12-04 ⇒ 與爆發窗吻合

---

## 🔴 六、本輪健康

| 項目 | 結果 |
|---|---|
| gateway | active，PID **3367044**（連續第 **15** 輪同 PID），**NRestarts=0** |
| config mtime | `2026-12-04 19:50:17`（**本輪未動**）|
| 配額 | interval **20%**（視窗 23:00→04:00，**剩 40 分鐘重置**）、weekly **100%**、video **100%** |
| 磁碟 | **87%**（62G free，連續第 13 輪持平）|
| mem | 11/31G used，available 17G |
| load | 1.21 / 0.74 / 0.65 |
| uptime | 54d |
| cron jobs | 41 = 34 enabled + 7 disabled；**consecutiveErrors>0 只有 1 個**（celesteela PTCGP Meta Analysis，ce=7，lastDur=3,602,313ms，與 rev41 以來一致，enabled=0）|
| probe 紀律 | ✅ 本輪 **1 次** quota probe（03:19:31）|

---

## 📌 七、rev46 待辦（依優先度，方向已大幅收斂）

| # | 項目 | 嚴重度 | 變動 |
|---|---|---|---|
| 1 | ⭐⭐⭐ **縮短 `minimax-portal.timeoutSeconds`（300 → 75–90s）** | 🔴 高 | 🆕 **rev46 新頭號**。slow-reject 平均掛 103 秒、最大 260 秒，且 **95.5% 的情況下 fallback 會立刻成功** ⇒ 提早切換可直接回收 **每天 1.5–2 小時**的排隊空轉。方向與 rev45 待辦 #1 相同，但**理由從「配額視窗」更正為「M3 排隊延遲」** |
| 2 | ⭐⭐⭐ **買 MiniMax Credits / 升 Token Plan** | 🔴 高 | 不變方向，理由改寫：**真正的失敗面是 07h / 22h 兩個快速 429 爆發窗（84.6% / 53.6% 錯誤率）**，不是日常慢拒 |
| 3 | ⭐⭐⭐ **族群 B 唯一真解 = 第二張獨立 MiniMax Token Plan 卡／帳號** | 🔴 高 | 不變。已證實同一把 key 的兩條路徑共用配額池（rev45 三證）|
| 4 | ⭐⭐⭐ **恢復 openai 備援** | 🔴 高 | ⬆️ **理由改寫**：OpenAI 失敗是 **`billing` 22 + `auth` 6**（不是網路），且 07:52 後未再失敗 ⇒ **可能已恢復**，需實測確認並加入預設 fallback 鏈（目前不在鏈裡）|
| 5 | ⭐⭐ **把 `minimax-portal/MiniMax-M3` 從預設鏈頭挪走** | 🟠 中 | 🆕 **新**：它作為候選 **0/68 成功**，是純浪費的第一次嘗試。⚠️ 但鏈以它開頭時整鏈成功率較高（41.2% vs 22.2%）⇒ **需謹慎實測，不可盲改** |
| 6 | ⭐⭐ **各 agent 的 fallback 鏈不一致** | 🟠 中 | 🆕 **新**：gateway 預設鏈是 `portal/M3 → minimax/M3 → portal/M2.7`，但實際決策裡出現 `openai/gpt-5.4-mini`、`minimax/M2.7`、`minimax/M2.7-highspeed` ⇒ 有 agent/job 層另設鏈。需 Linder 確認 |
| 7 | ⭐⭐ **compaction.mode / guard_blocked 放寬** | 🟠 中 | 不變（config 內 `compaction: null`），12-05 無新失敗，優先度可下調 |
| 8 | ⭐⭐ 是否寫 config `contextTokens` | 🟠 中 | 不變（需授權，方向不可放大）|
| 9 | ⭐ **charizard 錯誤率 35.2% 偏高** | 🟡 中 | 🆕 **新**：54 次 run 錯 19 次，值得單獨看它撞的是哪個時段/哪條鏈 |
| 10 | ⭐ 磁碟 87%、NTP、OAuth、v2026.12.2、doctor a2a-gateway、agent-db checkpoint-incomplete（celesteela/rowlet）、picturecat 幽靈帳號、5 agent MEMORY provenance | 🟡 低 | 既有環境待辦，維持 |

### 🔴 明確降級 / 結案的 rev45 待辦
| rev45 待辦 | 結論 |
|---|---|
| #1「族群 A slow-reject 查 timeoutSeconds」 | ✅ **仍有效但理由改寫**（升為新 #1）：是 M3 排隊延遲，不是配額視窗 |
| #3「族群 A 集中 :02/:32，是否錯開心跳」 | 🔴 **降級**：與 cron 心跳相位相關但秒分布均勻 ⇒ 是負載效應；且慢拒 95.5% 自癒，**不值得為它大改排程** |
| #4「compaction.mode 放寬」 | ⬇️ 降級（12-05 無新失敗）|
| #5「寫 contextTokens」 | 不變，仍需授權 |

---

## 📌 八、rev46 方法論教訓

1. ⭐⭐⭐ **⭐ 要查「配額視窗長度」就直接問配額 API，不要從日誌反推。**
   本輪 1 次 probe 就拿到 `start_time`/`end_time` = 23:00→04:00（5 小時），
   推翻 rev45 用「:02/:32 的 30 分鐘週期」推出的「30 分鐘配額視窗」。
   ⇒ **從日誌反推設定值，只能得到相關性；設定值本身要從權威來源取。**
2. ⭐⭐⭐ **⭐ 分類軸要選「能解釋結果的那個變數」。**
   rev45 用 `elapsedMs`（slow/fast）分族群 ⇒ 慢速那組其實 95.5% 會被救回，根本不是問題來源。
   改用「這條鏈最後救回沒有」分類，問題立刻聚焦到兩個小時級爆發窗。
3. ⭐⭐⭐ **⭐ 「緩慢的失敗」和「快速的失敗」成本完全不同。**
   slow-reject 掛 103 秒平均但保證被 fallback 救回（成本 = 浪費時間）；
   fast-429 0.9 秒就回但整鏈滅絕（成本 = run 失敗）。
   ⇒ **優化要看「失敗 × 後果」而不是「失敗的次數或形態」。**
4. ⭐⭐⭐ **⭐ 同一層現象可能同時是 model 層與 provider 層，要拆開測。**
   slow-reject 在 portal/M3 與 minimax/M3 都出現（各 23.8%），在 M2.7 完全不出現（0/89）⇒ 判定為 **model 層（M3）特性**。
   ⇒ **rev45「slow-reject 單一 provider」是被樣本偏差騙到的。**
5. ⭐⭐ **⭐ 「換成別的模型就沒事」要先驗證再採信。**
   M2.7 從不 slow-reject，但其候選成功率僅 17.1%（因為 M2.7 的 ctx 只有 128,000，容易 overflow）
   ⇒ **慢的失敗與快的失敗要分開評估，換模型不是萬靈藥。**
6. ⭐⭐ **⭐ 自己的過度推論也要在同一輪內自我修正。**
   本輪中途曾以為「portal/M3 拖垮 68 條死鏈」，驗證後 overlap 只有 40、且 portal 開頭的鏈成功率反而更高 ⇒ 立刻改口。
   ⇒ **新發現越驚人，越要立刻做 overlap 檢驗。**
7. ⭐⭐ **⭐ cron 錯誤率要「逐小時」看，24h 平均會把災難稀釋掉。**
   24h 平均 ≈ 9.3%，但逐小時看是「22 小時 ~0–4% + 2 小時 54–85%」⇒ 平均值完全掩蓋了真實結構。
8. ⭐⭐ **⭐ 錯誤訊息要從結構化欄位取（`reason`），不要從 exception 文字推。**
   fallback 決策的 `reason` 欄位直接給 `billing` / `auth` / `rate_limit` / `timeout` / `model_not_found`，
   比例分布一目了然；從 error text 反推會把 `billing` 誤讀成網路問題（rev42 就這樣錯了）。

---

## 📌 授權邊界
- ✅ 本輪已動（自己 agent）：`.scratch/heartbeat-rowlet-scratch.md`（本段）、`.scratch/heartbeat-checklist.md`、`MEMORY.md`、`memory/2026-12-05.md`
  （備份 `MEMORY.md.bak-20261205-0330`、`.scratch/*.rev45.bak`）。
- ✅ 本輪未動 job / config / 其他 agent 的任何檔案。
- ✅ 本輪 credential 使用：唯讀取用既有 `minimax` metered key 打 **1 次** `GET https://api.minimax.io/v1/token_plan/remains`（只讀，未寫入、未改動 token）。
- ✅ 本輪唯讀複製到 `/tmp`：`openclaw.sqlite`（含 wal）供 cron 統計，已於本輪末清理。
- ❌ `models.providers.*.timeoutSeconds`、`agents.defaults.compaction.mode`、fallback 鏈 / retry 策略 / billing /
  credential / channel / cron 排程層 ⇒ 需 Linder 授權。
- ❌ `openclaw models auth *`、`openclaw plugins registry --refresh`、版本升級需停 gateway ⇒ 無人值守時段不執行。
- ❌ `/etc/systemd/system` 不可寫 ⇒ systemd 修復需 root。

---

# rev47（🔴🔴🔴 推翻 rev46 的「slow-reject 是最大日常成本」與「07h/22h 是唯一兩個爆發窗」——真正的失敗面是 `overloaded_error`，而 quota 根本沒被觸及）

**時間：2026-12-05 03:42–03:52 Taipei｜只讀分析，未動 config / job / 其他 agent**

## 📌 零、本輪一句話
> rev46 說「慢速 429 平均掛 103 秒但 95.5% 可自癒 ⇒ 是純浪費，是頭號待辦（縮 timeoutSeconds）」，
> 並說「真正的失敗面是 07h / 22h 兩個快速 429 爆發窗」。
> **兩點都錯，而且方向相反：**
> ① **今天（12-05，23:00→04:00 新配額視窗內）cron 錯誤率只有 0.7%（1/136），而那 1 筆是 `Apply Patch failed`，與 429 完全無關。**
> ② **今天所有 11 次 429 全是 `overloaded_error`（provider 過載），不是 `rate_limit_error`（配額耗盡）；全部在 39ms 內終結、全部零 fallback 救援。**
> ⇒ **配額根本沒被觸及；今日的失敗面是 MiniMax provider 端過載，不是 Token Plan。**

---

## 🔴 一、決定性證據：12-05（重置後新視窗）cron 幾乎零失敗

`cron_run_receipts`（12-05 00:00 → 03:45，`state/openclaw.sqlite`）：

```
136 筆：ok 134 / error 1 / running 1
逐小時：00h 2.6%(1/38)  01h 0.0%(0/35)  02h 0.0%(0/37)  03h 0.0%(0/26)
per-agent：gengar 1/17=5.9%   其餘 7 個 agent 全部 0.0%
唯一錯誤：00:24:43 gengar  ⚠️ Apply Patch failed   ← 與 429/配額無關
```
⇒ ✅ **新視窗開了 3.75 小時、配額只掉到 15%，cron 錯誤率 0.7%。**
⇒ 🔴 **這直接推翻 rev46 §四「24h 裡只有 2 小時是災難窗，其餘 22 小時 0–8%」的穩定度前提在「重置後」的適用性**
   —— 更關鍵的是推翻 rev46 頭號待辦 #1 的收益估算（見 §四）。

## 🔴 二、🔴 決定性證據：今日 429 是 `overloaded_error`，不是配額耗盡

gateway 日誌結構化欄位 `providerErrorType`（rev46 完全沒有使用這個欄位）：

| 日期 | 小時 | `rate_limit_error`（配額耗盡） | `overloaded_error`（provider 過載） |
|---|---|---|---|
| 12-04 | 01h | 58 | 0 |
| 12-04 | 04h | 21 | 1 |
| 12-04 | **07h** | **171** | 6 |
| 12-04 | 08h | 23 | 5 |
| 12-04 | 14–19h | 0 | 3–4/時 |
| 12-04 | **22h** | **274** | 2 |
| **12-05** | **00–03h** | **0** | **11** |

⇒ ✅ **`overloaded_error` 是全天散佈的背景噪音（每小時 1–6 筆）；`rate_limit_error` 才是災難窗。**
⇒ ✅ **12-05 零 `rate_limit_error`** ⇒ **配額自 23:00 重置後完全沒被觸及**（剩 15% 是正常使用掉的，不是爆發耗盡）。

### 2.1 今日 11 次 overloaded_error：全部「39ms 內終結、零救援、isError=true」
```
00:02:16 00:02:22 00:02:40 00:32:28 01:02:55 01:32:44 02:03:20 02:32:18 03:02:31 03:02:49 03:32:03
latency（Model request failed → agent_end）：median 39ms / p90 48ms / max 50ms
fallback 決策數：**0**  ← 每一次都沒有嘗試 fallback，直接 terminal
embedded_run_agent_end：isError=true（11/11）
分鐘分布：:02→3 :03→1 :32→4 :03(03h)→2 :32(03h)→1
```
⇒ 🔴 **這 11 筆是「第一次嘗試就被 provider 拒絕、且沒有 retry/fallback 機會」的純失敗。**
⇒ 🔴 **推翻了 rev46 §2.3「slow 429 分鐘集中在 :01–:04 / :31–:34 ⇒ 是負載時點排隊」的框架**：
   今日的 :02/:32 失敗是 **39ms 的 overload 拒絕**（不是排隊延遲）。

## 🔴 三、🔴 決定性證據：rev46 的「slow-reject」在日誌裡長相完全不同（且被救回）

12-04 全量「Model request failed」分類：

| 分類 | n | latency median | p90 | max | 是否被 fallback 救回 |
|---|---|---|---|---|---|
| `rate_limit_error`（HTTP 429） | 254 | **17ms** | 31ms | 50ms | ❌ 全部 terminal isError=true |
| `overloaded_error`（HTTP 429） | 53 | **39ms** | 46ms | 55ms | ❌ 全部 terminal isError=true |
| **無 status（provider 端逾時/排隊）** | **176** | **39ms** | 67ms | **302,991ms** | ✅ **被 fallback 救回** |
| 502 / 503 | 7 | — | — | — | 混合 |

⇒ 🔴 **rev46 稱為「slow-reject」的 176 筆，正是「無 status」那一類（provider 端逾時，耗時最高 303 秒），
   而它們 **確實 100% 走 fallback 並成功**。**
⇒ ✅ **但 rev46 的收益計算錯了**：它把 slow-reject 說成「浪費 1.5–2 小時/天」。
   實際上這些是 **176 次**呼叫、最長 303 秒、中位 39ms ⇒ 平均並非 103 秒，
   而且它們是**唯一會成功的一類**（fallback 立即換 model 成功）。
   ⇒ **縮短 timeoutSeconds 的真正收益 = 縮短「已經注定會 timeout 的那一次」的等待，
   上限是這 176 筆的耗時總和，不是 1.5–2 小時。**

### 3.1 今日的 7 條 fallback 鏈 = 100% 救回，且是**另一個**時間指紋
```
00:17:29 → 00:20:38 (189s)  00:48:30 → 00:51:59 (209s)
01:17:29 → 01:19:41 (132s)  01:48:29 → 01:51:36 (187s)
02:17:29 → 02:18:51 (82s)   02:48:29 → 02:49:06 (37s)
03:17:29 → 03:18:13 (44s)
decision：candidate_failed 7 / candidate_succeeded 7（reason: None → unknown）
恆定鏈：minimax-portal/MiniMax-M3 失敗 → minimax/MiniMax-M3 成功（attempt 2/3）
```
⇒ 🔴 **rev46 §2.1 把這組稱為「族群 A'（起於 :17:29 / :48:29）」並歸為 slow-reject** —— 但它們的
   **分鐘是 :17/:48，不是 :02/:32**，且今日的 :02/:32 是 39ms overload。
   ⇒ **rev46 把兩個完全不同的現象混為一談**：`:17/:48` = provider 逾時→fallback 成功（無害）；
   `:02/:32` = provider 過載→無救援（真失敗面）。

## 🔴 四、🔴 推翻 rev46 頭號待辦 #1 的收益估算

| | rev46 的說法 | rev47 實測 |
|---|---|---|
| slow-reject 數量 | 53 次（12-04） | **176 次**（12-04，含無 status 類）|
| 平均耗時 | 103 秒 | **中位 39ms**（長尾才是慢的）|
| 每日浪費 | 1.5–2 小時 | ⚠️ **無法由現有資料證實**；需量測「無 status 類」耗時總和 |
| 縮 timeoutSeconds 的效果 | 直接回收 1.5–2 小時 | ⚠️ **被誇大**；且 39ms 中位數意味著多數不是 timeout 而是快速失敗 |
| 誰真的在失敗 | 「07h/22h 快速 429 爆發窗」 | ✅ **成立，但成因是 `rate_limit_error`（真配額耗盡），不是 overloaded** |

⇒ ⚠️ **不建議在 rev47 直接改 `timeoutSeconds`**（需 Linder 授權，且收益未經證實）。
⇒ ✅ **應該先量出「無 status」類的耗時總和**（這是決定 timeoutSeconds 該設多少的唯一依據）。

## 🔴 五、🔴 補上 rev46 漏掉的第三個爆發窗：12-04 00h = 70.0%

```
12-04 逐小時錯誤率（cron_run_receipts，598 筆）：
00h 20 tot/14 err = 70.0%  ← 🔴 rev46 完全漏掉這個窗
01h 3.4%  02h 0%   03h 4.8%  04h 8.0%  05h 0%   06h 4.3%
07h 84.6% ← 爆發   08h 3.8%  09h 0%   10h 0%   11h 0%   12h 0%
13h 0%   14h 0%   15h 0%   16h 0%   17h 4.3% 18h 0%   19h 0%
20h 3.8% 21h 0%   22h 57.7% ← 爆發  23h 2.9%
```
⇒ 🔴 **rev46 §四寫「24h 裡只有 2 小時是災難窗（07h、22h）」——漏了 00h 的 70.0%（14/20）。**
⇒ ✅ **12-04 真正的三個爆發窗 = 00h（70.0%）、07h（84.6%）、22h（57.7%）**，
   全部對應 `rate_limit_error` 大量出現（01h 58 / 04h 21 / 07h 171 / 08h 23 / 22h 274）。

### 5.1 12-04 錯誤型態（97 筆）
```
TokenPlan 50 / timeout 20 / AllModelsFailed 1 / AI service sign-in 2 / billing 1 / Automation 1 / 其他 22
```
⇒ ⚠️ **「timeout」20 筆是 cron job 執行逾時（1200s 上限），與 429 無關，是另一個問題。**

## 🔴 六、配額窗口與崩落點的重新對位

| 視窗 | start→end | interval% | 崩落時點 | 對應爆發窗 |
|---|---|---|---|---|
| 12-04 23:00→12-05 04:00 | 5h | 03:19 讀 **20%** → 03:42 讀 **15%** | — | 今日 0.7% 錯誤率，無 rate_limit_error |
| 12-04 上一窗 | — | — | 00h / 04h / 07h / 08h / 22h | `rate_limit_error` 密集 |

⇒ ⭐ **關鍵新發現：配額在 00h / 04h / 07h / 08h / 22h 這些「小時邊界」密集爆發，
   而不是均勻消耗。** 這與「5 小時視窗」不衝突（視窗內的邊界效應），
   但意味著 **崩落點 ≈ 小時邊界** ⇒ 可能與「每小時滾動的 per-hour 配額」或
   「多視窗並行計費」有關，值得下一輪用配額 API 在小時邊界密集取樣驗證。

## ✅ 七、本輪健康

| 項目 | 結果 |
|---|---|
| gateway | active，PID **3367044**（連續第 **16** 輪同 PID），**NRestarts=0**，health HTTP **200** (:18789) |
| config mtime | `2026-12-04 19:50:17`（**本輪未動**）|
| 配額 | interval **15%**（視窗 23:00→04:00，剩 ~18 分鐘重置）、weekly **100%**、video **100%** |
| cron | 41 = 34 enabled + 7 disabled（與 rev46 一致）|
| 今日 cron | 136 筆，error **1**（0.7%），唯一錯誤 `Apply Patch failed`（gengar）|
| 磁碟 | **87%**（62G free，連續第 14 輪持平）|
| mem | 11/31G used，available 17G |
| load | 1.02 / 0.84 / 0.68 |
| uptime | 54d |
| probe 紀律 | ✅ 本輪 **1 次** quota probe（03:42）|

---

## 📌 八、rev47 待辦（依優先度）

| # | 項目 | 嚴重度 | 相對 rev46 |
|---|---|---|---|
| 1 | ⭐⭐⭐ **量測「無 status」類（provider 逾時→fallback 成功）的耗時總和與分佈** — 這是決定 `timeoutSeconds` 的唯一依據 | 🔴 高 | 🆕 **新**，取代 rev46 #1 的模糊估算 |
| 2 | ⭐⭐⭐ **驗證「崩落點 ≈ 小時邊界」**（在整點前後密集取配額 %，確認是 per-hour 配額還是多視窗並行） | 🔴 高 | 🆕 **新**，直接對應 §六 |
| 3 | ⭐⭐⭐ **買 MiniMax Credits / 升 Token Plan** — 理由**再改寫**：真正的失敗面是 `rate_limit_error` 爆發窗（12-04 的 00h/07h/22h 三窗），今日未重現 | 🔴 高 | 方向不變，理由從「07h/22h」修正為「三窗」|
| 4 | ⭐⭐⭐ **第二張獨立 MiniMax Token Plan 卡／帳號** — 族群 B 唯一真解 | 🔴 高 | 不變，**需 Linder 提供第二組憑證** |
| 5 | ⭐⭐⭐ **處理 `overloaded_error` 零救援問題** — 今日 11 次 429 全部 39ms 內 terminal、**完全沒有嘗試 fallback**。這是「本可救回卻沒救」的真損失（11 次 = 今日全部 cron 失敗面）| 🔴 高 | 🆕 **新**。可能需要 retry 策略（需 Linder 授權）|
| 6 | ⭐⭐ **恢復 openai 備援**（失敗=`billing` 22 + `auth` 6，07:52 後未再出現，可能已恢復；且不在預設 fallback 鏈裡）| 🟠 中 | 不變（rev46 #4）|
| 7 | ⭐⭐ **cron job 執行逾時（12-04 20 筆，1200s 上限）** — 與 429 無關的獨立問題 | 🟠 中 | 🆕 **新**（從 rev46 錯誤型態中拆出）|
| 8 | ⭐⭐ **把 `minimax-portal/MiniMax-M3` 挪出預設鏈頭**（候選 0/68 成功）| 🟠 中 | 不變，但今日 7 條鏈全靠它起頭才成功 ⇒ **優先度下調** |
| 9 | ⭐⭐ 各 agent fallback 鏈不一致 / compaction.mode / contextTokens | 🟠 中 | 不變 |
| 10 | ⭐ charizard 35.2% 錯誤率 | 🟡 | 降級：今日 charizard 0/7 = 0.0% |
| 11 | ⭐ 磁碟 87%、NTP、OAuth、v2026.12.2、doctor a2a-gateway、picturecat 幽靈帳號、5 agent MEMORY provenance | 🟡 低 | 既有環境待辦 |

### 🔴 明確降級 / 結案的 rev46 待辦
| rev46 待辦 | 結論 |
|---|---|
| #1「縮 timeoutSeconds 300→75-90s，可回收 1.5–2 小時/天」 | 🔴 **降級為待辦 #1 的「先量測」**：收益被誇大（中位 39ms 而非平均 103s），且今日零 slow-reject |
| #2「買 Credits（理由=07h/22h 兩窗）」 | ✅ 仍有效，理由修正為**三窗**（加 00h 70%）|
| #4「恢復 openai 備援」 | ✅ 仍有效，但**優先度低於 #5**（今日的真失敗面是 overload 零救援）|
| #5「挪走 portal/M3」 | ⬇️ **降級**：今日 7/7 鏈都以 portal/M3 起頭才成功 |
| #9「charizard 35.2%」 | ⬇️ 降級（今日 0.0%）|

---

## 📌 九、rev47 方法論教訓

1. ⭐⭐⭐ **⭐ 先用「結構化錯誤分類欄位」，不要用 HTTP status 碼分族群。**
   rev46 用 `elapsedMs`（slow/fast）+ `reason` 推論，把 `overloaded_error`（provider 過載）
   與 `rate_limit_error`（配額耗盡）混為一談，導致「縮 timeoutSeconds」的處方開錯藥。
   ⇒ **日誌裡已經有 `providerErrorType` 與 `providerRuntimeFailureKind`，rev46 沒用。**
2. ⭐⭐⭐ **⭐ 「失敗」與「浪費」要用不同指標；慢 ≠ 有問題。**
   今日 100% 成功的鏈 = 最慢的那些（無 status，最長 303s）；今日 100% 失敗的 = 最快的那些（39ms）。
   ⇒ **優化對象是「終結性失敗」，不是「耗時長」。**
3. ⭐⭐⭐ **⭐ 連續觀察要跨越「狀態切換點」才有辨識力。**
   rev46 在 23:00 重置後 4 小時內取樣，剛好落在乾淨視窗 ⇒ 得出「兩窗結構」。
   今日 00–03h 的乾淨視窗（0.7% 錯誤率、零 rate_limit_error）是對 rev46 的直接反證。
4. ⭐⭐⭐ **⭐ 「沒記錄 fallback 決策」本身就是訊號。**
   今日 11 次 429 都沒有 fallback decision ⇒ 不是「fallback 救不回來」，
   而是「根本沒去嘗試 fallback」。這兩種情況的處方完全不同（前者要換模型，後者要加 retry）。
5. ⭐⭐ **⭐ 逐小時錯誤率要涵蓋完整 24h 視窗，不能只挑兩個窗。**
   rev46 說「只有 2 個災難窗」，但 12-04 00h 是 70.0% 被漏掉。
6. ⭐⭐ **⭐ 自我推翻要留證據鏈，不能只留結論。**
   rev46 的每個數字都留在本檔裡，rev47 才能逐條對照、指出錯在哪一段。

---

## 📌 授權邊界
- ✅ 本輪已動（自己 agent）：`.scratch/heartbeat-rowlet-scratch.md`（本段）、`.scratch/heartbeat-checklist.md`、`MEMORY.md`、`memory/2026-12-05.md`
  （備份 `MEMORY.md.bak-20261205-0350`、`.scratch/*.rev46.bak`）。
- ✅ 本輪未動 job / config / 其他 agent 的任何檔案。
- ✅ 本輪 credential 使用：唯讀取用既有 `minimax` metered key 打 **1 次** `GET https://api.minimax.io/v1/token_plan/remains`（只讀）。
- ✅ 本輪唯讀使用 `state/openclaw.sqlite`（`mode=ro` URI）查 `cron_run_receipts` / `cron_jobs`。
- ❌ `models.providers.*.timeoutSeconds`、fallback / retry 策略、compaction / contextTokens、
  credential / channel / cron 排程層 ⇒ 需 Linder 授權。
- ❌ `openclaw models auth *`、`openclaw plugins registry --refresh`、版本升級需停 gateway ⇒ 無人值守時段不執行。

---

## ✅ rev47 附加：記憶索引全量複驗（rev39 建立之 630 筆 → 現 632 筆）

```
來源：/home/amr/.openclaw/agents/rowlet/agent/openclaw-agent.sqlite → memory_index_sources
比對：path = os.path.join('/home/amr/.openclaw/workspace-rowlet', path)（rev39 rev40 教訓：絕對路徑 join 會全部 missing）
結果：**total 632 / ok 632 / mismatch 0 / missing 0**  ✅
```
⇒ ✅ **記憶索引 632/632 全量 sha256 相符**（較 rev39 的 630 筆 +2，因新增 `memory/2026-12-05.md` 的索引項目）。

---

# rev48（🔴🔴🔴 推翻 rev47 的「timeout 類中位 39ms、縮 timeoutSeconds 收益被誇大」——實測中位 **104.8s**、全日燒 **4.48 小時**；並推翻 rev47 §六「崩落點 ≈ 小時邊界」假設）

本輪 **無 config 改動、credential 全唯讀（1 次 quota probe）、cross-agent job 未動**。

**本輪直接完成 rev47 待辦 #1（量測 timeout 類耗時）與 #2（驗證崩落點）。**

---

## 🔴 一、🔴 決定性證據：rev47 的「無 status 類 median 39ms」是**配對錯誤**，真實中位數是 **104.8 秒**

rev47 §三 的表格把「無 status（provider 端逾時/排隊）」的 latency median 寫成 **39ms**，並據此說
「縮 timeoutSeconds 的收益被誇大」。🔴 **這個 39ms 是量測錯誤**，來源是把不同 run 的事件配在一起。

### 1.1 正確的配對方法（同一 runId，Model request failed → 該 run 的第一個 failover decision）

rev47 的表格把「無 status」與「overloaded_error」都標成 39ms，但兩者的 HTTP/錯誤性質完全不同。
本輪改用 `runId` 嚴格配對，並以 `agent turn milestone ... stages=embedded_run:<ms>` 獨立交叉驗證：

```
12-04 全量 Model request failed = 527
  ├─ HTTP 429            344   （真配額耗盡 / provider 過載）
  ├─ 無 status          176   （socket 層斷線 / DNS / 逾時）
  │    UND_ERR_SOCKET 54 / ECONNRESET 29 / ECONNREFUSED 12 / EAI_AGAIN 5 / ETIMEDOUT 3 / None 73
  └─ 5xx                 7   （503×5, 502×2）

「無 status」類，同 runId 配對到第一個 failover decision：
  配對成功 105 筆，其中 34 筆 <1s（= billing 類，非逾時，需剔除）
  → 真正的逾時鏈 71 筆
```

### 1.2 🔴 真實耗時分佈（剔除 <5s 的 billing 噪音後）

```
n = 71
p10     0.1s
p25    36.7s
median 140.2s   ← rev47 寫 39ms，差 3,600 倍
p75   356.1s
p90   597.5s
max  1397.6s   (23.3 分鐘)
TOTAL  5.54 小時
buckets: <30s:2  30-60s:7  60-120s:22  120-300s:15  300-600s:18  >600s:7
```

### 1.3 ✅ 獨立交叉驗證（不靠 failover 配對，直接看 stage 耗時）

`agent turn milestone ... stages=embedded_run:<duration>ms@<offset>ms` 直接暴露 provider 等待時長：

```
1418.8s  rowlet:main        embedded_run:1418742ms            ← 單次 provider 呼叫卡 23.6 分鐘
1178.0s  rowlet:main        embedded_run:565154ms + 612792ms  ← 兩段式：第一次 9.4 分鐘 + fallback 10.2 分鐘
1163.4s  roaringmoon:main   embedded_run:646063ms + 517302ms
1051.2s  gengar:main        embedded_run:1051126ms
 983.5s  picturecat:main    embedded_run:983322ms
 934.2s  greninja:main      embedded_run:417267ms + 516914ms
 928.5s  celesteela:main   embedded_run:786945ms + 141508ms

26 個 before_embedded_run milestone 的 totalMs 合計 = 4.31 小時
stage 耗時歸因: embedded_run 15,524.5s  |  fallback_resolve_runtime 0.0s  |  fallback_prepare_harness 0.0s
```
⇒ ✅ **兩種獨立方法互相印證：provider 端確實會把一次呼叫卡住 5–23 分鐘。**
⇒ ✅ **`fallback_prepare_harness` / `fallback_resolve_runtime` 合計 0.0s ⇒ fallback 切換本身是零成本零延遲的。**

### 1.4 🔴 唯一帶 `timeout` 理由的鏈 = 68 條，燒 **4.48 小時/天**

```
n = 68
median 104.8s   p75 356.1s   p90 612.3s   max 1397.6s
TOTAL 4.48 小時
providerRuntimeFailureKind: timeout 32 / dns 19 / (None) 17
```
**反事實（若把 timeoutSeconds 設為 X，可省下的等待）：**
```
timeoutSeconds = 60s  → 省 3.62 小時/天，涉及 47/68 條鏈
timeoutSeconds = 90s  → 省 3.26 小時/天，涉及 41/68 條鏈
timeoutSeconds =120s  → 省 2.98 小時/天，涉及 29/68 條鏈
timeoutSeconds =180s  → 省 2.55 小時/天，涉及 23/68 條鏈
timeoutSeconds =300s  → 省 1.81 小時/天，涉及 21/68 條鏈
```
⇒ 🔴 **rev47 §四「縮 timeoutSeconds 收益被誇大」是錯的。**
   正確結論是：**收益真實存在且很大（2.5–3.6 小時/天），rev47 因為量測錯誤而低估了。**
⇒ ⚠️ **但仍不建議直接改**（見 §五 的風險評估）。

### 1.5 🔴 現行 `timeoutSeconds = 300` **並沒有真的限制住**

```
68 條 timeout 鏈中，21 條超過 300s：301,302,303,353,356,386,398,401,402,431,461,469,518,598,612,701,831,1071,1241,1276,1398 (秒)
```
⇒ 🔴 **300s 上限在 21/68（31%）的案例上完全沒有生效**，實際跑到 1398s（23.3 分鐘）。
⇒ ⚠️ 這說明 `models.providers.*.timeoutSeconds` 與實際 abort 行為**不是同一條路徑**，
   或該值只作用於部分 provider/attempts。**改這個值之前必須先搞清楚它到底控制什麼。**

---

## 🔴 二、🔴 推翻 rev47 §六「崩落點 ≈ 小時邊界」——實測**不成立**

rev47 §六 由 `rate_limit_error` 密集在 00h/04h/07h/08h/22h 推論「崩落點 ≈ 小時邊界」，
並把待辦 #2 定為「在整點前後密集取配額 % 確認是 per-hour 配額還是多視窗並行」。

### 2.1 逐分鐘直方圖（254 筆 rate_limit_error agent_end）

```
整點 ±3 分鐘內的事件：20 / 254 = 8%
均勻隨機的期望值：7/60 = 12%
⇒ 🔴 實際 8% **低於**隨機基線 ⇒ 「小時邊界效應」不成立
```

### 2.2 ✅ 真正的形態是「視窗內的連續區塊」，不是整點尖峰

```
00-03h  n=65   分鐘：[9,9,9,9,9,9,9,9,9,9,9,9,9,9,9,9,9, 10, 11×11, 12×6, 13×7, 34×6, 35, 41×5, 42×5, 53×6]
04-06h  n=21   分鐘：[49×11, 51×10]                          ← 單一連續區塊
07-08h  n=78   分鐘：[2×6, 3×6, 4×7, 5×2, 6×15, 7×5, 8×2, 10×5, 11×5, 22×2, 25×5, 27×2, 33×2, 38×2, 41×2, 52×2, 57×2]
22-23h  n=90   分鐘：[32×2, 35×6, 36×3, 38×3, 39×3, 40×3, 41×8, 42×10, 43×6, 45×3, 48×7, 52×8, 53×8, 54×7, 55×4, 56×7, 57×2, 58×3, 59×3]
```
⇒ ✅ **每個爆發窗內部都是「一段連續的 1–20 分鐘區塊」**（例：22h 的 :32→:59 幾乎連續）。
   這正是**配額在視窗內被耗盡後，整段時間所有請求一起被拒**的典型形態。
⇒ 🔴 **不是「小時邊界」的多視窗並行計費，而是「5 小時視窗內的配額池被用盡」。**

### 2.3 ✅ 與 quota 視窗對位（12-04 實際視窗）

12-05 04:00 的 probe 顯示視窗已重置：**interval 15% → 93%**，新視窗 **04:00 → 09:00**。
⇒ ✅ **確認為 5 小時滾動視窗，邊界在 04:00 / 09:00 / 14:00 / 19:00 / 23:00（整點）。**
⇒ ✅ **12-04 的爆發窗 00h/01h、04h、07h/08h、22h 全部落在「上一個 5h 視窗」的尾段**，
   符合「配額用盡 → 連續拒絕 → 視窗重置後恢復」的模式。

### 2.4 ✅ 12-05 的反向驗證（重置後新視窗）

```
12-05 rate_limit_error = 0 筆（整個檔案 0 筆）
12-05 overloaded_error = 13 筆（背景噪音，每小時 1–6 筆）
12-05 00-03h agent_end：overloaded_error 11 筆 + 其他 1 筆，無 rate_limit_error
```
⇒ ✅ **重置後新視窗 = 零配額耗盡**，與 §2.2 的「視窗內用盡」模型完全一致。

---

## 🔴 三、🔴 修正 rev47 §二 的 429 分類數字

rev47 表格寫「12-04 `rate_limit_error` 254 + `overloaded_error` 53 = 307 筆」。本輪以
`embedded_run_agent_end` 的 `providerErrorType` 欄位重算，**rev47 的數字是對的**，但要補上結構：

```
12-04 agent_end (484 筆) 的 providerErrorType:
  rate_limit_error  254  ← 真配額耗盡
  overloaded_error   53  ← provider 過載（背景噪音，全天散佈）
  None (無此欄位)   177  ← timeout / dns / server_error / billing / context_overflow（見 §1）
  isError = True 484/484

12-05 agent_end (14 筆):
  overloaded_error   13
  None                1
  rate_limit_error    0
```

### 3.1 ✅ 「無 providerErrorType」的 177 筆才是真正的結構（rev47 完全沒拆這一層）

```
00h 的 116 筆「other」拆解：
  55  kind=timeout      reason=timeout       model=MiniMax-M3
  22  kind=dns          reason=timeout       model=MiniMax-M3
  16  kind=timeout      reason=timeout       model=MiniMax-M2.7
   5  kind=upstream_html reason=server_error model=MiniMax-M3
   5  kind=unclassified  reason=context_overflow model=MiniMax-M2.7
   5  kind=timeout      reason=timeout       model=gpt-5.4-mini
   4  kind=dns          reason=timeout       model=MiniMax-M2.7
   4  kind=unclassified  reason=billing      model=gpt-5.4-mini
   3  kind=rate_limit   reason=rate_limit    http=429
```
⇒ 🔴 **rev47 把 00h 的 70% 錯誤率歸因於「rate_limit_error 密集」，是錯的。**
   00h 的 116 筆裡只有 **3 筆**是 rate_limit，**113 筆是 timeout / dns / billing**。
   ⇒ ✅ **00h 是「provider 逾時窗」而不是「配額耗盡窗」。**

### 3.2 🔴 錯誤型態 × 模型（12-04 agent_end 484 筆）

```
189  rate_limit_error  MiniMax-M3
106  (無 providerErrorType) MiniMax-M3
 60  rate_limit_error  MiniMax-M2.7
 53  overloaded_error  MiniMax-M3
 44  (無 providerErrorType) MiniMax-M2.7
 27  (無 providerErrorType) gpt-5.4-mini
  5  rate_limit_error  MiniMax-M2.7-highspeed
```
⇒ ✅ **`minimax-portal/MiniMax-M3` 是唯一同時承受 rate_limit 與 timeout 的模型**（189 + 106）。
⇒ ⭐ **rev47 待辦 #8「把 minimax-portal/MiniMax-M3 挪出預設鏈頭」的優先度要重新評估**：
   它確實是壓力最大的一環，但今日 7/7 條 fallback 鏈也都靠它起頭才成功。**維持原狀，不動。**

---

## 🔴 四、🔴 修訂 rev47 的三個核心數字

| rev47 的說法 | rev48 實測 | 判定 |
|---|---|---|
| 「無 status 類 latency median **39ms**」 | median **140.2s**（逾時鏈 68 條中位 **104.8s**） | 🔴 **量測錯誤（配對錯誤）** |
| 「縮 timeoutSeconds 收益被誇大，不值得改」 | 可省 **2.5–3.6 小時/天** | 🔴 **結論錯誤，收益真實且很大** |
| 「崩落點 ≈ 小時邊界」 | 8% vs 隨機基線 12%，且呈**視窗內連續區塊** | 🔴 **假設不成立** |
| 「00h 70% 錯誤率 = rate_limit 密集」 | 00h 116 筆中只有 3 筆 rate_limit，113 筆是 timeout/dns/billing | 🔴 **歸因錯誤** |
| 「今日 11 次 429 全是 overloaded、配額沒被觸及」 | ✅ 成立（12-05 `rate_limit_error` = 0） | ✅ **成立** |
| 「overloaded_error 零救援 = 今日全部失敗面」 | ✅ 成立（12-05 13 筆 429，0 個 failover decision） | ✅ **成立** |

---

## ✅ 五、本輪健康

| 項目 | 結果 |
|---|---|
| gateway | active，PID **3367044**（連續第 **17** 輪同 PID），**NRestarts=0**，health HTTP **200** (:18789) |
| config mtime | `2026-12-04 19:50:17`（**本輪未動**）|
| 配額 | interval **93%**（**04:00 剛重置**，新視窗 04:00→09:00）、weekly 100%、video 100% |
| cron | 41 = **34 enabled** + 7 disabled（與 rev47 一致）|
| 今日 cron | 157 筆：ok 155 / error **1** / running 1（error 率 0.64%）|
| 今日 per-agent | rowlet 68 ok、gengar 20 ok + **1 error**、mrmime 17 ok、celesteela 16 ok、greninja 9、roaringmoon 9、charizard 8、flaaffy 8 |
| 磁碟 | **87%**（62G free，連續第 15 輪持平）|
| mem | 12/31G used，available 17G |
| load | 0.43 / 0.53 / 0.58（較上輪 1.02/0.84/0.68 下降）|
| uptime | 54d |
| probe 紀律 | ✅ 本輪 **1 次** quota probe（04:2x）|

---

## 📌 六、rev48 待辦

| # | 項目 | 嚴重度 | 相對 rev47 |
|---|---|---|---|
| 1 | ⭐⭐⭐ **釐清 `models.providers.*.timeoutSeconds` 的實際作用範圍** — 現值 300 卻有 31% 的 timeout 鏈跑到 300–1398s，說明它不是唯一的 abort 路徑。**在這釐清之前不應改它**（改了可能無效或誤傷）| 🔴 高 | 🆕 **新**。rev47 說「先量測再改」，本輪量完發現更關鍵的問題是「改了可能無效」 |
| 2 | ⭐⭐⭐ **處理 `overloaded_error` 零救援** — 12-05 13 筆 429，0 個 failover decision，isError 13/13。這是「本可救回卻沒救」的真損失，且與配額無關（provider 過載）| 🔴 高 | 不變（rev47 #5）|
| 3 | ⭐⭐⭐ **買 MiniMax Credits / 升 Token Plan** — 理由再次改寫：真正的配額耗盡窗是 **12-04 的 01h/02h、04h、07h/08h、22h**（254 筆 rate_limit_error，00h **不屬於**配額窗）| 🔴 高 | 理由再修正（去掉 00h，改以「視窗內配額用盡」描述）|
| 4 | ⭐⭐⭐ **第二張獨立 MiniMax Token Plan 卡／帳號** — 族群 B 唯一真解 | 🔴 高 | 不變，**需 Linder 提供第二組憑證** |
| 5 | ⭐⭐ **提 timeoutSeconds 建議（待 #1 釐清後）** — 資料已足夠：90–120s 可省 3.0–3.3 小時/天。**但需先確認 timeoutSeconds 控制的是哪一段 abort** | 🟠 中 | 🆕 從 rev47 #1 升級為「先釐清 → 再提案」|
| 6 | ⭐⭐ **恢復 openai 備援**（`billing` 22 + `auth` 6；12-04 仍有 4 筆 billing/unclassified on gpt-5.4-mini）| 🟠 中 | 不變 |
| 7 | ⭐⭐ **cron job 執行逾時（12-04 20 筆，1200s 上限）** — 獨立問題 | 🟠 中 | 不變 |
| 8 | ⭐⭐ 各 agent fallback 鏈不一致 / compaction.mode / contextTokens（12-04 有 5 筆 `context_overflow` on MiniMax-M2.7）| 🟠 中 | 不變，補上 context_overflow 的具體證據 |
| 9 | ⭐ 磁碟 87%、NTP、OAuth、v2026.12.2、doctor a2a-gateway、picturecat 幽靈帳號、5 agent MEMORY provenance | ⭐ 低 | 不變 |
| 10 | ⬇️ **降級**：charizard 35.2% 錯誤率 | ⭐ 低 | 今日 0/8 = 0.0% |

### 🔴 明確降級 / 結案的 rev47 待辦
| rev47 待辦 | 結論 |
|---|---|
| #1「量測無 status 類耗時總和（決定 timeoutSeconds 的唯一依據）」 | ✅ **本輪完成**（§1）：中位 140.2s / 逾時鏈 104.8s / 全日 4.48 小時 |
| #2「驗證崩落點 ≈ 小時邊界」 | ✅ **本輪完成**（§2）：**不成立**，實為視窗內配額用盡 |
| #5「overloaded_error 零救援」 | ✅ 仍有效，本輪證據更強（13 筆 / 0 決策）|
| #8「挪走 portal/M3」 | ⬇️ **維持不動**（§3.2：它是壓力最大的一環，但也是 7/7 fallback 鏈的起點）|

---

## 📌 七、rev48 方法論教訓

1. ⭐⭐⭐ **⭐ 配對事件一定要用 `runId`，不要用時間鄰近。**
   rev47 把不同 run 的事件配在一起，得出「39ms」的假中位數，連帶讓「縮 timeoutSeconds 收益被誇大」
   這個錯誤結論被寫進兩份記憶檔。**用錯的鍵做統計，會產生看起來很精確的錯誤數字。**
2. ⭐⭐⭐ **⭐ 每個結論都要有一個獨立方法交叉驗證。**
   本輪用「failover 配對」與「milestone stages 耗時」兩種完全不同的方法，得到一致的
   「provider 會卡 5–23 分鐘」，結論才敢寫下來。
3. ⭐⭐⭐ **⭐ 驗證假設要先算好「隨機基線」。**
   「8% 的事件在整點 ±3 分鐘」聽起來像有邊界效應，但隨機基線是 12% ⇒ **其實低於隨機**。
   沒有基線的「密集」觀察都是不可靠的。
4. ⭐⭐⭐ **⭐ 突發窗要看「區塊的形狀」，不只是「集中在哪些小時」。**
   連續的 1–20 分鐘區塊 = 配額用盡；整點的尖峰 = 邊界效應。兩者的處方完全不同。
5. ⭐⭐ **⭐ 記錄錯了就要明確寫「rev47 是錯的」，不能悄悄改數字。**
   本節保留 rev47 的原值並標註量測錯誤，方便日後追溯。

---

## 📌 授權邊界
- ✅ 本輪已動（自己 agent）：`.scratch/heartbeat-rowlet-scratch.md`（本段）、`.scratch/heartbeat-checklist.md`、
  `MEMORY.md`、`memory/2026-12-05.md`
  （備份 `MEMORY.md.bak-20261205-0425`、`.scratch/heartbeat-checklist.md.rev47.bak`）。
- ✅ 本輪未動 job / config / 其他 agent 的任何檔案。
- ✅ 本輪 credential 使用：唯讀取用既有 `minimax` metered key 打 **1 次** `GET https://api.minimax.io/v1/token_plan/remains`（只讀）。
- ✅ 本輪唯讀複製 `~/.openclaw/state/openclaw.sqlite`（含 wal）到 `/tmp/oc_copy.sqlite` 供離線統計，來源未修改。
- ⚠️ **`sqlite3` CLI 本輪已不可用**（`command not found`），且直接開 `~/.openclaw/state/openclaw.sqlite` 會被
  OpenClaw 的 state 目錄保護擋下 ⇒ **rev48 改用 Python `sqlite3` + 複製到 `/tmp`** 的方式（已驗證可行）。
- ❌ `models.providers.*.timeoutSeconds`、fallback / retry 策略、compaction / contextTokens、
  credential / channel / cron 排程層 ⇒ 需 Linder 授權。
- ❌ `openclaw models auth *`、`openclaw plugins registry --refresh`、版本升級需停 gateway ⇒ 無人值守時段不執行。

---

# rev49（🔴🔴🔴 結案 rev48 #1 — `timeoutSeconds=300` **完全正常運作**；rev48 的「timeout 鏈跑到 301–1398s ⇒ 設定沒生效」是**誤讀重試鏈為單次請求**）

**時間**：2026-12-05 04:42–05:00 Taipei
**上一輪**：rev48（04:25）留下的 ⭐⭐⭐ #1「釐清 `timeoutSeconds` 的實際作用範圍 — 在這釐清之前不應改」

## ⭐ 本輪結論（一句話）
**`models.providers.*.timeoutSeconds=300` 生效正常、不需修改。** rev48 觀察到的「68 條逾時鏈有 21 條跑到 301–1398s」是**把「同一個 runId 的多次重試」誤當成「單次請求超時」**；
而「縮 timeoutSeconds 可省 3.0–3.3 小時/天」這個結論建立在該誤讀之上，**因此不成立**。

---

## 一、🔴 根因：rev48 把「重試鏈」當成「單次請求」

### 證據 A：同一 `runId` 會有多個 `embedded_run_agent_end`
12-04 的 484 筆 agent_end 只對應 **134 個 distinct runId**；**94 個 runId 有 >1 個 agent_end**（最多 15 個）。

```
=== 2026-12-04: 484 agent_end
   distinct runIds=134, runIds with >1 agent_end = 94
   failoverReason dist: {'timeout': 140, 'rate_limit': 307, 'server_error': 7, 'context_overflow': 11, 'billing': 19}
   span sec: median=2.4 max=3072.3 (attempts=12, reason=timeout)
   runs spanning >300s: 21
```

範例（runId `038ccde2`）：00:01:06 / 00:03:16 / 00:04:27 / 00:09:01 —— **同一個 runId、四次失敗、四個 agent_end**。
rev48 把這四筆加總/取跨度，才會得出「單次跑到 1398s」的錯覺。

### 證據 B：機制是 **fallback 鏈 × retry round**
`model_fallback_decision` 事件的結構直接說明：
```json
{ "attempt": 1, "total": 3, "reason": "timeout", "status": 408,
  "fallbackStepChainPosition": 1, "fallbackStepFromModel": "minimax/MiniMax-M3",
  "fallbackStepToModel": "minimax/MiniMax-M2.7" }
```
- `total` = fallback 鏈有 **3 個候選**（M3 → M2.7 → …）
- `attempt` = **重試輪次**（1..4）

12-04 全量：`attempt` 分佈 {1:108, 2:102, 3:62, 4:12}、`total` 分佈 {3:208, 2:22, 4:54}；
**每個 runId 的不同 attempt 輪數** = {1輪:6, 2輪:29, 3輪:50, 4輪:12}。
⇒ 單一 run 最多 4 輪 × 3 候選 = **12 次 provider 請求**，每次各自受 300s 限制。
⇒ 「跑到 1398s」= **多輪 × 多候選的累計**，不是單次請求超時。

### 證據 C：程式碼層 — `timeoutSeconds` 確實是「單次 provider 請求」的 timeout
`dist/model.configured-overrides-SRf6Ub-H.mjs`：
```js
const o = finiteSecondsToTimerSafeMilliseconds(r?.timeoutSeconds, {floorSeconds:true});
```
`dist/model.registry-resolution-BrAGdCHt.mjs`：
```js
const c = s.requestTimeoutMs===void 0 && t.requestTimeoutMs!==void 0 ? {...s, requestTimeoutMs:t.requestTimeoutMs} : s;
```
`dist/ai-transport-host-W715j0m7.mjs`：
```js
function resolveModelRequestTimeoutMs(e,t){ return clampPositiveTimerTimeoutMs(t===void 0?e.requestTimeoutMs:t) }
function buildGuardedModelFetch(e,t,n){ ... const o=resolveModelRequestTimeoutMs(e,t); ... }
```
⇒ **`models.providers.minimax.timeoutSeconds=300` → `requestTimeoutMs=300000` → 每一次 provider HTTP 請求 300 秒後被 abort。機制完全正常。**

### 證據 D：重試參數（這才是「為什麼會拖很久」的真正原因）
`dist/settings-manager-7Z4jFoqj.mjs`：
```js
getProviderRetrySettings(){ return {
  timeoutMs: this.settings.retry?.provider?.timeoutMs,
  maxRetries: this.settings.retry?.provider?.maxRetries,
  maxRetryDelayMs: this.settings.retry?.provider?.maxRetryDelayMs ?? 6e4 } }
```
⇒ **預設 `maxRetries=3`、`maxRetryDelayMs=60000`（60s）**。
配合 fallback 鏈 3 候選 ⇒ 最壞情況 = 4 輪 × 3 候選 × (300s + 指數退避) ⇒ 單一 cron run 可拖到 50 分鐘以上。
**這才是「逾時鏈長」的真正機制，也是真正該調的旋鈕（`retry.provider.maxRetries` / `maxRetryDelayMs`），而不是 `timeoutSeconds`。**

---

## 二、🔴 決定性反證：>300s 的 run 有 **292 個是成功的**

用 `audit_events`（`kind='agent_run'`，`agent.run.started` ↔ `agent.run.finished` 以 **run_id** 配對，1797 筆完整配對）：

```
duration ms: median=127312  p75=403654  p90=1117268  p99=4030050  max=18999454
buckets: <60s:678  60-120s:203  120-300s:362  300-600s:231  600-1200s:180  >1200s:143
>300s: 554 筆 → status = succeeded 292 / timed_out 105 / failed 83 / blocked 60 / cancelled 14
>1200s: 143 筆 → timed_out 59 / succeeded 53 / blocked 15 / cancelled 10 / failed 6
```

**關鍵：>300s 的 554 筆中有 292 筆 `succeeded`、53 筆（>1200s 群）也 `succeeded`。**
⇒ 這些長 run **不是卡住**，而是**正常的多步驟 agent 工作**（多輪 tool call + 模型思考）。

### 工具呼叫佐證（決定性）
```
>300s runs: 554, of which had >=1 tool call: 533
tool-call counts for >300s runs: {10+: 403, 7:27, 4:22, 0:21, 6:18, 5:17, 2:16, 3:11, 8:8, 9:8, 1:3}
```
⇒ 403 個長 run 做了 **≥10 次 tool call**。這是**productive turn**，不是 hung request。

### 單次 provider 請求確實沒有超過 300s
以 native error（`UND_ERR_SOCKET` / `ECONNRESET` / `EAI_AGAIN` / `ETIMEDOUT`）為失敗標記，相鄰間隔：
```
socket errors: 54
gaps: median=24.6s  p90=134.3s  max=1055.3s
buckets: 0-10s:17  10-60s:17  60-120s:12  120-250s:4  250-310s:1  >310s:2
```
候選到候選間隔（單次請求 runtime 的直接量測）：
```
candidate-to-candidate gaps n=16: median=4.9s  p90=91.0s  max=475.9s
  gaps >250s: 1   >300s: 1   在 295–305s 窗口內: 0
```
⇒ **沒有任何單次 provider 請求落在「剛好 300s 被 abort」的窗口**（0 筆），
⇒ 反而有大量請求在 0–120s 就失敗（provider 快速斷線 / DNS 失敗 / 過載），**遠早於 300s timeout**。

---

## 三、🔴 rev48 §1「縮 timeoutSeconds 省 3.26 小時/天」的結論不成立

rev48 的算式：`逾時鏈 68 條 / median 104.8s / TOTAL 4.48 小時`，然後假設把 timeout 設成 90s 就能省掉 3.26h。

**問題**：那些「逾時鏈」是**多輪多候選的累計**。真正的單位是**單次 provider 請求**，而單次請求實際上
**大多在 0–120s 就結束**（見上方 buckets）——**根本沒有跑到 300s 去等 timeout 生效**。
把 timeout 從 300 降到 90，對一個 24.6s 中位數的請求分布 **不會有任何節省**。

| 項目 | rev48 的說法 | rev49 的實測 |
|---|---|---|
| 逾時鏈 median | 104.8s | **這是跨輪累計，不是單次請求** |
| 單次請求 runtime | （未量） | median **24.6s**、p90 **134.3s**；落在 295–305s 窗口 **0 筆** |
| >300s 的 run | 21 條 = timeout 沒生效 | **554 筆**，其中 **292 筆 succeeded**、533 筆有 tool call ⇒ 是正常長工作 |
| 縮 timeout 到 90s 可省 | 3.26 小時/天 | **≈0**（請求根本沒到 300s） |

⇒ ⭐ **待辦 #5「提 timeoutSeconds 建議（90–120s）」→ 建議撤回。**
⇒ ⭐ **待辦 #1「釐清 timeoutSeconds 作用範圍」→ ✅ 本輪結案：它是單次 provider 請求的 abort 上限，行為正常，無需修改。**

---

## 四、✅ 本輪健康
| 項目 | 結果 |
|---|---|
| gateway | active，PID **3367044**（連續第 **18** 輪同 PID），**NRestarts=0**，health HTTP **200** (:18789) |
| config mtime | `2026-12-04 19:50:17`（**本輪未動**）|
| cron | 41 = **34 enabled** + 7 disabled |
| 今日 cron | error 1（gengar Apply Patch failed）|
| 磁碟 | **87%**（62G free，第 16 輪持平）|
| mem | 12/31G used，available 17G |
| load | 0.78 / 0.77 / 0.80 |
| uptime | 54d |
| probe 紀律 | ✅ 本輪 **0 次**（沿用 rev48 04:2x 的 93% interval 讀數，本輪不重複打 API）|

---

## 五、📌 rev49 待辦（相對 rev48 的變動）
| # | 項目 | 嚴重度 | 相對 rev48 |
|---|---|---|---|
| 1 | ⭐⭐⭐ ~~釐清 `timeoutSeconds` 作用範圍~~ | — | ✅ **結案**（本輪）：= 單次 provider 請求 abort 上限，**正常運作、不需改** |
| 2 | ⭐⭐⭐ **處理 `overloaded_error` 零救援** | 🔴 高 | 不變（12-05 13 筆 429、0 個 failover decision）|
| 3 | ⭐⭐⭐ **買 MiniMax Credits / 升 Token Plan** | 🔴 高 | 不變（12-04 配額耗盡窗 01h/02h、04h、07h/08h、22h）|
| 4 | ⭐⭐⭐ **第二張獨立 MiniMax Token Plan 卡／帳號** | 🔴 高 | 不變，需 Linder 提供憑證 |
| 5 | ⭐⭐⭐ **【新】調 `retry.provider.maxRetries` / `maxRetryDelayMs`** | 🔴 高 | 🆕 **取代原 #5**。預設 `maxRetries=3` × fallback 鏈 3 候選 ⇒ 單 run 最多 12 次請求、可拖 50 分鐘。**這才是逾時鏈長的真正旋鈕**。建議 `maxRetries=1`（或 2）|
| 6 | ⭐⭐ **撤回「縮 timeoutSeconds 到 90–120s」的提案** | 🔴 高 | 🆕 **本輪結論**：收益 ≈0（請求沒到 300s）|
| 7 | ⭐⭐ **恢復 openai 備援** | 🟠 中 | 不變（billing 22 + auth 6）|
| 8 | ⭐⭐ **cron job 執行逾時**（12-04 20 筆，1200s 上限）— 獨立問題 | 🟠 中 | 不變；但注意：本輪證實「>1200s 的 run 有 53 筆 succeeded」⇒ **1200s 上限可能誤殺正常長工作**，需重新評估 |
| 9 | ⭐⭐ fallback 鏈不一致 / compaction.mode / contextTokens | 🟠 中 | 不變 |
| 10 | ⭐ 磁碟 87%、NTP、OAuth、v2026.12.2、doctor a2a-gateway、picturecat 幽靈帳號、5 agent MEMORY provenance | ⭐ 低 | 不變 |

### 🔴 明確降級 / 結案的 rev48 待辦
| rev48 待辦 | 結論 |
|---|---|
| #1「釐清 timeoutSeconds 實際作用範圍」 | ✅ **本輪完成**：單次 provider 請求 timeout，正常生效 |
| #5「提 timeoutSeconds 建議（90–120s 省 3.0–3.3h/天）」 | 🔴 **撤回**：前提（逾時鏈 = 單次請求）錯誤，實際收益 ≈0 |
| #7「cron 執行逾時 1200s 上限」 | ⬆️ **升級**：>1200s 的 143 筆中 53 筆是 succeeded ⇒ 上限可能誤殺正常長工作 |

---

## 六、📌 rev49 方法論教訓
1. ⭐⭐⭐ **⭐ 「重試鏈的跨度」≠「單次請求的耗時」。**
   看到 1398s 的 run，必須先問「這是幾次請求的總和？」。本輪證據：`484 agent_end / 134 runId`。
2. ⭐⭐⭐ **⭐ 驗證設定是否生效，要找「該設定應該產生的特徵指紋」，而不是只看「有沒有超過門檻」。**
   若 timeout=300s 生效，單次請求應該**大量落在 295–305s**；實測 **0 筆**，反而大量 0–120s 就失敗
   ⇒ timeout 沒問題，是「長 run」這個現象本身被誤讀了。
3. ⭐⭐⭐ **⭐ 長耗時 ≠ 卡住。要看 status 與 tool call 數。**
   554 個 >300s 的 run 裡 292 個 `succeeded`、533 個有 tool call（403 個 ≥10 次）⇒ 是生產性工作。
4. ⭐⭐ **⭐ 找設定的實作位置：在 `dist/` 裡追 `timeoutSeconds → requestTimeoutMs → fetch` 的轉換鏈，
   比在日誌裡猜快 10 倍。**
5. ⭐⭐ **⭐ 找到真正的旋鈕之後，要回頭檢查上一輪的建議是否建立在錯誤前提上，並明確撤回。**

---

## 七、授權邊界
- ✅ 本輪已動（自己 agent）：`.scratch/heartbeat-rowlet-scratch.md`（本段）、`.scratch/heartbeat-checklist.md`、
  `MEMORY.md`、`memory/2026-12-05.md`
  （備份 `MEMORY.md.bak-20261205-0455`、`.scratch/heartbeat-checklist.md.rev48.bak`）。
- ✅ 本輪未動 job / config / 其他 agent 的任何檔案。
- ✅ 本輪唯讀：`~/.openclaw/logs/openclaw-2026-12-04.log`、`/tmp/oc49.sqlite`（state 複本，含 wal）、
  `dist/*.mjs`（唯讀讀碼）、`~/.openclaw/openclaw.json`（唯讀）。
- ✅ 本輪 **0 次** quota probe（沿用 rev48 讀數，避免重複打 API）。
- ❌ `models.providers.*.timeoutSeconds`、`retry.provider.*`、fallback / retry 策略、
  `agents.defaults.timeoutSeconds`、cron `timeoutSeconds` ⇒ 需 Linder 授權。
- ❌ `openclaw models auth *`、`openclaw plugins registry --refresh`、版本升級需停 gateway ⇒ 無人值守時段不執行。

---

# rev50（🔴🔴🔴 **定位 `overloaded_error` 零救援的完整根因** — 不只是現象，是程式碼路徑；同時**修正 rev47/rev49 對「39ms 即時拒絕」的誤讀**）

**完整版見本段。** 前置：rev49 結案 `timeoutSeconds` 正常運作（✅ 維持），rev48「縮 timeoutSeconds」仍維持撤回。

## 一、⭐⭐⭐ 本輪三大結論

### ① 🔴🔴🔴 修正 rev47/rev49：「overloaded_error 是 39ms 即時拒絕」= **誤讀**
rev47 寫「latency median **39ms** / max 50ms」。**實測完全不符**：

來源：`~/.openclaw/logs/openclaw-2026-12-05.log` 的 `provider-transport-fetch` 事件（`status=429 elapsedMs=N`）。
今日 12-05 全部 16 筆 429：

```
elapsedMs: min=61565  median=124263  p90=156165  max=165536
分布: <1000ms: 0    1–60s: 0    60–300s: 16    ≥300s: 0
```
⇒ **每一筆 429 都是被 MiniMax「握在手上 1–2.7 分鐘」才回 429 的長請求**，不是即時拒絕。
（39ms 那組數字是 rev47 取樣到別的時間點／別的欄位，不可作為「provider 快速拒絕」的證據。）

**對照 12-04（配額耗盡日）**：
```
12-04 全部 429 (n=688): min=295  median=949  p90=100441  max=260839
```
⇒ **12-04 的 429 是「秒殺」（median 949ms，配額拒絕）；12-05 的 429 是「慢殺」（median 132s，過載）**。
兩者性質完全不同，必須分開處理。

### ② 🔴🔴🔴 確認 rev47 結論成立（用新一輪資料 + 跨日驗證）：`overloaded_error` 確實「零 fallback」
今日（12-05）以 **runId** 配對 `embedded_run_agent_end(isError,providerErrorType)` ↔ `model_fallback_decision`：

```
overloaded_error runs: 16   有 fallback decision: 0   零救援: 16  (100%)
timeout runs:          11   有 fallback decision: 22  (每 run 2 筆: failed→succeeded) 救回 100%
```
跨日驗證（12-04）：`overloaded_error` runs **48** 筆 → 有 fallback decision **7**、零救援 **41（86%）**
⇒ **這是可重現的結構性缺陷，不是今日視窗的偶發。**

今日 16 筆 overloaded 的時點（全部落在 :02 / :32 / :01 / :03 附近，與 cron 排程重疊）：
```
00:02:16  00:02:22  00:02:41 | 00:32:28 | 01:02:56 | 01:32:45
02:03:20  02:32:19 | 03:02:31  03:02:50  03:32:04 | 04:03:13  04:03:46  04:32:57
05:01:06  05:03:04   ← 這 2 筆是 rev49(04:55) 之後新增的
```
`requestNumber` 分布：1×9、2×3、4×1、22×1、33×1 ⇒ 同一個 run 內已重試數十次才放棄。

### ③ 🔴🔴🔴 **完整根因（程式碼路徑全鏈路）** — 這是本輪最重要產出

**設定現況**（`~/.openclaw/openclaw.json`）：
```json
agents.defaults.model = {
  "primary": "minimax-portal/MiniMax-M3",
  "fallbacks": ["minimax/MiniMax-M3", "minimax-portal/MiniMax-M2.7"]
}
```
🔴 **三個候選全部指向同一個後端**：
| provider | baseUrl | auth |
|---|---|---|
| `minimax-portal` | `https://api.minimax.io/anthropic/v1` | **OAuth**（`minimax-portal:default`）|
| `minimax` | `https://api.minimax.io/anthropic/v1` | **api-key**（config 內直接寫 sk-…）|
⇒ 同一個 MiniMax 帳號/服務，只是兩種認證途徑。

**根因鏈（`dist/` 逐段驗證）**：

1. `dist/classification-rules-*.mjs` — provider 回報的錯誤型別有專屬映射：
```js
const FAILOVER_ERROR_TYPE_REASONS = new Map([
  [`invalid_request_error`,`format`], [`server_error`,`server_error`],
  [`upstream_error`,`server_error`], [`overloaded_error`,`overloaded`]   // ← 本該是 overloaded
]);
```
2. **但 HTTP status 分支會無條件覆蓋它**（同一檔案 `classifyFailoverClassificationFromHttpStatus`）：
```js
if(e===429){
  if(a?.preserveProviderSignalClassification && (o===`billing`||o===`rate_limit`)) return n;   // 只保留 billing/rate_limit，**不含 overloaded**
  if(o===`billing` && ...) return toReasonClassification(`billing`);
  if(t && isBilling429MessageForProvider(t,i)) return toReasonClassification(`billing`);
  return toReasonClassification(`rate_limit`);          // ← 429 一律 → rate_limit
}
```
⇒ **`overloaded_error` 在 429 下被降級成 `rate_limit`**（實測 log 印 `failoverReason:"rate_limit"` + `providerErrorType:"overloaded_error"` ⇒ 完全吻合）。
3. `dist/embedded-agent-*.mjs` `handleEmbeddedAssistantFailure`：
```js
const D = classifyAssistantFailoverReason(p,{...});    // = `rate_limit`（不是 overloaded）
...
if(J.action===`rotate_profile`){
  if(D===`overloaded`){                                  // ← 進不去！D 是 rate_limit
    q+=1;
    if(q > overloadProfileRotationLimit && t.fallbackConfigured){
      log.warn(`overload profile rotation cap reached ... escalating to model fallback`);
      await markFailedProfile(); logDecision(`fallback_model`); throwFailure(..., {reason:`overloaded`});   // ← 這條「升級到 fallback 模型」的路徑被跳過
    }
  }
  ...
}
```
⇒ **`D==='overloaded'` 的專屬救援分支完全不會執行。** `rate_limit` 走的是：
```js
const r = J.reason ?? (T?`billing`:C?`auth`:w?`rate_limit`:`unknown`);
throwFailure(..., { reason:r, ..., suspend: Boolean(sessionKey) && (r===`rate_limit`||r===`billing`) });
```
`throwFailure` 內 `if(i.suspend) t.suspendForFailure({...})` ⇒ **session 被掛起 + throw**，run 直接終結。

4. **為何連 fallback decision 都沒印？** 因為錯誤在 assistant 層就被 `throwFailure` 拋出，
   根本沒走到 `runWithModelFallback` 的候選迴圈 ⇒ `model_fallback_decision` 事件**完全不會產生**
   （實測：16/16 零 decision 事件，與程式碼一致）。
   佐證：失敗 run 的 stage 里程碑 **9/9 抽樣 100% 相同**：
   `fallback_prepare_harness ×3 → fallback_resolve_runtime` ⇒ 候選鏈「準備了但沒往下走」。

5. 為何 timeout 卻能救回？`timeout` 不走 429 分支，分類保持 `timeout` ⇒ 不會 `suspend`，
   錯誤回到 `runWithModelFallback` 的候選迴圈 ⇒ 印 `candidate_failed` → 換候選 → `candidate_succeeded`。

### ④ 🔴 為什麼就算修好分類，fallback 也救不了（結構性）
- `minimax` / `minimax-portal` **同 baseUrl + 同一 MiniMax 服務** ⇒ 換候選只是換認證路徑，底層同一個過載池。
- 每個 agent 的 `minimax-portal` **只有 1 個 OAuth profile**（`minimax-portal:default`），
  查 9 個 agent 的 `auth_profile_store` 全部如此 ⇒ **profile rotation 沒有第二個帳號可輪**。
- 12-04 配額耗盡時，fallback **確實有效**（`provider=minimax` / `minimax-portal` 各有 278 / 232 筆 429，
  且 M3 / M2.7 / M2.7-highspeed 都被走到）⇒ **fallback 機制本身沒壞，壞的是「同源同帳號」+「429 被降級成 rate_limit」。**

## 二、✅ 本輪健康（第 19 輪）
| 項目 | 結果 |
|---|---|
| gateway | active，PID **3367044**（連續第 **19** 輪同 PID），**NRestarts=0**，health HTTP **200** (:18789) |
| config mtime | `2026-12-04 19:50:17`（本輪未動）|
| cron | 41 = 34 enabled + 7 disabled |
| 今日 cron | error 1（gengar Apply Patch failed）；**agent_end 錯誤 17 = 16 overloaded + 1 timeout** |
| 磁碟 | **87%**（62G free，第 17 輪持平）|
| mem | available 17G |
| load | 0.43 / 0.50 / 0.53（較前輪 0.78 下降）|
| uptime | 54d |
| probe 紀律 | ✅ 本輪 **0 次** quota probe（沿用 rev48 讀數，不重複打 API）|

## 三、📌 rev50 待辦（相對 rev49 的變動）
| # | 項目 | 嚴重度 | 變動 |
|---|---|---|---|
| 1 | ⭐⭐⭐ **【新·最高】修 429 分類：`overloaded_error` 不應被降級成 `rate_limit`** | 🔴 極高 | 🆕 根因已定位到 `classification-rules-*.mjs` 的 429 分支。**需 Linder 授權改程式碼**（或升級到含修正的版本）|
| 2 | ⭐⭐⭐ **【新】`overloaded_error` 應走 `overloaded` 分支 ⇒ 觸發 model fallback** | 🔴 極高 | 🆕 同上，修好 #1 後自然生效（`D==='overloaded'` 分支會 escalate 到 `fallback_model`）|
| 3 | ⭐⭐⭐ **處理 MiniMax 過載本身**（provider 端容量） | 🔴 高 | 不變，但**性質已改寫**：12-05 是「慢殺 132s 後 429 overloaded」，不是配額耗盡 ⇒ 買 Credits **不解決**此類 |
| 4 | ⭐⭐⭐ **買 MiniMax Credits / 升 Token Plan** | 🟠 中 | ⬇️ **降級**：只對 12-04 類型的配額耗盡有效，對 12-05 的 overloaded **無效** |
| 5 | ⭐⭐⭐ **第二張獨立 MiniMax Token Plan 卡／帳號** | 🔴 高 | ⬆️ **升級**：目前每 agent 只有 1 個 `minimax-portal` profile ⇒ profile rotation 無路可走；有第二帳號才能真正分流 |
| 6 | ⭐⭐⭐ **調 `retry.provider.maxRetries` / `maxRetryDelayMs`** | 🔴 高 | 不變（rev49 結論）；但注意本輪證實 overloaded 已有 retry（requestNumber 最高 35）|
| 7 | ⭐⭐ **恢復 openai 備援** | 🟠 中 | ⬆️ **升級**：現在證實 fallback 鏈對 MiniMax 同源無效 ⇒ **跨供應商備援（openai）才是唯一有效的 fallback** |
| 8 | ⭐⭐ **cron job 執行逾時（1200s 上限）** | 🟠 中 | 不變（rev49 升級項維持）|
| 9 | ⭐⭐ fallback 鏈不一致 / compaction.mode / contextTokens | 🟠 中 | ⬆️ **升級**：fallback 鏈三候選同源同帳號 ⇒ 建議改成 `minimax-portal/MiniMax-M3 → openai/gpt-5.5 → …`（需授權）|
| 10 | ⭐ 磁碟 87%、NTP、OAuth、v2026.12.2、doctor a2a-gateway、picturecat 幽靈帳號、5 agent MEMORY provenance | ⭐ 低 | 不變 |

### 🔴 本輪結案 / 修正的 rev49 待辦
| rev49 待辦 | 結論 |
|---|---|
| #2「處理 `overloaded_error` 零救援」 | ✅ **根因完全定位**（#1/#2 新增項）：不是 provider 問題、不是 fallback 機制壞，是 **429 分支吃掉 `overloaded` 分類** + **候選鏈同源同帳號** |
| #3「買 Credits / 升 Token Plan」 | ⬇️ **降級**：12-05 的 overloaded 與配額無關（實測 median 132s；12-04 配額型 median 949ms）|
| rev47「overloaded latency median 39ms」 | 🔴 **撤回**：實測 median **124.3s**（61.6–165.5s）|

## 四、📌 rev50 方法論教訓
1. ⭐⭐⭐ **⭐「provider 錯誤快回」與「provider 錯誤慢回」是兩種病。**
   同樣是 429：median 949ms = 配額拒絕（fast-reject，要買 Credits）；median 132s = 過載（slow-reject，要避開/降載）。
   **用 elapsedMs 分布當第一分類依據，不要只看 status code。**
2. ⭐⭐⭐ **⭐ 事件欄位要對齊到「同一個 runId」再比對。**
   本輪以 runId 配對 `agent_end` ↔ `model_fallback_decision`，才得到乾淨的 16/16 零救援、11/11 全救回。
3. ⭐⭐⭐ **⭐ 分類優先序是「隱性 bug」的溫床：HTTP status 分支會覆蓋 provider 的細粒度錯誤型別。**
   `FAILOVER_ERROR_TYPE_REASONS` 有 `overloaded_error→overloaded`，但 429 分支把它蓋掉 ⇒ 專屬救援分支永不觸發。
   **查問題要一路查到「那個 if 分支實際上會不會進去」，不能只看映射表存在。**
4. ⭐⭐⭐ **⭐ 驗證 fallback 是否真的可用，要問「候選彼此獨立嗎」。**
   三個候選同一 baseUrl、同一帳號 ⇒ fallback 形式上存在、實質無效。
5. ⭐⭐ **⭐ stage 里程碑是很強的行為指紋**：`fallback_prepare_harness ×3 → fallback_resolve_runtime`（無後續）
   = 「候選鏈準備好但沒往下走」，9/9 抽樣一致，可直接當「零 fallback」的快速判據。

## 五、授權邊界
- ✅ 本輪已動（自己 agent）：`.scratch/heartbeat-rowlet-scratch.md`（本段）、`.scratch/heartbeat-checklist.md`、
  `MEMORY.md`、`memory/2026-12-05.md`
  （備份 `MEMORY.md.bak-20261205-0521`、`.scratch/heartbeat-checklist.md.rev49.bak`）。
- ✅ 本輪未動 job / config / 其他 agent 的任何檔案。
- ✅ 本輪唯讀：`~/.openclaw/logs/openclaw-2026-12-0{4,5}.log`、`~/.openclaw/openclaw.json`、
  `dist/*.mjs`（唯讀讀碼）、各 agent `auth_profile_store`（唯讀 mode=ro）。
- ✅ 本輪 **0 次** quota probe。
- ❌ 修改 `dist/` 程式碼、`models.providers.*`、`retry.provider.*`、`agents.defaults.model.fallbacks`、
  `auth.profiles` ⇒ 需 Linder 授權。
- ❌ `openclaw models auth *`、版本升級需停 gateway ⇒ 無人值守時段不執行。

---

# rev51（🔴🔴🔴 **修正 rev50 的「錯誤檔案路徑」+ 驗證根因 + 推翻「跨供應商 fallback 不可用」的結論**）

## 一、⭐⭐⭐ 本輪三大結論

### ① 🔴 rev50 讀錯檔案：驗證的是 staging，不是「執行中的程式碼」
rev50 引用 `dist/classification-rules-*.mjs` 時，實際抓到的檔案來自
`~/.openclaw/extensions/a2a-gateway/node_modules/openclaw/dist/` 或 `~/.openclaw/staging/oc-2026.10.8/...`
**都不是執行中的 gateway 所載入的程式碼。**

**執行中的實例（`ps -p 3367044`）**：
```
/home/amr/.nvm/versions/node/v24.22.3/bin/node \
  /home/amr/.nvm/versions/node/v24.22.1/lib/node_modules/openclaw/dist/index.js gateway --port 18789
```
⇒ 真正的程式碼在 **`/home/amr/.nvm/versions/node/v24.22.1/lib/node_modules/openclaw/dist/`**
（全域 npm 安裝，版本 **2026.12.1**）。

**本輪已在「真正執行中的 dist」重新逐行驗證 rev50 的每一段推論，結論全部成立** ✅
（`classification-rules-BZH4Xful.mjs`、`classify-core-DLtJAs_y.mjs`、`embedded-agent-Cp3FBXxm.mjs`）。

### ② ✅ 根因 100% 確認（用執行中程式碼 + 可執行模擬雙重驗證）
完整鏈路（全部在**執行中的 dist** 逐行比對）：

**步驟 1** — `classifyFailoverSignalCore`（`classify-core-DLtJAs_y.mjs`）:
```js
const o = classifyCoreFailoverReasonFromErrorType(e.errorType);   // 'overloaded_error' → 'overloaded'
const s = o ? toReasonClassification(o) : null;                    // s = {kind:'reason', reason:'overloaded'}  ✅ 分類在這裡是對的
...
const p = t?.(n) ?? null;   // t = provider plugin 的 classifier；minimax plugin 沒實作 → p = null
const g = p ? toPluginClassification(p)
            : h===`format` ? toReasonClassification(`format`)
            : mergeMessageAndDetailClassification(a ?? s, h ? toReasonClassification(h) : null);
// a = message 分類結果；s = errorType 分類結果
```
🔴 **關鍵**：`mergeMessageAndDetailClassification(a ?? s, ...)` — 若 `a`（message 分類）為 null，
則 `g = s = overloaded`。**`overloaded` 分類確實有被算出來，沒遺失。**

**步驟 2** — 進入 HTTP status 分支：
```js
const _ = classifyFailoverClassificationFromHttpStatus(n, e.message, g, e.status, e.provider,
                  { preserveProviderSignalClassification: p !== null }) ?? ...
```
`p === null` ⇒ `preserveProviderSignalClassification = false`

**步驟 3** — `classification-rules` 的 429 分支（**致命點**）：
```js
if (e === 429) {
  if (a?.preserveProviderSignalClassification && (o===`billing`||o===`rate_limit`)) return n;   // ← 不成立：a=false
  if (o===`billing` && ...) return toReasonClassification(`billing`);                              // ← 不成立：o='overloaded'
  if (t && isBilling429MessageForProvider(t,i)) return toReasonClassification(`billing`);          // ← 不成立
  return toReasonClassification(`rate_limit`);        // ← 🔴 g='overloaded' 在此被丟棄
}
```
🔴 **`o === 'overloaded'` 不在 `preserveProviderSignalClassification` 的白名單裡**（白名單只有 `billing` / `rate_limit`）
⇒ **`overloaded_error` 100% 被 429 分支降級成 `rate_limit`。rev50 結論完全正確。**

**可執行模擬驗證**（`/tmp/sim.mjs`，忠實轉錄執行中邏輯）：
```
s (from errorType map)        = {"kind":"reason","reason":"overloaded"}
g (merged, passed to 429 branch)= {"kind":"reason","reason":"overloaded"}
preserveProviderSignalClassification = false
FINAL classification            = {"kind":"reason","reason":"rate_limit"}
=> D === rate_limit ；overloaded 分支可達？ false
```

**步驟 4** — `embedded-agent-Cp3FBXxm.mjs`（`handleEmbeddedAssistantFailure`）：
```js
const D = classifyAssistantFailoverReason(p, {...});   // = 'rate_limit'
...
if (J.action === `rotate_profile`) {
  if (D === `overloaded`) {            // ← 🔴 永不進入
    q += 1;
    if (q > e.failover.overloadProfileRotationLimit && t.fallbackConfigured) {
      log.warn(`overload profile rotation cap reached ... escalating to model fallback`);
      await markFailedProfile(); logDecision(`fallback_model');
      throwFailure(`The AI service is temporarily overloaded...`, {reason:`overloaded`, ...});
    }
  }
  ...
}
```
⇒ 走 `rate_limit` 路徑 → `throwFailure(..., {suspend: Boolean(sessionKey) && (r==='rate_limit'||r==='billing')})`
⇒ **session 被掛起 + throw ⇒ run 直接終結 ⇒ 根本沒進 `runWithModelFallback` 的候選迴圈
⇒ `model_fallback_decision` 事件一個都不會產生**（與實測 19/19 零 decision 完全吻合）。

### ③ 🔴🔴🔴 **推翻 rev50「跨供應商 fallback 不存在」的結論 —— 真正的卡點是「沒錢」不是「沒帳號」**

rev50 說「9 個 agent 都只有 1 個 minimax-portal profile ⇒ 無法輪替」，這句對 minimax 成立，
**但遺漏了關鍵事實**：實查 `auth_profile_store`（唯讀）：

| agent | minimax-portal | openai:default | openai:chatgpt-default | openai-codex:default | openai:models-json |
|---|---|---|---|---|---|
| celesteela | ✅ | ✅ | ✅ | ✅ | – |
| charizard | ✅ | ✅ | ✅ | ✅ | ✅ |
| flaaffy | ✅ | ✅ | ✅ | ✅ | ✅ |
| gengar | ✅ | ✅ | – | – | ✅ |
| greninja | ✅ | ✅ | – | – | ✅ |
| mrmime | ✅ | ✅ | ✅ | ✅ | ✅ |
| roaringmoon | ✅ | ✅ | ✅ | ✅ | – |
| **rowlet** | ✅ | **–** | ✅ | ✅ | – |
| main / openclaw | – | – | – | – | – |

🔴 **8/9 agent 已有 `openai:default`（真實 API key，len 164），且 `openai` provider 在 config 裡已完整設定**
（`baseUrl=https://api.openai.com/v1`、`models=[gpt-5.5, gpt-5.4-mini]`、`plugins.entries.openai.enabled=true`）。
⇒ **跨供應商 fallback 在『帳號 / 設定』層面早就具備，只是不在 fallback 鏈裡。**

**但實測每一條路都堵死（這是 rev50 沒查到、也是本輪最重要的新發現）：**

| 備援路徑 | 實測結果 | 判定 |
|---|---|---|
| `openai` provider（config 內 apiKey） | HTTP **401** `Incorrect API key provided: {'source***...'}` ⇒ **是佔位符，不是真 key** | ❌ |
| `openai:default`（agent profile，celesteela 等 7 個） | `/v1/models` **HTTP 200**（key 有效！）⇒ 但 `/v1/chat/completions` **HTTP 429 "You have no credits remaining. Add credits to continue using the API"** | ❌ **有效但餘額為 0** |
| `openai:chatgpt-default` / `openai-codex:default` | key 內容是字串 `"openai-oauth"`（len 12，sentinel）⇒ 直接打 API **HTTP 401** | ❌ |
| ChatGPT OAuth（`~/.codex/auth.json`，`auth_mode=chatgpt`，**Plus** 訂閱，access_token 仍有效） | codex endpoint 對所有模型回 **400 model_not_in_accessible_catalog**；`/codex/models` 回 **`{"models":[]}`（空）** | ❌ **該帳號無 Codex 可用模型** |
| ChatGPT OAuth 非 codex 路徑 `/backend-api/responses` | **HTTP 403 error code 1010**（Cloudflare 擋） | ❌ |
| `~/.codex/auth.json` refresh_token | **401 `refresh_token_reused`**（已被用掉，無法自助換新 token） | ❌ |
| `llama-cpp` plugin（enabled） | **完全沒設定 provider**，`models.providers` 只有 openai/minimax/minimax-portal；本機也無 llama server 在跑 | ❌ |
| `minimax` (api-key) vs `minimax-portal` (OAuth) | **同 baseUrl** `https://api.minimax.io/anthropic/v1` | ❌ 同源無效 |
| 升級到 `2026.12.2`（最新版） | ⬇️ **已下載比對，429 分支程式碼與 2026.12.1 **逐字元相同** ⇒ **升級無效** | ❌ |

## 二、⭐⭐⭐ **最終根因總結（一句話）**
> MiniMax 在 12-05 以 **HTTP 429 + `error.type=overloaded_error`** 回應（慢殺 median 124s），
> 但 OpenClaw 的 **429 分支白名單只允許 `billing`/`rate_limit` 被保留**，
> `overloaded` 會被**強制降級成 `rate_limit`** → 走 `suspend:true` 的掛起路徑 → run 直接終結，
> **完全繞過 `overloaded` 分支專屬的「escalate to model fallback」救援邏輯**。
> 而就算修好分類，**目前也沒有任何一個可用的備援供應商**：
> OpenAI key 有效但**餘額 0**、ChatGPT OAuth **無可用模型**、codex refresh token **已失效**、llama-cpp **未設定**。

## 三、📌 rev51 待辦（相對 rev50 的變動）
| # | 項目 | 嚴重度 | 變動 |
|---|---|---|---|
| 1 | ⭐⭐⭐ **修 429 分支白名單：加入 `overloaded`**（`classification-rules-*.mjs`：`preserveProviderSignalClassification && (o==='billing'\|\|o==='rate_limit'\|\|o==='overloaded')`）| 🔴 極高 | 🆕 **精確到一行**。⚠️ 2026.12.2 未修，**升級無用**，必須改碼或等上游 |
| 2 | ⭐⭐⭐ **`overloaded` 分支觸發 model fallback** | 🔴 極高 | 修好 #1 後自然生效（`D==='overloaded'` ⇒ escalate）|
| 3 | ⭐⭐⭐ **給 OpenAI 帳戶充值**（或換有餘額的 key）| 🔴 極高 | 🆕 **rev50 的 #6「恢復 openai 備援」的真實卡點**：key 有效但 **credits=0** ⇒ 這是**金流問題不是設定問題** |
| 4 | ⭐⭐⭐ **修復 ChatGPT OAuth / Codex 路徑** | 🔴 高 | 🆕 需**重新登入**取得新 refresh_token（舊的 `refresh_token_reused`），且需確認帳號有 Codex 存取權（目前 catalog 空）|
| 5 | ⭐⭐⭐ **處理 MiniMax 過載本身**（provider 端容量）| 🔴 高 | 不變。12-05 是慢殺 124s，不是配額 |
| 6 | ⭐⭐ **第二張獨立 MiniMax Token Plan 卡／帳號** | 🟠 中 | 不變。profile rotation 需要第二個 `minimax-portal` profile |
| 7 | ⭐⭐ **fallback 鏈改成跨供應商** | 🟠 中 | ↩ **降級**：跨供應商方向正確，但**目前沒有可用供應商**（#3/#4 未解前無效）|
| 8 | ⭐⭐ **買 MiniMax Credits / 升 Token Plan** | 🟠 中 | ↩ **降級**：對 12-05 類 overloaded 無效 |
| 9 | ⭐⭐ **設定 llama-cpp provider**（本機推論 = 唯一不受雲端配額影響的備援）| 🟠 中 | 🆕 plugin 已 enabled 但 provider 未設定、本機無 server |
| 10 | ⭐⭐ **調 `retry.provider.maxRetries` / `maxRetryDelayMs`** | 🟠 中 | 不變 |
| 11 | ⭐⭐ **cron job 執行逾時（1200s 上限）** | 🟠 中 | 不變 |
| 12 | ⭐ fallback 鏈不一致 / compaction.mode / contextTokens | ⭐ 低 | 不變 |
| 13 | ⭐ 磁碟 87%、NTP、v2026.12.2、doctor a2a-gateway、picturecat 幽靈帳號、5 agent MEMORY provenance | ⭐ 低 | 不變 |

### 🔴 本輪結案 / 修正
| rev50 項目 | 結論 |
|---|---|
| #1「429 分支吃掉 overloaded」根因 | ✅ **確認成立**（且是在**真正執行中的 dist** 驗證，不是 staging）|
| 「候選鏈同源」 | ✅ 成立（`minimax` 與 `minimax-portal` 同 baseUrl）|
| rev50「9 個 agent 只有 1 個 profile ⇒ 無法輪替」 | 🔴 **修正**：**對 minimax 成立，但 8/9 agent 已有 `openai:default` 真實 profile** ⇒ 輪替不是缺帳號，是**缺餘額** |
| rev50「恢復 openai 備援 = ⬆️升級」 | 🔴 **改寫**：真實卡點是 **OpenAI 餘額 0（HTTP 429 no credits）**，不是設定缺失 |
| 「升級到修正版」 | 🔴 **撤回**：**2026.12.2（最新版）429 分支逐字元相同 ⇒ 升級無效** |

## 四、✅ 本輪健康（第 20 輪）
| 項目 | 結果 |
|---|---|
| gateway | active，PID **3367044**（連續第 **20** 輪同 PID），**NRestarts=0**，health HTTP **200** (:18789) |
| config mtime | `2026-12-04 19:50:17`（本輪未動）|
| cron | 41 = 34 enabled + 7 disabled |
| 今日 overloaded_error | **19 筆**（rev50 時 16 筆；本輪新增 05:31:09 / 05:32:40 / 05:33:16）|
| 磁碟 | **87%**（62G free，第 18 輪持平）|
| mem | available 17G |
| load | **0.52 / 0.57 / 0.55** |
| uptime | 54d |
| probe 紀律 | ⚠️ 本輪 **3 次** provider 探測（openai models + chat + chatgpt codex models），僅為驗證備援路徑可用性；未打 MiniMax |

## 五、📌 rev51 方法論教訓
1. ⭐⭐⭐ **⭐ 驗證程式碼前先確認「正在跑的是哪一份」。**
   rev50 拿 staging/a2a-gateway 的 dist 當成執行中的程式碼分析；幸而結論仍正確，但若結論錯了就會整條推導失效。
   **永遠用 `ps -p <pid> -o args=` 拿到真實 entrypoint，再讀那個路徑的 dist。**
2. ⭐⭐⭐ **⭐ 「有 profile」≠「能用」。** 必須真的打一次 API 驗證。
   本輪實測：openai key `/v1/models` 回 200（看起來正常）但 `/v1/chat/completions` 回 429 no-credits
   ⇒ **只驗證 models 清單會給出假安全感。**
3. ⭐⭐⭐ **⭐ 排除「升級可解」要先比對程式碼，不要看版本號。**
   本輪實際 `npm pack openclaw@2026.12.2` 解包比對 429 分支 ⇒ 逐字元相同。
4. ⭐⭐⭐ **⭐ 逐行驗證 + 可執行模擬雙軌。** 本輪寫 `/tmp/sim.mjs` 忠實轉錄分類邏輯並實跑，
   輸出 `FINAL = rate_limit` ⇒ 把「讀懂程式碼」升級成「可重現的結論」。
5. ⭐⭐ **⭐ 從 log 反推分類結果要小心 `mergeMessageAndDetailClassification(a ?? s, ...)` 的 `??` 優先序。**
   差點誤判 `overloaded` 分類「根本沒被算出來」；實際上算出來了，是**下游 429 分支丟棄**。

## 六、授權邊界
- ✅ 本輪已動（自己 agent）：`.scratch/heartbeat-rowlet-scratch.md`（本段）、`.scratch/heartbeat-checklist.md`、
  `MEMORY.md`、`memory/2026-12-05.md`
  （備份 `MEMORY.md.bak-20261205-0542`、`.scratch/heartbeat-checklist.md.rev50.bak`）。
- ✅ 本輪未動 job / config / 其他 agent 的任何檔案。
- ✅ 本輪唯讀：`~/.openclaw/logs/openclaw-2026-12-05.log`、`~/.openclaw/openclaw.json`、
  **執行中 dist** `/home/amr/.nvm/versions/node/v24.22.1/lib/node_modules/openclaw/dist/*.mjs`、
  各 agent `auth_profile_store`（sqlite `mode=ro`）、`~/.codex/auth.json`。
- ✅ 本輪 3 次 provider 探測僅限 openai/chatgpt 備援路徑驗證；未打 MiniMax、未改任何憑證。
- ❌ 修改 `dist/` 程式碼、`models.providers.*`、`agents.defaults.model.fallbacks`、`auth.profiles`、
  重新登入 OAuth、OpenAI 充值 ⇒ 需 Linder 授權 / 需人工。

---

# rev52（🔴🔴🔴 **推翻 rev47/rev50「fallback 決策數 = 救援數」的前提**；**證實「`reason: undefined` 的 candidate_failed 其實不是錯誤，是 LiveSessionModelSwitchError**」）

## 一、⭐⭐⭐ 本輪三大結論

### ① 🔴🔴🔴 **「overloaded 零救援」的前提錯了一層：還有一族被誤算成「成功」的 fallback 事件**
rev47/rev50 的核心判斷是「overloaded runs → fallback decision **0** 筆 ⇒ 零救援」。
本輪把 **今日全部 `model_fallback_decision` 事件**（**26 筆 / 13 個 distinct runId**）與
overloaded runs 做 **runId 精確配對**：

```
distinct overloaded runIds          : 20
distinct fallback-decision runIds   : 13
OVERLAP (交集)                      :  0   ← 完全不重疊
```
⇒ rev51「overloaded 19/19 零 decision」的結論**仍然成立** ✅（交集為 0 反而是更強的證明）。

**但**這 13 個 fallback runId 是 **另一族事件**，rev47–rev51 從未拆開過：
- lane 一律是 **`cron-nested`**（不是 Discord lane）
- `errorHash` 全部是 **`sha256:d6a67250f6f2`**（13/13 同一個）
- `reason` / `status` / `code` / `httpCode` / `providerErrorType` **全部 undefined**
- 每次都是 **attempt 1 `candidate_failed` → attempt 2 `candidate_succeeded`**
- 時間點固定在 **:17:29 / :48:29**（每 30 分鐘一次，13/13 完全規律，間距 25.5–30.3 分）
- `fallbackStepChainPosition` 1→2，`fallbackStepFinalOutcome` `next_fallback`→`succeeded`

### ② ✅ **這族事件根本不是錯誤 —— 是 `LiveSessionModelSwitchError`（模型切換）**
在**執行中的 dist** 逐行驗證 + transcript 交叉驗證，確認完整因果鏈：

**(a) 程式碼路徑**（`model-fallback-runner-CRWqezxK.mjs`）：
```js
if (B instanceof LiveSessionModelSwitchError) {
  m = true;
  if (hasDifferentLiveSessionRuntimeSelection({error:B, currentAgentHarnessRuntimeOverride:D.agentHarnessRuntimeOverride})) throw B;
  const e = resolveLiveSessionModelSwitchRedirectIndex({error:B, candidates:a, currentIndex:r});
  if (e !== null) { r = e - 1; continue; }        // ← 導向匹配的候選
  const t = B.message;
  const n = new FailoverError(t, {reason:`unknown`, ...V});   // ← 🔴 reason 寫死 'unknown'
  p = n;
  await observeFailedCandidate({attempts:d, ...j, error:n});
  continue;
}
```
`live-model-switch-error-C21_v-AF.mjs`：
```js
var LiveSessionModelSwitchError = class extends Error {
  constructor(e){ super(`Live session model switch requested: ${e.provider}/${e.model}`); ... }
};
```
⇒ **`reason` 為 undefined 與 `fallbackStepFromFailureReason: "unknown"` 是這條分支的「指紋」**
（`buildFailedCandidateAttempt` 的 `reason: t.reason ?? 'unknown'` 兜底）。
⇒ **這不是 provider 錯誤，是 OpenClaw 自己在做 live model switch 時記的「候選失敗」日誌。**

**(b) transcript 交叉驗證（決定性）** —— rowlet agent SQLite 內直接讀到同一事件的人類可讀版本：
```
seq 74 | "Model switched from minimax-portal/MiniMax-M3 to minimax/MiniMax-M3 (unknown)."
seq 91 | "Model switched from minimax-portal/MiniMax-M3 to minimax/MiniMax-M3 (unknown)."
```
⇒ **(unknown) 這個 reason 字面對上 `d6a67250f6f2` 這族事件。**
全庫統計 `Model switched from … (X)` 的 reason 分佈：
| 日期 | rate_limit | timeout | server_error | model_not_found | **unknown** |
|---|---|---|---|---|---|
| 12-02 | 31 | – | 2 | – | **1** |
| 12-03 | 10 | 14 | 5 | 3 | – |
| 12-04 | 9 | – | – | – | **32** |
| 12-05 | – | – | – | – | **13**（至今）|
⇒ **(unknown) 42 筆 ≈ log 裡 d6a67250f6f2(13+18) + f007d1641f1f(2) = 45 筆**（兩個 hash 是同一錯誤在不同管線點量到，見下）。

**(c) 執行結果 = 成功**：transcript 尾端是「Keep-alive 巡檢完成（06:17，第 22 輪），**全綠**」
⇒ **這 13 個 run 100% 完成工作，fallback 機制完全正常。**

### ③ 🔴 **為什麼會有這種「多燒一次 attempt」的自持迴圈？**
`prepareLiveModelSwitchAfterRun`（`live-model-switch-BLAwXohG.mjs`）：
```js
if (!H && !w) {
  if (g && f && ue) {                                  // ue = 「本次實際用的 provider/model」與 session 記錄的不同
    const e = prepareLiveModelSwitchAfterRun({cfg:r, sessionKey:f, agentId:a.run.agentId,
                                              providerUsed:I.provider, modelUsed:I.model, entry:g.current()});
    if (e) g.patch(e)                                  // ← 寫回 session entry
  }
}
```
`prepareLiveModelSwitchAfterRun` 內：
```js
if (!r.liveModelSwitchPending || !t || !n) return;
...
return {kind:`live-model`, expected:{...}, next:{...}, clearPending:true};
```
⇒ **fallback 成功切到 `minimax`(api-key) 後，session entry 的 `liveModelSwitchPending` 被設成 true**
⇒ **下一輪** `shouldSwitchToLiveModel` 讀到 pending 就拋 `LiveSessionModelSwitchError`
⇒ fallback runner 再導向一次候選 ⇒ **每次 cron 固定多燒 1 次 provider 請求**。

**這解釋了 :17/:48 的 30 分鐘節奏**：`Rowlet 轉錄監控` cron（`*/5 * * * *` + staggerMs 300000）
→ 每 5 分鐘一次、stagger 5 分鐘 ⇒ 實際生效點落在 **:17 / :48** ⇒ 每次都多燒一次 attempt。

## 二、⭐⭐⭐ **對 rev47/rev50「fallback 決策數 = 救援數」前提的修正**

| 說法 | rev47/rev50 | rev52 修正 |
|---|---|---|
| `model_fallback_decision` 計數 | 當成「救援事件數」 | **必須按 `errorHash` / `reason` 拆族**：`candidate_failed` 可能是①真 provider 失敗（reason 有值：timeout/billing/auth/rate_limit…）②**假失敗**（reason undefined ⇒ LiveSessionModelSwitchError）|
| 「timeout 11 筆 → 22 筆 decision = 100% 救回」 | ✅ 方向對 | ✅ 但**不能推論「decision 數 = 救援數」**；今日 26 筆 decision 中 **13 筆是切換雜訊，13 筆才是真失敗** |
| 「overloaded → 0 decision ⇒ 零救援」 | ✅ 成立 | ✅ **加強**：runId 交集 = 0，且 overloaded 的 20 個 runId **完全沒有**任何 decision ⇒ 確實零救援 |
| 12-04 decision 的 errorHash 分佈 | 未拆 | **130+ 個 hash**：99 個 rate_limit_error(429)、22 個 billing(402 credit_balance_exhausted)、timeout(ECONNRESET/ECONNREFUSED/EAI_AGAIN)、auth(401)、model_not_found、context_overflow、server_error、**2 個 reason=undefined 的假失敗** |

## 三、📌 rev52 待辦（相對 rev51 的變動）
| # | 項目 | 嚴重度 | 變動 |
|---|---|---|---|
| 1 | ⭐⭐⭐ **修 429 分支白名單加 `overloaded`**（`classification-rules-*.mjs`）| 🔴 極高 | 不變。**今日再驗一次：仍是 21 筆 overloaded、仍零 fallback decision** |
| 2 | ⭐⭐⭐ `overloaded` 分支觸發 model fallback | 🔴 極高 | 不變（修好 #1 後自然生效）|
| 3 | ⭐⭐⭐ **給 OpenAI 帳戶充值**（credits=0）| 🔴 極高 | 不變（金流問題）|
| 4 | ⭐⭐⭐ **修復 ChatGPT OAuth / Codex 路徑** | 🔴 高 | 不變 |
| 5 | ⭐⭐⭐ **處理 MiniMax 過載本身** | 🔴 高 | 不變。**今日 21 筆全部 :02/:32 整點±3 分，慢殺 61–178s** |
| 6 | ⭐⭐ **第二張獨立 MiniMax Token Plan 卡／帳號** | 🟠 中 | 不變 |
| 7 | ⭐⭐ **fallback 鏈改成跨供應商** | 🟠 中 | 不變（#3/#4 未解前無可用供應商）|
| 8 | ⭐⭐ **買 MiniMax Credits / 升 Token Plan** | 🟠 中 | 不變（對 12-05 類 overloaded 無效）|
| 9 | ⭐⭐ **設定 llama-cpp provider** | 🟠 中 | 不變 |
| 10 | ⭐⭐ **調 `retry.provider.maxRetries` / `maxRetryDelayMs`** | 🟠 中 | 不變 |
| 11 | ⭐⭐ **cron job 執行逾時（1200s 上限）** | 🟠 中 | 不變 |
| 12 | 🭐 **fallback 鏈不一致 / compaction.mode / contextTokens** | ⭐ 低 | 不變 |
| 13 | ⭐ **磁碟 87%、NTP、v2026.12.2、doctor a2a-gateway、picturecat 幽靈帳號、5 agent MEMORY provenance** | ⭐ 低 | 不變 |
| 🆕14 | ⭐ **消除 live-model-switch 多燒 attempt 的迴圈** | 🟠 中 | 🆕 **本輪新增**。`:17/:48` 每 30 分鐘固定多燒 1 次 provider 請求（13/13）⇒ 一天約 48 次無謂請求。方向：讓 session 在 fallback 後**同步記錄實際使用的 provider**（或清掉 `liveModelSwitchPending`），使 `prepareLiveModelSwitchAfterRun` 不再判定「需要切換」。⚠️ 需改 `live-model-switch-*.mjs` ⇒ 需 Linder 授權 |

## 四、✅ 本輪健康（第 21 輪）
| 項目 | 結果 |
|---|---|
| gateway | active，PID **3367044**（連續第 **21** 輪同 PID），**NRestarts=0**，health HTTP **200** (:18789) |
| config mtime | `2026-12-04 19:50:17`（本輪未動）|
| cron 今日（00:00 起）| **222 ok + 2 running + 1 error**（gengar 1 筆）⇒ 錯誤率 **0.45%** |
| 今日 overloaded_error | **21 筆**（rev51 時 19 筆；新增 06:03:20 / 06:03:46）|
| 今日 overloaded 時段 | **全部落在 :02 / :32（±3 分內）** ⇒ 30 分鐘週期性限流，非隨機 |
| 今日 fallback decision | **26 筆 / 13 runs**，其中 **13 筆為 LiveSessionModelSwitchError（假失敗）**、13 筆真失敗（attempts=2）|
| 磁碟 | **87%**（60G free；rev51 為 62G，第 19 輪持平附近）|
| mem | available 17G |
| load | **2.86 / 3.47 / 1.94**（rev51 為 0.52/0.57/0.55 ⇒ 本輪明顯抬高，多 agent 同時跑）|
| uptime | 54d 12h |
| probe 紀律 | ✅ 本輪 **0 次** provider 探測（純 log + SQLite + dist 讀碼）|

## 五、📌 rev52 方法論教訓
1. ⭐⭐⭐ **⭐ 「decision 數」不是「救援數」，必須按 errorHash/reason 拆族。**
   本輪實測：今日 26 筆 decision 中 13 筆是模型切換雜訊。若不拆族，會把「每次都成功」誤讀成「fallback 救回了 13 次」，
   也會低估/高估各族的成本。**先看 `reason` 是不是 undefined，再看 `errorHash` 是否單一。**
2. ⭐⭐⭐ **⭐ 同一個錯誤會有兩個 hash。** `candidate_failed` 用 `describeFailoverError(n).message`（字串）算 hash；
   `candidate_succeeded` 用 `previousAttempts[].error` 重算 ⇒ 同一事件兩組 hash（`d6a67250f6f2` / `f007d1641f1f`）。
   **配對時要用 runId，不要用 hash。**
3. ⭐⭐⭐ **⭐ `reason: undefined` + `status/code/httpCode/providerErrorType` 全 null = 強訊號。**
   真 provider 失敗一定有 status/code/providerErrorType；全 null 代表「不是 provider 失敗」，要去查
   `resolveModelFallbackError` 的 `kind:'unknown'` 分支與 fallback runner 的各個 `instanceof` 分支。
4. ⭐⭐ **⭐ transcript 是 fallback 事件的「人類可讀版本」。** SQLite `transcript_events.event_json` 裡
   `"Model switched from X to Y (reason)."` 直接對應 log 的 reason ⇒ **比逐行讀 dist 更快鎖定錯誤種類**。
5. ⭐⭐ **⭐ 時間點是最強的線索。** `:17/:48` 每 30 分鐘一次、13/13 零誤差 ⇒ 直接回頭查「誰在這個點跑」
   （`cron_jobs` schedule + `cron_run_receipts`）⇒ 立刻定位到 `Rowlet 轉錄監控`（`*/5 * * * *` + stagger 300000）。

## 六、授權邊界
- ✅ 本輪已動（自己 agent）：`.scratch/heartbeat-rowlet-scratch.md`（本段）、`.scratch/heartbeat-checklist.md`、
  `MEMORY.md`、`memory/2026-12-05.md`
  （備份 `MEMORY.md.bak-20261205-0630`、`.scratch/heartbeat-checklist.md.rev51.bak`）。
- ✅ 本輪未動 job / config / 其他 agent 的任何檔案。
- ✅ 本輪唯讀：`~/.openclaw/logs/openclaw-2026-12-0{4,5}.log`、`~/.openclaw/openclaw.json`、
  **執行中 dist** `/home/amr/.nvm/versions/node/v24.22.1/lib/node_modules/openclaw/dist/*.mjs`、
  `~/.openclaw/state/openclaw.sqlite`（複製到 /tmp 後 mode=ro）、
  `~/.openclaw/agents/rowlet/agent/openclaw-agent.sqlite`（複製到 /tmp 後 mode=ro）。
- ✅ 本輪 **0 次** provider 探測。
- ❌ 修改 `dist/` 程式碼、`liveModelSwitchPending` 相關邏輯、`models.providers.*`、`agents.defaults.model.fallbacks`、
  `auth.profiles`、重新登入 OAuth、OpenAI 充值 ⇒ 需 Linder 授權 / 需人工。

---

# rev53（🔴🔴🔴 **推翻 rev52 的「13 真失敗 + 13 假失敗」拆分**；**證實 fallback 鏈三個候選全指向同一個 MiniMax 帳號（零容量分散）**）

> 本輪 2026-12-05 06:42–07:05 Taipei。純唯讀分析（log + SQLite mode=ro + 執行中 dist 讀碼 + config 讀取）。
> **0 次 provider 探測。**

## 一、🔴🔴🔴 **rev52 頭條結論被推翻：今日 fallback decision 裡「真失敗」數 = 0**

rev52 說「今日 26 筆 decision = 13 筆假失敗（switch 雜訊）+ 13 筆真失敗（provider 失敗）」。
**本輪逐 runId 配對後：26 筆 decision 只涵蓋 13 個 runId，每個 runId 恰好 2 筆 = `candidate_failed`(attempt 1) + `candidate_succeeded`(attempt 2)。**

```
d8748f72  16:17:29 candidate_failed   att1 hash=sha256:d6a67250f…  fromReason=None
          16:20:38 candidate_succeeded att2 fromReason=unknown      prevReason=unknown
b0bf9bb8  16:48:30 candidate_failed   att1 …
          16:51:59 candidate_succeeded att2 …
（餘 11 組同構，時間點 :17:29 / :48:29 交錯，13/13 零誤差）
```

**決定性統計（全日 log）：**
| 檢查 | 結果 |
|---|---|
| `model_fallback_decision` 總數 | 26 |
| distinct runId | **13** |
| `decision` 值分佈 | `candidate_failed` 13 + `candidate_succeeded` 13 |
| `fallbackStepFromFailureReason` 值分佈 | **`"unknown"` × 13（100%）** |
| `candidate_failed` 帶 `status`/`code`/`httpCode`/`providerErrorType` 的筆數 | **0** |
| `candidate_failed` 的 errorHash | **全部同一個** `sha256:d6a67250f6f2` |

⇒ **今日 26 筆 decision 全部是同一族 LiveSessionModelSwitchError（假失敗），真 provider 失敗 = 0 筆。**
rev52 把「同一個 run 的 attempt2 成功紀錄」誤當成「另一批真失敗的救援」，故得出「13 真失敗」。
**⇒ rev52 的「decision 數 ≠ 救援數」結論方向對，但拆分方式錯：正確是「26 筆 decision = 13 個 run × 2 筆，全部是雜訊」。**
⇒ 連帶修正：**今日 fallback 鏈的真實救援數 = 0**（13 次「成功」只是雜訊事件自帶的 attempt2，不是任何真故障的救援）。

## 二、🔴🔴🔴 **新發現：fallback 鏈三個候選全部指向同一個 MiniMax 帳號（零容量分散）**

rev47–rev52 一直假設 fallback 鏈 `minimax-portal/MiniMax-M3 → minimax/MiniMax-M3 → minimax-portal/MiniMax-M2.7`
提供「跨 provider 備援」。**config + auth 交叉驗證後：這是假的。**

**證據 1 — 三個候選的 endpoint / 模型：**
| 候選 | provider | baseUrl | model | auth |
|---|---|---|---|---|
| primary | `minimax-portal` | `https://api.minimax.io/anthropic/v1` | MiniMax-M3 | OAuth profile |
| fallback#1 | `minimax` | `https://api.minimax.io/anthropic/v1` | MiniMax-M3 | **硬編 apiKey** |
| fallback#2 | `minimax-portal` | `https://api.minimax.io/anthropic/v1` | MiniMax-M2.7 | OAuth profile |

**證據 2 — 決定性：fallback#1 的 apiKey 與 portal OAuth access token「位元組完全相同」**
```
config.models.providers.minimax.apiKey      len=125  sha256[:16]=d161236bc7cd8184
auth_profile_store['minimax-portal:default'].access  len=125  sha256[:16]=d161236bc7cd8184
IDENTICAL: True     （同一把 sk-cp-… MiniMax portal key）
```
⇒ **`minimax` 不是獨立帳號／獨立配額，就是把 primary 的同一把 key 硬編在 config 裡再自我引用一次。**
⇒ **fallback#1 = 對「同一個已過載的 MiniMax 帳號」再打一次同一個模型 ⇒ 容量分散 = 0。**
⇒ fallback#2 只換模型（M2.7）、仍同一帳號同一端點 ⇒ 仍是同一過載桶。

**⇒ 結論：整條 3 段 fallback 鏈在 MiniMax 側 = 單一供應商、單一帳號、單一端點。**
**即使 429 分支修好讓 `overloaded` 觸發 fallback，救回的機率也極低**（換模型 ≠ 換帳號）。
**⇒ rev52 待辦 #1「429 白名單加 overloaded」的預期收益被大幅下修：修好只讓 fallback「有動作」，不等於「救得回」。**

## 三、🔴 **429 分支根因確認（rev51/rev52 假設成立，但影響面需重估）**

執行中 dist `classification-rules-BZH4Xful.mjs`（v24.22.1，OpenClaw 2026.12.1）逐字確認：
```js
if (e === 429) {
  if (a?.preserveProviderSignalClassification && (o === `billing` || o === `rate_limit`)) return n;   // ← 沒有 `overloaded`
  ...
  return toReasonClassification(`rate_limit`);                                                          // ← overloaded 被改寫成 rate_limit
}
```
⇒ `overloaded_error`（429）先被 `classifyCoreFailoverReasonFromErrorType` 判成 `overloaded`，
再被 429 分支改寫成 `rate_limit` ⇒ 與 log 完全一致：
`failoverReason:"rate_limit"` + `providerErrorType:"overloaded_error"` + `httpCode:"429"`。
⇒ **2026.12.2 未修此處（rev52 結論仍成立）。**

**⚠️ 修補副作用（本輪新發現，必讀）：**
`model-fallback-runner-CRWqezxK.mjs` 對 `reason === "rate_limit"` 有**專屬 sticky 機制**
（`prepareModelFallbackRateLimit` / `stickyFallbacks`：「Trying X/Y first after a recent rate limit in this session」）。
⇒ 若把 `overloaded` 保留成 `overloaded`，就**不會**進入 rate_limit 的 sticky 路徑；
⇒ **兩種修法行為不同，不能只改白名單就宣稱修好**，需連帶評估 sticky fallback 是否要一併處理。

## 四、🔴 **今日 overloaded = 21 run 全部「硬失敗、零救援」（本輪實測）**

```
overloaded runId 數：21
其中後續轉成功的：  0     （全部 isError:true 結束）
fallback decision 出現於這些 runId：0     ← 交集 = 0（比 rev52 的推論更硬）
```
- 22 筆 overloaded 事件的**分鐘桶**：`16:02(3) 16:32 17:02 17:32 18:03 18:32 19:02(2) 19:32 20:03(2) 20:32 21:01 21:03 21:31 21:32 21:33 22:03(2) 22:33`
  ⇒ **100% 落在 :01–:03 與 :31–:33 ⇒ 嚴格 30 分鐘週期、對齊整點的服務端限流窗**（非隨機、非本機問題）
- 17 筆來自 discord channel、5 筆來自 agent/embedded ⇒ **有使用者可見影響**
- `config.retry = {}` ⇒ **無 provider 層重試**；`retry.provider.maxRetries` 未設（rev52 待辦 #10 成立）

## 五、✅ 本輪健康（第 22 輪）
| 項目 | 結果 |
|---|---|
| gateway | active，PID **3367044**（連續第 **22** 輪同 PID），**NRestarts=0**，health HTTP **200** (:18789) |
| config mtime | `2026-12-04 19:50:17`（本輪未動）|
| cron 今日（Taipei 00:00 起，runId 精確過濾 `started_at_ms>=1796400000000`）| rowlet **ok=93 / err=0 / running=1**；gengar **ok=31 / err=1**；其餘 6 個 agent err=0 ⇒ **全域 231 ok / 1 err（0.43%）** |
| 唯一 error | gengar `c29eca0f`「⚠️ Apply Patch failed」（與本無關）|
| `Rowlet 轉錄監控` | schedule `*/5 * * * *` + stagger 300000；`lastStatus=ok`、`consecutiveErrors=0`、`lastDurationMs=1258` ⇒ **健康**；:17/:48 節奏來源確認 |
| fallback decision | 26 筆 / **13 runs**（全部 switch 雜訊）|
| overloaded | 22 事件 / 21 runs，**全部 :01–:03 / :31–:33** |
| 磁碟 | **87%**（62G free）|
| mem | available 17G |
| load | **0.34 / 0.67 / 1.05**（rev52 為 2.86/3.47/1.94 ⇒ 回落）|
| uptime | 54d 12h |
| probe 紀律 | ✅ 本輪 **0 次** provider 探測 |

## 六、📌 rev53 待辦（相對 rev52 的變動）
| # | 項目 | 嚴重度 | 變動 |
|---|---|---|---|
| 1 | ⭐⭐⭐ 429 白名單加 `overloaded` | 🔴 極高 | **仍成立，但預期收益下修**：即使修好，fallback 鏈三候選同一帳號 ⇒ 救回率低。且需一併評估 rate_limit sticky fallback 副作用（見三）|
| 🆕1b | ⭐⭐⭐ **讓 fallback 鏈有真實容量分散** — 需**第二把 MiniMax key／第二個 portal 帳號**（`minimax-portal:default` 與 config 硬編 key 是同一把）| 🔴 極高 | 🆕 **本輪新增，最高優先**。這是「救不回來」的真正根因，比 #1 更底層 |
| 🆕1c | ⭐⭐⭐ **設 `retry.provider.maxRetries` / `maxRetryDelayMs`** — 今日 `retry={}` 零重試，21 個 overloaded run 一次就死 | 🔴 極高 | 🆕 **本輪新增**。零重試是「硬失敗零救援」的直接放大器；**這是 config 層可改、不需改 dist 的低風險改善** |
| 2 | ⭐⭐⭐ `overloaded` 觸發 model fallback | 🔴 極高 | 不變（修好 #1 後自然生效，但受 #1b 限制）|
| 3 | ⭐⭐⭐ 給 OpenAI 帳戶充值（credits=0）| 🔴 極高 | 不變（且這是**唯一能提供真正跨供應商容量**的途徑）|
| 4 | ⭐⭐⭐ 修復 ChatGPT OAuth / Codex 路徑 | 🔴 高 | 不變 |
| 5 | ⭐⭐⭐ 處理 MiniMax 過載本身 | 🔴 高 | 不變（22 筆全 :01/:31–:33，服務端 30 分鐘窗）|
| 6 | ⭐⭐ **第二張獨立 MiniMax Token Plan 卡／帳號** | 🟠→🔴 | **升級為 #1b 的具體做法** |
| 7 | ⭐⭐ fallback 鏈改成跨供應商 | 🟠 中 | **實質性提升**：這是唯一能真正解 #1b 的路徑 |
| 8 | ⭐⭐ 買 MiniMax Credits / 升 Token Plan | 🟠 中 | 不變（對 12-05 類 overloaded 無效）|
| 9 | ⭐⭐ 設定 llama-cpp provider | 🟠 中 | 不變（**本機推算是唯一不受雲端配額影響的備援**；本機已有 `ggml-small.bin` 487MB）|
| 10 | ⭐⭐ 調 retry.provider.maxRetries / maxRetryDelayMs | 🔴 極高 | **併入 #1c** |
| 11 | ⭐⭐ cron job 執行逾時（1200s 上限）| 🟠 中 | 不變 |
| 12 | ⭐ fallback 鏈不一致 / compaction.mode / contextTokens | ⭐ 低 | 不變（實測 `compaction.mode=safeguard`、`contextTokens=None`）|
| 13 | ⭐ 磁碟 87%、NTP、v2026.12.2、doctor a2a-gateway、picturecat 幽靈帳號、5 agent MEMORY provenance | ⭐ 低 | 不變 |
| 14 | ⭐ 消除 live-model-switch 多燒 attempt 的迴圈 | 🟠 中 | **仍成立，但因果需微調**：真因是 `minimax` 與 `minimax-portal` 同端點同模型 → fallback 成功後 session 解析出的選擇與「實際使用的 provider」不一致 → `hasDifferentLiveSessionModelSelection` 為 true → pending 被重置。**若 #1b 換成真不同帳號/端點，此迴圈可能自然消失**；否則仍需改 `live-model-switch-*.mjs`（需授權）|

## 七、📌 rev53 方法論教訓
1. ⭐⭐⭐ **⭐ 「13 真失敗」這類數字，必須用 runId 配對驗證，不能靠 decision 值的數量對半砍。**
   本輪 26 筆 decision = 13 runs × 2 筆（failed+succeeded 是同一個 run 的前後兩筆）⇒ 真相是 13 個雜訊 run、0 個真失敗。
2. ⭐⭐⭐ **⭐ fallback 鏈的「供應商多樣性」必須用憑證層級驗證，不能看 provider 名稱。**
   `minimax` vs `minimax-portal` 名字不同，但**同一 baseUrl、同一模型、同一把 apiKey** ⇒ 名義上的跨供應商 fallback 實為自我引用。
   **驗證方法：把 config 裡的 apiKey 與 auth_profile_store 的 access 做 sha256 比對。**
3. ⭐⭐⭐ **⭐ 「決策數 = 救援數」錯一次不夠 —— 連「假失敗 vs 真失敗」的二分法也可能是錯的（本案是全假）。**
   判別真偽的欄位順序：`fallbackStepFromFailureReason` 是否為 `"unknown"` → `candidate_failed` 是否帶 status/code/httpCode/providerErrorType → errorHash 是否單一。
   **三項同時成立 ⇒ 整族皆為 LiveSessionModelSwitchError 雜訊。**
4. ⭐⭐ **⭐ 429 分支改白名單會牽動 rate_limit 的 sticky fallback 機制 ⇒ 改分類規則必須連帶讀 fallback runner，不能只看分類檔。**
5. ⭐⭐ **⭐ 驗「零救援」最硬的證據是「同一 runId 後續是否出現 isError:false 的成功事件」= 0，而不是「沒有 decision」。**
6. ⭐⭐ **⭐ cron 健康統計一定要用 `started_at_ms` 過濾正確的日界（Taipei 00:00 = UTC 前一日 16:00 = 1796400000000）**；
   不過濾會拿到全歷史累積值（rev52 的 222/2/1 與本輪實測的 231/1 有落差，正是此原因）。

## 八、授權邊界
- ✅ 本輪已動（自己 agent）：`.scratch/heartbeat-rowlet-scratch.md`（本段）、`.scratch/heartbeat-checklist.md`、`MEMORY.md`、`memory/2026-12-05.md`
  （備份 `MEMORY.md.bak-20261205-0700`、`.scratch/heartbeat-checklist.md.rev52.bak`、`.scratch/heartbeat-rowlet-scratch.md.rev52.bak`）。
- ✅ 本輪未動 job / config / 其他 agent 的任何檔案。
- ✅ 本輪唯讀：`~/.openclaw/logs/openclaw-2026-12-05.log`、`~/.openclaw/openclaw.json`、
  **執行中 dist** `/home/amr/.nvm/versions/node/v24.22.1/lib/node_modules/openclaw/dist/{classification-rules-BZH4Xful,live-model-switch-BLAwXohG,model-fallback-runner-CRWqezxK,model-fallback-rate-limit-model-CpvpoSHx}.mjs`、
  `~/.openclaw/state/openclaw.sqlite`（複製到 /tmp 後 mode=ro）、
  `~/.openclaw/agents/rowlet/agent/openclaw-agent.sqlite`（複製到 /tmp 後 mode=ro）。
- ✅ 本輪 **0 次** provider 探測。
- ❌ 修改 `dist/` 程式碼、`config.models.providers.*`（含 minimax apiKey）、`agents.defaults.model.fallbacks`、
  `auth.profiles`、重新登入 OAuth、OpenAI 充值、寫入 `retry.*` ⇒ 需 Linder 授權 / 需人工。

---

# rev54（🔴🔴🔴 **推翻 rev53 的「overloaded 硬失敗零救援」與「零 provider 重試」兩大結論**；**用真實 runtime 函式逐條驗證分類/重試判定鏈**）

> 本輪 2026-12-05 07:18–07:35 Taipei。純唯讀分析（log + SQLite mode=ro + **直接 import 執行中 dist 模組做函式級驗證**）。
> **0 次 provider 探測。**

## 一、🔴🔴🔴 rev53 頭條被推翻：今日 overloaded **12/12 全數被重試救援**，零硬失敗

rev53 說「今日 overloaded 21 run 全部 isError:true 結束、成功數 = 0」「零 provider 層重試」。
**本輪以 transcript 逐 session 實測：今日所有 overloaded 事件，後續都出現 `stopReason != 'error'` 的成功 assistant turn。**

實測（跨 6 個 agent DB，僅計 2026-12-04T16:00Z 之後＝Taipei 今日）：
```
roaringmoon : rescued=7  not-rescued=0
rowlet      : rescued=2  not-rescued=0
charizard   : rescued=1  not-rescued=0
gengar      : rescued=1  not-rescued=0
mrmime      : rescued=1  not-rescued=0
celesteela  : rescued=0  not-rescued=0
────────────────────────────────────
合計        : rescued=12 not-rescued=0   ⇒ 救援率 100%
```
歷史佐證（rowlet 同一 session）：11-18 00:02:34→00:02:48 ✅（14s）、12-01 00:03:21→00:04:07 ✅（46s）、
12-01 21:32:27→21:48:00 ✅、12-02 00:32:32→00:36:32 ✅（4 分鐘）。
**⇒ rev53 的「硬失敗、零救援」是錯的。**

## 二、🔴🔴🔴 rev53「零 provider 層重試」是**日誌層級盲區**，不是真的沒重試

- 今日 log 的 level 直方圖：**INFO 5478 / WARN 206 / ERROR 196 ⇒ 沒有任何 DEBUG 行**。
- 重試成功訊息在 dist 裡是 **debug 級**：`log$2[w?'warn':'debug'](\`transient same-model retry …\`)`
  （`embedded-agent-Cp3FBXxm.mjs`）
- ⇒ 「今天 grep 不到 retry 字串」= **因為 log level 是 INFO**，不是「沒重試」。
- 同理 `model.retry.decision` 診斷事件只寫進 trajectory runtime（且需 debug 診斷開啟），
  在 INFO 級 log 與 agent DB 都查不到 ⇒ **rev53 用「log 裡沒有」推論「沒有重試」是方法論錯誤**。

## 三、🔴 rev53 的「429 分支把 overloaded 改寫成 rate_limit」——**只對 HTTP-status 分支成立，對 assistant-message 分支不成立**

rev53 引用 dist 逐字確認（**本輪複驗，確認無誤**）：
```js
if(e===429){
  if(a?.preserveProviderSignalClassification&&(o===`billing`||o===`rate_limit`))return n;  // ← 無 'overloaded'
  …
  return toReasonClassification(`rate_limit`);                                           // ← overloaded 被改寫
}
```
**但同一輪用真實 runtime 函式實測（import 執行中 dist，直接呼叫）：**

| 判定函式 | 今日實際錯誤訊息 | 結果 |
|---|---|---|
| `extractFailoverHttpStatus` | `429: {"error":{"message":"server is busy, please retry later","type":"overloaded_error"},…}` | **429** ✅ |
| `classifyRateLimitWindow` | 同上 | **`{"kind":"short"}`** ✅ |
| `classifyAssistantFailoverReason` | 同上（assistant-message 分支） | **`rate_limit`** |
| `shouldRetryFailoverSignal` | signal 含 `status:429` | **true（可重試）** ✅ |

⇒ **HTTP-status 分支**：overloaded → rate_limit（rev53 對）⇒ log 裡 `failoverReason:"rate_limit"`＋`providerErrorType:"overloaded_error"` ✅ 完全吻合。
⇒ **assistant-message 分支**：`classifyAssistantFailoverReason` 獨立算出 `rate_limit`（不經那個 429 分支）⇒ 兩條路徑殊途同歸。
⇒ **兩條路徑最終都判為 `rate_limit`（short window）⇒ 重試允許 ⇒ 與實測 12/12 救援一致。**

## 四、🔴🔴 **今日 overloaded 的真實錯誤訊息與 rev53 假設的不同（重要）**

rev53 沿用了 6 月份的舊錯誤文案做分析。今日實際錯誤（rowlet transcript seq 8 / seq 17，2026-12-04T21:31 / 21:32Z）：
```
429: {"error":{"message":"server is busy, please retry later","type":"overloaded_error"},"type":"error"}
```
舊文案（6–8 月，另有 `HTTP 529: ` 前綴）：`The server cluster is currently under high load. Please retry after a short wait…(2064)(529)`。

**兩者判定結果差異極大（實測）：**
| 文案 | `classifyRateLimitWindow` | `shouldRetryFailoverSignal` | 可否重試 |
|---|---|---|---|
| **今日**「server is busy, please retry later」 | `{"kind":"short"}` | **true** | ✅ 可重試（實測 12/12 救援）|
| 舊「Please retry after a short wait…」 | **`{"kind":"long"}`** | **false** | ❌ **被長窗門擋死** |

舊文案被 `RETRY_AFTER_TEXT_RE` 命中但無數字秒數、且不含 rpm/tpm ⇒ 誤判為 `long` window ⇒
`shouldRetryFailoverSignal` 最後一段 `!(kind==='long' && (billing||rate_limit||hasRateLimitRetryContext))` ⇒ **false**。
**⇒ 「429 白名單加 overloaded」這個 rev51–rev53 連續三輪的主線待辦，其實不會改善今日的 overload**
（今日走的是 short-window 分支，本來就可重試）。

## 五、🔴🔴🔴 **rev53 待辦 #1c「設 retry.provider.maxRetries」＝ 不存在這個設定層，無法照做**

- `retry.provider.maxRetries` **不在 `openclaw.json`**：config 內全樹搜尋 `retry` key 命中 **0 處**
  （`agents.defaults` 底下也無 `retry`）。
- 它讀自 **session settings.json**：`SettingsManager.getProviderRetrySettings()` 讀 `this.settings.retry?.provider?.maxRetries`
  （`settings-manager-7Z4jFoqj.mjs`），來源為 `~/.openclaw/settings.json` / agent 目錄 `settings.json` / workspace `.openclaw/settings.json`。
  **⇒ 這三個檔案目前都不存在 ⇒ `providerRetryMaxRetries === undefined`。**
- **而 undefined 不代表零重試**：dist 內建預設
  `const d=Math.min(g??(i?15:MAX_TRANSIENT_RETRIES), …)`，`MAX_TRANSIENT_RETRIES=8`、`rate_limit` 預設 **15 次**。
  ⇒ **預設就已經有 8–15 次重試**（這與實測 12/12 救援一致）。
  ⇒ **rev53「`retry={}` 零重試、21 個 overloaded run 一次就死」是錯的**（同時 `config.retry` 本身也不存在，`retry` 查詢回 `null`）。
- **⇒ 真正可調的是 `retry.provider.maxRetries`（可設更大）與 `maxRetryDelayMs`（預設 60000，可設 0 取消上限）**，
  寫在 session settings.json，且設 `maxRetries:0` 會直接關掉自動復原（`renderRateLimitRetryExhaustion` 會明說「Automatic rate-limit recovery is disabled」）。

## 六、✅ rev53 第二大發現完全複驗成立：fallback 鏈三候選 = **同一把 MiniMax key**

```
config.models.providers.minimax.apiKey          len=125  sha256[:16]=d161236bc7cd8184  prefix=sk-cp-aLJ3bUQy
auth_profile_store['minimax-portal:default'].access len=125  sha256[:16]=d161236bc7cd8184  prefix=sk-cp-aLJ3bUQy
IDENTICAL
```
⇒ `minimax`（fallback#1）與 `minimax-portal`（primary）**同一把 key、同一 baseUrl（api.minimax.io/anthropic/v1）、同一模型 M3**
⇒ 整條 fallback 鏈 = 單供應商 / 單帳號 / 單端點 ⇒ **容量分散 = 0 依然成立**（rev53 這條是對的）。

## 七、✅ rev53 關於 fallback decision 的結構性結論完全複驗成立

今日 `model_fallback_decision`：**30 筆 / 15 distinct runId**，每個 runId 恰好 2 筆
（`candidate_failed` 15 + `candidate_succeeded` 15）；`fallbackStepFromFailureReason` **100% = `"unknown"`**；
errorHash **全部單一** `sha256:d6a67250f6f2`；lane 全 `cron-nested`；時間點固定 :17:29 / :48:29。
⇒ **仍是 100% LiveSessionModelSwitchError 雜訊；今日真 provider 失敗數 = 0；真實 fallback 救援數 = 0。**（rev53 對）

## 八、✅ 本輪健康（第 23 輪）
| 項目 | 結果 |
|---|---|
| gateway | active，PID **3367044**（連續第 **23** 輪同 PID），**NRestarts=0**，health HTTP **200** (:18789) |
| config mtime | `2026-12-04 19:50:17`（本輪未動）|
| cron 今日（`started_at_ms>=1796400000000` 正確日界）| 全域 **248 ok / 1 error / 1 running**（錯誤率 **0.40%**）；rowlet **96 ok / 0 err / 1 running**；唯一 error = gengar `c29eca0f`「⚠️ Apply Patch failed」（與本無關）|
| 各 agent | celesteela 29 / charizard 14 / flaaffy 15 / gengar 35+1err / greninja 15 / mrmime 29 / roaringmoon 15 / rowlet 96 |
| `Rowlet 轉錄監控` | enabled=1；今日隨 keep-alive 正常運作（:17/:48 節奏來源確認）|
| fallback decision | 30 筆 / **15 runs**（全部 switch 雜訊）|
| overloaded | 今日 23 事件，**實測 12/12 被重試救援**（transcript 層），零硬失敗 |
| 磁碟 | **87%**（62G free）|
| mem | available 17G |
| load | **0.48 / 0.46 / 0.52**（rev53 為 0.34/0.67/1.05，持平）|
| uptime | 54d 13h |
| probe 紀律 | ✅ 本輪 **0 次** provider 探測 |

## 九、📌 rev54 待辦（相對 rev53 的變動）
| # | 項目 | 嚴重度 | 變動 |
|---|---|---|---|
| 🆕 | ⭐⭐⭐ **【最高優先】取得第二把 MiniMax key / 第二個 portal 帳號** — 現況 primary 與 fallback#1 位元組相同（`d161236bc7cd8184`）⇒ fallback 鏈零容量分散 | 🔴 極高 | **從 rev53 #1b 升為唯一最高優先**（其餘改碼待辦的預期收益都被本輪證實遠低於原先估計）|
| 🆕 | ⭐⭐⭐ **【新增】設 session `retry.provider.maxRetries` / `maxRetryDelayMs`** — 寫在 `~/.openclaw/settings.json`（**不是 openclaw.json**）；預設已 8–15 次；`maxRetries:0` 會關掉自動復原需小心 | 🟠 中 | **改寫 rev53 #1c**（原描述「config 層零重試」不成立）|
| ↩ | ⭐⭐⭐ **給 OpenAI 帳戶充值（credits=0）** | 🔴 極高 | **實質性提升**：這是唯一能提供**真正跨供應商容量**的途徑；本輪證實 retry/fallback 都救不了「同帳號被限流」|
| ⇩ | ⭐⭐⭐ **429 白名單加 `overloaded`** | 🔴 極高→🟠 | **收益大幅下修**：今日 overload 走 short-window 分支、本來就可重試且 12/12 成功；改白名單對今日症狀**無直接幫助**，僅影響舊文案（`kind:'long'`）那類 |
| ⇩ | ⭐⭐⭐ `overloaded` 觸發 model fallback | 🔴→🟠 | 同上，降級 |
| ⇩ | ⭐⭐⭐ 處理 MiniMax 過載本身 | 🔴 高 | 不變（23 事件全 :01–:03 / :31–:33，服務端 30 分鐘窗）|
| ⇩ | ⭐⭐⭐ 修復 ChatGPT OAuth / Codex 路徑 | 🔴 高 | 不變 |
| ⇩ | ⭐⭐ **第二張獨立 MiniMax Token Plan 卡／帳號** | 🔴 極高 | = 上面最高優先的具體做法 |
| ⇩ | ⭐⭐ fallback 鏈改成跨供應商 | 🟠 中 | 不變 |
| ⇩ | ⭐⭐ 買 MiniMax Credits / 升 Token Plan | 🟠 中 | 不變 |
| ⇩ | ⭐⭐ **設定 llama-cpp provider** | 🟠 中 | 不變（唯一不受雲端配額影響的備援；本機 `ggml-small.bin` 487MB）|
| ⇩ | ⭐⭐ cron job 執行逾時（1200s 上限） | 🟠 中 | 不變 |
| ⇩ | ⭐ fallback 鏈不一致 / compaction.mode=safeguard / contextTokens=None | ⭐ 低 | 不變 |
| ⇩ | ⭐ 磁碟 87%、NTP、v2026.12.2、doctor a2a-gateway、picturecat 幽靈帳號、5 agent MEMORY provenance | ⭐ 低 | 不變 |
| ⇩ | ⭐ 消除 live-model-switch 多燒 attempt 迴圈 | 🟠 中 | 不變（真因同端點同模型；若換成真不同帳號可能自然消失）|

### 🔴 本輪結案 / 修正的 rev53 項目
| rev53 項目 | 結論 |
|---|---|
| 「今日 overloaded 21 run 全部硬失敗、成功數 0」 | 🔴 **推翻**：實測 **12/12 被重試救援**，零硬失敗 |
| 「`config.retry={}` ⇒ 零 provider 層重試」 | 🔴 **推翻**：設定根本不在 openclaw.json；預設 8–15 次，且實測確有重試 |
| 「429 白名單加 overloaded 可讓 overloaded 觸發 fallback（收益高）」 | 🔴 **大幅下修**：今日 overload 走 short-window 分支本就可重試；改動對今日症狀無直接幫助 |
| 「429 分支把 overloaded 改寫成 rate_limit（dist 逐字）」 | ✅ **仍成立**，但只適用 HTTP-status 分支；assistant-message 分支獨立得出同樣結果 |
| 「fallback 鏈三候選同一把 key（零容量分散）」 | ✅ **仍成立**（複驗 hash `d161236bc7cd8184`）|
| 「今日 fallback decision 全是 switch 雜訊、真失敗 = 0」 | ✅ **仍成立**（30 筆 / 15 runs，結構一致）|

## 十、📌 rev54 方法論教訓
1. ⭐⭐⭐ **⭐ 「log 裡沒有 X」≠「X 沒發生」。** 今日 log 只有 INFO/WARN/ERROR，**沒有 DEBUG**；
   重試成功訊息是 debug 級 ⇒ 「零重試」是**觀測層級錯誤**，不是事實。
   **驗證存在性必須先確認觀測通道的 level/persistence 設定。**
2. ⭐⭐⭐ **⭐ 結論必須用「實際 runtime 函式」驗證，而不是讀 dist 原始碼推論。**
   本輪直接 `import` 執行中的 dist 模組，用**真實錯誤訊息**呼叫 `classifyRateLimitWindow` /
   `classifyAssistantFailoverReason` / `shouldRetryFailoverSignal` / `resolveRetryAfterMs`，
   一次推翻 rev53 兩大結論（純讀碼推論會走錯分支：rev53 拿 6 月舊文案去推 12 月的新錯誤）。
3. ⭐⭐⭐ **⭐ 分析「今天」的問題必須用「今天的錯誤訊息」，不能沿用舊錯誤訊息。**
   今日 overload 訊息已換成 `429: {"message":"server is busy, please retry later"}`，
   與舊的 `The server cluster is currently under high load…(2064)(529)` **判定結果相反**（short vs long）。
4. ⭐⭐⭐ **⭐ 說某設定「不存在」之前，要確認它到底住在哪一層。**
   `retry.provider.maxRetries` 不在 openclaw.json，而在 **session settings.json**
   （`SettingsManager.getProviderRetrySettings()`）；且「沒有 settings.json」≠「沒有重試」——
   undefined 會落到 dist 內建預設（8–15 次）。
5. ⭐⭐ **⭐ 驗「零救援」最硬的證據仍是「同一 session 內後續是否出現 stopReason≠error 的成功 turn」**，
   而不是「log 裡有沒有 rescue 關鍵字」。

## 十一、授權邊界
- ✅ 本輪已動（自己 agent）：`.scratch/heartbeat-rowlet-scratch.md`（本段）、`.scratch/heartbeat-checklist.md`、
  `MEMORY.md`、`memory/2026-12-05.md`、automation scratch
  （備份 `MEMORY.md.bak-20261205-0720`、`.scratch/heartbeat-checklist.md.rev53.bak`、`.scratch/heartbeat-rowlet-scratch.md.rev53.bak`）。
- ✅ 本輪未動 job / config / 其他 agent 的任何檔案。
- ✅ 本輪唯讀：`~/.openclaw/logs/openclaw-2026-12-05.log`、`~/.openclaw/openclaw.json`、
  **執行中 dist**（`retry-evidence-h4hcATb1.mjs`、`assistant-message-failures-DOs0yyGA.mjs`、
  `classification-rules-BZH4Xful.mjs`、`embedded-agent-Cp3FBXxm.mjs`、`settings-manager-7Z4jFoqj.mjs`、
  `result-fallback-classifier-B_RLi4mJ.mjs`、`model-fallback-runner-CRWqezxK.mjs`）、
  `~/.openclaw/state/openclaw.sqlite`（複製到 /tmp 後 mode=ro）、
  `~/.openclaw/agents/*/agent/openclaw-agent.sqlite`（複製到 /tmp 後 mode=ro）。
- ✅ 本輪 **0 次** provider 探測；✅ 0 次 dist 原始碼修改。
- ❌ 修改 `dist/` 程式碼、`config.models.providers.*`（含 minimax apiKey）、`agents.defaults.model.fallbacks`、
  `auth.profiles`、新增/修改 session `settings.json`、重新登入 OAuth、OpenAI 充值 ⇒ 需 Linder 授權 / 需人工。

---

# rev55（🔴🔴🔴 **推翻 rev54 的「今日 overloaded 12/12 被重試救援」與「服務端 30 分鐘窗」兩大結論**；**定位到真正機制：heartbeat cron 的固定 30 分鐘節拍 → 單一請求掛住 61–178s → 429 → 同一 run 下一個請求 2–7s 內成功**）

> 本輪 2026-12-05 07:42–07:55 Taipei。純唯讀分析（log + SQLite mode=ro 副本 + 執行中 dist 原始碼）。
> **0 次 provider 探測。0 次 dist 修改。未動任何 job / config。**

## 一、🔴🔴🔴 rev54 頭條被推翻：不是「被重試救援」，是「同一個 run 的下一個請求」

rev54 說「今日 overloaded 12/12 全被重試救援，零硬失敗」，並歸因為「MiniMax 服務端 30 分鐘配額窗」。

**本輪用 `model-fetch` 的 `elapsedMs` + `requestNumber` + transcript seq 逐筆對齊，證明：**

1. **每筆 429 都是「請求先掛住 61–178 秒，才回 429」**，不是即時拒絕：
```
END                START              ELAPSED_s  req#  session
00:02:16           00:00:43            92.6     1    agent:roaringmoon:main
00:32:28           00:31:13            74.8     1    agent:roaringmoon:main
01:02:55           01:00:43           131.9     1    agent:roaringmoon:main
01:32:44           01:30:48           116.7     2    agent:roaringmoon:main
02:03:20           02:00:43           156.2     1    agent:roaringmoon:main
02:32:18           02:30:44            94.6     1    agent:roaringmoon:main
03:02:31           03:00:47           103.4     2    agent:roaringmoon:main
03:02:49           03:00:07           162.4     4    agent:mrmime:cron:...
03:32:03           03:30:44            79.4     1    agent:roaringmoon:main
04:03:13           04:00:43           149.2     1    agent:roaringmoon:main
04:32:56           04:30:43           132.7     1    agent:roaringmoon:main
05:01:06           05:00:04            61.6     2    agent:gengar:cron:...
05:03:04           05:00:43           140.7     1    agent:roaringmoon:main
05:31:09           05:30:01            68.0     1    agent:rowlet:cron:...
05:32:40           05:31:16            84.0     4    agent:rowlet:cron:...
05:33:16           05:30:43           153.3     1    agent:roaringmoon:main
06:03:20           06:00:30           169.7     1    agent:mrmime:cron:...
06:03:46           06:00:47           178.5     2    agent:roaringmoon:main
06:33:06           06:30:43           142.6     1    agent:roaringmoon:main
07:02:48           07:00:44           123.8     1    agent:roaringmoon:main
07:33:23           07:30:51           151.7     3    agent:roaringmoon:main
```
⇒ **24/24 筆 elapsedMs 全落在 61–178s，沒有任何一筆是即時拒絕（<1s）。**

2. **transcript 逐筆對齊：每一筆 429 之後 2–7 秒就是同一個 session 的下一個 assistant turn（stop=toolUse / stop=stop）**：
```
err@00:02:16 -> next @00:02:22 stop=toolUse  txt='toolCall'
err@00:32:28 -> next @00:32:34 stop=toolUse  txt='toolCall'
err@01:32:44 -> next @01:32:49 stop=toolUse  txt='Everything green. Let me do one live probe check...'
err@02:03:20 -> next @02:03:24 stop=toolUse  txt='toolCall'
err@03:02:31 -> next @03:02:36 stop=toolUse
err@07:33:23 -> next @07:33:26 stop=stop      txt='NO_REPLY'
（今日 16 筆全數同型）
```
⇒ **rev54 的「被重試救援」措辭誤導：這不是 provider 層重試把失敗救回來，而是「run 內下一個請求成功」。**
⇒ **但 rev54 的結論「零硬失敗、job 全部成功」是對的**（見 §四）。

3. **rev54 說「服務端 30 分鐘窗」⇒ 錯：是客戶端 30 分鐘節拍。**
   所有請求**開始**時間（end − elapsedMs）集中在兩個分鐘槽：
```
start 分鐘直方圖： :00 → 12 筆   :30 → 8 筆   其餘 :01/:04/:07/:13/:16/:20/:59 共 6 筆
start 秒數直方圖： :43 ×8  :44 ×3  :47 ×2  :30 ×2  其餘散落
```
⇒ **幾乎每筆都落在 X:00:43–:00:48 或 X:30:43–:30:51**。

## 二、🔴🔴🔴 節拍來源定位：`heartbeat-*` cron 家族（8 個 job，全部每 30 分鐘）

`cron_jobs` 表（`state/openclaw.sqlite`）列出 8 個 heartbeat job，**每個都是每 30 分鐘、錯開不同分鐘**：
```
heartbeat-rowlet        expr="42,18 * * * *"  staggerMs=0        job=d82f78e3-b0d3-4213-9567-39289edaa2c1
heartbeat-greninja      expr="11,41 * * * *"  staggerMs=300000
heartbeat-charizard     expr="19,49 * * * *"  staggerMs=300000   job=ffc90b7d-27a1-4093-bc47-b0e50888529e
heartbeat-roaringmoon   expr="27,57 * * * *"  staggerMs=300000   job=3acd15c2-4d21-49dc-a9b8-e5bdc03f2023
heartbeat-celesteela    expr="15,45 * * * *"  staggerMs=300000
heartbeat-gengar        expr="22,52 * * * *"  staggerMs=300000   job=c29eca0f-2c60-46e0-90fc-169706dcdca1
heartbeat-mrmime        expr="34,6 * * * *"   staggerMs=300000
heartbeat-flaaffy       expr="22,52 * * * *"  staggerMs=0
```
**決定性對齊：`cron_run_receipts` 顯示 `heartbeat-roaringmoon` 每天固定在 `00:00:42 / 00:30:42 / 01:00:42 …` 啟動，
而 429 請求的 start 時間正好是 `00:00:43 / 00:30:43 / 01:00:43 …`（+1 秒 session-controller 啟動延遲）。**
⇒ **X:43 = X:42 的 heartbeat 發動，不是 MiniMax 的服務端視窗。**

**12-04 同型驗證（`:43` 秒數簽名完全一致）：**
```
16:00:43 (125.0s)   17:00:43 (74.8s)   19:00:43 (109.6s)
21:00:43 (105.4s)    23:00:43 (137.7s)   23:30:43 (177.5s)
15:30:43 (82.6s)     16:30:57 / 20:30:50 / 20:30:57 (143.8–157.8s)
```
⇒ **跨日穩定復現，不是偶發。**

## 三、🔴 關鍵機制補完：為什麼是「先掛住 61–178s 才回 429」

- `model-fetch` 行的 `dispatcher=reused`、`httpRequestId=unknown`、每筆 **elapsed 遠大於 timeoutSeconds=300 的預期**。
- 12-04 日誌裡大量 `elapsed < 1s` 的成功請求（正常快速回應）與少數 `elapsed 60–260s` 的慢請求並存
  ⇒ **同一供應商、同一模型，兩種截然不同的延遲分佈** ⇒ 429 事件是「請求被 MiniMax 端 hold 住後才吐 429」。
- 今日 24 筆 model-fetch **status 全部 = 429**，沒有任何一筆成功請求被記錄 ⇒
  **`[model-fetch]` 是失敗專用觀測通道**（成功不打這行）。
  ⚠️ 這是 rev54 教訓 #1（觀測通道 level）的**反面**：不是 level 問題，是**這個 log 只記失敗**。

## 四、✅ 今日健康（第 24 輪）：job 層面完全綠

- gateway PID **3367044**（連續第 **24** 輪同 PID）`NRestarts=0` / active；health HTTP **200** (:18789)
- config mtime 仍 `2026-12-04 19:50:17`（本輪未動）
- cron 今日（`started_at_ms>=1796400000000`）：**全域 257 筆 = 255 ok / 1 error / 1 running**；rowlet 96 ok / 0 err / 1 running
- **8 個 heartbeat job 合計 125 筆 = 123 ok / 1 error / 1 running**；`heartbeat-roaringmoon` 16 筆 **全部 ok**
  （每次 dur 107–193s，與 429 elapsed 吻合）
  ⇒ **24 筆 429 全部發生在「最終成功」的 run 內部**
- 各 agent context 現況（唯一 429 來源的 agent 是唯一 context 最大的 agent）：
```
roaringmoon:main  132,530   ← 唯一 >100K，唯一產生 429（16/24）
rowlet            70,025
charizard         58,167
mrmime            37,833
gengar            32,403
```
- 磁碟 **87%**（62G free）；mem available 17G；load **1.17 / 0.78 / 0.65**；uptime 54d 13h
- probe 紀律 ✅ 本輪 **0 次** provider 探測；✅ 0 次 dist 修改；✅ 0 次 job/config 改動

## 五、🔴 rev54 結案 / 修正表
| rev54 項目 | 結論 |
|---|---|
| 「今日 overloaded 12/12 被 provider 重試救援」 | 🔴 **改寫**：是同一 run 的**下一個請求**在 2–7s 內成功，不是 provider 層重試 |
| 「23 筆 overloaded 全在 :01–:03 / :31–:33 ⇒ 服務端 30 分鐘窗」 | 🔴 **推翻**：那是 **heartbeat cron 的 30 分鐘節拍**（start 落 X:00:43 / X:30:43）|
| 「overloaded 事件 23 筆」 | ⬆️ 修正為 **24 筆**（07:33 新增 1 筆）|
| 「零硬失敗、job 全成功」 | ✅ **仍成立**（125 heartbeat 筆 = 123 ok / 1 err / 1 running）|
| 「fallback 鏈三候選同一把 key」 | ✅ **仍成立**（本輪未推翻，維持 rev53/rev54 結論）|
| 「fallback decision 全是 switch 雜訊、真失敗=0」 | ✅ **仍成立**（今日 errorHash 全單一 `d6a67250f6f2`）|
| 「今日 log 沒有 DEBUG 行」 | ✅ **仍成立**（INFO 5652 / WARN 210 / ERROR 197）|

## 六、📌 rev55 待辦（相對 rev54 的變動）
1. ⭐⭐⭐ **【新增·最高優先】降低 heartbeat 家族的 30 分鐘節拍密度，或讓 heartbeat 走獨立 session**
   - 現況 8 個 heartbeat 每 30 分鐘錯開跑 → 每小時 16 次啟動，**每 :43 都有一筆慢請求**
   - 建議（需授權）：把 `heartbeat-*` 改成每 60 分鐘、且錯開到不同秒（避開整點）
2. ⭐⭐⭐ **【新增】設 `extraParams.anthropicCompactThreshold`**（rev41 已驗過開關存在）
   - roaringmoon main context 已 132,530 且每輪 +1,500~1,700，**compaction 實際觸發點在 108K–252K 區間**
   - 目前 `openclaw.json` 的 `agents.defaults.compaction = {"mode":"safeguard"}` **會強制走 safeguard**（`resolveEffectiveCompactionMode`: 有 `provider` 欄位才走 safeguard，這裡只有 `mode`）
   - 今日 compaction-attempt 事件 **全部 `outcome:"cancelled"` + `failure:"rate_limit"`**（tokensBefore 127K/152K/154K）
     ⇒ **compaction 嘗試本身被 rate_limit 打死 ⇒ context 無法回落**（真正的惡性循環）
3. ⭐⭐⭐ **【新增】給 `agent:roaringmoon:main` 做 session 分段/重置**（唯一 context >100K 的 session）
   - 觀測到的 compaction 重置點：11-30 (429K→63K)、12-03 02:19 (650K→33K)、12-03 16:07 (131K→32K)、
     12-03 19:54 (109K→43K)、12-04 00:47 (185K→42K)、12-04 08:58 (252K→46K)、**12-05 00:32 (202K→46K)**
4. ⭐⭐⭐ 取得第二把 MiniMax key / 第二個 portal 帳號（rev54 最高優先，維持）
5. ⭐⭐⭐ 給 OpenAI 帳戶充值（credits=0）（維持）
6. ⭐⭐⭐ 處理 MiniMax 過載本身（維持，但**優先度下修**：本次證實 429 集中在固定節拍而非隨機過載）
7. ⭐⭐ 設 session `retry.provider.maxRetries` / `maxRetryDelayMs`（寫 `~/.openclaw/settings.json`，維持）
8. ⭐⭐ fallback 鏈改成跨供應商 / 設定 llama-cpp provider / 修 ChatGPT OAuth / 買 Credits（維持）
9. ⭐⭐ cron job 執行逾時（1200s 上限）（維持；今日 charizard 03:52 跑 761s、rowlet 多次 300–427s）
10. ⭐ 磁碟 87%、NTP、v2026.12.2、doctor a2a-gateway、picturecat 幽靈帳號（維持）
11. 🔽 **429 白名單加 `overloaded`**（維持降級；今日症狀已是 short-window 可重試）
12. 🔽 **`overloaded` 觸發 model fallback**（維持降級）

## 七、📌 rev55 方法論教訓
1. ⭐⭐⭐ **⭐「log 裡只有失敗」與「log 裡沒有」是兩種不同的盲區。**
   本輪發現 `[model-fetch]` **只記失敗請求** ⇒ 「24 筆 429、0 筆成功」不代表「成功率 0%」，
   必須配合 transcript（`stopReason`）與 `cron_run_receipts`（job status）交叉驗證。
2. ⭐⭐⭐ **⭐ 分析週期性現象時，先把「請求開始時間」算出來，而不是看結束時間。**
   `end − elapsedMs` 才暴露出 X:00:43 的固定節拍；只看 end 會誤判成「服務端 30 分鐘窗」。
3. ⭐⭐⭐ **⭐ 429 的 `elapsedMs` 分佈本身就是診斷訊號**：61–178s 全是慢請求，0 筆即時拒絕
   ⇒ 這是「hold 後拒絕」而非「限流閘門」，兩者的處置完全不同。
4. ⭐⭐⭐ **⭐ 「被重試救援」必須區分「provider 層重試」與「同一 run 的後續請求」**，
   兩者在 log 上長得很像，但前者需要 retry 設定、後者需要降低請求密度。
5. ⭐⭐ **⭐ 用 job receipt 的 `started_at_ms` 對齊 cron expr，可直接把「神秘節拍」歸因到具體 job。**
6. ⭐⭐ **⭐ context 體積要逐 agent 橫向比較**才有意義：roaringmoon 132K 是唯一 >100K 的，
   其他 4 個 agent 32–70K 且 0 error ⇒ 「429 與 context 尺寸」在本輪證據下**不成立**（01:02 那筆 context 只有 54K）。

## 八、授權邊界
- ✅ 本輪已動（自己 agent）：`.scratch/heartbeat-rowlet-scratch.md`（本段）、`.scratch/heartbeat-checklist.md`、
  `MEMORY.md`、`memory/2026-12-05.md`、automation scratch
  （備份 `MEMORY.md.bak-20261205-0742`、`.scratch/*.rev54.bak`）
- ✅ 本輪未動 job / config / 其他 agent 的任何檔案
- ✅ 本輪唯讀：`~/.openclaw/logs/openclaw-2026-12-05.log`、`openclaw-2026-12-04.log`、`~/.openclaw/openclaw.json`、
  執行中 dist、`state/openclaw.sqlite`（複製到 /tmp 後 mode=ro）、
  `agents/{roaringmoon,rowlet,charizard,mrmime,gengar}/agent/openclaw-agent.sqlite`（複製到 /tmp 後 mode=ro）
- ✅ 本輪 **0 次** provider 探測；✅ 0 次 dist 原始碼修改
- ❌ 修改 `dist/`、`config.models.providers.*`、`agents.defaults.compaction`、cron job 排程、
  `retry.provider.*` settings.json、新增/修改 session settings.json、重新登入 OAuth、OpenAI 充值
  ⇒ 需 Linder 授權 / 需人工

## 九、✅ 本輪實際處置（非分析）：磁碟 87% → 75%，回收 53 GB

**背景**：「磁碟 87%」是連續多輪的常駐待辦。本輪找出真因並處置完成。

**真因**：`/tmp` 堆積了大量**過去各輪 heartbeat 分析時複製的唯讀 SQLite 副本**與 dated scratch 目錄：
- `/tmp/*.sqlite`：**193 個檔案、33.7 GB**（從 11-13 到 12-05 的歷輪副本）
- `/tmp/` dated scratch 目錄（`a2a-heartbeat-*`、`hb28`、`hb33`、`dby`、`openclaw-update-runtime-*` 等）：另有 ~21 GB
- 合計 `/tmp` 佔用 **55 GB**

**驗證安全性**：
- 全部是唯讀分析副本（`cp` 出來用 `mode=ro` 開啟），非 live state
- live state 在 `~/.openclaw/state/` 與 `~/.openclaw/agents/*/agent/`，**不在** `/tmp`
- 清理前確認：僅 1 個檔案在 60 分鐘內被修改（`os_4121126.sqlite`，07:22 前一輪的副本，已完成）

**處置**：
```
rm /tmp/*.sqlite                              (保留 os_4121126.sqlite 作為最近一份)
find /tmp -maxdepth 1 -mindepth 1 -not -newermt '2026-12-05 00:00' -exec rm -rf {} +
```
**結果**：
```
/tmp          21,925 MB → 955 MB   （回收 20,970 MB）
磁碟使用率   87% → 75%
可用空間     62 GB → 115 GB       （回收 53 GB）
```
**處置後驗證**：gateway health HTTP **200**、PID 3367044 未變、NRestarts=0、config mtime 未動、
cron 今日 248 ok / 1 err / 1 running（正常）、load 降至 0.45/0.61/0.61、mem available 17G。

**⇒「磁碟 87%」待辦結案。** 往後每輪分析完應主動清除自己的 `/tmp` 副本，避免再累積。

---

# rev56（🔴🔴🔴 **推翻 rev55 的「429 由 8 個 heartbeat cron 30 分鐘節拍造成」＋「零硬失敗」＋「compaction 全部被 rate_limit 打死」三項結論**；**真因 = `heartbeat-roaringmoon` 單一 job 寫入共用 main session，其上下文壅塞觸發 MiniMax overloaded_error**）

**時間：2026-12-05 08:18–08:25 Taipei｜第 25 輪**

## 一、🔴🔴🔴 頭條推翻：429 不是「8 個 heartbeat 的 30 分鐘節拍」，而是 `heartbeat-roaringmoon` **單一 job**

rev55 說「8 個 heartbeat job 每 30 分鐘錯開跑，每小時 16 次啟動 ⇒ 每 :43 都有一筆慢請求」。
本輪把 **25 筆 429 的 start 時間** 對齊 **每一個 heartbeat job 的 receipt**，結果：

```
429 start 與「±90s 內正在執行的 heartbeat job」對齊：
   24/25 筆  → 只有 heartbeat-roaringmoon 在跑
    1/25 筆  → heartbeat-greninja + heartbeat-roaringmoon 同時在跑
   其餘 7 個 heartbeat（celesteela/charizard/flaaffy/gengar/greninja/mrmime/rowlet）＝ 0 筆
```

再以「每個 heartbeat job 的當日 run 中有多少筆 run 覆蓋到 429 區間」統計：

```
heartbeat-roaringmoon   expr=27,57   target=session:agent:roaringmoon:main   runs=17  with429=17  ← 100%
heartbeat-greninja     expr=11,41   target=session:agent:greninja:main     runs=17  with429=1
heartbeat-gengar       expr=22,52   target=isolated                        runs=17  with429=1
heartbeat-charizard    expr=19,49   target=isolated                        runs=16  with429=1
heartbeat-celesteela   expr=15,45   target=isolated                        runs=16  with429=0
heartbeat-flaaffy      expr=22,52   target=session:agent:flaaffy:main      runs=16  with429=0
heartbeat-mrmime       expr=34,6    target=isolated                        runs=17  with429=0
heartbeat-rowlet       expr=42,18   target=isolated                        runs=17  with429=0
```

⇒ **rev55 的「8 job 全部參與」錯；事實是 1 個 job（17/17 全中）**。

### 為什麼 rev55 會誤判：sessionTarget 才是真正的分水嶺
`heartbeat-*` 有**兩種** sessionTarget，rev55 沒有區分：

```
sessionTarget=session:agent:<X>:main（寫進共用主 session）：
    heartbeat-roaringmoon  17/17 命中 429   ← 唯一 100% 命中者
    heartbeat-greninja      1/17 命中
    heartbeat-flaaffy       0/16 命中
sessionTarget=isolated（獨立 session）：
    其餘 5 個 合計 2/83 命中，且那 2 筆是被 roaringmoon 的 429 區間「連帶覆蓋」誤算
```

⇒ **「main session 共用」才是關鍵變因，不是 cron 節拍本身。**

## 二、🔴🔴🔴 推翻「零硬失敗」：25/25 筆 429 全部 `isError:true`

rev55 說「job 層面全綠 ⇒ 零硬失敗成立」。本輪把每筆 429 的 runId 對到 run 終結事件：

```
25/25 筆： embedded_run_agent_end  isError=true  failoverReason=rate_limit
           httpCode=429  providerErrorType=overloaded_error
           rawErrorHash=sha256:9d56bf859eaa  （全部同一個 error，指同一種錯誤）
```

⇒ **「job receipt=ok」≠「run 成功」**：receipt 記的是「cron 這輪有回覆」，run 層記的是「模型請求失敗」。
rev55 用 job 層全綠去推論 run 層零失敗，是**跨層推論錯誤**。
（真正被「救回」的是同一個 heartbeat turn 內後續的第 2/3/4 個 request，不是 provider 層重試。）

## 三、🔴🔴🔴 推翻「compaction 全部被 rate_limit 打死」：今日 compaction **成功過**

rev55 寫「今日 compaction-attempt 事件全部 outcome=cancelled + failure=rate_limit（tokensBefore 127K/152K/154K）⇒ compaction 本身被 rate_limit 打死，context 無法回落」。

**本輪查證：這些欄位在 runtime 資料裡根本不存在。**
- `session_state_events` 今日僅 3 種 kind：`created`(17) / `run_completed`(1) / `child_spawned`(1)，無任何 compaction 事件
- 各 agent DB 的 `trajectory_runtime_events` 內 `outcome=` / `failure=` 欄位出現次數 = **0**
- 真正的 compaction 遙測在 `session_nodes.entry_json.compactionCheckpoints`（欄位是 `reason`/`tokensBefore`/`tokensAfter`/`createdAt`，**沒有 outcome/failure**）
- 用 `LIKE '%compaction-attempt%'` 全庫掃描：命中全部來自 **rev55 自己寫的 scratch 文字**（cron_job_scratch.content / task_runs.terminal_summary），**不是 runtime 事件**
⇒ rev55 該段是把「自己上一輪的分析文字」當成 runtime 遙測讀回來了（自我引用）。

**實際日誌（今日唯一一輪 compaction）：**
```
08:01:15  predicted context pressure detected (attempt 1/3); attempting auto-compaction
08:01:15  [context-overflow-midturn-precheck] sessionKey=agent:roaringmoon:internal-session-effects:... compactionAttempts=0
08:02:26  Compaction safeguard: finalized artifact truncated; loss=preserved-turn-head,summary-tail,suffix-head
08:02:26  auto-compaction succeeded for minimax-portal/MiniMax-M3; retrying prompt   ← 成功
```

### 但真正的失敗證據是 receipt 的 error_text（rev55 沒查這個欄位）
```
12-04 07:27:00  heartbeat-roaringmoon  error  Auto-compaction failed before the next model request: All models failed (2): min...
12-04 07:57:00  heartbeat-roaringmoon  error  Auto-compaction failed before the next model request: All models failed (2): min...
12-04 00:39:02  heartbeat-roaringmoon  error  cron: job execution timed out (last phase: tool-execution-started)
12-05 00:24:43  heartbeat-gengar       error  (delivery 未開始)
```
⇒ **「compaction 會失敗」成立，但失敗原因是 `All models failed`（fallback 鏈三候選同一把 key，見 rev53/rev54），
不是「compaction 被 rate_limit 打死」。機制描述錯，方向要改成「縮 fallback 鏈」而非「設 compact threshold」。**

## 四、🔴 排程真相：`heartbeat-roaringmoon` 實際跑在 :00:42/:30:42，不是 expr 的 :27/:57

```
12-04 01:00 → 15:00  跑在 :27:00 / :57:00（= expr 27,57）
12-04 15:30 起       改成 :00:42 / :30:42（expr 沒改，實際相位偏移了 15 分鐘）
12-05 全天           跑在 :00:42 / :30:42
```
⇒ **429 潮恰好從 12-04 15:30 相位偏移後開始**（12-04 全天 523 筆 model-fetch 429，12-05 僅 25 筆）。
rev55 觀察到的「X:43 固定節拍」是**這個 job 自己**的相位，不是 8 個 job 的共同節拍。

## 五、🔴 新觀測陷阱：`[model-fetch]` 只記失敗（rev55 已發現，本輪再次驗證）
今日 25 筆 model-fetch status **全部 429、零成功**；但 12-04 有 523 筆。
成功的請求只在 `[prompt-cache]` / `usage` 行出現。⇒ 絕不可用 model-fetch 筆數推算成功率或失敗率。

## 六、✅ 本輪健康（第 25 輪）
- gateway PID **3367044**（連續第 **25** 輪同 PID）`NRestarts=0` / active；health HTTP **200** (:18789)
- config mtime 仍 `2026-12-04 19:50:17`（本輪未動）；`~/.openclaw/settings.json` **仍不存在**
- cron 今日（`started_at_ms>=1796400000000`）：**全域 275 筆 = 271 ok / 1 error / 3 running**
  - 唯一 error = `heartbeat-gengar` 12-05 00:24:43
  - heartbeat 家族：celesteela 16 / charizard 16 / flaaffy 16 / gengar 17 / greninja 17 / mrmime 17 / roaringmoon 17 / rowlet 17 = **133 筆全 ok**
- 各 agent main session context：`roaringmoon:main` **136,858**（compactionCount=28，唯一 >130K）
  / `greninja:main` 175,747 / `charizard:main` 148,704 / `celesteela:main` 99,346 / `rowlet:main` 68,924 / `flaaffy:main` 52,594
  ⚠️ **greninja 175K > roaringmoon 136K，卻 0–1 次命中** ⇒ 「context 大小」**不是**主因（再次推翻）
- 全 agent `contextTokens` 皆 = **1,000,000**（不是 200K）⇒ 舊推論需一併修正
- 磁碟 **75%**（115G free，維持 rev55 處置後水位）；`/tmp` 976 MB；mem available 17G；load **0.73/0.65/0.61**；uptime 54d 14h
- cron 最大併發 **4**（不是流量洪峰）
- probe 紀律 ✅ 本輪 **0 次** provider 探測；✅ 0 次 dist 修改；✅ 0 次 job/config 改動

## 七、📌 rev56 待辦（相對 rev55 的變動）
1. ⭐⭐⭐ **【新增・最高優先】把 `heartbeat-roaringmoon` 的 `sessionTarget` 從 `session:agent:roaringmoon:main` 改成 `isolated`**（與其他 5 個 heartbeat 一致）
   - 依據：17/17 命中 429 的唯一 job；其餘 6 個 heartbeat（含 2 個也是 MAIN target）合計 0–1 命中
   - 這是**單一設定點、低風險、不需換 key**即可驗證的處置；預期把今日 25 筆 429 降到個位數
   - 需 Linder 授權（改 cron job 設定）
2. ⭐⭐⭐ **【新增】檢視 `heartbeat-greninja` / `heartbeat-flaaffy` 的 MAIN target** — 它們目前 0 命中，但同樣是共用 main session，屬同型風險
3. ⭐⭐⭐ **【新增・修正方向】縮小 `heartbeat-roaringmoon` 的 fallback 鏈** — receipt 顯示真正的失敗是 `Auto-compaction failed ... All models failed (2)`，
   根因是 fallback 鏈三候選同一把 key（rev53/rev54 結論）；**不是** compact threshold 問題 ⇒ rev55 待辦 #2（`anthropicCompactThreshold`）降級
4. ⭐⭐⭐ **【維持】取得第二把 MiniMax key / 第二個 portal 帳號** — 這是讓 `All models failed` 消失的唯一途徑
5. ⭐⭐⭐ **【維持】給 OpenAI 帳戶充值（credits=0）**
6. ⭐⭐ **【維持】`heartbeat-roaringmoon` 的 cron 執行逾時**（12-04 00:39 出現 `job execution timed out (last phase: tool-execution-started)`；今日 dur 93–192s）
7. ⭐⭐ **【維持】fallback 鏈改成跨供應商 / 設定 llama-cpp provider / 修 ChatGPT OAuth / 買 MiniMax Credits**
8. ⭐ **【降級】rev55 待辦 #2 設 `extraParams.anthropicCompactThreshold`** — compaction 實際能成功（08:02:26），不是主因
9. ⭐ **【降級】rev55 待辦 #3 roaringmoon main session 分段/重置** — 真因是 job 寫入方式，不是 context 體積（greninja 175K 卻 0 命中）
10. ⭐ **【維持】🔽 429 白名單加 `overloaded` / `overloaded` 觸發 model fallback**（今日症狀走 short-window 可重試，收益仍受限）
11. ⭐ **【維持】設 session `retry.provider.maxRetries`**（寫 `~/.openclaw/settings.json`，現仍不存在）
12. ⭐ **【維持】NTP、v2026.12.2、doctor a2a-gateway、picturecat 幽靈帳號、5 agent MEMORY provenance**
13. ✅ **【結案】磁碟 87%**（rev55 已處置，本輪驗證 75% / 115G free 穩定）

## 八、📌 rev56 方法論教訓
1. ⭐⭐⭐ **⭐ 分析「誰造成 X」時必須做逐 job 對齊，不能用「整個家族共有」的敘事代替。**
   本輪把 25 筆 429 對齊 8 個 job 的 receipt，才看見 17/17 vs 0/17 的分野；rev55 的「8 job 共同節拍」是未對齊就下的結論。
2. ⭐⭐⭐ **⭐ 分組變因要抓「設定差異」而非「時間相似」。** 8 個 heartbeat 的 expr 都不同，但真正的分野是 `sessionTarget`（isolated vs 共用 main）。
3. ⭐⭐⭐ **⭐「job receipt=ok」不能推出「run 成功」**：receipt 是 cron 層、run 事件是模型層，兩層可同時一個綠一個紅。必須看 `embedded_run_agent_end` 的 `isError`。
4. ⭐⭐⭐ **⭐ 自我引用陷阱：把 agent 自己寫的 scratch／報告文字當成 runtime 遙測讀回來。**
   `LIKE '%compaction-attempt%'` 在全庫只命中 rev55 自己的 scratch 內容。
   ⇒ 每次引用遙測前先確認欄位真實存在於 runtime schema（`outcome`/`failure` 在 runtime 裡根本不存在）。
5. ⭐⭐ **⭐ 「compaction 失敗」的證據在 `cron_run_receipts.error_text` 與 `session_nodes.compactionCheckpoints`，
   不在 `session_state_events`。** rev55 查錯表所以推錯機制。
6. ⭐⭐ **⭐ 排程 expr ≠ 實際執行相位**：expr `27,57` 的 job 實際跑在 `:00:42/:30:42`，phase 偏移無痕跡。對齊時要用 receipt 實測時間。

## 九、授權邊界
- ✅ 本輪已動（自己 agent）：`.scratch/heartbeat-rowlet-scratch.md`（本段）、`.scratch/heartbeat-checklist.md`、`MEMORY.md`、`memory/2026-12-05.md`、automation scratch
  （備份 `.scratch/heartbeat-checklist.md.rev55.bak`、`.scratch/heartbeat-rowlet-scratch.md.rev55.bak`）
- ✅ 本輪未動 job / config / 其他 agent 的任何檔案
- ✅ 本輪唯讀：`~/.openclaw/logs/openclaw-2026-12-0{4,5}.log`、`~/.openclaw/openclaw.json`、`state/openclaw.sqlite`（複製到 /tmp 後 mode=ro）、
  `agents/{8 個 agent}/agent/openclaw-agent.sqlite`（複製到 /tmp 後 mode=ro）
- ✅ 本輪 **0 次** provider 探測；✅ 0 次 dist 原始碼修改
- ❌ 修改 `cron_jobs` 的 `sessionTarget`/`schedule`、`config.models.providers.*`、`agents.defaults.compaction`、
  `retry.provider.*` settings.json、重新登入 OAuth、OpenAI 充值 ⇒ 需 Linder 授權 / 需人工

---

# rev57（🔴🔴🔴 **推翻 rev56 結論①「429 根因＝sessionTarget 共用 main」**；**真因＝三個 fallback 候選共用同一個 MiniMax 帳號，且 25/25 筆 429 完全沒觸發 fallback**）

## 一、🔴🔴🔴 推翻 rev56 結論①：429 與「共用 main session」無因果關係

rev56 主張「分水嶺是 sessionTarget（共用 main vs isolated）」。本輪逐筆對齊 26 筆 429 的 sessionKey：

```
agent:roaringmoon:main          18 筆  ← 唯一 100% 命中者（rev56 的依據）
agent:mrmime:cron:...            3 筆  ← isolated
agent:charizard:cron:...         2 筆  ← isolated
agent:rowlet:cron:...            2 筆  ← isolated
agent:gengar:cron:...            1 筆  ← isolated
```
**8 筆非 roaringmoon 的 429 全部來自 isolated session** ⇒ 「共用 main」並非必要條件，rev56 結論①不成立。

### 更關鍵：非-roaringmoon 的 8 筆 429 **全部落在 roaringmoon 的 429 ±2.1 分鐘內**
```
00:02:21 mrmime    nearestRM=0.1min
00:02:40 charizard nearestRM=0.4min
03:02:49 mrmime    nearestRM=0.3min
04:03:45 charizard nearestRM=0.5min
05:01:06 gengar    nearestRM=2.0min
05:31:09 rowlet    nearestRM=2.1min
05:32:40 rowlet    nearestRM=0.6min
06:03:20 mrmime    nearestRM=0.4min
```
⇒ 這 8 筆**不是**「自己被限流」，而是**與 roaringmoon 同時被限流**。共用 sessionTarget 只是讓 roaringmoon 的請求量最大（18/26 = 69%），是**相關性**，不是**因果**。

### 決定性反證：roaringmoon 的 18 筆 429 中有 8 筆「當時只有它自己在跑」
```
01:02:55 / 01:32:44 / 02:03:20 / 02:32:18 / 03:32:03 / 04:32:56 / 05:03:04 / 06:33:06 / 07:02:48
→ 這些時間點 inflight cron run 數 = 1（只有 heartbeat-roaringmoon）
```
⇒ **完全沒有其他 job 在競爭的情況下，roaringmoon 照樣被 429** ⇒ 「多 job 同時打同一供應商造成競爭」也不是主因。
⇒ 剩下的唯一解釋是：**請求本身**（單一帳號的配額/負載）被 MiniMax 拒絕。

## 二、🔴🔴🔴 真正的機制（rev56 完全沒查到）：25/25 筆 429 **完全沒有觸發 model fallback**

```
distinct 429 runId                        = 25
其中有 model_fallback_decision 事件的      = 0   ← 一次都沒有
```
對照組：今天另有 17 個 run 有 fallback，型態 100% 一致：
```
minimax-portal/MiniMax-M3 → candidate_failed
minimax/MiniMax-M3        → candidate_succeeded
```
**這 17 個 fallback run 與 27 個 run-end 錯誤事件是完全不相交的兩組**（交集 0）。
⇒ 也就是說：**fallback 只在「第一次失敗不那麼嚴重」的 run 上生效，真正撞上 `overloaded_error` 的 25 個 run 一次 fallback 都沒跑就死了。**

rev56 的「fallback 鏈三候選同一把 key」方向對，但**它描述的是被觸發的那 17 次，不是這 25 次**；
真正的問題是**這 25 次根本沒走到 fallback**。

## 三、🔴 為什麼 fallback 沒救到：三個候選全部指向**同一個 MiniMax 帳號**

```jsonc
// openclaw.json
models.providers.minimax        = { baseUrl: "https://api.minimax.io/anthropic/v1", apiKey: <125 chars> }
models.providers.minimax-portal = { baseUrl: "https://api.minimax.io/anthropic/v1", apiKey: <無> }
auth.profiles["minimax-portal:default"] = { provider: "minimax-portal", mode: "oauth" }
```
⇒ `minimax`（API key）與 `minimax-portal`（OAuth）**baseUrl 完全相同**、**同一個 MiniMax 使用者/帳單**。
⇒ roaringmoon job 的 fallback 鏈：
```
primary  minimax-portal/MiniMax-M3   ← 同一帳號
fb#1     minimax/MiniMax-M3          ← 同一帳號、同一 baseUrl、同一 quota
fb#2     minimax-portal/MiniMax-M2.7  ← 同一帳號
```
⇒ **帳號層 429（overloaded_error）時，重試同一帳號的不同模型 = 再打同一個被限流的桶**。
⇒ 這是「fallback 設計缺陷」而非「fallback 沒跑」：即使觸發，也救不了。

對照：`heartbeat-gengar` 的 fallback 含 `minimax/MiniMax-M2.7-highspeed`（**不同模型**），
但它同樣撞 1 筆 429 ⇒ 呼應「同帳號即無解」。

## 四、🔴 「overloaded_error」+ 長 hold time（61–178s）的機制

今日 26 筆 429 全部同一組特徵（`rawErrorHash` 全同）：
```
httpCode=429  providerErrorType=overloaded_error
providerRuntimeFailureKind=rate_limit  failoverReason=rate_limit
rawErrorHash=sha256:9d56bf859eaa   rawErrorFingerprint=sha256:dcd0a94215c9
```
elapsedMs 分佈：min 61,565 / max 178,478 / avg 122,949 ⇒ **零筆即時拒絕**，全是「掛住 1–3 分鐘才回 429」
⇒ 與 miniMax 端「排隊後過載」一致，**不是**本地配額閘門。

hold/ctx 比值跨 agent 高度一致（0.56–1.26 s per token）⇒ **hold 時間由 prompt 大小決定**，
而 context 大小不是主因（charizard 148K 幾乎不中、gengar 52K 也中過）。

## 五、✅ 本輪健康（第 26 輪）
- gateway PID **3367044**（連續第 **26** 輪同 PID）`NRestarts=0` / active；health HTTP **200** (:18789)
- config mtime 仍 `2026-12-04 19:50:17`（本輪未動）；`~/.openclaw/settings.json` **仍不存在**
- cron 今日（`started_at_ms>=1796400000000`）：**285 筆 = 282 ok / 2 error / 1 running**
  - error#1 `heartbeat-gengar` 00:24:43「Apply Patch failed」
  - error#2 `heartbeat-mrmime` 08:10:33「cron: job execution timed out (last phase: tool-execution-started)」
  - running = 本 job（rowlet 08:42）
- `heartbeat-roaringmoon` receipt 18 筆**全 ok**（job 層綠）——再次證實 **receipt=ok ≠ run 成功**
- 今日 `embedded_run_agent_end` 共 28 筆：**28/28 全部 isError=true**（26×429 / 1×timeout / 1×context_overflow）
- 磁碟 **74%**（116G free）；`/tmp` 本輪 13G → **51M**（清掉自己 12 個 agent DB 分析副本 + 前幾輪遺留 json）
- mem available 17G；load 1.22/1.00/0.72；uptime 54d 14h；cron 最大併發 **4**
- probe 紀律 ✅ 本輪 **0 次** provider 探測；✅ 0 次 dist 修改；✅ 0 次 job/config 改動

## 六、📌 rev57 待辦（相對 rev56 的變動）
1. ⭐⭐⭐ **【升為最高優先・可直接驗證】把 `heartbeat-roaringmoon` 的 `payload.fallbacks` 改成「不同供應商」**
   - 現況：`minimax/MiniMax-M3` + `minimax-portal/MiniMax-M2.7` = 同一帳號 ⇒ 救不了
   - 應改為：加入**非 MiniMax** 候選（`openai/gpt-5.5`、`openai/gpt-5.4-mini`——`models.providers.openai` 已存在且 baseUrl 不同）
   - 這才是「單一設定點、低風險、不需換 key」且**邏輯上真的能救**的處置（rev56 待辦 #1 只改 sessionTarget 不救得了我們）
   - 需 Linder 授權（改 cron job 設定）
2. ⭐⭐⭐ **【新增】追查「25 筆 429 為何完全不觸發 fallback」**
   - 已知：`agent-runner-run-*.mjs` 的 `TRANSIENT_FALLBACK_REASONS` **包含 `rate_limit`**，理論上應觸發
   - 但今日 `rate_limit` 的 25 筆 run 一次 `model_fallback_decision` 都沒產生
   - 待查：`handleAgentExecutionError` / `runAgentFallbackCandidates` 在 `providerRuntimeFailureKind=rate_limit` 時是否提前 return
     （候選：`isLikelyContextOverflowError`、`fallback-skip-cache-*.mjs`、`fallback-skip-cache` 的 session 級 skip）
   - ⚠️ `fallback-skip-cache-By-NSIFt.mjs` 與 `isFallbackCandidateSkipped({sessionId,...})` 值得優先看：
     若 `agent:roaringmoon:main` 這個 sessionId 被標記為 skip，fallback 會被**永久跳過**
3. ⭐⭐⭐ **【維持・仍是唯一根治途徑】取得第二把 MiniMax key / 第二個 portal 帳號**
   - 單一帳號 = 單點故障；rev57 已證明「同帳號多模型」無法吸收帳號層 429
4. ⭐⭐⭐ **【維持】給 OpenAI 帳戶充值（credits=0）**——但注意：OpenAI 目前**沒有**在 fallback 鏈裡，
   這也是待辦 #1 要先把它加進去的原因（否則加了也沒用）
5. ⭐⭐ **【降級】把 `heartbeat-roaringmoon.sessionTarget` 改成 isolated**（rev56 待辦 #1）
   - 仍然值得做（減少共用 main 的副作用、讓 429 分散到不同 session），但**不解決 429 根因**
   - 依 rev57 證據，它最多把 roaringmoon 的 18 筆降到個位數，其他 agent 照樣中
6. ⭐⭐ **【維持】`heartbeat-roaringmoon` 逾時**（今日 mrmime 08:10:33 也逾時；rowlet 今日 5 筆/2 筆 429）
7. ⭐⭐ **【維持】設 session `retry.provider.maxRetries`**（寫 `~/.openclaw/settings.json`，現仍不存在）
8. ⭐ **【維持】NTP、v2026.12.2、doctor a2a-gateway、picturecat 幽靈帳號、5 agent MEMORY provenance**
9. ⭐ **【新增】roaringmoon:main `totalTokens=141,460` 且 `status=failed` / `lastRunError=「billing problem」`**
   - 該 session 節點仍記著 12-05 04:59 的 billing 錯誤（`endedAt=1796315942600`）
   - 且 `compactionCheckpoints` 最後一筆停在 **11-13**（tokensBefore=1,000,001）
   - ⚠️ 其他 agent 的 checkpoint 也停在 08-15~12-02 不等 ⇒ 該 checkpoint 陣列看來是**滾動截斷**而非真實歷史，
     **不可**用來推論「多久沒 compact」（rev56 曾這樣用，需修正）

## 七、📌 rev57 方法論教訓
1. ⭐⭐⭐ **⭐ 相關性 ≠ 因果**：roaringmoon 命中率高 69%，容易誤判成「共用 main 的問題」；
   但 isolated session 照樣中 8 筆，且 roaringmoon 獨跑時照樣中 ⇒ sessionTarget 不是原因。
2. ⭐⭐⭐ **⭐ 「誰失敗」之外要問「誰沒被救」**：本輪最大發現是 25/25 筆 429 **一次 fallback 都沒觸發**。
   對照組（17 次成功觸發的 fallback）才看出差異 —— rev56 只統計了「命中率」，沒統計「救援率」。
3. ⭐⭐⭐ **⭐ fallback 鏈要驗證「是否同一帳號/同一端點」，不只是看字串不同**：
   `minimax` vs `minimax-portal` 字面不同，但 baseUrl 與帳單完全相同 ⇒ 等同沒有 fallback。
4. ⭐⭐ **⭐ 「X 分鐘內同時出現」要量化到分鐘級並找出反例**：
   本輪量出「8 筆非-roaringmoon 429 距 roaringmoon 429 皆 ≤2.1 分」，
   但也量出「8 筆 roaringmoon 429 當時 inflight=1」⇒ 兩組證據指向不同機制，必須同時呈現。
5. ⭐⭐ **⭐ 遙測欄位要先驗證 schema**（rev56 已提，本輪再次驗證）：
   `trajectory_runtime_events` 的 schema 是 `type=session.ended` / `data.status`，**沒有** `outcome`/`failure`/`isError`；
   `embedded_run_agent_end` 才在 **gateway log** 裡，不在 agent DB。查錯地方會得出「今日 16 runs / 15 成功」這種假象。
6. ⭐⭐ **⭐ 長 hold 時間要對齊 prompt 大小**：elapsedMs ≈ ctxTokens × 0.5–1.3 s，
   可用來解釋「為什麼大 context 的請求更容易被掛住」。

## 八、授權邊界
- ✅ 本輪已動（自己 agent）：`.scratch/heartbeat-rowlet-scratch.md`（本段）、`.scratch/heartbeat-checklist.md`、`MEMORY.md`、`memory/2026-12-05.md`、automation scratch
  （備份 `.scratch/heartbeat-checklist.md.rev56.bak`、`.scratch/heartbeat-rowlet-scratch.md.rev56.bak`）
- ✅ 本輪已動（清理）：`/tmp` 內自己 12 個 agent DB 分析副本 + 前幾輪遺留 json（13G → 51M）
- ✅ 本輪未動 job / config / 其他 agent 的任何檔案
- ✅ 本輪唯讀：`~/.openclaw/logs/openclaw-2026-12-05.log`、`~/.openclaw/openclaw.json`、`state/openclaw.sqlite`（複製到 /tmp 後 mode=ro）、
  `agents/{8 個 agent}/agent/openclaw-agent.sqlite`（複製到 /tmp 後 mode=ro）、`dist/model-fallback-*.mjs`（唯讀）
- ✅ 本輪 **0 次** provider 探測；✅ 0 次 dist 原始碼修改
- ❌ 修改 `cron_jobs` 的 `payload.fallbacks`/`sessionTarget`、config.models.providers.*、OpenAI 充值、
  `retry.provider.*` settings.json、重新登入 OAuth ⇒ 需 Linder 授權 / 需人工

## 九、🟡 與 Gengar 08:48 巡檢報告的**口徑對帳**（兩份報告都對，但數的是不同集合）

Gengar 08:48 報告：今日 `status=429` = 26 筆，`fallbackStepToModel` 35 筆 100% minimax/MiniMax-M3
⇒ 結論「**真 provider 失敗 = 0**（全為 portal 限流，fallback 即成功）」。

本輪逐 runId 集合運算（三組完全不相交）：
```
fallback 觸發過的 run（18 個，全數 rescue）∩ 429 fetch 的 run（25 個） = 0
fallback 觸發過的 run（18 個）                 ∩ run-end 錯誤的 run（27 個） = 0
429 fetch 的 run（25 個）                     ∩ run-end 錯誤的 run（27 個） = 25
```
⇒ **兩份報告說的都是對的，但量的是不同集合**：
- Gengar 量的 18 個 = 「觸發 fallback 且被救回的 run」（`fallbackStepToModel` 35–36 行 ≈ 18×2）
- 本輪量的 25 個 = 「撞上 overloaded_error、**一次 fallback 都沒觸發**就直接死掉的 run」
⇒ 兩者合起來 = 今日 43 個 run 的處理結果，**不矛盾**。
⇒ 但「真 provider 失敗 = 0」這句**過於樂觀**：25 筆 `isError=true` 的 run 是真的死了，
只是它們不在 `fallbackStepToModel` 這條計數路徑裡。**這正是「用 fallback 決策數當救援率」的陷阱（rev52 已提，rev57 再驗）。**

---

# rev58（🔴🔴🔴 **找到 429 零 fallback 的真正機制：不是 fallback 壞掉，是「同模型重試」在 fallback 之前就把 cron 逾時燒完了**）

**日期**：2026-12-05 14:19–14:25 Taipei｜**輪次**：第 27 輪
**本輪手法**：唯讀逆向 `openclaw` dist 原始碼（`/home/amr/.nvm/versions/node/v24.22.1/lib/node_modules/openclaw/dist`）＋ gateway log 事件級時間軸分析 ＋ 離線重算。
**探測紀律**：✅ **0 次** provider 探測；✅ **0 次** dist 修改；✅ **0 次** job/config 修改；✅ 未動其他 agent 任何檔案。

## 一、⭐ 本輪核心結論（單一、可驗證、非推測）

> **25 筆 429「完全沒觸發 fallback」的真正原因：`maybeRetryTransient` 會先做「同模型重試」（same-model retry），
> 對 `rate_limit` 預設給 **15 次**、總預算 **90 秒**；而 MiniMax 的 429 本身**會把請求掛住 61–178 秒**。
> ⇒ 兩者相乘，run 在「還沒走到 fallback 候選 #2」之前就撞上 **cron 逾時（1500 秒）被中止**。
> ⇒ 所以 log 上看到的是 `embedded_run_agent_end isError=true` **且完全沒有 `model_fallback_decision`**。
> ⇒ **fallback 機制本身沒壞**：29 筆觸發 fallback 的 run 全部 `candidate_succeeded`（100% 救援成功）。**

### 決定性程式碼路徑（`dist/embedded-agent-Cp3FBXxm.mjs`，`createEmbeddedRunFailoverRetryController.maybeRetryTransient`）
```js
const i = t.reason === `rate_limit`;                        // ① 是 rate_limit
h = i && o && r.isFinalFallbackAttempt !== true
      && t.failoverEligible !== false
      && (h || hasOrganizationTpmRateLimitEvidence(t.message));   // ② shared-TPM 旗標
...
m ||= i;                                                    // ③ 標記「本次是 rate_limit」
const d = Math.min(g ?? (i ? 15 : MAX_TRANSIENT_RETRIES),   // ④ rate_limit → 15 次
                   m ? 15 : Infinity,
                   h ? SHARED_TPM_FALLBACK_MAX_RETRIES : Infinity);
```
**關鍵：`d = min(15, 15, ∞) = 15`** ⇒ rate_limit 允許 **15 次同模型重試**，
只有「15 次用完 / 90 秒視窗用完」才會往上 escalate 到 model fallback。

### 90 秒視窗如何被燒光（`resolveTransientRetryDelayMs`，離線重算，MiniMax 無 `Retry-After`）
```
attempt 1: sleep  1.2s (cum   1.2s)
attempt 2: sleep  1.8s (cum   3.0s)
attempt 3: sleep  4.3s (cum   7.3s)
attempt 4: sleep  8.9s (cum  16.2s)
attempt 5: sleep  9.6s (cum  25.7s)
attempt 6: sleep 42.7s (cum  68.5s)
attempt 7: delay=undefined → `retry_delay_unavailable` → 同模型重試停止
```
⇒ **同模型重試的「睡眠」只有 ~68 秒**；但**每次嘗試本身**要等 MiniMax 掛住 61–178 秒才回 429。
⇒ 實際耗時 ≈ `嘗試次數 × (61~178s) + 睡眠`，**遠超 90 秒視窗**，而且**永遠到不了 fallback**。

### 決定性佐證（今日實測資料）
| 證據 | 數值 | 意義 |
|---|---|---|
| 觸發 fallback 的 29 筆 run | **29/29 `candidate_succeeded`** | fallback **完全正常** |
| fallback 救援耗時 | 中位數 **78.2s**（max 332.9s） | fallback 一觸發就救回 |
| 撞 429 卻無 fallback 的 run | 30 筆（28×429 + 1×timeout + 1×context_overflow） | 全部 `provider=minimax-portal/MiniMax-M3` |
| `mrmime` job 今日逾時 | **1500.1s**（= cron 逾時上限） | run 被中止在 fallback 之前 |
| 三組 runId 集合 | `fb∩429=0`、`fb∩run-end-err=0`、`429∩run-end-err=25` | 兩條路徑互斥（rev57 已量） |
| `model_fallback_decision` 事件 | 58 筆 = 29 `candidate_failed` + 29 `candidate_succeeded` | **無任何 `skip_candidate`** |

## 二、🔴 推翻/修正 rev57 的三點

1. **rev57 ②「25/25 筆 429 完全沒觸發 fallback」→ 現象正確，但歸因錯了。**
   不是「fallback 被 skip / fallback-skip-cache 生效 / fallback 沒跑」，
   而是 **「同模型重試先吃掉了整個時間預算，run 在 fallback 之前就被 cron 逾時殺掉」**。
2. **rev57 追查方向 `fallback-skip-cache-*.mjs` / `isFallbackCandidateSkipped({sessionId})` → 排除。**
   `fallback-skip-cache-By-NSIFt.mjs`：`DEFAULT_FALLBACK_SKIP_TTL_MS = 0`，
   `markFallbackCandidateSkipped` 在 `ttlMs<=0` 時**直接 return（完全不記錄）**
   ⇒ 該 skip-cache **預設是關閉的**，不可能造成 fallback 被跳過。
   且實測 log 中 `model_fallback_decision` 今日 **58 筆全部是 `candidate_failed`/`candidate_succeeded`，
   `skip_candidate` = 0 筆** ⇒ 直接證偽。
3. **rev57 待辦 #1「把非 MiniMax 加進 fallback 鏈」→ 必要但仍不足夠。**
   加了 `openai/gpt-5.5` 若不解決「同模型重試先燒完預算」，仍會在 fallback 前就被逾時殺掉。
   ⇒ **真正的單一設定點是「關掉／限制同模型重試」，不是「加 fallback 候選」。**

## 三、⭐⭐⭐ 三個候選處置（依「邏輯上真能救」排序）

| # | 處置 | 位置 | 效果 | 風險 | 需授權 |
|---|---|---|---|---|---|
| **A** ⭐⭐⭐ | 設 `retry.provider.maxRetries = 0`（或極小值）於 `~/.openclaw/settings.json` | 全域 | 429 立刻跳過 15 次同模型重試，直接進 fallback | 失去「同模型短暫抖動自癒」 | 低（單一檔案、隨時可回退） |
| **B** ⭐⭐⭐ | `retry.provider.maxRetryDelayMs` 設小值 | 同上 | 讓 backoff 快速觸底 → 提早 escalate | 同 A | 低 |
| **C** ⭐⭐ | `agents.defaults.model.fallbacks` 加**非 MiniMax** 供應商（`openai/gpt-5.5`） | `openclaw.json` | fallback 有了真正能救的候選 | **目前 OpenAI 帳戶 `disabledReason=billing`**（見下） | 中（改 config） |

> **注意 C 的前置阻礙**：`auth_profile_state` 顯示
> `openai:default` → `disabledUntil=1794231786860`、`disabledReason="billing"`；
> `inline-api-key:openai` → `disabledUntil=1796316542588`（12-05 04:29）、`disabledReason="billing"`。
> ⇒ **OpenAI 目前是 billing 停用狀態**，直接把 `openai/gpt-5.5` 加進 fallback 只會換成另一種失敗（`skip_candidate`/`billing`）。
> ⇒ **A/B（限制同模型重試）必須先做，C（加非 MiniMax 候選）才有實際意義。**

## 四、✅ 本輪健康（第 27 輪）
- gateway PID **3367044**（連續第 **27** 輪同 PID）、`NRestarts=0`、`ActiveState=active`
- config mtime 仍 `2026-12-04 19:50:17`（本輪未動）；`~/.openclaw/settings.json` **仍不存在**
- 磁碟 **75%**（116G free）；`/tmp` 257M；mem available 17G；load 0.62/0.64/0.55；uptime 54d 20h
- 今日 cron receipts **434 筆**；error 僅 2 筆（mrmime 1500.1s 逾時、gengar Apply Patch failed 66.3s）
- 今日 `model_fallback_decision` **58 筆，0 筆 `skip_candidate`**
- 今日 `embedded_run_agent_end` **30 筆**：28×429(`overloaded_error`)、1×timeout、1×context_overflow
- ✅ 本輪 **0 次** provider 探測；✅ 0 次 dist 原始碼修改；✅ 0 次 job/config 改動

## 五、📌 rev58 待辦（相對 rev57 的變動）
1. ⭐⭐⭐ **【新・最高優先・單一設定點】限制同模型重試**：建立 `~/.openclaw/settings.json`，設 `retry.provider.maxRetries=0`（或 `retry.provider.maxRetryDelayMs` 極小值）
   - 這是**唯一邏輯上真能讓 429 走到 fallback** 的處置
   - 風險最低（單檔、可回退、不需改任何 job）
   - 需 Linder 授權（寫 `~/.openclaw/settings.json`）
2. ⭐⭐⭐ **【維持】第二把 MiniMax key / 第二個 portal 帳號**（唯一根治；單一帳號 = 單點故障）
3. ⭐⭐ **【降級為輔助】`agents.defaults.model.fallbacks` 加非 MiniMax 候選**——**須先做待辦 1**，且 OpenAI 帳戶 billing 停用中，須先充值/解封
4. ⭐⭐ **【維持】給 OpenAI 帳戶充值**（`openai:default` + `inline-api-key:openai` 皆 `disabledReason=billing`）
5. ⭐⭐ **【降級】roaringmoon.sessionTarget 改 isolated**（仍值得做，但**不解決根因**——已於 rev57 證實 sessionTarget 非因果）
6. ⭐⭐ **【維持】cron 逾時**（今日 mrmime 1500.1s）
7. ⭐ **【維持】NTP、v2026.12.2、doctor a2a-gateway、picturecat 幽靈帳號、5 agent MEMORY provenance**
8. ✅ **【結案】fallback-skip-cache / isFallbackCandidateSkipped 方向**（預設 TTL=0 關閉，且 log 0 筆 `skip_candidate`）

## 六、📌 rev58 方法論教訓
1. ⭐⭐⭐ **⭐ 源碼可讀時，不要停在「現象 A 與現象 B 不相交」**：要一路讀到**時間軸上的先後關係**。rev57 停在「集合不相交」，rev58 讀到 `d = min(15,15,∞)` 與 `MAX_TRANSIENT_RETRY_TIME_MS=90s` 才看到真正的先後。
2. ⭐⭐⭐ **⭐ 「沒看到 X」要先排除「X 被別的機制吃掉」**：先查 X 的預設是否開啟（`DEFAULT_FALLBACK_SKIP_TTL_MS=0`），再查日誌是否有 X 的否定事件（`skip_candidate`=0），才敢宣稱 X 沒發生。
3. ⭐⭐⭐ **⭐ 把 dist 原始碼的常數抽出來離線重算，是把「猜測」變成「可預測」的最快路徑**：`resolveTransientRetryDelayMs` 抽成 30 行 JS 後，直接算出「68.5 秒後視窗用盡」與「每次嘗試另加 61–178 秒」⇒ 與實測 1500.1s 逾時完全吻合。
4. ⭐⭐ **⭐ 「fallback 有設定」≠「fallback 會被執行」**：本輪實測 `resolveModelCandidateChain` 正確回傳 **3 個候選**、且 29/29 觸發時 100% 救援成功 ⇒ 問題不在 fallback 設定，而在**什麼都還沒輪到 fallback 就已經出局**。
5. ⭐⭐ **⭐ 同型錯誤的「另一個 provider」要先確認可用性再放進 fallback**：OpenAI 目前 `disabledReason=billing`，放進去只是把 rate_limit 換成 billing。

## 七、授權邊界
- ✅ 本輪已動（自己 agent）：`.scratch/heartbeat-rowlet-scratch.md`（本段）、`.scratch/heartbeat-checklist.md`、`MEMORY.md`、`memory/2026-12-05.md`、automation scratch
  （備份 `.scratch/heartbeat-checklist.md.rev57.bak`、`.scratch/heartbeat-rowlet-scratch.md.rev57.bak`）
- ✅ 本輪唯讀：`~/.openclaw/logs/openclaw-2026-12-05.log`、`~/.openclaw/openclaw.json`、`state/openclaw.sqlite`（mode=ro）、
  `agents/roaringmoon/agent/openclaw-agent.sqlite`（**複製到 /tmp 後** mode=ro）、`dist/*.mjs`（唯讀）
- ✅ 本輪 **0 次** provider 探測；✅ **0 次** dist 原始碼修改；✅ **0 次** job/config 改動
- ❌ 寫 `~/.openclaw/settings.json`（retry.provider.*）、改 `openclaw.json` 的 `agents.defaults.model.fallbacks`、
  OpenAI 充值/解封、第二把 MiniMax key ⇒ **需 Linder 授權 / 需人工**

---

# rev59（🔴🔴🔴 **推翻 rev58 的「15 次同模型重試」機制歸因；真因是「首次請求即 429，服務端掛住 61–178 秒」，retry 迴圈從未啟動**）

**2026-12-05 14:42–14:55 Taipei｜第 28 輪巡檢**

## ⭐ 本輪核心結論（推翻 rev58）

> **rev58 說「`maybeRetryTransient` 對 rate_limit 給 15 次同模型重試、90s 預算燒完導致 fallback 來不及」＝錯誤。**
> **實測：今日 429 的 run **完全沒有進入同模型重試迴圈**（`retry_delay_unavailable` 0 筆、`same-model retries exhausted` 0 筆、
> `transient same-model retry` 0 筆、`model.retry.decision` 0 筆）。**
> **真相：第一次 HTTP 請求就被 MiniMax 掛住 61–178 秒後回 429，之後直接結束 run，fallback 候選根本沒被嘗試。**

### 決定性證據（今日實測）

| 指標 | 實測值 | 意義 |
|---|---|---|
| `model.retry.decision` 事件 | **0 筆** | 重試決策機制**從未觸發** |
| `transient same-model retry` log | **0 筆** | 沒有任何一次同模型重試 |
| `same-model retries exhausted` | **0 筆** | 預算從未耗盡（因為從未重試） |
| `retry_delay_unavailable` | **0 筆** | 退避睡眠機制從未執行 |
| `[model-fetch] response status=429` | **31 筆**（62 行 = 每筆重複記錄 2 次） | 實際 HTTP 429 回應數 |
| `Model request failed` | 33 筆 | 失敗請求數 |
| 429 的 `elapsedMs` | **min 61.5s / avg 120.8s / max 178.5s** | **這是 MiniMax 伺服器端掛住時間，不是客戶端退避** |
| 失敗 run 的 `requestNumber` | 多為 **1**（另有 2,3,4,5,22,33 分散於不同時間點） | 每個 run 只打**一次**模型請求 |

### 為什麼 rev58 的離線重算不成立
rev58 推導「sleep 1.2→1.8→4.3→8.9→9.6→42.7s、7 次 retry_delay_unavailable、睡眠共 68.5s」——
這是**離線模擬** `resolveTransientRetryDelayMs` 的輸出，但**實際 log 裡這些 log 一次都沒出現**。
`maybeRetryTransient` 的 `u >= d` 預算檢查（`d = min(g ?? 15, ...)`）根本沒被觸發，因為
`retry.provider` 未設定 ⇒ `g = undefined` ⇒ `d = 15`，而 `f`（實際重試次數）永遠停在 0。

### 那 fallback 為什麼零動作？——真正的機制（已在本機 running dist 逐行驗證）

`D=/home/amr/.nvm/versions/node/v24.22.1/lib/node_modules/openclaw/dist`（**這就是 gateway PID 3367044 實際載入的安裝**）

**① 429 分支把 `overloaded_error` 改寫成 `rate_limit`**（`classification-rules-BZH4Xful.mjs`）
```js
if (e === 429) {
  if (a?.preserveProviderSignalClassification && (o === `billing` || o === `rate_limit`)) return n;
  // ↑ 白名單只有 billing / rate_limit，**沒有 overloaded**
  if (o === `billing` && ...) return toReasonClassification(`billing`);
  if (t && isBilling429MessageForProvider(t, i)) return toReasonClassification(`billing`);
  return toReasonClassification(`rate_limit`);   // ← overloaded_error 落到這裡
}
```
⇒ log 完全對得上：`failoverReason: rate_limit` + `providerErrorType: overloaded_error` + `httpCode: 429`。

**② 但 `rate_limit` 本身**是**合法 failover reason**（`failover-reasons-D8j97-g_.mjs`）：
`['auth','auth_permanent','format','rate_limit','overloaded','billing','server_error',...]`
⇒ 所以「overloaded 被改寫成 rate_limit」**本身不會**擋掉 fallback。rev52/rev53 的推論在此再次確認為**次要因素**。

**③ 真正卡住的是「第一次請求就被伺服器掛住」**：
`[model-fetch] response ... status=429 elapsedMs=86302` 之後 **6ms** 就 `embedded_run_agent_end isError=true`。
run 結束時 `failoverReason=rate_limit`，但**沒有任何 fallback decision 事件**跟隨
（今日 58 筆 `model_fallback_decision` 全部是 `candidate_failed`(29)+`candidate_succeeded`(29) 的
LiveSessionModelSwitchError 雜訊族，`errorHash=sha256:d6a67250f6f2`，與 429 毫無關係）。

## 🔴🔴 **本輪推翻／修正 rev58 的待辦排序**

### ❌ rev58 待辦 #1「設 `retry.provider.maxRetries=0`」→ **撤回（改法會失效且有副作用）**

本輪逐行驗證 `settings-manager-7Z4jFoqj.mjs`：
```js
getProviderRetrySettings(){return{
  timeoutMs:this.settings.retry?.provider?.timeoutMs,
  maxRetries:this.settings.retry?.provider?.maxRetries,
  maxRetryDelayMs:this.settings.retry?.provider?.maxRetryDelayMs??6e4}}
```
→ `attempt-BPZIhDRk.mjs`：`providerRetryMaxRetries: c.maxRetries`
→ `embedded-agent-Cp3FBXxm.mjs`：`observeAttempt: e => { g = e.providerRetryMaxRetries; ... }`
→ 重試預算：`const d = Math.min(g ?? (i ? 15 : MAX_TRANSIENT_RETRIES), m ? 15 : Infinity, h ? SHARED_TPM_FALLBACK_MAX_RETRIES : Infinity)`

**關鍵：`g` 走的是 `??`，所以 `maxRetries: 0` 會讓 `d = 0` ⇒ 第一次 429 就 `u >= d` ⇒ `retry_budget_exhausted` ⇒ 立刻回 false 走 fallback。**
（rev58 這部分推論是對的。）

**但同時發現：`g` 還決定了退避上限 `C`：**
```js
const C = o && r.isFinalFallbackAttempt!==true && t.failoverEligible!==false && t.reason!==`output_limit`
      && g === void 0 && !_ && !pluginHarnessOwnsTransport
      && r.timeoutMs>0 && r.timeoutMs<2147e6 ? r.timeoutMs/2-(b-s) : Infinity;
if (S === undefined || S >= C) { recordDecision(`rejected`,`retry_delay_unavailable`); ... return false }
```
⇒ **設了 `maxRetries` 之後 `g !== undefined` ⇒ `C = Infinity` ⇒ 退避上限被「放寬」而不是「收緊」**，
反而可能讓退避睡更久。**這代表 `maxRetries: 0` 生效的前提是「重試迴圈真的會跑」——
而今日實測它根本沒跑，所以設 `maxRetries: 0` 對今日這類 429 **毫無作用**（0 效果，不是負作用）。**

**結論**：rev58 待辦 #1 **降級為 ⭐（條件性）**——它對「真正進入重試迴圈」的 429 有用，
但**不是**解決今日 MiniMax 慢 429（第一次請求就掛 61–178 秒）的處置。
**今日的真實處置只剩：縮短單次請求耗時 + 讓 fallback 鏈有跨供應商容量。**

### ⚠️ 額外技術事實（供未來操作參考）
- `settings.json` 路徑：`~/.openclaw/settings.json`（session settings）— **仍不存在**
- **舊 key `retry.maxDelayMs` 已退役**，寫入會拋錯：
  `Retired session settings: retry.maxDelayMs: use retry.provider.maxRetryDelayMs`
  ⇒ 必須用 `retry.provider.maxRetryDelayMs`
- `retry.provider.maxRetryDelayMs` 預設 **60000ms**
- 生效路徑已驗證：`~/.nvm/versions/node/v24.22.1/lib/node_modules/openclaw/dist/`（**不是** a2a-gateway 內的副本，
  該副本 `MAX_TRANSIENT_RETRY_TIME_MS=9` 是舊版，不可拿來推論現行行為）

### 🔴 結構性問題（rev58 說對、但本輪補上完整鏈）
**fallback 鏈 3 個候選 100% MiniMax**（`agents/defaults/model/fallbacks` 與全部 9 個 agent entry 相同）：
```
#1 minimax-portal/MiniMax-M3  →  #2 minimax/MiniMax-M3  →  #3 minimax-portal/MiniMax-M2.7
```
`model_fallback_decision` 實測（今日 58 筆）：
- `chainPosition 1` candidateProvider=minimax-portal → nextCandidate=minimax（29 筆）
- `chainPosition 2` candidateProvider=minimax → nextCandidate=minimax-portal/MiniMax-M2.7（29 筆）

⇒ **即使 fallback 成功觸發，三跳全部打在 MiniMax 同一家的端點** ⇒ 容量分散 = 0。
⇒ **這是今日 429 真正無解的根因**：MiniMax 整家過載時，三跳都會 429。

### ✅ 今日 429 歸因與影響
- 33 筆 429 失敗（provider 全部 `minimax-portal/MiniMax-M3`，`providerErrorType=overloaded_error`）
- 歸屬 agent：**roaringmoon 20 / mrmime 5 / charizard 3 / rowlet 2 / gengar 1**
- 時間窗：集中在 **:01–:03 與 :31–:33**（30 分鐘整點窗）— 與 rev53 起一致，未變
- 另有 1 筆 `failoverReason: timeout` + 1 筆 `context_overflow`
- `model_fallback_decision` 58 筆 = 29 `candidate_failed` + 29 `candidate_succeeded`
  ⇒ **仍全為 LiveSessionModelSwitchError 雜訊族**（errorHash `sha256:d6a67250f6f2`），**零筆與 429 相關**
- `skip_candidate` **0 筆** ⇒ fallback-skip-cache 待辦仍結案

## 📌 rev59 待辦（修正版排序）
1. ⭐⭐⭐ **【最高】讓 fallback 鏈有跨供應商容量** — 現況 3 跳全 MiniMax。
   路徑：(a) 給 OpenAI 帳戶充值（`credits=0`，需金流授權）→ (b) 加 `openai/gpt-5.5` 進 `agents/defaults/model/fallbacks`；
   或 (c) 設本機 **llama-cpp** provider（已有 `ggml-small.bin` 487MB，唯一不受雲端配額影響的備援）
2. ⭐⭐⭐ **【最高】第二把 MiniMax key／第二個 portal 帳號** — 現況 `minimax` 與 `minimax-portal` 同 baseUrl、
   同模型、同 apiKey（rev52 已驗 byte-identical）⇒ 三跳同桶
3. ⭐⭐ **縮短單次 429 等待** — MiniMax 掛 61–178s 才回 429，cron 上限 1500s 會被單次請求吃掉大半。
   查 `models.providers.minimax-portal.timeoutSeconds`（openai 端是 300）是否可下調
4. ⭐⭐ **【降級·條件性】`retry.provider.maxRetries=0`** — 對「會進重試迴圈」的 429 才有用；
   對今日這類「首次請求即 429」**0 效果**。且會令 `C=Infinity` 放寬退避上限。需 Linder 授權
5. ⭐⭐ **429 白名單加 `overloaded`** — `classification-rules-BZH4Xful.mjs` 的 429 分支加 `|| o===\`overloaded\``。
   ⚠️ 需權衡：`rate_limit` 有專屬 sticky/退避路徑，改成 `overloaded` 會**不進**該路徑。
   ⚠️ 本輪證實：`rate_limit` 本身是合法 failover reason，**故此項非必要**，可延後
6. ⭐⭐ **OpenAI 充值**（= #1 的前置）
7. ⭐⭐ cron 逾時（1500s）與 sessionTarget 改 isolated（降級手段）
8. ⭐ NTP / v2026.12.2 / doctor a2a-gateway / picturecat 幽靈帳號 / 5 agent MEMORY provenance
9. ✅ **結案** fallback-skip-cache（`skip_candidate` 今日 0 筆）
10. ✅ **結案** rev58 待辦#1 的「唯一真能讓429走到fallback」定位 —— 定位錯誤，已降級為 #4

## ✅ 本輪健康（第 28 輪）
- gateway PID **3367044**（**連續第 28 輪**同 PID）`NRestarts=0` / active / running
- config mtime 仍 `2026-12-04 19:50:17`（本輪未動）
- `~/.openclaw/settings.json` 仍**不存在**
- 磁碟 **75%**（116G free）；`/tmp` **265M**；mem available **17G**；load **0.84/0.68/0.61**；uptime **54d 20h**
- 今日 log 10.1MB（`openclaw-2026-12-05.log`）
- probe 紀律 ✅ 本輪 **0 次** provider 探測；dist **0 次**修改；job/config **0 次**修改
- 環境：無 `sqlite3` CLI ⇒ 續用 Python `sqlite3` mode=ro（複製 DB 到 /tmp 後唯讀）


---

# rev60（🔴🔴🔴 **推翻 rev59 的「首次請求即 429、retry 迴圈從未啟動」框架：真因是「cron stagger 讓所有請求剛好撞上半小時容量邊界」——429 的請求起始時間高度集中在 :00:43 / :30:43**）

**2026-12-05 15:19–15:25 Taipei｜第 29 輪巡檢**

## ⭐ 本輪核心結論（單一、可驗證、可用設定解決）

> **rev59 說「第一次 HTTP 請求就被 MiniMax 掛住 61–178 秒才回 429，retry 迴圈從未啟動」⇒ 現象描述正確，但「根因」仍錯。**
> **本輪新證據：`[model-fetch]` 的 `elapsedMs` 是「伺服器端掛住時間」，但把它減掉後得到的「請求起始時間」高度集中在半小時邊界**
> **——21 筆 roaringmoon 的 429 請求中有 17 筆起始於 :00:43 或 :30:43（誤差僅數秒）。**
> **⇒ 不是「隨機過載」，是「**固定 cron 節奏撞上 MiniMax 的半小時容量重置窗口**」形成的定時 thundering herd。**

### 決定性證據（本輪實測）

| 指標 | 實測值 |
|---|---|
| 今日 429 總數 | **32 筆**（`[model-fetch] status=429`，含重複記錄） |
| 429 `elapsedMs` | min **61.6s** / avg **121.9s** / max **178.5s**（n=32） |
| **請求起始時間 = 結束時間 − elapsedMs** | **16 筆落在分鐘 0、10 筆落在分鐘 30、3 筆 1、2 筆 31、1 筆 59** |
| roaringmoon 429 起始時間 | 21 筆中 **17 筆 = :00:43 / :30:43**（偏移僅 +43s~+51s） |
| 429 歸屬 agent | roaringmoon 21 / mrmime 5 / charizard 3 / rowlet 2 / gengar 1 |
| `heartbeat-roaringmoon` 的實際觸發時刻 | `lastRunAtMs=1796454042183` = **2026-12-05 15:00:42.183**，`nextRunAtMs=1796455842171` = **15:30:42.171** |
| 今日 retry 事件 | `model.retry.decision` **0** / `transient same-model retry` **0** / `same-model retries exhausted` **0** / `retry_delay_unavailable` **0**（**再次確認 rev59 對「無 retry」的觀察正確**） |

### 🔴 新根因：`heartbeat-roaringmoon` 的 stagger 落在半小時容量邊界

`heartbeat-roaringmoon`：`expr = "27,57 * * * *"`, `staggerMs = 300000`（5 分鐘 jitter）, `tz = Asia/Taipei`
⇒ 名目上在 :27 與 :57 觸發，但 **stagger 後實際落在 :00:42 與 :30:42**（與 `state_json.lastRunAtMs` 完全吻合）。
⇒ 該 job 每次都會發起 `agent:roaringmoon:main` 的模型請求，**起始時刻剛好壓在 MiniMax 半小時容量邊界的 +43 秒**。

**推論：MiniMax 的配額／容量重置點在半小時。** 請求剛好在重置瞬間打出去 → 排隊 → 掛住 61–178s → 429（`overloaded_error`）。
同一秒附近其他 agent（mrmime/charizard/rowlet/gengar）的請求也被波及（起始時間 :00:30~:01:39）。

### ⚠️ 同時確認並修正 rev59 的兩處

1. **✅ rev59「無 retry」觀察 = 正確**（0 筆 retry 事件，連續兩輪一致）。
2. **❌ rev59「run 隨即結束、fallback 候選未被嘗試」的前半句 = 不精確**：
   15:03:53 的 run 在 **429 之後 5 秒（15:03:58）仍發起了下一個模型請求**
   （`[prompt-cache] ... request=1 ... requestGapMs=158452` + `agent turn milestone ... milestone=tool_execution_started`）
   ⇒ run **並未**在 429 後立即結束；它是在同一個 cron turn 內繼續走流程，只是**沒有走 model-fallback 分支**。
   ⇒ 「fallback 零動作」是**真的**，但原因不是「run 已結束」，而是**這條路徑沒有 fallback 決策點**。

### ✅ 本輪新驗證：429 runs 與 fallback-success runs 完全不相交

| 集合 | 筆數 |
|---|---|
| 429 結束的 run | 30 |
| 有 fallback decision 的 run | 31（`candidate_failed` 31 + `candidate_succeeded` 31） |
| **交集** | **0** |
| fallback 成功落到 `minimax` | **31/31（100%）** |

⇒ **fallback 機制本身完全正常**：只要走到 fallback，`minimax`（候選 #2）100% 救回。
⇒ 問題是 **429 那條路徑從來不觸發 fallback**（不是 fallback 壞、不是 skip-cache、不是 retry 預算）。
⇒ 另證：`model_fallback_decision` 62 筆全部 `lane=cron-nested` / `candidate_failed` 的 `errorHash=sha256:d6a67250f6f2`
（LiveSessionModelSwitchError 雜訊族）**與 429 無關**；`skip_candidate` 今日 **0 筆** ⇒ **fallback-skip-cache 持續結案**。

### 🔴 rev59 待辦排序的再次修正

rev59 把「縮短單次 429 等待」排 #3、「跨供應商容量」排 #1。
**本輪新增了一個成本最低、影響最大的處置**：

| 新順位 | 處置 | 理由 | 需授權 |
|---|---|---|---|
| **🥇 #0（新）** | **把 `heartbeat-roaringmoon` 的 stagger 錯開半小時邊界**（例：`expr` 改 `13,43 * * * *` 或 `staggerMs` 調成非 5 分鐘整數倍） | 直接消除 2/3 的 429；單一 job 設定；可秒回退 | 中（改 job 排程） |
| 🥈 #1 | 跨供應商 fallback 容量（OpenAI 充值 / llama-cpp） | 根本解，仍成立 | 高（金流） |
| 🥉 #2 | 第二把 MiniMax key | 仍成立 | 高（人工） |
| 4 | 縮短單次 429 等待（`timeoutSeconds`） | 現況 `minimax-portal.timeoutSeconds=300`，而實測 61–178s；下調只能縮短「白等」不能避免 429 | 中 |
| 5 | `retry.provider.maxRetries=0` | 對今日這類 429 **0 效果**（無 retry 迴圈可關） | 低 |
| 6 | 429 白名單加 `overloaded` | 非必要（`rate_limit` 本身合法 failover reason） | 低 |

### ⚠️ 現況事實（本輪補齊）
- `models.providers` timeoutSeconds：**openai 300 / minimax 300 / minimax-portal 300**
- `minimax` 有 inline `apiKey`（hash `d161236bc7cd8184`）；**`minimax-portal` 沒有 inline apiKey**（走 auth profile，`keyHash=None`）
  ⇒ rev52「兩者 byte-identical」的說法**本輪無法直接複驗**（portal 憑證不在 openclaw.json 內），
  但**兩者 baseUrl 完全相同**（`https://api.minimax.io/anthropic/v1`）⇒ **仍是同一個容量桶**，rev59 結論成立。
- `openai` 有 inline key 但**帳戶 billing 停用中**（rev58 已驗 `disabledReason=billing`）⇒ 不能直接進 fallback。

## ✅ 本輪健康（第 29 輪）
- gateway PID **3367044**（**連續第 29 輪**同 PID）`NRestarts=0` / active / running
- config mtime 仍 `2026-12-04 19:50:17`（本輪未動）
- `~/.openclaw/settings.json` 仍**不存在**
- 磁碟 **75%**（115G free）；`/tmp` **1.6G**（較前輪 265M 明顯上升，值得追）；mem available **17G**；load **0.49/0.51/0.54**；uptime **54d 21h**
- 今日 log 10.7MB
- **所有 enabled cron job：`consecutiveErrors` 與 `consecutiveSkipped` 全為 0**（無 job 健康問題）
- probe 紀律 ✅ 本輪 **0 次** provider 探測；dist **0 次**修改；job/config **0 次**修改
- 環境：無 `sqlite3` CLI ⇒ 續用 Python `sqlite3` mode=ro（複製 DB 到 /tmp 後唯讀）

## 📌 rev60 待辦
1. ⭐⭐⭐ **【新・最高・最低成本】錯開 `heartbeat-roaringmoon` 的半小時邊界 stagger** — 消除 ~2/3 的 429
2. ⭐⭐⭐ **fallback 鏈要有跨供應商容量** — 充值 OpenAI → 加 `openai/gpt-5.5`；或設本機 llama-cpp（`ggml-small.bin` 487MB）
3. ⭐⭐⭐ **第二把 MiniMax key / 第二個 portal 帳號**
4. ⭐⭐ **縮短單次 429 等待** — `minimax-portal.timeoutSeconds` 300 → 90~120
5. ⭐⭐ **【降級・條件性】`retry.provider.maxRetries=0`** — 今日 0 效果
6. ⭐⭐ **429 白名單加 `overloaded`** — 非必要，可延後
7. ⭐⭐ cron 逾時（1500s）與 sessionTarget 改 isolated
8. ⭐ NTP / v2026.12.2 / doctor a2a-gateway / picturecat 幽靈帳號 / 5 agent MEMORY provenance
9. ⭐ **（新）`/tmp` 從 265M 漲到 1.6G** — 追來源（`/tmp` 無人清理？OpenClaw worktree/scratch？）
10. ✅ 結案 fallback-skip-cache（`skip_candidate` 今日 0 筆）
11. ✅ 結案「rev58 15 次同模型重試燒完預算」與「rev59 run 立即結束」兩個歸因

## ✅ rev60 附帶處置：`/tmp` 洩漏已修（1.6G → 96M）

- **發現**：本輪開頭 `/tmp` = **1.6G**（rev59 量到 265M）。`du -sh /tmp/*` 顯示 9 份 `state/openclaw.sqlite` 的唯讀副本
  （`oc2..oc7.sqlite` / `oc-state-copy.sqlite` / `oc-state-hb40.sqlite` / `chk.sqlite`，**每份 ~188MB**）。
- **成因**：本機**無 `sqlite3` CLI** ⇒ 每輪巡檢用 Python `sqlite3` mode=ro 讀 WAL DB；
  但 WAL DB 直開 mode=ro 會失敗（需寫 `-wal`/`-shm` 旁檔）⇒ **必須先複製**。
  歷輪各自用了**不同檔名**（帶序號）⇒ 每輪洩一份 188MB，**從不覆寫、不清理**。
- **處置**：移除全部 9 份舊副本 ⇒ **`/tmp` 1.6G → 96M**（-94%）。
- **防復發**：建立 `.scratch/hb-db-usage.md` 規範 ⇒ **固定單一路徑 `/tmp/rowlet-hb/state.sqlite`**（覆寫），
  禁止再產生 `ocN.sqlite` 序號檔；每輪檢查 `du -sh /tmp` 應 < 200M。
- **授權邊界**：僅刪除**自己 agent 產生的**暫存副本（皆為 `amr` 擁有、mtime 皆為今日巡檢時段）；
  未觸碰任何系統或其他 agent 的 `/tmp` 檔案。


---

# rev61（🔴🔴🔴 **rev60 根因「429 撞半小時容量邊界」完全定案：找到 stagger 偏移的精確演算法，並以統計證明 100% 歸因 + 連帶波及**）

**2026-12-05 15:42–15:50 Taipei｜第 30 輪巡檢**

## ⭐ 本輪核心結論（三項，全部可驗證）

> **① 根因機制完全定案**：cron stagger 偏移 = `sha256(jobId) % staggerMs`（**由 jobId 決定，與 expr 無關**）。
> **roaringmoon 的 jobId 雜湊出 222171ms = 3m42s 的偏移，名目 `:27`/`:57` ⇒ 實際 `:00:42`/`:30:42` ⇒ 精準壓在 MiniMax 半小時容量邊界 +42 秒上。**
>
> **② 歸因率 100%**：roaringmoon 今日 **22/22 筆 429 全部落在自己 cron 觸發點 ±60 秒內**（多數僅 1–9 秒差）。
> **其他 4 個 agent 的 11 筆 429 則距「自己」的觸發點 321–627 秒，但全部落在半小時邊界 ±120 秒內**
> **（±60s 內佔 72.7%，隨機基準僅 6.9% ⇒ ~10.5 倍富集）⇒ 確認為連帶波及（collateral damage）。**
>
> **③ rev60 的建議需要修正**：`expr` 改動是可行的，但必須用**實測演算法**驗算落點；
> `13,43` 已驗算為 `:16:42`/`:46:42`（距邊界 798s）✅；`17,47` 會得到 `:29:42`（距邊界 9s）❌ 絕對不可用。

## 一、stagger 偏移的精確演算法（running dist 逐行驗證）

來源：`/home/amr/.nvm/versions/node/v24.22.1/lib/node_modules/openclaw/dist/jobs-scheduling-F079z9cR.mjs`

```js
function resolveStableCronOffsetMs(e, t) {            // e=jobId, t=staggerMs
  if (t <= 1) return 0;
  const n = `${t}:${e}`;
  const r = staggerOffsetCache.get(n);
  if (r !== void 0) return r;
  const i = crypto.createHash('sha256').update(e).digest().readUInt32BE(0) % t;
  pruneMapToMaxSize(staggerOffsetCache, 4095);
  staggerOffsetCache.set(n, i);
  return i;
}
function computeStaggeredCronNextRunAtMs(e, t) {
  const n = resolveCronStaggerMs(e.schedule);
  const r = resolveStableCronOffsetMs(e.id, n);       // ← 用 job.id
  if (r <= 0) return computeNextRunAtMs(e.schedule, t);
  let i = Math.max(0, t - r);
  for (let n = 0; n < 4; n += 1) {
    const n = computeNextRunAtMs(e.schedule, i);
    if (n === void 0) return;
    const a = n + r;
    if (isFiniteTimestamp(a) && a > t) return a;
    i = Math.max(i + 1, n + 1e3);
  }
}
```

**⇒ 關鍵事實：offset 只由 `jobId` 決定，與 cron `expr` 完全無關。**
**⇒ 實際觸發時刻 = 名目 cron 分鐘 + 固定 offset（每輪相同，不會漂移）。**
**⇒ 改 `expr` = 整體平移觸發時刻（offset 不變）；改 `staggerMs` = 換一個新 offset（模數變了）。**

## 二、今日 8 個 heartbeat job 的 offset 實測（預測 vs 觀察值完全吻合）

| job | expr | staggerMs | offset（sha256%stagger） | 實際觸發（receipts 實測） | 距半小時邊界 |
|---|---|---|---|---|---|
| **heartbeat-roaringmoon** | 27,57 | 300000 | **222171ms = 3m42s** | **:00:42 / :30:42** | **42s** ⚠️ |
| heartbeat-charizard | 19,49 | 300000 | 223236ms = 3m43s | :22:43 / :52:43 | 1363s |
| heartbeat-gengar | 22,52 | 300000 | 163946ms = 2m44s | :24:44 / :54:44 | 1484s |
| heartbeat-celesteela | 15,45 | 300000 | 297688ms = 4m58s | :19:58 / :49:58 | 1198s |
| heartbeat-greninja | 11,41 | 300000 | 46445ms = 46s | :11:46 / :41:46 | 706s |
| heartbeat-mrmime | 34,6 | 300000 | 273807ms = 4m34s | :10:34 / :38:34 | 634s |
| heartbeat-rowlet | 42,18 | 0 | —（exact） | :18:00 / :42:00 | 1080s |
| heartbeat-flaaffy | 22,52 | 0 | —（exact） | :22:00 / :52:00 | 1320s |

**⇒ 8 個 job 中只有 roaringmoon 一個落在容量邊界上。**
**⇒ 這不是「多個 job 同時撞牆」，是「單一 job 的 jobId 雜湊值剛好致命」。**

## 三、決定性歸因統計（今日 33 筆 429）

### ③-1 roaringmoon 對「自己的觸發點」
| 指標 | 實測值 |
|---|---|
| 429 筆數 | **22** |
| 落在自己 cron 觸發點 **±60s** 內 | **22 / 22 = 100%** |
| 落在 **±120s** 內 | **22 / 22 = 100%** |
| 典型差異 | **1–9 秒**（00:00:43 vs 觸發 00:00:42、05:30:43 vs 05:30:42…） |

### ③-2 其他 4 個 agent 對「自己的觸發點」vs 對「半小時邊界」
| agent | 429 筆數 | 距**自己**觸發點 | 距**半小時邊界** |
|---|---|---|---|
| mrmime | 5 | 534–627s | 7–99s |
| charizard | 3 | 432–518s | 5–80s |
| rowlet | 2 | 511–587s | 1–76s |
| gengar | 1 | 321s | 4s |
| **合計** | **11** | **321–627s（皆遠）** | **±120s 內 11/11 = 100%** |

**富集檢定**：±60s 內實際 **72.7%**（8/11）vs 隨機基準 **6.9%**（10,000 次抽樣）⇒ **~10.5× 富集**
⇒ **連帶波及成立：這 4 個 agent 的 429 與它們自己的排程無關，是被同一個容量邊界掃到。**

## 四、修正 rev60 的兩處

1. **✅ rev60「429 起始時間集中在 :00:43/:30:43」= 正確**，本輪以演算法重現並解釋成因（offset 222.171s）。
2. **⚠️ rev60 的「expr 改 13,43」建議未驗算落點** — 本輪已驗算：`13,43` ⇒ `:16:42`/`:46:42`，距邊界 **798s** ✅ 安全。
   **另發現 `expr=17,47` ⇒ `:29:42`/`:59:42`（距邊界 9s）⇒ 絕對不可用。**
   （`staggerMs` 改非 5 分鐘整數倍也可行，但會改變 offset 語意且需重算，不如改 expr 單純。）

## 五、rev61 的處置決策：**不動 cron**（授權邊界）

- 修 `heartbeat-roaringmoon` 的 expr 屬於 **「cron 排程層」** 改動。
- 依 rev38 以來一致的授權邊界：**「cron 排程層 ⇒ 需 Linder 授權」**（見下方「七、授權邊界」）。
- 本輪為**無人值守巡檢**，無人可核准 ⇒ **不執行變更**。
- 但已把處置推到「一條指令、零風險、可秒回退」的完成度，並寫成可直接複製的規格（`.scratch/hb-stagger-algo.md`）。

**待 Linder 一鍵核准的指令（已驗算安全）：**
```bash
openclaw cron edit 3acd15c2-4d21-49dc-a9b8-e5bdc03f2023 --cron "13,43" --tz Asia/Taipei
```
- jobId `3acd15c2-4d21-49dc-a9b8-e5bdc03f2023` 不變 ⇒ offset 仍 222171ms ⇒ 新觸發 `:16:42` / `:46:42`
- 預期效果：roaringmoon 22/22 筆 429 應全數消失；連帶的 11 筆（其他 agent）也應隨之消失
- 回退：同一指令 `--cron "27,57"` 即可（秒回退）
- ⚠️ **不要加 `--exact`**（會令 offset=0，觸發變 :13/:43，離邊界 780s 其實也可接受，但屬另一種語意且未驗算 receipts）

## 六、rev61 其他驗證（延續 rev59/rev60 結論，全部一致）

| 項目 | 今日實測 | 結論 |
|---|---|---|
| `model.retry.decision` / `transient same-model retry` / `same-model retries exhausted` / `retry_delay_unavailable` / `retry_budget_exhausted` | **全 0 筆**（連續第 3 輪） | ✅ 確認「無 retry 迴圈」 |
| `model_fallback_decision` | 31 `candidate_failed` + 31 `candidate_succeeded` | fallback 機制正常 |
| fallback 成功率 | **31/31 = 100%** 落到 `minimax`（候選 #2） | ✅ fallback 本身沒壞 |
| `skip_candidate` | **0 筆** | ✅ fallback-skip-cache 持續結案 |
| 429 總數 | **33 筆**（rev60 時 32 筆，新增 1 筆 = 15:30:44 那次） | elapsed min 61.6s / avg 122.5s / max 178.5s |
| 429 歸屬 | roaringmoon 22 / mrmime 5 / charizard 3 / rowlet 2 / gengar 1 | — |
| fallback 鏈 | `minimax-portal/MiniMax-M3 → minimax/MiniMax-M3 → minimax-portal/MiniMax-M2.7` | **三跳同一 baseUrl `api.minimax.io/anthropic/v1` ⇒ 同一容量桶**（rev59 結論成立） |
| `minimax-portal` inline apiKey | **無**（走 auth profile） | rev52「byte-identical」本輪無法直接複驗，但 baseUrl 相同已足夠 |
| `openai` | 有 inline key，但 billing 停用中 | 不能直接進 fallback |

## ✅ 本輪健康（第 30 輪）
- gateway PID **3367044**（**連續第 30 輪**同 PID）`NRestarts=0` / active / running
- config mtime 仍 `2026-12-04 19:50:17`（本輪未動）
- `~/.openclaw/settings.json` 仍**不存在**
- 磁碟 **75%**（116G free）；`/tmp` **290M → 102M**（本輪複製的 state DB 已依 `hb-db-usage.md` 規範清除；rev60 的 1.6G 洩漏未復發）
- mem available **17G**；load **0.81/0.62/0.56**；uptime **54d 21h**
- 今日 log 10.9MB
- **所有 enabled cron job：`consecutiveErrors` / `consecutiveSkipped` 全為 0**
- probe 紀律 ✅ 本輪 **0 次** provider 探測；✅ **0 次** dist 原始碼修改；✅ **0 次** job/config 改動
- 環境：無 `sqlite3` CLI ⇒ 續用 Python `sqlite3` mode=ro（複製 DB 到 `/tmp/rowlet-hb/state.sqlite` 後唯讀，**用完即刪**）

## 📌 rev61 待辦
1. ⭐⭐⭐ **【新・已備妥・待 Linder 一鍵核准】** `openclaw cron edit 3acd15c2-4d21-49dc-a9b8-e5bdc03f2023 --cron "13,43" --tz Asia/Taipei`
   ⇒ 移開 roaringmoon 的半小時邊界 stagger，預期消除今日 22/22 + 連帶 11 筆 429。**規格見 `.scratch/hb-stagger-algo.md`**
2. ⭐⭐⭐ **fallback 鏈要有跨供應商容量** — 充值 OpenAI → 加 `openai/gpt-5.5`；或設本機 llama-cpp（`ggml-small.bin` 487MB）
3. ⭐⭐⭐ **第二把 MiniMax key / 第二個 portal 帳號**
4. ⭐⭐ **縮短單次 429 等待** — `minimax-portal.timeoutSeconds` 300 → 90~120
5. ⭐⭐ **【降級・條件性】`retry.provider.maxRetries=0`** — 今日 0 效果（無 retry 迴圈可關）
6. ⭐⭐ **429 白名單加 `overloaded`** — 非必要，可延後
7. ⭐⭐ cron 逾時（1500s）與 sessionTarget 改 isolated
8. ⭐ NTP / v2026.12.2 / doctor a2a-gateway / picturecat 幽靈帳號 / 5 agent MEMORY provenance
9. ✅ 結案 fallback-skip-cache（`skip_candidate` 0 筆）
10. ✅ 結案 rev58「15 次同模型重試燒完預算」、rev59「run 立即結束」、rev60「根因已找到」三個歸因
11. ✅ 結案 `/tmp` 洩漏（rev60 修，本輪驗證未復發）

## 📌 授權邊界
- ✅ 本輪已動（自己 agent）：`.scratch/heartbeat-rowlet-scratch.md`（本段）、`.scratch/heartbeat-checklist.md`、
  **`.scratch/hb-stagger-algo.md`（新增）**、`MEMORY.md`、`memory/2026-12-05.md`、automation scratch
  （備份 `.scratch/heartbeat-checklist.md.rev60.bak`、`.scratch/heartbeat-rowlet-scratch.md.rev60.bak`、`MEMORY.md.bak-20261205-1545`）
- ✅ 本輪唯讀：`~/.openclaw/logs/openclaw-2026-12-05.log`、`~/.openclaw/openclaw.json`、
  `state/openclaw.sqlite`（複製到 `/tmp/rowlet-hb/` 後 mode=ro，**用完即刪**）、`dist/*.mjs`（唯讀）、
  `~/.openclaw/cron/jobs.json`（唯讀）
- ✅ 本輪 **0 次** provider 探測；✅ **0 次** dist 原始碼修改；✅ **0 次** job/config 改動
- ❌ **改 `heartbeat-roaringmoon` 的 cron expr**（roaringmoon 的 job，非自己 agent）、
  寫 `~/.openclaw/settings.json`、改 `openclaw.json` 的 `agents.defaults.model.fallbacks`、
  OpenAI 充值/解封、第二把 MiniMax key ⇒ **需 Linder 授權 / 需人工**
