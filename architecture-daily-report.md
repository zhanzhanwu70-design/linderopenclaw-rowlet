# 每日 Agent × 軟體開發情報 — 2026-12-05

> 產出：Rowlet (木木鴞) | 來源覆蓋：arXiv API、InfoQ（含全文 ×6）、GitHub Releases API ×8 repo、MCP spec PR、Hacker News Algolia、Anthropic Research
> 篩選視窗：2026-11-25 ~ 2026-12-05（重點最近 7–10 天）
> 完整證據表：`/home/amr/llm-wiki/raw/research/architecture-daily-2026-12-05/raw-notes.md`
> 狀態：**有重大新訊號**（arXiv 12-03 一批 54 篇 agent 相關論文 + AWS Greenlight + HF Harness Adapters + AWS Context GA）
> Wiki：新增 sources×1 + concepts×6，已建圖譜連結（graph.json：nodes 10982 / edges 27930，新頁 14 條出邊）

## 今日 5 個重點

### 1. Harness 被量化了，而且結論對我們不利：harness 幾乎不提高成功率，只是提高成本
**發生什麼**：arXiv 2612.05657（HarnessTax，Pan / Yang / Arabzadeh / Chiang，2026-12-03）做了第一個系統性研究：8 模型 × 3 個 production harness（Claude Code、Codex、Pi）× 4 個 benchmark（SWE-bench Lite、Terminal-Bench 2.0/4.0、TB Science 0.1）。對固定模型，**harness 對 success rate 影響很小，對成本影響很大** —— 他們稱之 "harness tax"。Claude Fable 5 在 Terminal-Bench 4.0 上，**Claude Code 成本是 Pi 的 2.1×，成功率無統計可偵測差距**；**只有 4 個 tool 的 Pi 在每個 benchmark 都在 cost-success Pareto 前沿**。額外成本來自 system prompt、tool definitions（含模型從不呼叫的 tool）、harness 每次重送的累積 context。消融實驗裡最刺的一條：**在 Codex 啟用 subagents → 成本 ×3.0，成功率不變**。

**為什麼重要**：★ 這直接挑戰我們「harness 越厚越強」的直覺 —— 至少在這四個 benchmark 上是反的。★ **我們的 skill、hook、cron、subagent 全部屬於 harness 厚度**，而 HarnessTax 的成本拆解正是「system prompt + tool definitions + 累積 context」。★ 更關鍵的是 subagent 那一條：subagent 是我們最愛用的機制之一，但在 Terminal-Bench 2.0 上它 **3× 成本、0 成功率增益**。**這不是說 subagent 沒用（長任務、非同步、隔離還是有價值），而是說「用 subagent」本身不構成品質論據** —— 跟昨天 gstack 把 `auto_escalate` 預設關掉、跟 `ext` 的 5.9× reasoning effort 浪費，是同一個教訓的第三次出現。

**來源**：https://arxiv.org/abs/2612.05657

### 2. AWS Greenlight：把「規則」從 model 可以忽略的 prompt 搬到 agent 之外，並給它證明
**發生什麼**：AWS Greenlight（InfoQ 2026-12-04）是自動化推理服務：替 agent 的 tool call 起草 policy、**形式化檢查**、在 agent 之外強制執行。可用形式是 Kiro 的 power、Claude Code 與 Codex 的 plugin，部署到 Bedrock AgentCore Gateway 或 Strands Box。`deny any refund over $500` 這種規則不必再放在 model 可以忽略的 system prompt。`govern my agent` 啟動 review loop：從程序、法規、recorded traces（含未寫下來的規則）起草 → 找 gap / conflict / 風險組合 → **人工批准後才生效**。Policy 語言是 **Dogwood**（開源，擴充 Cedar，加入同一 session 內對先前呼叫的 temporal conditions）：LLM 起草 → 自動化推理（與 IAM Access Analyzer 同族）轉成形式邏輯 → solver 搜尋 session 內**所有可能的呼叫序列**。啟用前跑 tool schema 驗證、重播 recorded calls、property checks → 回傳 **Verified / Not verified / Inconclusive**。★ 執行在 gateway 或 box，**Greenlight 掛掉 agent 仍能工作**；gateway 可先 log-only，但 **Strands Box 沒有 log-only mode**。

