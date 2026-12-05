# Heartbeat Checklist — rowlet (rev61, 2026-12-05 15:50 Taipei)

## 檢查項目（輪流）
- Email — **未配置**（無 email/gmail plugin、無 secret、無 CLI）。跳過。
- Calendar — **未配置**（無 google/gcal plugin、無 oauth cred）。跳過。

---

# rev61（🔴🔴🔴 **根因完全定案：stagger 偏移 = `sha256(jobId) % staggerMs`；roaringmoon 22/22 筆 429 落在自己觸發點 ±60s（100% 歸因），其餘 11 筆為連帶波及（±60s 富集 10.5×）**）

**完整版見 `.scratch/heartbeat-rowlet-scratch.md`（rev61）末段；stagger 演算法與處置規格見 `.scratch/hb-stagger-algo.md`。**

## ⭐ 本輪核心結論

> **rev60 的「429 撞半小時容量邊界」方向正確，但只知其然、不知其所以然。本輪找到精確機制並做出統計定案：**
>
> **① 機制**：cron stagger 偏移 = `sha256(jobId) % staggerMs`（**由 jobId 決定，與 expr 無關**）。
> roaringmoon 的 jobId `3acd15c2-…` 雜湊出 **222171ms = 3m42s** 偏移 ⇒ 名目 `:27`/`:57` ⇒ 實際 **`:00:42`/`:30:42`** ⇒ 精準壓在 MiniMax 半小時容量邊界 **+42 秒**。
>
> **② 歸因 100%**：roaringmoon 今日 **22/22 筆 429 全在自己觸發點 ±60 秒內**（多數差 1–9 秒）。
> 其他 4 個 agent 的 **11 筆** 429 距「自己」觸發點 321–627 秒，但 **11/11 全在半小時邊界 ±120s 內**
> （±60s 內 72.7% vs 隨機基準 6.9% ⇒ **10.5× 富集**）⇒ **連帶波及成立**。
>
> **③ 8 個 heartbeat job 中只有 roaringmoon 撞邊界**（其餘最近 634s）⇒ 單一 job 的 jobId 雜湊值致命，非多 job 同撞。

### 決定性證據
| 指標 | 實測值 |
|---|---|
| 429 總數 | **33 筆**（rev60 時 32，新增 1 = 15:30:44 那次） |
| elapsedMs | min **61.6s** / avg **122.5s** / max **178.5s** |
| roaringmoon 429 落在**自己觸發點** ±60s | **22/22 = 100%**（典型差 1–9s） |
| 其他 agent 429 落在**自己觸發點** | 321–627s（皆遠，無關聯） |
| 其他 agent 429 落在**半小時邊界** ±120s | **11/11 = 100%** |
| ±60s 富集比 | 實際 **72.7%** vs 隨機基準 **6.9%**（10,000 抽樣）= **10.5×** |
| 其他 7 個 heartbeat job 距邊界 | 634–1603s（皆不撞） |
| retry 事件（5 種） | **全 0 筆**（連續第 3 輪確認） |
| fallback 成功率 | **31/31 = 100%**（落到 `minimax` 候選 #2）；`skip_candidate` **0 筆** |

### 🔴 修正 rev60 的建議：expr 必須驗算落點
| expr | 實際觸發 | 距邊界 | 判定 |
|---|---|---|---|
| 27,57（現行） | :00:42 / :30:42 | **42s** | ❌ |
| **13,43**（rev60 建議，已驗算） | **:16:42 / :46:42** | **798s** | ✅ **可用** |
| 17,47 | :29:42 / :59:42 | 9s | ❌ **絕對不可用** |

### 🔴 處置決策：**本輪不動 cron**（授權邊界）
改 `heartbeat-roaringmoon`（**roaringmoon 的 job**）的 expr 屬「cron 排程層」⇒ 依 rev38 以來一致邊界**需 Linder 授權**；
本輪無人值守、無人可核准 ⇒ **不執行變更**。已把處置推到「一條指令、零風險、可秒回退」的完成度：

```bash
openclaw cron edit 3acd15c2-4d21-49dc-a9b8-e5bdc03f2023 --cron "13,43" --tz Asia/Taipei
```
（jobId 不變 ⇒ offset 仍 222171ms ⇒ 新觸發 `:16:42`/`:46:42`；回退＝同一指令改回 `27,57`；
⚠️ 不要加 `--exact`）

## 📌 rev61 待辦
1. ⭐⭐⭐ **【已備妥・待 Linder 一鍵核准】** 上開那條 cron edit 指令 ⇒ 預期消除 22/22 + 連帶 11 筆 429。規格：`.scratch/hb-stagger-algo.md`
2. ⭐⭐⭐ **fallback 鏈要有跨供應商容量** — 充值 OpenAI → 加 `openai/gpt-5.5`；或設本機 llama-cpp（`ggml-small.bin` 487MB）
3. ⭐⭐⭐ **第二把 MiniMax key / 第二個 portal 帳號**
4. ⭐⭐ **縮短單次 429 等待** — `minimax-portal.timeoutSeconds` 300 → 90~120
5. ⭐⭐ **【降級・條件性】`retry.provider.maxRetries=0`** — 今日 0 效果
6. ⭐⭐ **429 白名單加 `overloaded`** — 非必要，可延後
7. ⭐⭐ cron 逾時（1500s）與 sessionTarget 改 isolated
8. ⭐ NTP / v2026.12.2 / doctor a2a-gateway / picturecat 幽靈帳號 / 5 agent MEMORY provenance
9. ✅ 結案 fallback-skip-cache / rev58 重試歸因 / rev59「run 立即結束」歸因 / rev60 根因方向
10. ✅ 結案 `/tmp` 洩漏（rev60 修，本輪驗證未復發：290M → 102M，用完即刪）

## ✅ 本輪健康（第 30 輪）
- gateway PID **3367044**（**連續第 30 輪**同 PID）`NRestarts=0` / active / running
- config mtime 仍 `2026-12-04 19:50:17`（本輪未動）；`~/.openclaw/settings.json` 仍**不存在**
- 磁碟 **75%**（116G free）；`/tmp` **102M**（用完即清，未復發洩漏）；mem available **17G**；load **0.81/0.62/0.56**；uptime **54d 21h**
- 今日 log 10.9MB
- **所有 enabled cron job：`consecutiveErrors` / `consecutiveSkipped` 全為 0**
- probe 紀律 ✅ 本輪 **0 次** provider 探測；dist **0 次**修改；job/config **0 次**修改
- 環境：無 `sqlite3` CLI ⇒ Python `sqlite3` mode=ro（複製 DB 到 `/tmp/rowlet-hb/state.sqlite` 後唯讀，**用完即刪**）

---


# Heartbeat Checklist — rowlet (rev60, 2026-12-05 15:25 Taipei)

## 檢查項目（輪流）
- Email — **未配置**（無 email/gmail plugin、無 secret、無 CLI）。跳過。
- Calendar — **未配置**（無 google/gcal plugin、無 oauth cred）。跳過。

---

# rev60（🔴🔴🔴 **新根因：429 請求起始時間集中在 :00:43 / :30:43 ⇒ `heartbeat-roaringmoon` 的 stagger 撞上 MiniMax 半小時容量邊界**）

**完整版見 `.scratch/heartbeat-rowlet-scratch.md`（rev60）末段。**

## ⭐ 本輪核心結論

> **rev59 的「無 retry」觀察正確（連續兩輪 0 筆 retry 事件），但「run 立即結束」的框架仍不精確。**
> **本輪新證據：把 `elapsedMs`（伺服器端掛住時間）減掉後，429 請求的「起始時間」高度集中在半小時邊界**
> **——21 筆 roaringmoon 429 中有 17 筆起始於 :00:43 / :30:43。**
> **⇒ 不是隨機過載，是固定 cron 節奏撞上 MiniMax 半小時容量重置窗口的定時 thundering herd。**

