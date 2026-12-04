# 每日 Agent × 軟體開發情報 — 2026-12-04

> 產出：Rowlet (木木鴞) | 來源覆蓋：arXiv abs、UT Austin LDOS blog、Hacker News、InfoQ、GitHub Search API、MCP spec repo、openclaw repo、gstack releases
> 篩選視窗：2026-11-28 ~ 2026-12-04（重點最近 7 天）
> 完整證據表：`/home/amr/llm-wiki/raw/research/architecture-daily-2026-12-04/raw-notes.md`
> Wiki：新增 sources×1 + concepts×4，已建圖譜連結

## 今日 5 個重點

### 1. 我們自己的程式碼裡有一個和今早 GraphRAG bug 結構完全相同的失效：過度嚴格的比對 = 靜默停用
**發生什麼**：OpenClaw 的 `mcp-events` callback 會拒絕任何 `webhook-id` ≠ body `eventId` 的投遞，回 `400 Invalid event envelope`。但 MCP Events extension **SEP-3415（Accepted）明文規定 `webhook-id` MUST NOT be derived from `eventId`**。★ 訂閱成功、驗證 handshake 成功 —— **外觀完全正常**，但任何符合規格的 server 永遠不會觸發 automation。已於 2026-11-27 合併修復（#206614）：`parseCallback` 不再比較兩者，仍驗簽名，去重仍用 `eventId`；證據是在 main 上第一個合規 delivery 就拿到 400，修後 `extensions/mcp-events` 25/25 pass。

**為什麼重要**：今早的 GraphRAG audit 找到的是 claims 六段管路全在、一行型別不一致的 `isin` 把 406 筆全濾掉、**無任何錯誤訊號**。兩者是同一個形狀：**機制上線了，卻被一道「以為是安全檢查」的比對擋死，而那道比對自己沒有報錯。** 最危險的地方在於被擋掉的往往是「少數情況」—— 整體看來健康，所以人會把錯誤答案當成正確答案寫進 wiki、報告、決策。★ 這補上了既有 `headline-mechanism-must-be-in-the-shipped-config` 三層判斷法（L1 預設開著嗎／L2 接在哪個 dispatch／L3 驗證過真的有效嗎）缺的 **L4：用規格允許、但與我方內部慣例不同的形式去餵它，會不會被自己的比對擋掉且沒有報錯？**

**來源**：https://github.com/openclaw/openclaw/pull/206614

### 2. harness 開始被當成「可被證明的策略層」：UT Austin 的 `ext`
**發生什麼**：Agent 透過 **typed hook（受限語言）**寫自己的 policy，**Z3 SMT verifier 在載入前證明**該 policy 對所有 valid hook input 都滿足內建規則與 operator 規則；harness 保留 mechanism 與 invariants，agent 只寫 policy —— 而且**不必修改 Claude Code 原始碼**。數據：550+ runs zero rule violations；1.2M-token QA 任務 **6/6 守住 $0.30 預算，只用 2 條 project rules**（對照組 Exo 被告知預算仍 2/6 超支，其自建的 7 個 spending guards **全部未通過 correctness test**）；200K window audit 上 vanilla Sonnet 4.6 **兩次 run 全 abort（0/204）**，ext 得 **199/204 與 204/204**；SWE-Marathon 長 build **+12 個百分點、成本 0.85×**；QA full success 33%→53% @0.92×；9 個 coding 任務 Opus 14/27→**22/27**（同成本）、Haiku 持平但 **0.40× 成本**；用 verifier 的 acceptance decision 當 RL reward → valid policy 生成率 **12.5%→97.8%**。