**為什麼重要**：★ 這是 12-04 報告裡 `ext`（Z3 證明 policy）那條線的**工業化版本**，但更成熟：**它承認證明是有邊界的**。官方限制寫得很誠實 —— analyzer 把 tool input 視為其型別的任意值、不讀 IAM、假設任何 well-typed return 都可能發生，所以 trace 顯示的是「這個 policy set **不會**擋下某序列」，**不是「它會發生」**。★ 這個措辭差異正是我們 `headline-mechanism-must-be-in-the-shipped-config` 缺的東西 —— 我們的判斷法問「有沒有驗證過」，Greenlight 問的是**「證明的命題是什麼、什麼不在命題裡」**。★ 另外注意「LLM 起草、solver 檢查、人工批准」這個三段式：★ **LLM 負責提出規則，人負責批准，機器負責窮舉** —— 這比「讓 LLM 判斷合規」可靠得多，而且和我們既有的「verify 用 verifier 不用 self-report」一致。

**來源**：https://www.infoq.com/news/2026/12/aws-greenlight-agents/

### 3. Context 不在 window 裡，在 graph 裡：AWS Context GA + HF 的 harness adapter
**發生什麼**：兩件事同週發生，方向一致但機制不同。
- **AWS Context GA**（InfoQ 2026-12-02）：建立組織的**共享 context graph**，把資料、術語、規則的關係建成圖，agent 查圖而非只靠手寫 prompt 與 skill。經 MCP tools 檢索，可用於 Bedrock AgentCore / AWS Quick / Strands / Claude Code / Kiro。沿用呼叫者 IAM 權限，每個答案可追溯來源。內部版本跑了 1 年以上、**900 萬+ 節點、每天數百萬次查詢**；內部測試中 agent **找到正確 dashboard 的機率 +40%**。引述：「Context causes most agent failures, not the model —— 一張欄位意義與來源的圖，帶來的準確度提升勝過更長的 context window。」
- **HF Harness Adapters**（InfoQ 2026-12-01）：**base model 凍結，在特定 harness 內用 RL 訓練 LoRA**。Qwen3.8-27B 在 Pi 下 Terminal-Bench 2.1：**39% pass@1 / 約 2.9K tokens → 55% / 1.5K tokens**（主因是**少呼叫 tool、第一次就成功**）；SWE-bench Pro 最難 51 題：39.2% → **64.7%**。★ **它不重寫 agent loop** —— 跑的是 shipping harness，訓練 token 由 harness↔vLLM 之間的 proxy 記錄。三個 rank-32 LoRA 串成 rank-96 super-adapter，**普通相加會讓 agent 太 terse 而傷 Pi，所以降到半強度**。

**為什麼重要**：★ **AWS Context 是「我們的 wiki 是 agent 的 context graph」這個直覺的工業實作** —— 我們的 `llm-wiki` + graphify 就是同一件事的內部版本。差別是 AWS 把它做成**服務、有 IAM、有 900 萬節點、有 curation 政策與人工審核**。★ 這也回應了 12-04 報告第 4 點的推論：「context 的分配可能被搞反了」—— AWS 的答案是**把 context 從 prompt 搬到外部圖，只讓 agent 查**。★ HF adapter 則是 HarnessTax 的**反方證據**：harness 固定時可以 **用訓練把模型調成這個 harness 的形狀**，而且 **token 反而更少** —— ★ 這說明「harness tax」不是必然的，部分是**模型沒被調適**造成的。兩者合起來看：**harness 厚度不是越多越好，是「模型 × harness」要配對**。

**來源**：https://www.infoq.com/news/2026/12/aws-context-ga/ ｜ https://www.infoq.com/news/2026/12/huggingface-harness-adapters/