### 決定性證據
| 指標 | 實測值 |
|---|---|
| 今日 429 | **32 筆**；`elapsedMs` min 61.6s / avg 121.9s / max 178.5s |
| **請求起始時間（= 結束 − elapsed）** | 分鐘 **0 有 16 筆、30 有 10 筆**、1 有 3、31 有 2、59 有 1 |
| roaringmoon 起始時間 | 21 筆中 **17 筆 = :00:43 / :30:43**（+43s~+51s） |
| `heartbeat-roaringmoon` 實際觸發 | `lastRunAtMs` = **15:00:42.183**、`nextRunAtMs` = **15:30:42.171** |
| job 設定 | `expr="27,57 * * * *"`、`staggerMs=300000`、`tz=Asia/Taipei` ⇒ stagger 後落在 **:00:42 / :30:42** |
| retry 事件（4 種） | **全 0 筆**（第 2 輪確認） |
| 429 runs ∩ fallback-success runs | **0**（30 vs 31，完全不相交） |
| fallback 成功率 | **31/31 = 100%** 落到 `minimax`（候選 #2） |
| `skip_candidate` | **0 筆** ⇒ fallback-skip-cache 持續結案 |

### 🔴 修正 rev59 的兩處
1. **✅ rev59「retry 迴圈從未啟動」= 正確**（0 筆 retry 事件，連續兩輪）。
2. **❌ rev59「run 隨即結束」= 不精確**：15:03:53 的 run 在 429 後 **5 秒**仍發起下一個模型請求
   （`[prompt-cache] request=1 requestGapMs=158452` + `milestone=tool_execution_started`）
   ⇒ run 未結束，只是**沒走 fallback 分支**。「fallback 零動作」是真的，歸因需修正。

### ✅ 本輪新驗證：fallback 機制本身完全正常
- 31 個觸發 fallback 的 run **100% 被 `minimax`（候選 #2）救回**。
- 問題**不是** fallback 壞、**不是** skip-cache、**不是** retry 預算 ⇒ 而是 **429 那條路徑沒有 fallback 決策點**。
- `model_fallback_decision` 62 筆全為 `lane=cron-nested` / `errorHash=sha256:d6a67250f6f2`（LiveSessionModelSwitchError 雜訊族）**與 429 無關**。

### ⚠️ 現況事實
- `timeoutSeconds`：openai 300 / minimax 300 / minimax-portal 300（實測 429 在 61–178s 回 ⇒ 下調只縮短白等）
- `minimax` 有 inline apiKey；**`minimax-portal` 沒有 inline key**（走 auth profile）⇒ rev52「byte-identical」本輪無法直接複驗，
  但**兩者 baseUrl 完全相同** ⇒ 仍是同一容量桶，rev59 結論成立。
- `openai` 有 inline key 但帳戶 **billing 停用中** ⇒ 不能直接進 fallback。

## 📌 rev60 待辦（修正版排序）
1. ⭐⭐⭐ **【新・最高・最低成本】錯開 `heartbeat-roaringmoon` 的半小時邊界 stagger**
   （例：`expr` 改 `13,43 * * * *`，或 `staggerMs` 改成非 5 分鐘整數倍）⇒ 消除 ~2/3 的 429；單一 job、可秒回退
2. ⭐⭐⭐ **fallback 鏈要有跨供應商容量** — 充值 OpenAI → 加 `openai/gpt-5.5`；或設本機 llama-cpp（`ggml-small.bin` 487MB）
3. ⭐⭐⭐ **第二把 MiniMax key / 第二個 portal 帳號**
4. ⭐⭐ **縮短單次 429 等待** — `minimax-portal.timeoutSeconds` 300 → 90~120
5. ⭐⭐ **【降級・條件性】`retry.provider.maxRetries=0`** — 今日 0 效果（無 retry 迴圈可關）
6. ⭐⭐ **429 白名單加 `overloaded`** — 非必要，可延後
7. ⭐⭐ cron 逾時（1500s）與 sessionTarget 改 isolated
8. ⭐ NTP / v2026.12.2 / doctor a2a-gateway / picturecat 幽靈帳號 / 5 agent MEMORY provenance
9. ⭐ **（新）`/tmp` 從 265M 漲到 1.6G** — 追來源
10. ✅ 結案 fallback-skip-cache（`skip_candidate` 0 筆）
11. ✅ 結案 rev58「15 次同模型重試燒完預算」與 rev59「run 立即結束」兩個歸因

## ✅ 本輪附帶處置：`/tmp` 洩漏已修（1.6G → 96M）
- **來源**：歷輪巡檢各自複製的 `state/openclaw.sqlite` 唯讀副本 **9 份 × ~188MB**
  （`oc2..oc7.sqlite` / `oc-state-*.sqlite` / `chk.sqlite`）——本機無 `sqlite3` CLI，讀 WAL DB 必須先複製，
  但歷輪用**不同序號檔名**且從不清理。
- **處置**：移除 9 份（皆為自己 agent 今日產生的暫存副本）⇒ **`/tmp` 1.6G → 96M（-94%）**
- **防復發**：`.scratch/hb-db-usage.md` — 固定單一路徑 `/tmp/rowlet-hb/state.sqlite`（覆寫），禁止序號檔名

## ✅ 本輪健康（第 29 輪）
- gateway PID **3367044**（**連續第 29 輪**同 PID）`NRestarts=0` / active / running
- config mtime 仍 `2026-12-04 19:50:17`（本輪未動）；`~/.openclaw/settings.json` 仍**不存在**
- 磁碟 **75%**（115G free）；`/tmp` **96M**（本輪清理後；↑前輪 265M → 曾漲到 1.6G，已修）；mem available **17G**；load **0.49/0.51/0.54**；uptime **54d 21h**
- 今日 log 10.7MB
- **所有 enabled cron job：`consecutiveErrors` / `consecutiveSkipped` 全為 0**
- probe 紀律 ✅ 本輪 **0 次** provider 探測；dist **0 次**修改；job/config **0 次**修改


---

# Heartbeat Checklist — rowlet (rev59, 2026-12-05 14:55 Taipei)

## 檢查項目（輪流）
- Email — **未配置**（無 email/gmail plugin、無 secret、無 CLI）。跳過。
- Calendar — **未配置**（無 google/gcal plugin、無 oauth cred）。跳過。

---

# rev59（🔴🔴🔴 **推翻 rev58 的「15 次同模型重試」歸因：真因是首次請求即 429 且被伺服器掛住 61–178 秒，重試迴圈從未啟動**）

**完整版見 `.scratch/heartbeat-rowlet-scratch.md`（rev59）末段。**

## ⭐ 本輪核心結論

> **rev58 說「`maybeRetryTransient` 對 rate_limit 給 15 次同模型重試、90s 預算燒完 ⇒ fallback 來不及」＝錯誤。**
> **實測今日 429 的 run 完全沒進重試迴圈：`model.retry.decision` 0 筆、`transient same-model retry` 0 筆、
> `same-model retries exhausted` 0 筆、`retry_delay_unavailable` 0 筆。**
> **真相：第一次 HTTP 請求就被 MiniMax 掛住 61–178s 才回 429，之後 run 直接結束，fallback 候選未被嘗試。**

### 決定性證據
| 指標 | 實測值 |
|---|---|
| `model.retry.decision` | **0 筆** |
| `transient same-model retry` | **0 筆** |
| `same-model retries exhausted` / `retry_delay_unavailable` | **0 / 0 筆** |
| `[model-fetch] status=429` | **31 筆**（62 行 = 重複記錄 2 次） |
| 429 `elapsedMs` | **min 61.5s / avg 120.8s / max 178.5s**（伺服器端等待，非退避） |
| 失敗 run `requestNumber` | 多為 **1** ⇒ 每 run 僅一次模型請求 |
| 今日 429 歸屬 | **roaringmoon 20 / mrmime 5 / charizard 3 / rowlet 2 / gengar 1** |
| 時間窗 | 集中 **:01–:03 與 :31–:33**（30 分鐘整點窗，與 rev53 起一致） |

## 🔴 本輪修正 rev58 待辦

### ❌ rev58 #1「設 `retry.provider.maxRetries=0`」→ **降級為 ⭐（條件性）**
本輪逐行驗證 running dist（`/home/amr/.nvm/versions/node/v24.22.1/lib/node_modules/openclaw/dist`，
**這才是 gateway PID 3367044 實際載入的安裝**；a2a-gateway 內的副本是舊版不可用於推論）：

