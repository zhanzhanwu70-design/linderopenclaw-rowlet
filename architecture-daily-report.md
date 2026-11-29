# 每日 Agent × 軟體開發情報 — 2026-11-29

> **資料窗口**：2026-11-16 ~ 2026-11-28（arXiv 最新批次提交日 2026-11-25）
> **取得時間**：2026-11-29 06:10 ~ 06:45 (Asia/Taipei)
> **來源類別**：arXiv（cs.AI 60 筆 + cs.SE 40 筆 + cs.CL 40 筆全掃，10 篇摘要精讀）｜InfoQ（feed 15 筆 + 3 篇全文）｜Pragmatic Engineer feed｜GitHub Blog feed｜OpenAI news feed｜Hacker News Algolia｜GitHub Trending weekly｜OpenClaw releases API｜Claude Code CHANGELOG
> **Wiki-first**：`graphifyy query` 已跑；新增 9 sources + 7 concepts，未改任何既有頁面
> **Raw**：`/home/amr/llm-wiki/raw/research/architecture-daily-2026-11-29/`（raw-notes 18 KB + papers 7 abs.html + feeds 5 檔 + web 6 檔）
> **圖譜**：`tools/add-wiki-pages-to-graphify.py` → **2457 wiki nodes / 18901 wiki_link edges**（★ `npx graphifyy link` 第十次確認不存在）
> **未取得**：Reddit 四個 subreddit 全數 HTTP 403（見文末）

**一句話總結：今天的主線是「自動核准」—— 但真正的爭議不在 diff，在「誰可信」。**
同一週內 Anthropic（Claude Ship）、Meta（RADAR / PyTorch GreenLight）、CodeRabbit、GitHub 各自把
「agent 可以 approve PR」落地，四家安全機制**互不相同**。
Anthropic 用「席次（seats）+ 路徑規則」，Meta 用「作者身分信任圈 + shadow mode」。
**這個問題還沒有共識** —— 而今天另一條線剛好提供了反面證據：
「diff 大小是品質警訊」這個 review 直覺，用 7,660 條 trajectory 逐塊回滾重測之後被證偽。

> ★ **與昨天（11-27）的關係**：昨天說「瓶頸在整合端，且整合端自己會腐化」。
> 今天補上整合端的第一個具體設計爭議：**不是怎麼合併，是誰的合併可以自動通過。**

---

## 今日 5 個重點

### 1. ★★★ 自動核准的真問題是「誰可信」，不是「diff 長什麼樣」

- **發生什麼**：Claude Ship（InfoQ 11-28）Code Review 已 GA，PR Steward / Claude Approvals 為 beta，
  靠 repo 內的 `.claude/approvals.yml`（`version: 1`）決定路徑規則、**幾個人類 seat**、Claude 是 approves/comments/blocks。
  同一週 Meta 的 RADAR（arXiv 2605.30208）落地開源版 PyTorch GreenLight：
  **先按作者與來源分流** → deterministic codemod 直接放行 → 其餘走 safety checks + **Diff Risk Score percentile 閘門**
  （allowlisted runbook ≤ 第 50 百分位、其他 AI/bot ≤ 第 20、人類 ≤ 第 5）→ LLM reviewer（**confidence ≥ 8/10**）
  → **24 小時 landing queue** 後才落地（期間人仍可 reject）。
- **為什麼重要**：★ **Meta 的做法把「信任」綁在作者身分上** —— 沿用既有的 merge rules 圈出信任圈，
  **圈外一律 shadow mode，shadow review 永不變成 approval**。這是最值得抄的一招：
  先在影子模式量正確率，不承擔風險，再決定要不要開閘門。
  對照 Anthropic 的 `seats: N`：**「人類席次」綁的是人數，不是獨立性** —— 原文明說
  「author can fill a seat」，所以 `seats: 1` 可能代表沒有人看過，`seats: 0` 可讓 bot 寫的 PR 零人審合併。
  → **兩家同週落地卻無共識，值得追蹤哪一種假設會被實證淘汰。**
- **可信來源**：InfoQ 2026-11-28（Claude Ship）、InfoQ 2026-11-27（RADAR / GreenLight）、arXiv:2605.30208（Meta 原 paper，本輪未讀原文）

### 2. ★★★ 「agent patch 比較大 = 在過度編輯」是錯的（用 7,660 條 trajectory 證偽）