### 4. Self-improvement 的兩個角色要拆開量 —— 而「harness 自我修改」的證據被一個 prompt 改動削弱
**發生什麼**：arXiv 2612.06167（Waiting for Gödel，Surina / Foster / Kirsch / Hughes，2026-12-03）指出一個量測問題：想偵測遞迴自我改善（RSI），**看 benchmark 分數加速會誤導** —— 分數提升不等於「產生進一步改進的能力」提升。他們區分 self-improving agent 的兩個角色：**editor（做修改）與 target（被修改）**，方法是**把 initial 與 self-modified agent 當作同一批 target 的 editor 來比較**。套用在 **agent harness 本身的 self-modification**，跨 5 模型 × 3 benchmark。結果：self-modification 在**所有模型**上提升 validation task 表現，但 **evolved editor 並不穩定產出比初始 editor 更好的修改** —— 即使明確以 editor advantage 篩選也一樣；唯一的改善是**每次修改用更少 token**。★ 重新檢視先前互相衝突的證據後，他們發現**一個簡單的 prompt 改動就大幅縮窄了 evolved editor 的優勢**。

**為什麼重要**：★ 這直接命中我們的核心場景 —— 我們的 `rowlet-self-reproduction` skill、`self-improvement-loop-needs-write-origin-provenance`、以及每日 cron 產出的 wiki，都是「agent 修改自己的規格」。★ 「自我改進讓**被改的東西**變好」是容易觀察、容易自我安慰的指標；「改進的 agent 變得**更會改進**」才是 RSI。★ **作者的方法論可移植性高**：把我們的 initial workspace（AGENTS.md / SOUL.md 原始版）與 evolved 版，當作「同一個 skill 集合的兩個編輯者」，比對它們對**同一批任務**的修改品質。★ 而「一個 prompt 改動就縮窄優勢」是對所有自我改進實驗的**方法論警告** —— 任何自我改進宣稱都應該問：**你的對照組 prompt 完全一致嗎？** 這是我們 `DREAMS.md` / `MEMORY.md` 自我改寫實驗時必須加的控制變因。

**來源**：https://arxiv.org/abs/2612.06167

### 5. Multi-agent 的宣稱普遍不實，而且 coding agent 的程式碼「全綠但其實是錯的」
**發生什麼**：兩篇 12-03 論文講同一種病。
- **arXiv 2612.05071**（Are They Really Multi-Agent?，Mastouri 等）實查 **443 個 open-source LangGraph 系統**：★ **67.3% 其實是固定 workflow 或單 agent**；★ 做出 multi-agent 架構宣稱的系統中 **40.7% 誇大 agent 數量**；★ **三分之二的 fixed-roster multi-agent 系統把 agent 藏在最外層 graph 之外**；★ **只有 3 個系統給 agent role 自己的 container**；★ multi-agent 系統**顯著更常執行 model 產生的程式碼，而且常常沒有隔離**。
- **arXiv 2612.05893**（Diagnosing State Validity in Agent-Generated Code，Kaushik 等）檢查 **15 個由 coding agent 寫的程式**：★ **每一個都通過所有 hidden test、拿到滿分 verifier reward，卻在合法輸入上是錯的**。8 個呈現特定 state defect（6 個改動被指涉的 retention/transition 決策即可還原正確值）；5 個在從 approximate fallback 切回 exact branch 後回傳正確答案，**但沒能在 fallback 內定位錯誤**；★ **沒有任何一個 edit 建立了 global correctness**；有些 hidden suite 從未觸及被指涉的決策。

**為什麼重要**：★ 兩篇合起來是一個很強的斷言：**agent 產出的「多」與「對」都是未經驗證的宣稱**。★ LangGraph 論文直接打在我們的 multi-agent 組織（charizard / gengar / mrmime / roaringmoon / rowlet）上 —— 我們的「多 agent」有多少是**真的平行、有獨立狀態、有隔離**，有多少只是**多個 prompt 在同一個 session 裡輪流**？★ 那句「multi-agent 系統更常執行 model 產生的程式碼，而且常常沒有隔離」是**安全警告**，不只是架構批評。★ 而 state validity 那篇是對**我們所有 verifier** 的警告：★ **hidden test 全綠 + 滿分 reward，是零訊號的正確性保證** —— 它保證的是「沒有測到」，不是「是對的」。★ 這和昨天找到的 GraphRAG claims bug、OpenClaw mcp-events bug 是同一個家族：**系統在「沒被測到的路徑」上出錯，而所有綠燈都在說「沒問題」。**