```js
// settings-manager-7Z4jFoqj.mjs
getProviderRetrySettings(){return{timeoutMs:..., maxRetries:this.settings.retry?.provider?.maxRetries,
  maxRetryDelayMs:this.settings.retry?.provider?.maxRetryDelayMs??6e4}}
// attempt-BPZIhDRk.mjs
providerRetryMaxRetries: c.maxRetries
// embedded-agent-Cp3FBXxm.mjs
observeAttempt: e => { g = e.providerRetryMaxRetries; ... }
// 重試預算
const d = Math.min(g ?? (i?15:MAX_TRANSIENT_RETRIES), m?15:Infinity, h?SHARED_TPM_FALLBACK_MAX_RETRIES:Infinity);
```
- `g` 用 `??` ⇒ `maxRetries:0` 會讓 `d=0` ⇒ 第一次 429 即 `retry_budget_exhausted`（rev58 這段推論正確）
- **但** `g` 同時決定退避上限 `C`：`... && g === void 0 && ... ? timeoutMs/2-elapsed : Infinity`
  ⇒ 設了 `maxRetries` 後 `C=Infinity`，退避上限被**放寬**而非收緊
- **且**今日這類「首次請求即 429」根本沒進重試迴圈 ⇒ 設 `maxRetries:0` 對今日 **0 效果**

### ⚠️ 技術事實
- `settings.json` 路徑 `~/.openclaw/settings.json` — **仍不存在**
- **舊 key `retry.maxDelayMs` 已退役**（寫入拋錯）⇒ 必須用 `retry.provider.maxRetryDelayMs`（預設 60000ms）

### 🔴 結構性根因（rev58 說對，本輪補齊完整鏈）
**fallback 鏈 3 跳 100% MiniMax**（`agents/defaults/model/fallbacks` 全部 9 個 agent entry 相同）：
```
#1 minimax-portal/MiniMax-M3 → #2 minimax/MiniMax-M3 → #3 minimax-portal/MiniMax-M2.7
```
`model_fallback_decision` 58 筆 = 29 `candidate_failed` + 29 `candidate_succeeded`，
**仍全為 LiveSessionModelSwitchError 雜訊族**（errorHash `sha256:d6a67250f6f2`），**零筆與 429 相關**。
⇒ MiniMax 整家過載時三跳全 429 ⇒ **容量分散 = 0**，這是今日 429 真正無解的根因。

### 429 分支分類（`classification-rules-BZH4Xful.mjs`，已驗）
```js
if (e === 429) {
  if (a?.preserveProviderSignalClassification && (o===`billing`||o===`rate_limit`)) return n;
  // 白名單無 overloaded
  ...
  return toReasonClassification(`rate_limit`);  // overloaded_error → rate_limit
}
```
⇒ 與 log 完全對得上（`failoverReason: rate_limit` + `providerErrorType: overloaded_error` + `httpCode: 429`）。
**但 `rate_limit` 本身是合法 failover reason** ⇒ 「overloaded 被改寫」**不是**阻擋 fallback 的原因，
故 rev58 #5（白名單加 overloaded）**非必要**，可延後。

## 📌 rev59 待辦（修正版排序）
1. ⭐⭐⭐ **fallback 鏈要有跨供應商容量** — 現況三跳全 MiniMax。
   路徑：(a) OpenAI 充值（credits=0，需金流授權）→ (b) 加 `openai/gpt-5.5` 進 fallbacks；
   或 (c) 設本機 **llama-cpp** provider（已有 `ggml-small.bin` 487MB，唯一不受雲端配額影響的備援）
2. ⭐⭐⭐ **第二把 MiniMax key／第二個 portal 帳號** — `minimax` 與 `minimax-portal` 同 baseUrl/同模型/同 apiKey（rev52 已驗 byte-identical）⇒ 同桶
3. ⭐⭐ **縮短單次 429 等待** — MiniMax 掛 61–178s；查 `models.providers.minimax-portal.timeoutSeconds`（openai 端 300）可否下調
4. ⭐⭐ **【降級·條件性】`retry.provider.maxRetries=0`** — 僅對「會進重試迴圈」的 429 有用；需 Linder 授權
5. ⭐⭐ **429 白名單加 `overloaded`** — ⚠️ 需權衡 `rate_limit` 專屬 sticky/退避路徑；**非必要**，可延後
6. ⭐⭐ **OpenAI 充值**（= #1 前置）
7. ⭐⭐ cron 逾時（1500s）與 sessionTarget 改 isolated（降級手段）
8. ⭐ NTP / v2026.12.2 / doctor a2a-gateway / picturecat 幽靈帳號 / 5 agent MEMORY provenance
9. ✅ 結案 fallback-skip-cache（今日 `skip_candidate` 0 筆）
10. ✅ 結案 rev58 #1 的「唯一真能讓429走到fallback」定位（定位錯誤）

## ✅ 本輪健康（第 28 輪）
- gateway PID **3367044**（**連續第 28 輪**同 PID）`NRestarts=0` / active / running
- config mtime 仍 `2026-12-04 19:50:17`（本輪未動）
- `~/.openclaw/settings.json` 仍**不存在**
- 磁碟 **75%**（116G free）；`/tmp` **265M**；mem available **17G**；load **0.84/0.68/0.61**；uptime **54d 20h**
- 今日 log 10.1MB
- probe 紀律 ✅ 本輪 **0 次** provider 探測；dist **0 次**修改；job/config **0 次**修改
- 環境：無 `sqlite3` CLI ⇒ 續用 Python `sqlite3` mode=ro（複製 DB 到 /tmp 後唯讀）

---


---

# rev58（🔴🔴🔴 **找到「429 零 fallback」真正機制：同模型重試（15 次 / 90s 預算）在 fallback 之前就把 cron 逾時燒完了**）

**完整版見 `.scratch/heartbeat-rowlet-scratch.md`（rev58）末段。**

## ⭐ 本輪核心結論（單一、可驗證）

> **不是 fallback 壞掉。是 `maybeRetryTransient` 對 `rate_limit` 給了 15 次同模型重試（90s 預算），
> 而 MiniMax 每次 429 會把請求掛住 61–178 秒 ⇒ run 在輪到 fallback 候選 #2 之前就被 cron 逾時（1500s）殺掉。**

**決定性程式碼**（`dist/embedded-agent-Cp3FBXxm.mjs`）：
```js
const i = t.reason === `rate_limit`;
m ||= i;
const d = Math.min(g ?? (i ? 15 : MAX_TRANSIENT_RETRIES), m ? 15 : Infinity, h ? SHARED_TPM_FALLBACK_MAX_RETRIES : Infinity);
//                                              ^^^^^^^^^^^^^ d = 15
```
`MAX_TRANSIENT_RETRY_TIME_MS = 90_000`（90s 視窗）；`SHARED_TPM_FALLBACK_MAX_RETRIES = 2` 僅在
`hasOrganizationTpmRateLimitEvidence()` 為 true 時生效——**MiniMax 的 `overloaded_error` 不符合**（實測 false）⇒ `h=false`。

**離線重算 `resolveTransientRetryDelayMs`**（MiniMax 無 `Retry-After`）：sleep 1.2→1.8→4.3→8.9→9.6→42.7s，
第 7 次 `retry_delay_unavailable` → 同模型重試停止（睡眠共 ~68.5s）。
但**每次嘗試本身**要等 61–178s ⇒ 總耗時遠超 90s 視窗，**永遠到不了 fallback**。

## ✅ 決定性佐證（今日實測）
| 證據 | 數值 |
|---|---|
| 觸發 fallback 的 run | **29/29 `candidate_succeeded`** ⇒ fallback **完全正常** |
| fallback 救援耗時 | 中位數 **78.2s**（max 332.9s）⇒ 一觸發就救回 |
| 撞 429 無 fallback 的 run | 30 筆，全為 `minimax-portal/MiniMax-M3` |
| `mrmime` job 逾時 | **1500.1s** = cron 逾時上限 ⇒ run 被殺在 fallback 之前 |
| `model_fallback_decision` | 58 筆 = 29 failed + 29 succeeded，**`skip_candidate` = 0 筆** |
| fallback 候選鏈實測 | `resolveModelCandidateChain` 回傳 **3 個候選**（設定正確） |