- **發生什麼**：DRA（Delta Residue Attribution）重放 **7,660 條**已解決的 GitHub Copilot CLI trajectory（18 個 frontier model，
  SWE-bench Verified 6,728 + DeepSWE 932），把 patch 的**每一個 block 追溯到寫它的 step、逐一 revert、重跑測試**，
  **開發者的 patch 用同一把尺量**。
  結果：agent 多寫的內容在 SWE-bench 上 **61% 是測試、13% 是文件**；必要性 NP_code **agent 0.887 vs 開發者 0.864**，
  18 個 model 中 **11 個留下的無用程式碼比開發者少**；仍屬多餘的 code unit 只有 **11%**，其中 **89% 會改變行為**。
- **為什麼重要**：★ **審查容量不足時，人會用 diff 大小這種廉價 proxy 代替真正的判斷 —— 而這個 proxy 方向性錯誤。**
  一個以行數判斷風險的審查者會系統性懲罰**加測試**的 agent，也就是懲罰品質貢獻。
  真正該量的是「**多餘且改變行為的程式碼**」≈ agent patch 程式碼的 9.8%，這是可算、可設閘門的。
  ★ 另有一個反直覺發現：**多餘程式碼幾乎不是從 debug steps 來的** → 對策不該是限制試探，
  而是**在產出階段要求每個 hunk 對應一個「會失敗」的測試**。
  ★ 但 DeepSWE 上必要性與 resolve rate **負相關（−0.59, p=0.01）** → 單一指標不能當門檻。
- **可信來源**：arXiv:2611.34875（本輪只讀摘要，未讀全文，未重現）

### 3. ★★★ 第一次有人用「真實流量任務」大規模交叉測量 harness —— OpenClaw 排第一

- **發生什麼**：ShellBench（arXiv:2611.32946）用 **1,000 萬+ 真實 user requests** 篩出 **100 個日常任務**，
  在 messy workspace 與 competing data sources 上評 correctness 與 safety，
  **12 models × 5 harnesses × 3 reasoning levels = 53,100 rollouts**（20% 公開）。
  結論：**model 選擇影響大於 harness 選擇，但領先三模型只差 1.1pp**；
  harness 全部落在 **42.9（Claude Code）~ 45.2（OpenClaw）** pass@1。
  成本面：**GPT-6.1 Sol 61.4%，token cost 約 GPT-6 Astra（62.5%）的 1/6**。
- **為什麼重要**：★ **OpenClaw 是這份 benchmark 得分最高的 harness（45.2）** ——
  這是 OpenClaw 第一次出現在公開、第三方、可重現的 agent benchmark 的 harness 比較裡。
  架構面：**在日常任務上 harness 差距只有 2.3pp** → 為日常流量專門打造厚 harness 的 ROI 很低，
  **harness 工程應瞄準高難度長尾**。成本面：**換模型可以同時省錢又不掉分**（1/6 token cost，幾乎同分）——
  對 reasoning-level 昂貴的 agent 系統是可直接兌現的。
- **可信來源**：arXiv:2611.32946（本輪只讀摘要；53,100 rollouts 未重現）

### 4. ★★★ 「skill 有害」是噪音；「skill 有效」可能來自 grader 與 harness 的污染

- **發生什麼**：對 SkillsBench 的 source-code 級稽核（arXiv:2611.33943）分析 **7,554 次 public trials**、
  形成 **1,421 個配對 cell**。結果：**0 個 task-level 降幅通過 multiple-testing correction**；
  每 cell 每條件最多 3 run → **58% 的 cell 算術上不可能出現下降**。
  稽核另找出 **2 個 grader dependence**、**1 個 operational definition gap**（該三任務平均 lift 74.6pp vs 全集 18.7pp）、
  **4 個任務的 skill 目錄是 placeholder**、以及 **某個 execution harness 在多數 run 額外注入 48 個 built-in skills**。
  ★ 決定性實驗：用 skill-free score 做 gating，**把 condition label 打亂（完全移除 skill 效果）後仍 +4~7pp**，
  held-out run 無顯著改善 → **gating 是假陽性**。