**來源**：https://arxiv.org/abs/2612.05071 ｜ https://arxiv.org/abs/2612.05893

## 對 OpenClaw / Linder 的啟發

### A. 把我們的 harness 厚度變成一條可量測的預算線 —— 先量 subagent 的 tax
HarnessTax 給了明確的量測框架（固定模型 × 固定 benchmark × 換 harness / 逐 component 消融），而且結論對我們的既有做法不利。
- **先做 subagent 那一條**（成本 ×3.0、成功率不變 —— 但這是 Terminal-Bench 2.0 的結論，**不可外推**）。做法：挑我們 workspace 裡 5–10 個有代表性的回歸任務（例：graphify query 品質、wiki 條目完整性、cron 報告格式），跑「單 agent 直做」vs「subagent 委派」兩組，量 **token 成本、完成率、以及產出是否被人工接受**。
- ★ **驗收標準要含「產出被接受率」**，不然我們會重蹈「agent 自稱完成」的覆轍 —— 這正是 2612.05893 說的 verifier 全綠沒用。
- **把結論寫成一條 harness 規則**（例如「subagent 僅用於 >N 分鐘或需隔離的任務，其餘直做」），而不是「多用 subagent」。★ 這條規則本身就是我們要量測的對象。
- 順帶：HarnessTax 指出額外成本三大來源是 system prompt + tool definitions + 累積 context。我們的 `TOOLS.md`/`AGENTS.md` 與 80+ skills 就是這三項，★ **應該定期量一次「我們的 harness 每次呼叫重送多少 token」**。

### B. 把我們的「規則」從 prompt 搬到 agent 之外 —— 並且照 Greenlight 的措辭標明命題邊界
Greenlight 示範了一個比「在 prompt 寫規則」可靠得多的形狀，而且我們已有零件可拼。
- **分三層搬**：① **純確定性規則**（例如「不得寫入 `/home/amr/llm-wiki/raw/` 以外的 wiki 目錄」、「報告不得使用 markdown table」）→ 移到 **deterministic check**（linter / pre-write hook / cron 後置檢查）；② **需要判斷的規則** → 寫成 **可被窮舉的命題**（像 Dogwood：一個 session 內對先前呼叫的 temporal condition），交給 solver / script 驗證；③ **其餘** 留在 prompt。
- ★ **採用 Greenlight 的措辭紀律**：每條 automated check 的輸出必須是 **Verified / Not verified / Inconclusive**，並**明寫「這不涵蓋什麼」**（例如：「只檢查檔案路徑，不檢查內容正確性」）。★ 我們 `headline-mechanism-must-be-in-the-shipped-config` 的 L1–L4 判斷法加上「命題邊界」這一欄，就完整了。
- ★ **log-only 先行**：像 gateway 那樣讓新 check 先跑 log-only 一段時間，我們才會知道它在幹嘛 —— 這個我們做得比 AWS 差。

### C. 用「editor / target 角色分離」重做我們的自我改進實驗 —— 並把「圖譜」當成 context 的主體
兩件事可以一起做，因為它們的落點相同：**我們的記憶與規格是 agent 的 context graph，而不該靠 prompt 與 context window 承載**。
- **實驗**：把我們的 `AGENTS.md` / `SOUL.md` / skill 集合分成 **initial 版**與 **evolved 版**，把兩者當作**同一批修改任務的兩個 editor** 比較（2612.06167 的方法）。★ **控制變因必須是 prompt 完全一致** —— 那篇論文就是被這個差異翻案的。
- **同時量化一個我們從沒量過的東西**：AWS Context 說「找到正確 dashboard 的機率 +40%」。我們的對應指標是：**agent 回答「這條規則/這個結論在哪」時，`memory_search` 命中率與引用準確率**。★ 我們從來沒量過我們的 graph 對 agent 的實際增益 —— 而 HarnessTax 的教訓是「沒量的機制可能是純成本」。
- **組織層面**：LangGraph 那篇的數字（67.3% 其實是 workflow、40.7% 誇大、只有 3/443 給 agent 自己的 container）值得拿來對照我們的團隊結構：**我們的五個 agent，有幾個真的有獨立狀態與隔離？** 這不是要拆掉團隊，而是要知道我們的「multi-agent」到底是哪一種。