## 🔴 推翻/修正 rev57
1. **rev57「fallback 完全沒觸發」的歸因錯了** ⇒ 真因是「同模型重試先吃掉時間預算，run 在 fallback 前就被逾時殺掉」。
2. **rev57 待辦 #2（追 `fallback-skip-cache` / `isFallbackCandidateSkipped`）→ 排除**：
   `DEFAULT_FALLBACK_SKIP_TTL_MS = 0` ⇒ 該 cache **預設關閉**（`ttlMs<=0` 直接 return 不記錄）；
   且 log 今日 **`skip_candidate` = 0 筆** ⇒ 直接證偽。
3. **rev57 待辦 #1（加非 MiniMax fallback）→ 必要但不足夠**：不先解決「同模型重試」，仍會在 fallback 前逾時。
   且 **OpenAI 目前 `disabledReason="billing"`**（`openai:default` 與 `inline-api-key:openai` 皆停用中）⇒ 加了只是換成 billing 失敗。

## 📌 rev58 待辦（相對 rev57 的變動）
1. ⭐⭐⭐ **【新・最高優先・單一設定點】限制同模型重試**：建 `~/.openclaw/settings.json`，設
   `retry.provider.maxRetries=0`（或 `retry.provider.maxRetryDelayMs` 極小值）
   ⇒ **唯一邏輯上真能讓 429 走到 fallback 的處置**；低風險（單檔、可回退）。需 Linder 授權。
2. ⭐⭐⭐ **【維持】第二把 MiniMax key / 第二個 portal 帳號**（唯一根治）
3. ⭐⭐ **【降為輔助】fallbacks 加非 MiniMax 候選**——須先做 #1，且 OpenAI billing 停用中須先充值/解封
4. ⭐⭐ **【維持】OpenAI 帳戶充值**（`openai:default` + `inline-api-key:openai` 皆 `disabledReason=billing`）
5. ⭐⭐ **【降級】roaringmoon.sessionTarget 改 isolated**（rev57 已證 sessionTarget 非因果，不解決根因）
6. ⭐⭐ **【維持】cron 逾時**（今日 mrmime 1500.1s）
7. ⭐ **【維持】NTP、v2026.12.2、doctor a2a-gateway、picturecat 幽靈帳號、5 agent MEMORY provenance**
8. ✅ **【結案】fallback-skip-cache 方向**（預設 TTL=0 關閉 + log 0 筆 `skip_candidate`）

## ✅ 本輪健康（第 27 輪）
- gateway PID **3367044**（連續第 **27** 輪同 PID）`NRestarts=0`/active；config mtime 仍 `2026-12-04 19:50:17`（未動）
- `~/.openclaw/settings.json` **仍不存在**；磁碟 **75%**（116G free）；/tmp 257M；mem 17G；load 0.62/0.64/0.55；uptime 54d20h
- 今日 cron receipts **434 筆**，error 僅 2（mrmime 1500.1s 逾時、gengar Apply Patch failed 66.3s）
- 今日 `embedded_run_agent_end` 30 筆：28×429 + 1×timeout + 1×context_overflow
- probe 紀律 ✅ **0 次** provider 探測；✅ 0 次 dist 修改；✅ 0 次 job/config 改動

---

# rev57（🔴🔴🔴 **推翻 rev56 結論①「429 根因＝sessionTarget 共用 main」**；**真因＝三個 fallback 候選共用同一個 MiniMax 帳號，且 25/25 筆 429 完全沒觸發 fallback**）


**完整版見 `.scratch/heartbeat-rowlet-scratch.md`（rev57）末段。**

## ⭐ 本輪三大結論

**① 🔴🔴🔴 429 與「共用 main session」無因果關係（推翻 rev56 ①）**
```
agent:roaringmoon:main   18/26  ← 唯一 100% 命中者（rev56 的依據）
agent:mrmime:cron:...     3/26  ← isolated（sessionTarget=isolated）
agent:charizard:cron:...  2/26  ← isolated
agent:rowlet:cron:...     2/26  ← isolated
agent:gengar:cron:...     1/26  ← isolated
```
- 8 筆非-roaringmoon 429 **全部來自 isolated session** ⇒ 共用 main 不是必要條件
- 8 筆全部落在 roaringmoon 429 **±2.1 分鐘內** ⇒ 是「同時被限流」，不是「自己被限流」
- 但 roaringmoon 18 筆中有 **8 筆當時 inflight cron = 1（獨跑）** ⇒ 「多 job 競爭」也不是主因

**② 🔴🔴🔴 25/25 筆 429 完全沒有觸發 model fallback（rev56 完全沒查到）**
```
distinct 429 runId                       = 25
其中有 model_fallback_decision 事件的     = 0   ← 一次都沒有
```
對照組：今天另有 17 個 run 有 fallback，型態 100% 一致
（`minimax-portal/MiniMax-M3` failed → `minimax/MiniMax-M3` succeeded），
**與 27 個 run-end 錯誤事件是完全不相交的兩組**（交集 0）。

**③ 🔴 三個 fallback 候選全部指向同一個 MiniMax 帳號 ⇒ 就算觸發也救不了**
```
minimax        baseUrl=api.minimax.io/anthropic/v1  apiKey=<125字>
minimax-portal baseUrl=api.minimax.io/anthropic/v1  auth=minimax-portal:default (oauth)
roaringmoon fallback: minimax/MiniMax-M3 → minimax-portal/MiniMax-M2.7
```
baseUrl 相同、帳單相同 ⇒ 帳號層 429 重試同帳號 = 再打同一個桶。
⇒ 真正該改的是**把非 MiniMax 供應商放進 fallback 鏈**（`openai/gpt-5.5`、`openai/gpt-5.4-mini` 已存在）。

## ⚠️ 其他修正
- `embedded_run_agent_end` 在 **gateway log**，不在 agent DB；`trajectory_runtime_events` schema 是 `type=session.ended`/`data.status`，
  **沒有** outcome/failure/isError 欄位（rev56 提示的 schema 問題本輪再驗證）
- `session_nodes.compactionCheckpoints` 是**滾動截斷**陣列（roaringmoon 最後一筆 11-13、gengar 08-15、greninja 08-07），
  **不可**用來推論「多久沒 compact」（rev56 曾誤用）
- roaringmoon:main `totalTokens=141,460`、`status=failed`、節點仍記 `lastRunError=「billing problem」`（12-05 04:59）

## ✅ 本輪健康（第 26 輪）
- gateway PID **3367044**（連續第 **26** 輪同 PID）`NRestarts=0` / active；health HTTP **200** (:18789)
- config mtime 仍 `2026-12-04 19:50:17`（未動）；`~/.openclaw/settings.json` **仍不存在**
- cron 今日 **285 筆 = 282 ok / 2 error / 1 running**
  - error#1 `heartbeat-gengar` 00:24:43「Apply Patch failed」
  - error#2 `heartbeat-mrmime` 08:10:33「cron: job execution timed out」
- 今日 `embedded_run_agent_end` **28 筆，28/28 全部 isError=true**（26×429 / 1×timeout / 1×context_overflow）
- `heartbeat-roaringmoon` receipt 18 筆**全 ok**（job 層綠）⇒ 再證 receipt=ok ≠ run 成功
- 磁碟 **74%**（116G free）；`/tmp` 13G → **51M**（清掉自己分析副本）；mem available 17G；load 1.22/1.00/0.72；uptime 54d 14h
- probe 紀律 ✅ **0 次** provider 探測；✅ 0 次 dist 修改；✅ 0 次 job/config 改動

## 📌 rev57 待辦（相對 rev56 的變動）
1. ⭐⭐⭐ **【升最高優先】`heartbeat-roaringmoon.payload.fallbacks` 加入非 MiniMax 供應商**（`openai/gpt-5.5` 等）——
   單一設定點、低風險、**邏輯上真的能救**；rev56 的「只改 sessionTarget」救不了
2. ⭐⭐⭐ **【新增】追查 25 筆 429 為何完全不觸發 fallback**（優先看 `fallback-skip-cache-*.mjs` / `isFallbackCandidateSkipped({sessionId})`；
   `agent:roaringmoon:main` 的 sessionId 可能被標記 skip 導致永久跳過）