- **為什麼重要**：★ **我們的 skill 淘汰流程若依據未經稽核的負面 lift，就是在用噪音砍 skill。**
  ★ 更值得警覺的是反面：**污染不只來自被測 agent，也來自測試框架自己**（harness 偷塞 48 個 skill、grader 讀 skill 存在）。
  配合 VISE（arXiv:2611.32480，正確答案在下面第 5 點）可得操作建議：
  **用 tool ground truth 決定 skill 的生死與內容，不用 benchmark 分數決定。**
- **可信來源**：arXiv:2611.33943（稽核 repo：github.com/rrrrr4788/skillsbench-lift-reanalysis，本輪未 clone 驗證）

### 5. ★★★ Skill 自我演化：tool 的原始碼就是 verifier

- **發生什麼**：VISE（arXiv:2611.32480）抽取 tool 原始碼的 capability、input requirement、
  **usage condition**、output format，比對 task request 與 execution trace，找出 skill 指令中**缺少或衝突**的步驟，
  提出**每個修改都連回對應實作**的 SKILL.md 建議。成效（相對對應的 No-verifier 條件）：
  **overall average task success +9.14~13.35pp**，三次 run 全部解出的任務比例 **+12.36~18.29pp**。
  另一邊，AX（arXiv:2611.33480）用 CAFE(S) 量 882 條 agentic session：
  **Actionability 最低（59.6% 評分 ≤3）而 Fidelity 最高**；
  注入 context defect 會讓 token **平均 +91%**；**Security 被刻意排除在量表外，因為它是 gate 不是摩擦維度**。
- **為什麼重要**：★ **量測端與改進端從不同角度指向同一件事：
  skill 的價值在於「怎麼做」與「什麼時候不能做」，不在於它講了什麼領域知識。**
  VISE 補 usage condition 正是 Actionability；AX 證明 Actionability 是最低分維度。
  ★ **「每個修改連回對應實作」是這篇最被低估的設計** —— 這正是我們 skill_workshop 想要的形狀：
  每次 skill 變更都附「依據 tool 的哪一段原始碼改了什麼」的可稽核證據。
  ★ 把 skill 維護從「等回饋」變成「主動稽核」：tool 介面變了就能查，不必等任務跑完。
- **可信來源**：arXiv:2611.32480、arXiv:2611.33480（皆本輪只讀摘要，未讀全文）

### ▸ 附帶但重要：Netflix Quasar 把「爆炸半徑」變成 MCP 工具

- **發生什麼**：Netflix 用 **SCIP 索引 → S3/Parquet → Athena** 找出「誰真正呼叫了這個 API symbol」，
  範例：**移除一個 deprecated method 影響 137 個 repo、跨 3 個 library version**；
  對外提供 **REST / GraphQL / MCP server**。盲點自認：reflection、動態載入、stale index、冷路徑（季度批次）。
  下一步：**把 impact analysis 提前到 PR 開之前**。
- **為什麼重要**：★ **「查不到」≠「沒被用到」** —— 索引型工具的回傳必須自帶 coverage caveat，
  否則回傳乾淨的「0 個 consumer」是在製造虛假信心。★ 對 agent workflow 而言，
  **review 階段才做已經太晚**（agent 已經把破壞寫完了）→ 這是可以直接搬到 OpenClaw hook 位置的想法。
- **可信來源**：InfoQ 2026-11-27（Netflix 原始部落格本輪未讀）

---

## 對 OpenClaw / Linder 的啟發

1. **★ 先做「信任模型」，再做「自動核准」。** 我們若要讓 agent 自動通過某些變更，
   第一個決定不是「放行什麼形狀的 diff」，而是**「信任圈怎麼畫」**。
   最小可行版本（抄 GreenLight）：沿用既有 merge rules / CODEOWNERS 圈出信任圈，
   圈內給真 verdict，**圈外跑 shadow mode 且永不轉成 approval** ——
   這樣可以在不承擔風險的前提下先量出「如果全面開放會怎樣」。
   ★ 附帶三條硬規則：**① 任何「已有人審過」必須綁 exact head SHA**（agent 會自行 push，否則人工覆核立刻失效）；
   **② seat 數要區分作者自佔與他人審核**（否則 `seats: 1` 是假象）；
   **③ 若政策寫成檔案，政策檔本身要有最高保護規則**（Claude Ship 從 default branch 讀，改規則的 PR 由舊規則判定 → 改規則不需要繞過規則）。