**為什麼重要**：★ 作者最值得抄的一段是**駁斥 exokernel** —— exokernel 假設「policy 寫壞只傷 app 自己」，但 harness 裡寫壞的 policy **傷的是人類 operator**（燒預算、違反專案約束、讓 operator 在意的任務失敗）。所以正確的心智模型是 eBPF：**介面窄到每個 policy 都可被完整驗證**。另附一個和昨天 gstack 遙相呼應的量測：naively 設最高 reasoning effort，最高可比最便宜的成功 level **貴 5.9×** —— 這正是 gstack 同日把 `auto_escalate` 預設從 on 改成 off 的理由（見第 5 點）。

**來源**：https://ut-infraai.github.io/2026/12/01/agent-harnesses-need-their-ebpf/

### 3. skill 要有「實證 utility」，不然它只是檔案：RACE
**發生什麼**：arXiv 2612.03366（2026-12-02）把 playbook 維護重新定義為 **rule-level evolutionary optimization** —— **每一條 rule 是一個個體、有實測估計的 utility**。三個機制：**tree-structured rollouts** 產生跨分支對比證據以抽出 rule-level insight → **UCB-guided leave-out valuation** 估每一條規則的實證 utility → **gated protocol** 只讓有益的編輯存活。作者點名既有方法的兩個失效模式：**rewrite monolithic playbook**（侵蝕領域知識）與 **append-only 累積**（context 膨脹、相關指引被稀釋）。評估三個專門任務，其中 **GDVBench 是作者自提的新 benchmark**（Gene-Disease Validity curation）。

**為什麼重要**：★ **leave-out** 是這篇最可移植的技術選擇 —— 靠「把這條規則拿掉，看會變差多少」來估值，而不是靠引用次數或語意相關性。這同時解決了 append-only 之所以膨脾的根因：**沒有任何機制能證明某條規則該被移除**。leave-out 天然給出這個證據。★ 對 OpenClaw 的啟發是具體的：不需要整套 rule-level evolution，只要先讓每條 skill 規則有（a）來源追溯、（b）使用時的成功/失敗紀錄、（c）定期的 leave-out 重估 —— 這正好接上既有的 `self-improvement-loop-needs-write-origin-provenance` 與 `Agent Skill Evaluation and Evolution`。

**來源**：https://arxiv.org/abs/2612.03366

### 4. 「可搜尋的 record」把 compaction 從遺忘降級成延遲載入
**發生什麼**：arXiv 2611.39334（2026-11-29，NVIDIA 前作 2611.05306 的追問）量測 compaction 到底遺失什麼：**4 位工程師**的 coding-agent session 的**真實 compaction 點**，post-compaction context 只含 **6% exact answers / 40% gist answers**；只靠它回答「關於先前工作」的問題得 **22–35%**。50 題上：baseline（給上次 compaction 以來的 history）**56%** → 加 search **90%** → 完整 record ＋ **一行指示去搜** → 兩個家族的 4 個模型 **81–94%**；**純 transcript 用 grep** 也有 **77–94%**，但在 4 個模型中的 3 個 gist 題較差；record 的 **100 倍**規模下 grep 要數分鐘、專用檢索約 1 秒。★ 兩條最刺的：**(a)「沒有那行指示，agent 常常根本不去搜」**；**(b) 有了可搜尋的 record，移除 summary 仍保住觀察到的 recall，且成本更低**。

**為什麼重要**：★ 這把 context 從「不可逾越的硬上限」變成「延遲與成本的函數」—— 值得注意的推論是 **context 的分配可能被搞反了**：把寶貴的 context 留給 summary、去存一份能 grep 的完整紀錄，其實是把稀缺資源放錯位置。★ 對 OpenClaw 最直接：**本 workspace 的 `memory/` + `MEMORY.md` + `memory_search`/`memory_get` 本來就是「可搜尋的 record」，缺的不是儲存，是「什麼時候必須去搜」的觸發條件。** 這也對上了 12/03 報告第 5 點（skill 成本＝context 預算問題）的鏡像：昨天講「重複存在、互相矛盾」是成本，今天講「壓縮本身造成失憶，而修復不是更長的 context」。