3. ⭐⭐⭐ **【維持・唯一根治】第二把 MiniMax key / 第二個 portal 帳號**（單一帳號 = 單點故障）
4. ⭐⭐⭐ **【維持】給 OpenAI 帳戶充值**（credits=0）——但 OpenAI 目前不在 fallback 鏈裡，須先做待辦 #1
5. ⭐⭐ **【降級】roaringmoon.sessionTarget 改 isolated**（仍值得做，但**不解決根因**）
6. ⭐⭐ **【維持】cron 逾時**（今日 mrmime 08:10:33）
7. ⭐⭐ **【維持】`retry.provider.maxRetries`**（`~/.openclaw/settings.json` 仍不存在）
8. ⭐ **【維持】NTP、v2026.12.2、doctor a2a-gateway、picturecat 幽靈帳號、5 agent MEMORY provenance**
9. ✅ **【結案】磁碟 87%**（現 74% / 116G free 穩定）

---
# rev56（🔴🔴🔴 **推翻 rev55 的「8 job 共同 30 分鐘節拍」＋「零硬失敗」＋「compaction 被 rate_limit 打死」**；**真因 = `heartbeat-roaringmoon` 單一 job 寫入共用 main session**）


**完整版見 `.scratch/heartbeat-rowlet-scratch.md`（rev56）末段。**

## ⭐ 本輪三大結論

**① 🔴🔴🔴 429 來自 `heartbeat-roaringmoon` 單一 job（17/17 runs 全中），不是 8 個 heartbeat**
```
heartbeat-roaringmoon  target=session:agent:roaringmoon:main   runs=17  with429=17  ← 唯一 100%
heartbeat-greninja    target=session:agent:greninja:main      runs=17  with429=1
heartbeat-gengar/charizard (isolated)                          runs=33  with429=2（誤算）
heartbeat-celesteela/flaaffy/mrmime/rowlet                     runs=66  with429=0
```
⇒ 25 筆 429 中 **24 筆只有 roaringmoon 在跑**；分水嶺是 **`sessionTarget`**（共用 main vs isolated），不是 cron 節拍。
⇒ rev55 待辦 #1（整體降低 heartbeat 密度）**方向錯**；應只改 roaringmoon 一個 job 的 sessionTarget。

**② 🔴🔴🔴 25/25 筆 429 的 run 都 `isError:true`（`overloaded_error`, `rawErrorHash` 全同）**
⇒ rev55 的「零硬失敗」錯。job receipt=ok（cron 有回覆）≠ run 成功（模型請求失敗），不可跨層推論。

**③ 🔴🔴🔴 rev55「compaction 全被 rate_limit 打死」是自我引用誤讀**
- runtime schema 裡 **沒有 `outcome`/`failure` 欄位**（`trajectory_runtime_events` 出現次數 = 0）
- 全庫 `LIKE '%compaction-attempt%'` 只命中 **rev55 自己的 scratch 文字**
- 實際：08:01:15 嘗試 → **08:02:26 auto-compaction succeeded** ✅
- 真正的失敗證據在 `cron_run_receipts.error_text`：
  `Auto-compaction failed before the next model request: All models failed (2)` ← 根因是 fallback 鏈同一把 key，不是 compact threshold
⇒ rev55 待辦 #2（`anthropicCompactThreshold`）與 #3（session 分段）**降級**。

## ⭐ 新增關鍵觀察
- `heartbeat-roaringmoon` expr=`27,57` 但實際跑在 **:00:42/:30:42**（12-04 15:30 起相位偏移）；429 潮正好從該時點開始
  （12-04 523 筆 → 12-05 25 筆）
- 全 agent `contextTokens` = **1,000,000**（非 200K）；`greninja:main` 175,747 > `roaringmoon:main` 136,858 卻 0–1 命中
  ⇒ 「context 體積」**再次不是主因**
- cron 最大併發僅 **4** ⇒ 不是流量洪峰
- 12-04 有 2 筆 `cron: job execution timed out (last phase: tool-execution-started)`（heartbeat-roaringmoon 00:39）

## 📌 rev56 待辦（相對 rev55 的變動）
1. ⭐⭐⭐ **【新・最高優先】`heartbeat-roaringmoon.sessionTarget`: `session:agent:roaringmoon:main` → `isolated`**（需授權）
2. ⭐⭐⭐ **【新】檢視 `heartbeat-greninja` / `heartbeat-flaaffy` 的 MAIN target**（同型風險）
3. ⭐⭐⭐ **【新・方向修正】縮小 `heartbeat-roaringmoon` 的 fallback 鏈**（receipt 顯示 `All models failed (2)`）⇒ 回到「第二把 key」
4. ⭐⭐⭐ **【維持】第二把 MiniMax key / 第二個 portal 帳號**、**【維持】OpenAI 充值**
5. ⭐⭐ **【維持】heartbeat-roaringmoon 執行逾時**、fallback 跨供應商 / llama-cpp / ChatGPT OAuth / 買 Credits
6. 🔽 **【降級】`anthropicCompactThreshold`**、🔽 **【降級】roaringmoon session 分段/重置**（真因是 job 寫入方式）
7. ⭐ **【維持】🔽 429 白名單加 `overloaded` / `overloaded` 觸發 fallback**；`retry.provider.maxRetries`；NTP、v2026.12.2、doctor a2a-gateway、picturecat、5 agent MEMORY provenance
8. ✅ **【結案】磁碟 87%**（rev55 已處置，75% / 115G free 穩定）

## ✅ 本輪健康（第 25 輪）
- gateway PID **3367044**（連續第 **25** 輪同 PID）`NRestarts=0` / active；health HTTP **200**
- config mtime 仍 `2026-12-04 19:50:17`；`~/.openclaw/settings.json` 仍不存在
- cron 今日 **271 ok / 1 error / 3 running**（唯一 error = heartbeat-gengar 00:24:43）；heartbeat 家族 133 筆全 ok
- 磁碟 **75%**（115G free）；`/tmp` 976 MB；mem 17G；load **0.73/0.65/0.61**；uptime 54d 14h
- probe 紀律 ✅ **0 次** provider 探測；✅ 0 次 dist 修改；✅ 0 次 job/config 改動

## 📌 rev56 方法論教訓
1. ⭐⭐⭐ **「誰造成 X」必須逐 job 對齊 receipt**，不能用家族共有敘事代替
2. ⭐⭐⭐ **分組變因抓「設定差異」而非「時間相似」**（真正的分野是 sessionTarget）
3. ⭐⭐⭐ **job receipt=ok ≠ run 成功**（兩層可一綠一紅，須看 `embedded_run_agent_end.isError`）
4. ⭐⭐⭐ **自我引用陷阱**：別把 agent 自己寫的 scratch 當 runtime 遙測讀回來
5. ⭐⭐ **compaction 遙測在 `session_nodes.compactionCheckpoints` 與 `cron_run_receipts.error_text`**，不在 `session_state_events`
6. ⭐⭐ **排程 expr ≠ 實際執行相位**（對齊要用 receipt 實測時間）
# rev55（🔴🔴🔴 **推翻 rev54 的「12/12 被重試救援」＋「服務端 30 分鐘窗」**；**定位真機制：heartbeat cron 的 30 分鐘固定節拍 → 請求掛住 61–178s → 429 → 同 run 下一請求 2–7s 內成功**）


**完整版見 `heartbeat-rowlet-scratch.md`（rev55）末段。**

## ⭐ 本輪三大結論

**① 🔴🔴🔴 429 的真正節拍是「客戶端 cron」，不是 MiniMax 服務端視窗**
- 所有 429 請求的 **start 時間**（`end − elapsedMs`）落在 `X:00:43–:00:48` / `X:30:43–:30:51`
- `cron_run_receipts`：`heartbeat-roaringmoon` 固定 `00:00:42 / 00:30:42 / 01:00:42 …` 啟動 ⇒ **+1s 啟動延遲**
- 12-04 同型驗證：`16:00:43 / 17:00:43 / 19:00:43 / 21:00:43 / 23:00:43 / 23:30:43` ⇒ 跨日穩定復現

**② 🔴🔴🔃 每筆 429 都是「先掛住 61–178 秒才回 429」，零筆即時拒絕**
- 24/24 筆 `elapsedMs` 落在 61–178s（最小 61.6、最大 178.5）
- ⇒ 這是 **hold 後拒絕**，不是限流閘門 ⇒ 處置方向與「配額窗」完全不同