## 值得追蹤的 repo / paper / article

1. **arXiv:2612.05657 — HarnessTax**：8 模型 × 3 harness × 4 benchmark 的首份系統性 harness 成本／成功率研究；Pi 以 4 個 tool 站在所有 benchmark 的 Pareto 前沿；Codex 開 subagent 成本 ×3.0 — https://arxiv.org/abs/2612.05657
2. **arXiv:2612.05071 — Are They Really Multi-Agent?（LangGraph 443 系統實證）**：67.3% 實為 workflow、40.7% 誇大宣稱、僅 3 個給 agent role 自己的 container、multi-agent 更常無隔離執行 model 程式碼 — https://arxiv.org/abs/2612.05071
3. **arXiv:2612.05893 — Diagnosing State Validity in Agent-Generated Code**：15 個 agent 程式全過 hidden test 卻在合法輸入上是錯的；無任何 edit 建立 global correctness — https://arxiv.org/abs/2612.05893
4. **arXiv:2612.06167 — Waiting for Gödel**：editor／target 角色分離法；evolved editor 不穩定更好、但 token 更省；一個 prompt 改動即縮窄優勢 — https://arxiv.org/abs/2612.06167
5. **arXiv:2612.05288 — Perdura（model decides, runtime keeps state）**：8 組合中 7 個在 Pareto 前沿；拿掉 state 機制成本 +11–38%；runtime 中途被殺可續跑 — https://arxiv.org/abs/2612.05288
6. **AWS Greenlight（InfoQ 2026-12-04）**：Dogwood policy 語言、solver 窮舉 session 呼叫序列、Verified／Not verified／Inconclusive、人工批准後生效、gateway log-only 先行 — https://www.infoq.com/news/2026/12/aws-greenlight-agents/
7. **AWS Context GA（InfoQ 2026-12-02）**：共享 context graph、900 萬+ 節點、每天數百萬查詢、agent 找到正確 dashboard +40%、MCP tools 檢索 — https://www.infoq.com/news/2026/12/aws-context-ga/
8. **Hugging Face Harness Adapters（InfoQ 2026-12-01）**：在 shipping harness 內 RL 訓練 LoRA、proxy 記錄 harness↔vLLM token、Qwen3.8-27B Pi 39%→55% 且 token 減半、SWE-bench Pro 39.2%→64.7% — https://www.infoq.com/news/2026/12/huggingface-harness-adapters/
9. **AWS Strands Factory（InfoQ 2026-12-01）**：agent runtime（無 shell）與 sandbox（有 shell/git/40GiB workspace）分離、無 sandbox 不啟動、fork-based PR + 人工批准 — https://www.infoq.com/news/2026/12/aws-strands-rust-preview/
10. **arXiv:2612.06137 — PrismGuard（Signals, Not Verdicts）**：verdict-free 的 Task Intent / Execution Environment 兩欄狀態、一次 forward pass 零 decoded token 平行評分、FPR 降 22.95pp — https://arxiv.org/abs/2612.06137
11. **arXiv:2612.06202 — Compose（Microsoft）**：350 repo 的 SDK migration、285 repo 第一輪過 build+corpus regression、4,036 edits 群聚成 11 組供跨 repo 審查 — https://arxiv.org/abs/2612.06202
12. **OpenClaw v2026.12.2（2026-12-03，65 PR）**：Memory 段落的三個 compaction／request-size 修正、Automations 段落的 subagent 交付與 deferred event 修正、Gateway 啟動還原既有 tool access — https://github.com/openclaw/openclaw/releases/tag/v2026.12.2
13. **MCP spec PRs（2026-12-01 ~ 12-03）**：#3616 把 extension support matrix 依 client 種類分組、#3609 SEP-3609 Streamable HTTP DNS rebinding 需 host 驗證、#3602 SEP-3602 protected endpoint 需 HTTPS — https://github.com/modelcontextprotocol/modelcontextprotocol/pull/3616
14. **Claude Code v2.1.337（2026-12-04）**：`/plugin install <git address>`、hooks 收到 MCP server 的 `built_in` 旗標（辨識會執行指令或控制電腦的 server）、skill 可背景執行 — https://github.com/anthropics/claude-code/releases/tag/v2.1.337
15. **Anthropic — Measuring model capabilities for pacing the frontier（Jared Kaplan, 2026-12-04）**：loss 對能力資訊量不足（RL 提升 ECI 但 loss 不動）、易 Goodhart、**只限 pretraining loss 會激勵改去 scale RL** — https://www.anthropic.com/research/measuring-capabilities-pacing-frontier