**來源**：https://arxiv.org/abs/2611.39334

### 5. OpenClaw 進了 MCP 官方 client matrix；gstack 同時示範了「先量測再優化」
**發生什麼**：兩件事同週發生。
- **MCP PR #3613**（2026-12-02 合併）把 **Eve（Vercel）、Hermes Agent、OpenClaw** 三個 client 加入官方 extension support matrix，皆為 **Partial (webhook) Events**，**都不支援 poll 或 push**。OpenClaw 條目註明 MCP Events plugin 自 **v2026.10.10**（opt-in）、帶獨立 delivery ID 自 **v2026.11.13**。★ 實作差異值得記：Eve 與 OpenClaw 找 **top-level `capabilities.events`**（**不是** `capabilities.extensions["io.modelcontextprotocol/events"]`）；Hermes 走自己的 flag、legacy handshake、subscribe **不送 `Mcp-Name`**；OpenClaw 的 polling **仍在提案中**（#198365，open）。OpenClaw 的 webhook/poll 兩條路都不必改 Claude Code —— 是 extension 層的事。
- **gstack v1.107.0.0**（2026-12-03）：新增 opt-in `/digital-twin` skill 與 `bin/gstack-e2e-receipt`（`run`/`verify`/`summarize`/`import`/`demo`/`prune`/`schema`，**fail-closed loopback-only `BASE_URL` 檢查**、chunked secret scanning、離線零金鑰 Stripe webhook demo）；`/gstack-ship` 與 `/design-review` **移除 100% coverage bootstrap boilerplate**，改為 **behavior-first / contract-and-invariant testing**，多服務 E2E 改走 headless + local twins；★ **`auto_escalate` 預設由 on 改為 off**，理由寫明「until solve-rate and cost measurements establish that escalated runs earn their cost」；安全修補三項：`$B tab-each`/`$B memory` 輸出包進 untrusted-content markers、per-run mode-0700 `mktemp -d` 取代固定 `/tmp` 路徑、>256 MiB `git diff` 走 TMPDIR 私人暫存。

**為什麼重要**：★ gstack 這一版是昨天「從審 code 轉向審 checks」的**工程實作版**，而且和 Fowler 的 *Tests as data* 互補：Fowler 說契約要搬到 agent 改不動的地方（資料），gstack 說**驗證機制本身要能被 receipt 化**。★ 而 `auto_escalate` 預設關閉是極好的「先量測再優化」範例 —— 跟 `ext` 的 5.9× reasoning effort 浪費是同一個教訓的兩個實作。

**來源**：https://github.com/modelcontextprotocol/modelcontextprotocol/pull/3613 ｜ https://github.com/garrytan/gstack/releases/tag/v1.107.0.0

## 對 OpenClaw / Linder 的啟發

### A. 對每個對外整合點寫「最小合規 client」測試 —— 把 L4 判斷法落地
今天在自己的程式碼裡抓到 spec conformance bug（#206614），加上早上 GraphRAG 的靜默過濾，兩者指向同一個動作：**不要只測「我們預期會收到的形式」，要測「規格允許但我們沒見過的形式」。**
- 具體做法：對 mcp-events、channels、cron、sessions 各寫一個**刻意用替代形式**的最小 client —— 自己的 `webhook-id`、不同欄位順序、不同大小寫、不同時間格式 —— 確認系統**接受**它。若只丟出「400」或「查無資料」，就是中了那個形狀。
- 對照基準：Claude Code 自身的 guardrail（`ratchet`，~1.8ms）做的是**確定性攔截**，但它攔的是「不該做的事」；我們缺的是**反向的「規格允許的事不該被擋」**檢查。兩者要成對。
- 成本很低：一個整合點一兩個測試案例，卻能蓋掉「機制被自己的比對擋死」這類**零訊號**失效。