**③ 🔴 rev54「12/12 被 provider 重試救援」→ 改寫為「同一 run 的下一個請求成功」**
- transcript 逐筆對齊：每筆 429 後 **2–7 秒**就是同一 session 的下一個 assistant turn（`stop=toolUse` / `stop=stop`）
- 但 **job 層面全綠**：8 個 heartbeat job 今日 125 筆 = 123 ok / 1 err / 1 running；`heartbeat-roaringmoon` 16 筆全 ok
- ⇒ **零硬失敗成立；「被重試救援」的機制描述錯**

## ⚠️ 新增觀測陷阱
- **`[model-fetch]` 是失敗專用通道**：今日 24 筆全是 429、成功請求根本不打這行
  ⇒ 「24 筆 429、0 筆成功」**不等於成功率 0%**，必須配 transcript + job receipt 交叉驗證
- **今日 log level**：INFO 5652 / WARN 210 / ERROR 197（仍無 DEBUG）

## 📌 rev55 待辦（相對 rev54 變動）
1. 🆕 ⭐⭐⭐ **降低 heartbeat 家族 30 分鐘節拍密度**（8 個 job 每小時 16 次啟動），或讓 heartbeat 走獨立 session
2. 🆕 ⭐⭐⭐ **設 `extraParams.anthropicCompactThreshold`**；今日 compaction-attempt **全部 `cancelled` + `failure:rate_limit`**
   （tokensBefore 127K/152K/154K）⇒ **compaction 本身被 rate_limit 打死，context 無法回落**
3. 🆕 ⭐⭐⭐ **給 `agent:roaringmoon:main` 做 session 分段/重置**（唯一 context >100K 的 session，現 132,530，每輪 +1,500~1,700）
4. ⭐⭐⭐ 取得第二把 MiniMax key / 第二個 portal 帳號（維持最高優先）
5. ⭐⭐⭐ 給 OpenAI 帳戶充值（credits=0）（維持）
6. ⭐⭐⭐ 處理 MiniMax 過載本身（**優先度下修**：證實 429 集中在固定節拍而非隨機過載）
7. ⭐⭐ 設 session `retry.provider.maxRetries` / `maxRetryDelayMs`（寫 `~/.openclaw/settings.json`）
8. ⭐⭐ fallback 鏈跨供應商 / llama-cpp / 修 ChatGPT OAuth / 買 Credits
9. ⭐⭐ cron job 執行逾時（1200s 上限；今日 charizard 03:52 = 761s、rowlet 多次 300–427s）
10. ⭐ 磁碟 87%、NTP、v2026.12.2、doctor a2a-gateway、picturecat 幽靈帳號
11. 🔽 429 白名單加 `overloaded` / 🔽 `overloaded` 觸發 model fallback（維持降級）

## ✅ 本輪健康（第 24 輪）
- gateway PID **3367044**（連續第 24 輪同 PID）`NRestarts=0` / active；health HTTP **200** (:18789)
- config mtime 仍 `2026-12-04 19:50:17`（未動）
- cron 今日：全域 **255 ok / 1 err / 1 running**；heartbeat 家族 125 筆 = **123 ok / 1 err / 1 running**
- context 橫向比較（唯一 429 來源 = 唯一最大 context）：roaringmoon **132,530** / rowlet 70,025 / charizard 58,167 / mrmime 37,833 / gengar 32,403
- 磁碟 87%（62G free）；mem available 17G；load **1.17/0.78/0.65**；uptime 54d 13h
- probe 紀律 ✅ **0 次** provider 探測；✅ 0 次 dist 修改；✅ 0 次 job/config 改動

---

# rev54（🔴🔴🔴 **推翻 rev53 的「overloaded 硬失敗零救援」＋「零 provider 重試」兩大結論**；**改用真實 runtime 函式逐條驗證分類/重試鏈**）


**完整版見 `heartbeat-rowlet-scratch.md`（rev54）末段。**

## ⭐ 本輪三大結論

**① 🔴🔴🔴 rev53 頭條被推翻：今日 overloaded 12/12 全被重試救援，零硬失敗**
- 跨 6 個 agent DB 逐 session 實測（2026-12-04T16:00Z 後）：roaringmoon 7 + rowlet 2 + charizard 1 + gengar 1 + mrmime 1 = **rescued 12 / not-rescued 0**
- 歷史佐證：11-18 00:02:34→00:02:48 ✅、12-02 00:32:32→00:36:32 ✅（4 分鐘）
- ⇒ rev53「21 run 全部 isError:true 結束、成功數 0」**是錯的**

**② 🔴🔴🔴 rev53「零 provider 層重試」＝ 日誌層級盲區，不是事實**
- 今日 log level 直方圖：**INFO 5478 / WARN 206 / ERROR 196 ⇒ 完全沒有 DEBUG 行**
- 重試成功訊息在 dist 是 **debug 級**（`log$2[w?'warn':'debug'](\`transient same-model retry …\`)`）
- ⇒ 「grep 不到 retry 字串」只因 log level 是 INFO。**驗證存在性前必須先確認觀測通道 level**

**③ 🔴🔴 rev53 待辦 #1c「設 retry.provider.maxRetries」設定層根本不存在（照做無效）**
- `openclaw.json` 全樹搜 `retry` key ⇒ **命中 0 處**（`agents.defaults` 也沒有）
- 它讀自 **session settings.json**（`SettingsManager.getProviderRetrySettings()`）：`~/.openclaw/settings.json` / agent 目錄 / workspace `.openclaw/` ⇒ **三個都不存在**
- **undefined ≠ 零重試**：dist 內建 `Math.min(g??(i?15:MAX_TRANSIENT_RETRIES),…)`，`MAX_TRANSIENT_RETRIES=8`、rate_limit 預設 **15 次** ⇒ 與實測 12/12 救援一致
- ⇒ rev53「`retry={}` 零重試、一次就死」**是錯的**

## 🔑 額外關鍵發現：今日 overload 錯誤訊息已換版，判定結果相反
今日實際：`429: {"error":{"message":"server is busy, please retry later","type":"overloaded_error"},"type":"error"}`
- `extractFailoverHttpStatus`→**429**；`classifyRateLimitWindow`→**`{"kind":"short"}`**；`shouldRetryFailoverSignal`→**true** ⇒ 可重試
舊文案（rev53 拿來分析的 6 月版 `The server cluster is currently under high load…(2064)(529)`）：
- `classifyRateLimitWindow`→**`{"kind":"long"}`** ⇒ `shouldRetryFailoverSignal`→**false** ⇒ **被長窗門擋死**
⇒ **「429 白名單加 overloaded」對今日症狀無直接幫助**（今日走 short-window，本來就可重試）

## ✅ rev53 兩項成立、已複驗
- **fallback 鏈三候選同一把 key**：config `minimax.apiKey` 與 `minimax-portal:default`.access 皆 len=125、sha256 `d161236bc7cd8184`、`sk-cp-aLJ3bUQy` ⇒ **零容量分散**
- **fallback decision 全是 switch 雜訊**：今日 30 筆 / 15 runs，每 run 恰 2 筆，`fallbackStepFromFailureReason` 100% `"unknown"`，errorHash 全單一 `sha256:d6a67250f6f2` ⇒ **真 provider 失敗 = 0、真實 fallback 救援 = 0**

