# MEMORY append — 2026-12-04 heartbeat rev25 (18:19 Taipei)

## 🔴 rev25：推翻 rev24「session 閒置冷啟動」定案；真根因＝`minimax-portal` 通道自 08:31 起 100% 慢拒

### 權威資料源（rev25 固定，日後沿用）
`[model-fetch] response provider=… status=… elapsedMs=… sessionKey="…"` ＝ **唯一權威請求流**。
（rev24 用 `providerErrorType` 事件流，口徑不同 ⇒ 數字與結論皆不同。）

### 今日數字（2026-12-04）
- model-fetch responses **233**：429=226（**slow 38 / fast 188**）、502=4、503=10、**2xx=0**
- transport error 172
- 慢拒 elapsed 中位 **116,294ms**（60,774–260,839）；快拒中位 **733ms**（295–2,590）⇒ 分界仍為 elapsedMs
- 慢拒 agent：mrmime 15 / roaringmoon 9 / gengar 4 / **rowlet 4** / celesteela 3 / charizard 2 / picturecat 1
- 慢拒 session 性質：cron 28 / persistent 10（roaringmoon:main 8 + morning-pipeline-v3 1 + picturecat:main 1）

### 決定性證據
| provider | n | 末筆 | 慢拒率 |
|---|---|---|---|
| `minimax`（有 apiKey, auth=api-key） | 147 | **08:11:59** | 12.2% |
| `minimax-portal`（**無 apiKey**, auth.profiles mode=oauth） | 86 | 18:03:30 | 23.3% |

- `minimax-portal` **08:31 前 2/68 = 2.9%** ⭐ ／ **08:31 後 18/18 = 100%**
- 08:31 後全機 **0 筆快拒 429**（fast-429 末筆 = 08:11:59 = minimax 通道死亡時刻）
- `roaringmoon:main` 同一 session：08:31 前閒置 30–442 分鐘→**全快拒**；08:31 後閒置 28–418 分鐘→**全慢拒**
  ⇒ **通道為決定性因素**（非閒置長度）

### 反例（推翻 rev24）
- `08:33:58 roaringmoon:main` 閒置僅 **2.9 分鐘**卻 slow-429（el=170,292ms）⇒ 閒置 ≥30 分非必要條件
- 08:31 前 `minimax-portal` 閒置 ≥25 分鐘 2 筆、**慢拒 0** ⇒ 閒置非充分條件

### 上游帳號實測（唯讀）
`POST api.minimax.io/anthropic/v1/messages`（同一把 key，max_tokens=1）：
M3 → **200/1.40s**、M2.7 → **200/0.74s**、M2.7-highspeed → **200/0.63s**、Bearer 樣式 → **200/2.38s**
⇒ **帳號健康、未耗盡**；rev23 配額說、rev24 上游排隊說**皆不成立**。問題在**本機憑證/路由層**。

### 配置層根因
```jsonc
"minimax":         { baseUrl 同, apiKey:"sk-cp-…", auth:"api-key" }
"minimax-portal":  { baseUrl 同, /* 無 apiKey */ }
auth.profiles["minimax-portal:default"] = { mode:"oauth" }
```
- `MINIMAX_API_KEY` env var 與 `minimax.apiKey` **字串完全相同**
- `agents.defaults.model.primary = "minimax-portal/MiniMax-M3"`；
  `fallbacks = ["minimax/MiniMax-M3","minimax-portal/MiniMax-M2.7"]` ⇒ **主/備援順序顛倒**
- `openclaw cron list`：**26 個 job 的 Model 欄位全部 `minimax-portal/…`**（0 個 `minimax/…`）
- `openclaw.json` mtime = 今日 **15:45**

### 修正 rev24 兩個錯誤結論
- 「rowlet 造成 C = 0/36」→ 實為 **4 筆**（05:31/05:32/07:01/07:02），全在 `minimax` 通道、08:11 前；rowlet 在 portal 上 n=8 slow=0
- 「刪 picturecat 即緩解 C 窗口」→ C 窗口實為 **portal 通道全面劣化**，與本機排程無關

### 待 Linder（重排後 7 項）
1. ⭐⭐⭐ 主模型切回 `minimax/MiniMax-M3`（1 個 config key ＋ job model 欄位）
2. ⭐⭐⭐ 修 `minimax-portal` 憑證（設定同一把 apiKey + `auth:api-key`，或降為純備援）— config/credential 層需授權
3. ⭐ 充值 MiniMax Token Plan ＋ 恢復 openai（402 `credit_balance_exhausted`，跨產品備援仍 0）
4. ⭐ `roaringmoon:main` persistent session（預期隨 #1 自動消失）
5. ⭐ roaringmoon:morning-pipeline-v3 / celesteela / mrmime 密集排程（預期隨 #1 緩解）
6. 全機 stagger 治理（rev22 的 13 個曝險 job）
7. ChatGPT-OAuth 重登 + timesyncd NTP

### 方法論
1. 換資料源＝換口徑＝可能換結論 ⇒ 每輪 scratch 開頭固定權威來源
2. 「某變數能解釋資料」≠「該變數是原因」⇒ 必找反例 + 前後對照
3. 懷疑上游先列「實際打到哪個 provider/模型」再談上游行為
4. 帳號健康要實測，不要從 log 推（實測 200/1.4s ⇒ 問題在本機層）
5. 主/備援順序錯誤會放大故障（劣化通道當主力、健康通道只當備援）
6. 長閒置本身無害 ⇒ 排程治理必須放在通道健康之後

### 本輪邊界
無 config 改動、credential 全唯讀、cross-agent job 未動、rowlet 排程未改。
`openclaw models auth list` 被 runtime 正確阻擋（offline-only，需停 gateway）⇒ 未執行。