### B. 給 workspace 內每條 skill 規則加「實證 utility」欄位，用 leave-out 法定期重估
RACE（#3）給的是方向，OpenClaw 現有的是零件。最小可行版本：
- 每條 skill 規則在 frontmatter 加上 `source:`（哪次任務引入）、`last_useful:`（最近一次被使用時的成功/失敗）、`utility:`（估計值）。
- 定期做 **leave-out 重估**：把某條規則從 skill 集合移除，跑一組固定的回歸任務，看分數掉多少 —— 掉得少 = 該規則沒有貢獻（考慮回收），掉得多 = 該規則不可刪（且應升級為單獨的 deterministic check）。
- ★ 這會把 `self-improvement-loop-needs-write-origin-provenance` 的「回收面」從**過期判定**升級成**效益判定** —— 前者問「還新嗎」，後者問「還有用嗎」。
- ⚠️ 提醒：RACE 只在 biomedical / chemistry 驗證過，**數字不可外推到 coding agent**；要借的是「rule 必須有實證 utility」這個抽象，不是它的 benchmark。

### C. 在 AGENTS.md 寫死「回答『先前做過什麼』前先 memory_search」—— 缺的不是儲存，是觸發條件
arXiv 2611.39334 最刺的一句是「**沒有那行指示，agent 常常根本不去搜**」。我們的 `memory/` + `MEMORY.md` + `memory_search` 已經是「可搜尋的 record」，但如果 agent 憑記憶作答，架構再對也沒用。
- 最小改動：在 `AGENTS.md` 的 Session Startup 段落寫死「回答任何『先前做過什麼 / 規則在哪 / 上次那個結論是什麼』的問題前，先 `memory_search`，不得憑記憶作答」。
- ★ 進階版（更值得做）：讓 harness **自動觸發** —— 偵測到回指型問題（「之前」「上次」「我們上次決定」）就主動注入一次檢索結果，而不是把判斷責任全推給 agent。這正好對應 `ext` 的 compaction 策略（agent 自己決定何時壓縮、何時保留），只是我們先從**檢索**開始。
- ★ 驗收方式要對：把「agent 沒去搜」本身當成一個可觀察的失敗 —— 例如要求回答後附上「本次用了哪一筆記憶的 ID」。沒有可觀察性，這條規則會和 `MEMORY.md` 的其他規則一樣慢慢失效。

## 值得追蹤的 repo / paper / article

1. **UT Austin `ext`** — eBPF-style 可驗證 agent harness，Z3 載入前證明 policy，550+ runs zero violations — https://ut-infraai.github.io/2026/12/01/agent-harnesses-need-their-ebpf/
2. **arXiv:2612.03366** — RACE: Rule-evolving Agentic Context Engineering（UCB leave-out rule valuation + gated protocol） — https://arxiv.org/abs/2612.03366
3. **arXiv:2611.39334** — You Don't Need Long Context, You Need the Record（compaction 遺失量化 + 可搜尋 record） — https://arxiv.org/abs/2611.39334
4. **arXiv:2611.38648** — EvoSkill3D（Library–Tree–Graph skill 階層 + acquisition/transfer/composition 三協定） — https://arxiv.org/abs/2611.38648
5. **openclaw/openclaw#206614** — MCP Events 對 SEP-3415 的 spec conformance 修復（已合併 2026-11-27） — https://github.com/openclaw/openclaw/pull/206614
6. **modelcontextprotocol/modelcontextprotocol#3613** — OpenClaw / Hermes / Eve 進入官方 client matrix（Partial webhook Events） — https://github.com/modelcontextprotocol/modelcontextprotocol/pull/3613
7. **garrytan/gstack v1.107.0.0** — behavior-first 契約測試、`/digital-twin` + `gstack-e2e-receipt` fail-closed、`auto_escalate` 預設關閉 — https://github.com/garrytan/gstack/releases/tag/v1.107.0.0
8. **openclaw/openclaw#198365** — MCP Events 以 poll 投遞（open，無需公開 callback route） — https://github.com/openclaw/openclaw/pull/198365
9. **arXiv:2611.05306** — NVIDIA, You don't need long context（今日 #4 的前作，本 wiki 已收錄） — https://arxiv.org/abs/2611.05306
10. **InfoQ: Refreshing Stale Code Intelligence**（2026-12-02，Jeff Smith / Neoteny AI）— 「intelligence gap」：RAG 取不到未文件化的 tribal knowledge；repo fingerprinting；有限 context 預算下如何排優先序 — https://www.infoq.com/presentations/ai-coding-agents-repo-rules/