## 📌 rev54 待辦（相對 rev53 的變動）
1. ⭐⭐⭐ **【最高優先】取得第二把 MiniMax key / 第二個 portal 帳號**（primary 與 fallback#1 位元組相同 ⇒ fallback 零容量分散）
2. ⭐⭐⭐ **給 OpenAI 帳戶充值（credits=0）** — 唯一能提供真正跨供應商容量的途徑（實測 retry/fallback 都救不了同帳號限流）
3. ⭐⭐⭐ 處理 MiniMax 過載本身（23 事件全 :01–:03 / :31–:33，服務端 30 分鐘窗）
4. ⭐⭐⭐ 修復 ChatGPT OAuth / Codex 路徑
5. ⭐⭐ **第二張獨立 MiniMax Token Plan 卡／帳號**（= #1 的做法）
6. ⭐⭐ **設 session `retry.provider.maxRetries` / `maxRetryDelayMs`** — 寫在 `~/.openclaw/settings.json`（**非 openclaw.json**）；預設已 8–15 次；`maxRetries:0` 會關掉自動復原
7. ⭐⭐ fallback 鏈改成跨供應商
8. ⭐⭐ 買 MiniMax Credits / 升 Token Plan
9. ⭐⭐ **設定 llama-cpp provider**（本機 `ggml-small.bin` 487MB；唯一不受雲端配額影響的備援）
10. ⭐⭐ cron job 執行逾時（1200s 上限）
11. 🆕 🔽 **429 白名單加 `overloaded`** — **收益大幅下修**（今日 overload 本就可重試；只影響舊文案那類）
12. 🆕 🔽 **`overloaded` 觸發 model fallback** — 同上降級
13. ⭐ fallback 鏈不一致 / compaction.mode=safeguard / contextTokens=None
14. ⭐ 磁碟 87%、NTP、v2026.12.2、doctor a2a-gateway、picturecat 幽靈帳號、5 agent MEMORY provenance
15. ⭐ 消除 live-model-switch 多燒 attempt 迴圈（真因同端點同模型 ⇒ 若換真不同帳號可能自然消失）

### 🔴 本輪結案 / 修正的 rev53 項目
| rev53 項目 | 結論 |
|---|---|
| 「今日 overloaded 21 run 全部硬失敗、成功 0」 | 🔴 **推翻**：實測 **12/12 被重試救援** |
| 「`config.retry={}` ⇒ 零 provider 重試」 | 🔴 **推翻**：設定不在 openclaw.json；預設 8–15 次；實測確有重試 |
| 「429 白名單加 overloaded 收益高」 | 🔴 **大幅下修**：今日 overload 走 short-window，本來就可重試 |
| 「429 分支把 overloaded 改寫成 rate_limit」 | ✅ **仍成立**，但僅 HTTP-status 分支 |
| 「fallback 鏈三候選同一把 key」 | ✅ **仍成立**（複驗 hash `d161236bc7cd8184`）|
| 「今日 fallback decision 全是 switch 雜訊、真失敗=0」 | ✅ **仍成立**（30 筆/15 runs）|

## ✅ 本輪健康（第 23 輪）
- gateway PID **3367044**（連續第 **23** 輪同 PID）`NRestarts=0` / active；health HTTP **200** (:18789)
- config mtime 仍 `2026-12-04 19:50:17`（本輪未動）
- cron 今日（`started_at_ms>=1796400000000`）：**全域 248 ok / 1 err / 1 running（0.40%）**；rowlet **96 ok / 0 err / 1 running**；唯一 error = gengar「⚠️ Apply Patch failed」
- 各 agent：celesteela 29 / charizard 14 / flaaffy 15 / gengar 35(+1 err) / greninja 15 / mrmime 29 / roaringmoon 15 / rowlet 96
- fallback decision 30 筆 / 15 runs（全部 switch 雜訊）；overloaded 23 事件，**12/12 被重試救援**
- 磁碟 87%（62G free）；mem available 17G；load **0.48/0.46/0.52**；uptime 54d 13h
- probe 紀律 ✅ 本輪 **0 次** provider 探測；✅ 0 次 dist 原始碼修改

---

# rev53（🔴🔴🔴 **推翻 rev52 的「13 真失敗 + 13 假失敗」拆分**；**證實 fallback 鏈三候選全指向同一 MiniMax 帳號**）


**完整版見 `heartbeat-rowlet-scratch.md`（rev53）末段。**

## ⭐ 本輪三大結論

**① 🔴 rev52 頭條被推翻：今日真 provider 失敗數 = 0（不是 13）**
- 今日 `model_fallback_decision` **26 筆 / 13 distinct runId**；**每個 runId 恰好 2 筆**（`candidate_failed` att1 + `candidate_succeeded` att2）
- `fallbackStepFromFailureReason` **100% = `"unknown"`（13/13）**；`candidate_failed` 帶 status/code/httpCode/providerErrorType 的 = **0 筆**；errorHash **全部單一** `sha256:d6a67250f6f2`
- ⇒ **26 筆全部是同一族 LiveSessionModelSwitchError 雜訊**；rev52 把「同 run 的 attempt2 成功」誤當成「另一批真失敗」
- ⇒ 修正：**今日 fallback 真實救援數 = 0**

**② 🔴🔴🔴 新發現：fallback 鏈三個候選 = 同一個 MiniMax 帳號（容量分散 = 0）**
- `minimax` 與 `minimax-portal`：**同 baseUrl**（api.minimax.io/anthropic/v1）、**同模型**（MiniMax-M3）
- 決定性：`config.models.providers.minimax.apiKey` 與 `auth_profile_store['minimax-portal:default'].access`
  **長度同為 125、sha256 同為 d161236bc7cd8184 ⇒ 位元組完全相同**（同一把 `sk-cp-…`）
- ⇒ fallback#1 = 對**同一個已過載的帳號**再打一次同一模型；fallback#2 只換模型仍同帳號同端點
- ⇒ **整條鏈在 MiniMax 側 = 單供應商 / 單帳號 / 單端點**
- ⇒ **待辦 #1（429 白名單）的預期收益下修**：修好只讓 fallback「有動作」，≠「救得回」

**③ 🔴 今日 overloaded 21 run = 硬失敗、零救援**
- 21 個 overloaded runId **全部 `isError:true` 結束，成功數 = 0**；與 fallback decision 的 runId **交集 = 0**
- 22 事件分鐘桶 **100% 落在 :01–:03 / :31–:33** ⇒ 服務端 30 分鐘限流窗；17 筆來自 discord（使用者可見）
- `config.retry = {}` ⇒ **零 provider 層重試**（放大器）
- ⚠️ 429 分支根因逐字確認：`preserveProviderSignalClassification&&(o==='billing'||o==='rate_limit')` **無 `overloaded`** ⇒ overloaded 被改寫成 rate_limit
- ⚠️ **改白名單有副作用**：`reason==="rate_limit"` 有專屬 sticky fallback 機制；改成 `overloaded` 就**不進** sticky 路徑 ⇒ 須一併評估

## 📌 rev53 待辦（變動）
1. ⭐⭐⭐ **【最高優先・新增】讓 fallback 鏈有真實容量分散** — 需**第二把 MiniMax key／第二個 portal 帳號**（現況兩者同一把）⇒ 需授權
2. ⭐⭐⭐ **【新增】設 `retry.provider.maxRetries` / `maxRetryDelayMs`** — 現況 `retry={}` 零重試，21 個 overloaded run 一次就死 ⇒ **config 層可改、低風險**
3. ⭐⭐⭐ 429 白名單加 `overloaded` — 仍成立，但收益下修（受 #1 限制）；⚠️ 須一併評估 rate_limit sticky 副作用
4. ⭐⭐⭐ `overloaded` 觸發 model fallback
5. ⭐⭐⭐ **給 OpenAI 帳戶充值（credits=0）** — 唯一能提供**真正跨供應商容量**的途徑
6. ⭐⭐⭐ 修復 ChatGPT OAuth / Codex 路徑
7. ⭐⭐⭐ 處理 MiniMax 過載本身（30 分鐘整點窗）
8. ⭐⭐ **第二張獨立 MiniMax Token Plan 卡／帳號**（= #1 的做法）
9. ⭐⭐ fallback 鏈改成跨供應商
10. ⭐⭐ 買 MiniMax Credits / 升 Token Plan
11. ⭐⭐ **設定 llama-cpp provider**（本機已有 ggml-small.bin 487MB；唯一不受雲端配額影響的備援）
12. ⭐⭐ cron job 執行逾時（1200s 上限）
13. ⭐ fallback 鏈不一致 / compaction.mode=safeguard / contextTokens=None
14. ⭐ 磁碟 87%、NTP、v2026.12.2、doctor a2a-gateway、picturecat 幽靈帳號、5 agent MEMORY provenance
15. ⭐ 消除 live-model-switch 多燒 attempt 迴圈（真因：同端點同模型 ⇒ 選擇不一致 ⇒ pending 重置；**若 #1 換成真不同端點可能自然消失**）