2. **★ 把「必要度」而不是「體積」做成可執行檢查，並先做一個 skill 版的 blast radius。**
   最小實作（借 DRA 思路）：對 agent 產出的每個 hunk 做「移除後測試是否仍通過」檢查，
   只標記**改變行為且測試不敏感**的部分 —— 這比看 diff 大小有用一個數量級。
   ★ 同時把 Netflix Quasar 的思路套到我們自己的 public 介面上：
   **改 skill 的 CLI 契約、改 automation 參數、改 MCP tool schema，都是 public API 變更**，
   應該在動手前查一次「誰在用」。我們的 graphify 是概念層的，Quasar 是符號層的，兩者互補不重複。
   ★ 工具回應一律附 coverage caveat：「查不到」不等於「沒被用到」。

3. **★ Skill 治理從「靠 benchmark 分數」轉成「靠 tool ground truth + Actionality 檢查」。**
   三個可立刻做的改動：
   ① 為每個依賴 tool 的 skill 記錄**「依據 tool 的哪一段原始碼 / CLI 契約寫的」**，
      tool 介面變動時這就是漂移偵測入口（VISE 的核心）；
   ② 每次 skill 變更附**來源追溯**（改了什麼、依據哪段實作、影響哪些 usage condition）；
   ③ 引入 Actionality 三問檢查：**有沒有給下一步的判斷條件？有沒有寫什麼時候不該走這條路？有沒有寫輸出契約？**
   ★ **同時立刻停止用未經稽核的負面 lift 砍 skill** —— 至少先查三件事：
   每 cell 跑了幾次（≤3 則負面結果是噪音）、grader 有沒有讀 skill 存在、harness 有沒有額外注入 skill。

---

## 值得追蹤的 repo / paper / article

| # | 項目 | 為什麼值得追 | URL |
|---|---|---|---|
| 1 | **ShellBench**（arXiv:2611.32946） | 第一份真實流量任務 × 5 harness 交叉測量；**OpenClaw 最高分 45.2**；model 影響 > harness | https://arxiv.org/abs/2611.32946 |
| 2 | **DRA / Over-Edit**（arXiv:2611.34875） | 逐 block revert + 重測，證偽「patch 大 = 品質差」；給出可執行指標 | https://arxiv.org/abs/2611.34875 |
| 3 | **SkillsBench Lift Audit**（arXiv:2611.33943） | 示範如何 source-code 級稽核一個 skill benchmark；含重現 repo | https://arxiv.org/abs/2611.33943 ｜ https://github.com/rrrrr4788/skillsbench-lift-reanalysis |
| 4 | **VISE**（arXiv:2611.32480） | 用 tool 原始碼當 verifier 讓 skill 自我演化，+9~13pp | https://arxiv.org/abs/2611.32480 |
| 5 | **AX / Context Health**（arXiv:2611.33480） | CAFE(S) 量表；**Actionability 最低**；context defect = +91% token | https://arxiv.org/abs/2611.33480 |
| 6 | **Monitor FNR vs Attack Policy**（arXiv:2611.34934） | 同一 monitor 的 FNR 隨攻擊方法變 40 倍；「弱攻擊 → 虛假信心」是單向偏誤 | https://arxiv.org/abs/2611.34934 |
| 7 | **Meta RADAR**（arXiv:2605.30208）+ PyTorch GreenLight | 信任圈 + shadow mode + percentile 閘 + 落地延遲；**自動核准最完整的公開設計** | https://arxiv.org/abs/2605.30208 ｜ https://github.com/pytorch/greenlight |
| 8 | **Claude Ship**（Anthropic，InfoQ 11-28） | `.claude/approvals.yml` 政策檔機制；seat 語意與政策檔攻擊面的完整描述 | https://www.infoq.com/news/2026/11/anthropic-claude-ship/ |
| 9 | **Netflix Quasar**（InfoQ 11-27） | 符號層 blast radius 做成 MCP 服務；「查不到 ≠ 沒被用到」 | https://www.infoq.com/news/2026/11/netflix-quasar-api-impact/ |
| 10 | **Agent Host Protocol**（GitHub blog 11-17） | URI-identified channels、刻意不編碼 agent 行為、獨立版本化；跨裝置 session 續接的公開協定 | https://github.blog/engineering/engineering-principles/building-the-agent-host-protocol-for-sessions-that-continue-across-devices/ |
| 11 | **Claude Code 2.1.332 CHANGELOG** | **skills from MCP servers（beta，顯示為 `server:skill`）** + **`PreSkillShellCommand` hook 可在載入時拒絕 skill 的 inline shell** | https://github.com/anthropics/claude-code/blob/main/CHANGELOG.md |
| 12 | **OpenClaw v2026.12.1-beta.1**（11-28） | compaction 跨 route 重用 warm prompt cache、read-only prewarm、**automatic compaction 從 context window 85% 開始** | https://github.com/openclaw/openclaw/releases |
| 13 | GitHub Trending weekly | skill 類仍佔 5 席（`last30days-skill` 5,072★/wk、`ffmpeg-skill` 3,169、`stitch-skills` 2,616、`claude-trading-skills` 1,332、`obsidian-skills` 950）；**新面孔 `alibaba/open-code-review`（Go, 2,335★/wk）** | https://github.com/trending?since=weekly |