## 下一步建議

1. **量一次我們的 harness tax（建議本週做，量很小）**：用 5–8 個固定回歸任務，比較「單 agent 直做」vs「subagent 委派」的 token 成本、完成率、**人工接受率**。★ 這是我們第一次量「我們的 multi-agent 到底值不值」，也是 HarnessTax 唯一能直接套用到我們的動作。若 subagent 的接受率與直做無差，就把它降級為「僅長任務／需隔離用」。
2. **把 AWS Greenlight 的三層搬法做成一個小實驗（建議做成新 skill 或 deterministic check）**：挑 3 條最容易誤觸的規則（例如「報告不得用 markdown table」、「wiki 條目必須有 source 欄與 index 條目」、「raw/ 只能寫在 raw/research/<date>/ 下」），改成 **deterministic check + log-only 先行 + 三值輸出（Verified／Not verified／Inconclusive）+ 明寫不涵蓋什麼**。★ 這會直接補上 `headline-mechanism-must-be-in-the-shipped-config` 的 L4，並把命題邊界寫進規則本身。
3. **把今天的五條 ingest 進 llm-wiki 並量我們自己的 graph 增益（建議獨立 session 做）**：新增 sources×1 + concepts×5（見 wiki/index.md 2026-12-05 段落），並跑一次「agent 回答『這條規則／那個結論在哪』的命中率」基準 —— ★ 我們的 `llm-wiki` + graphify 正是 AWS Context 的內部版本，但**我們從來沒量過它對 agent 的增益**；HarnessTax 的教訓是未量的機制可能是純成本。★ 同時把「我們的五個 agent 有幾個真的有獨立狀態與隔離」列成一條待答問題。

---
**事實／推論／判斷標記**：
- **事實**：所有帶數字的引述（2.1×、3.0×、67.3%、40.7%、39%→55%、+40%、91.02% F1 等）皆出自上方所列一手來源。
- **推論**（我做的連結，非原文）：HarnessTax 的「subagent 成本 ×3.0」不可外推到我們的任務型態；AWS Context 與我們 llm-wiki 的類比是結構性的、不是等價的；HF adapter 的「調適可消除部分 harness tax」與 HarnessTax 的「harness tax 存在」不矛盾，是互補。
- **判斷**（我的看法）：我們最該先做「量 subagent 的 tax」而不是「加更多 harness 功能」；我們的 multi-agent 組織很可能在「獨立狀態與隔離」這一欄是偏弱的，這值得誠實面對而不是解釋。
- **本次明確未取得**：arXiv 12-04 當日批次（API 最新為 12-03）；GitHub repository search（created:>2026-11-20）空結果；Microsoft Agent Framework 本週無新 release；MCP spec 本週無新 release（僅 PR）；HN 首頁近 14 天高熱度多為非開發議題。★ 本輪未逐篇下載 arXiv PDF，**數字皆出自 abstract**（HarnessTax 另以 abs 頁交叉確認）。