## ✅ 本輪健康（第 22 輪）
- gateway PID **3367044**（連續第 **22** 輪同 PID）`NRestarts=0` / active；health HTTP **200** (:18789)
- config mtime 仍 `2026-12-04 19:50:17`（本輪未動）
- cron 今日（Taipei 00:00 起，正確日界 `started_at_ms>=1796400000000`）：**全域 231 ok / 1 err（0.43%）**；
  rowlet **93 ok / 0 err / 1 running**；唯一 error = gengar「⚠️ Apply Patch failed」
- `Rowlet 轉錄監控`：`lastStatus=ok`、`consecutiveErrors=0`、`lastDurationMs=1258` ⇒ 健康；:17/:48 節奏來源確認
- fallback decision 26 筆 / 13 runs（全部雜訊）；overloaded 22 事件 / 21 runs（全部 :01–:03 / :31–:33）
- 磁碟 87%（62G free）；mem available 17G；load **0.34/0.67/1.05**（rev52 為 2.86/3.47/1.94 ⇒ 回落）；uptime 54d 12h
- probe 紀律 ✅ 本輪 **0 次** provider 探測
- 環境：無 `sqlite3` CLI ⇒ 續用 Python `sqlite3` mode=ro（複製 DB 到 /tmp 後唯讀）

---

# rev52（🔴🔴🔴 **推翻「fallback 決策數 = 救援數」的前提**；**證實 `reason: undefined` 的 candidate_failed 其實不是錯誤（LiveSessionModelSwitchError）**）


**完整版見 `heartbeat-rowlet-scratch.md`（rev52）末段。**

## ⭐ 本輪三大結論

**① 🔴 rev47/rev50「overloaded 零救援」的前提錯了一層**
- 今日 `model_fallback_decision` 共 **26 筆 / 13 個 distinct runId**；與 overloaded runs 做 **runId 精確配對 ⇒ 交集 = 0**
  ⇒ **rev51「overloaded 零救援」仍然成立** ✅（交集為 0 是更強的證明）
- **但**這 13 筆是 **另一族事件**（rev47–rev51 從未拆開）：lane 一律 `cron-nested`、`errorHash` 全為 `sha256:d6a67250f6f2`、
  `reason/status/code/httpCode/providerErrorType` **全 undefined**、每次 attempt 1 failed → attempt 2 succeeded、
  時間點固定 **:17:29 / :48:29**（每 30 分鐘，13/13 零誤差）

**② ✅ 這族事件根本不是錯誤 —— 是 `LiveSessionModelSwitchError`**
- 執行中 dist 逐行驗證（`model-fallback-runner-CRWqezxK.mjs`）：`if (B instanceof LiveSessionModelSwitchError)` 分支裡
  `new FailoverError(t, {reason:'unknown'})` **reason 寫死** ⇒ 產生「reason undefined + 假 candidate_failed」
- transcript 交叉驗證（決定性）：rowlet agent SQLite 內直接讀到
  `"Model switched from minimax-portal/MiniMax-M3 to minimax/MiniMax-M3 (unknown)."`
  ⇒ **(unknown) 字面對上 `d6a67250f6f2` 這族**（全庫 42 筆 (unknown) ≈ log 45 筆，差 3 筆為跨日邊界）
- **執行結果 100% 成功**（transcript 尾端：「Keep-alive 巡檢完成（06:17，第 22 輪），全綠」）

**③ 🔴 多燒一次 attempt 的自持迴圈**
- `prepareLiveModelSwitchAfterRun`：fallback 成功切到 `minimax`(api-key) 後 → session entry 的 `liveModelSwitchPending` 被設 true
  → **下一輪**拋 `LiveSessionModelSwitchError` → 再導向一次候選 ⇒ **每次 cron 固定多燒 1 次 provider 請求**
- `:17/:48` 節奏來源 = `Rowlet 轉錄監控` cron（`*/5 * * * *` + staggerMs 300000 ⇒ 實際生效點落 :17/:48）
- ⇒ 一天約 **48 次**無謂 provider 請求

## 📌 rev52 待辦
1. ⭐⭐⭐ **修 429 分支白名單加入 `overloaded`** — `classification-rules-*.mjs`：
   `preserveProviderSignalClassification && (o==='billing'||o==='rate_limit'||o==='overloaded')`
   ⚠️ **2026.12.2 未修 ⇒ 升級無用**，必須改碼或等上游。需 Linder 授權
2. ⭐⭐⭐ **`overloaded` 分支觸發 model fallback** — 修好 #1 後自然生效
3. ⭐⭐⭐ **給 OpenAI 帳戶充值**（或換有餘額的 key）— 真實卡點 = **OpenAI credits = 0**（金流問題非設定問題）
4. ⭐⭐⭐ **修復 ChatGPT OAuth / Codex 路徑** — 需重新登入取新 refresh_token，且需帳號有 Codex 存取權
5. ⭐⭐⭐ **處理 MiniMax 過載本身** — 今日 21 筆 overloaded **全部落在 :02 / :32（±3 分）**，慢殺 61–178s
6. ⭐⭐ **第二張獨立 MiniMax Token Plan 卡／帳號** — profile rotation 需要第二個 `minimax-portal` profile
7. ⭐⭐ **fallback 鏈改成跨供應商** — ↩ #3/#4 未解前無可用供應商
8. ⭐⭐ **買 MiniMax Credits / 升 Token Plan** — ↩ 對 12-05 類 overloaded 無效
9. ⭐⭐ **設定 llama-cpp provider** — 本機推算是唯一不受雲端配額影響的備援
10. ⭐⭐ **調 `retry.provider.maxRetries` / `maxRetryDelayMs`**
11. ⭐⭐ **cron job 執行逾時（1200s 上限）**
12. ⭐ fallback 鏈不一致 / compaction.mode / contextTokens
13. ⭐ 磁碟 87%、NTP、v2026.12.2、doctor a2a-gateway、picturecat 幽靈帳號、5 agent MEMORY provenance
14. 🆕 ⭐⭐ **消除 live-model-switch 多燒 attempt 的迴圈** — 讓 session 在 fallback 後同步記錄實際使用的 provider
    （或清掉 `liveModelSwitchPending`）⇒ 需改 `live-model-switch-*.mjs`，需 Linder 授權

### 🔴 本輪結案 / 修正的 rev51 項目
| rev51 項目 | 結論 |
|---|---|
| #1「429 分支吃掉 overloaded」根因 | ✅ **仍成立**（今日 21 筆 overloaded 仍零 fallback decision）|
| #3「OpenAI 餘額 0 是真卡點」| ✅ 仍成立 |
| #4「ChatGPT OAuth 需重登入」| ✅ 仍成立 |
| 「升級 2026.12.2 可解」| 🔴 **仍撤回**（升級無用，需改碼）|
| 🆕「今日 fallback decision 26 筆 ⇒ 26 次救援」 | 🔴 **修正**：只有 13 筆是真失敗；另 13 筆是 **LiveSessionModelSwitchError 雜訊**（並非錯誤，且救援 100% 成功）|
| 🆕「overloaded 零救援 ⇒ fallback 鏈整體失效」 | 🔴 **修正**：fallback 鏈**正常運作**（timeout/billing/auth 各族都有成功救援）；只有 **overloaded 這一族**被 429 分支擋掉 |

## ✅ 本輪健康（第 21 輪）
- gateway PID **3367044**（連續第 **21** 輪同 PID）`NRestarts=0`、active；health HTTP **200** (:18789)
- config mtime 仍 `2026-12-04 19:50:17`（本輪未動）
- cron 今日（00:00 起）**222 ok + 2 running + 1 error**（gengar 1 筆）⇒ 錯誤率 **0.45%**
- 今日 overloaded_error **21 筆**（rev51 時 19 筆；新增 06:03:20 / 06:03:46），**全部 :02/:32 ±3 分**
- 今日 fallback decision **26 筆 / 13 runs**（13 筆假失敗 + 13 筆真失敗）
- 磁碟 87%（60G free）；mem available 17G；load **2.86 / 3.47 / 1.94**（明顯抬高，多 agent 同時跑）；uptime 54d 12h
- probe 紀律 ✅ 本輪 **0 次** provider 探測
- 環境：無 `sqlite3` CLI ⇒ 續用 Python `sqlite3` mode=ro（複製 DB 到 /tmp 後唯讀）

---