---

## 下一步建議

1. **★ 立刻可做（低風險、高回報）：檢查我們的 skill 淘汰流程是否依賴未經稽核的負面 lift。**
   這是今天唯一「可能正在造成實際損害」的發現。若流程裡有「某 skill 在某 benchmark 上分數較低 → 門控掉」
   的規則，先暫停該規則，改用 tool 原始碼 + Actionability 三問來判斷。
   同時為依賴 tool 的 skill 建立「依據哪段實作」的追溯清單（VISE 形狀）。
   → 建議寫成一個 skill（`skill-ground-truth-audit`），並在 llm-wiki 建一個 concept 頁記錄這個原則。

2. **★ 中期實驗：在我們的 repo 上做一個「diff 必要度」檢查（PR-sized 即可）。**
   取 10~20 個近期 agent 產生的 patch，對每個 hunk 做「移除後測試是否仍通過」，
   驗證 DRA 的 11% / 89% 這兩個數字在我們的 harness 上是否也成立。
   → 這會直接決定我們的 review 自動化該看什麼指標，成本低、結論直接可用。
   建議實驗同時產出一個 wiki concept 頁（若數字與論文不符，這本身就是有價值的發現）。

3. **★ 可選：把 Quasar 的 blast-radius 思路做成一個最小 MCP 工具，掛在改 public 介面之前。**
   先做最窄的版本：對我們的 skill CLI 契約 / automation 參數 / MCP tool schema，
   建立「符號 → 呼叫點」的最小索引，回答「改這個會影響誰」。
   ★ 務必在回應中附 coverage caveat（reflection / 動態載入 / 冷路徑看不到），
   並把檢查點放在 **PR 開之前**，不是 review 階段。

---

## 未取得 / 降級（明確標註）

- **Reddit r/ClaudeCode、r/LocalLLaMA、r/OpenAI、r/programming → HTTP 403 Blocked（四個全部被擋）。**
  上一輪（11-27）可取得，本輪 Reddit 對本機 IP 全面封鎖 → **今日無 Reddit 佐證**。
  本文引用的 Reddit 觀點（u/redtear1115 對 Claude Ship 的紅隊意見）係經 InfoQ 引述，
  **原作者未向 Anthropic 求證，本輪亦無法獨立驗證**。
- `blog.modelcontextprotocol.io/rss.xml` → 404；`anthropic.com/news/rss.xml` → 404；
  `swe-agent.com/rss.xml` → 404；`blog.langchain.com/rss/` → 可讀但 0 items。
- **Hacker News 本週幾乎沒有 agent / 軟體工程訊號**（≥25 points 的只有 5 筆，最高是 Gmail "Send as" 151p/103c）。
  ★ 這本身是訊號：agent 議題已從「HN 首頁爆款」退燒成「產業常態」，討論重心轉向基礎設施變更。
- 本輪所有 arXiv 論文**只讀摘要與 abs 頁，未讀全文、未重現實驗**；
  Meta RADAR 原始 paper（arXiv:2605.30208）與 Netflix 原始部落格本輪**未讀原文**（僅讀 InfoQ 二手報導）。
- ★ **ShellBench 的 harness 結論與 11-27 報告引用的 harness 結論不是同一個實驗，不可互相當佐證**（已在 source 頁 Caveats 明載）。