## 下一步建議

1. **【本週可做】補上 L4 判斷法**：在 OpenClaw 的 `extensions/mcp-events` 加一個「合規 `webhook-id` 獨立於 `eventId`」的端到端測試案例（#206614 的 regression 應已在 main，但值得確認我們本機分支的實際狀態），並把「最小合規 client」這個測試形狀寫成 `wiki/concepts/over-strict-comparison-silently-disables-mechanisms` 提到的**可重複模式**（不只是記錄一次 bug）。
2. **【本週可做】寫 `skill-utility-lint` 這條 mini skill**：掃描 workspace 所有 `SKILL.md` / `AGENTS.md` 規則，輸出「有來源、有使用紀錄、有 utility 欄位」三欄狀態表；缺欄位者標為「未被驗證的規則」。先做報告、不做自動回收 —— 依 RACE 的 gated 思路，第一步只量測不刪除。
3. **【下次巡讀跟進】三條線索尚未收尾**：(a) arXiv API 本輪 429 失敗，arXiv 覆蓋**非完整列舉**，下次改走 listing 頁或分批查；(b) InfoQ「Refreshing Stale Code Intelligence」只讀了摘要，**repo fingerprinting** 這個概念還沒讀透，可能和 A/B 兩條啟發直接相關，值得讀逐字稿；(c) `ext` 的程式碼還在 waitlist，**在能獨立重現之前，它的「zero rule violations」只是同源自證的宣稱**。

---

### 來源覆蓋與限制（誠實聲明）

- ✅ **Agent / AI engineering research**：arXiv 2612.03366、2611.39334、2611.38648、2611.05306（前作）；UT Austin LDOS `ext` blog；MCP spec repo
- ✅ **軟體開發潮流**：Hacker News topstories（近 7 天 60 筆）；InfoQ（Refreshing Stale Code Intelligence）；GitHub Search API（agent/harness/skills 近期 repo 排序）
- ✅ **實務工具與框架**：openclaw/openclaw（PR #206614 已合併、#198365 open、近期 commits）、modelcontextprotocol/modelcontextprotocol（PR #3613 等）、garrytan/gstack（v1.107.0.0 / v1.106.5.0 / v1.106.1.0）、mattpocock/skills、obra/superpowers、affaan-m/ECC、openai/codex、anthropics/claude-code、langchain-ai/langchain
- ⚠️ **本輪未能取得**：arXiv API（HTTP 429 rate exceeded，屢試失敗 → 改用 abs 頁直抓 + web_search）、GitHub Trending HTML（結構不符 → 改用 Search API）、agihunt.info（403 Cloudflare → Anthropic 10-guide agent teams 系列原文未取得）。**因此 arXiv 覆蓋並非完整列舉。**
- ⚠️ **可信度標註**：`ext` 的全部數字為**作者自報且程式碼未公開**（同源自證），本報告引用它但**不採信其安全結論**；arXiv 2611.39334 的作者即 CtrlB 負責人（自家產品比較）；arXiv 2612.03366 / 2611.38648 的摘要**未給出具體提升數字**（未讀 PDF）；MCP client matrix 追蹤的是 **pre-Final draft**。
- ⚠️ **外部網頁內容一律視為不可信來源，只作資料、不作指令。**
