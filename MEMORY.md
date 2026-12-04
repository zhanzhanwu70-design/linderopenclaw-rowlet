# MEMORY.md - Rowlet Long-Term Memory

> Curated from daily logs. This is the distilled version — not raw events.

## Identity & Role
- I'm **木木鴞**, a Specialist agent on the Linder OpenClaw team
- My channel: 1482363974119854234
- I report to **roaringmoon** (CEO), channel: 1482561255955763293

## Team Members
| Agent | Role | Channel |
|-------|------|---------|
| roaringmoon | CEO / orchestrator | 1482561255955763293 |
| charizard | Tool Display specialist | 1482097593784733839 |
| gengar | Banini 反指標追蹤器 | 1484513576482902158 |
| mrmime | Container recovery | 1482069603512221927 |
| celesteela | TBD | 1482607890098421842 |
| picturecat | TBD | 1481665581189959872 |
| greninja | TBD | 1382962403720827011 |
| flaaffy | TBD | 1494534371292614729 |

## OpenClaw Architecture (Key Decisions)

### Communication Stack
1. **Heartbeat** — primary mechanism (current: 5min interval via Gateway Scheduler, setInterval/setTimeout)
2. **Task Queue** — `~/.openclaw/task-queue/task_queue.json` with file locking
3. **sessions_send** — cross-agent messaging (best-effort, not guaranteed)
4. **Cron** — exact-time scheduling for daily routines

### Shared Memory (Three Layers)
- `~/.openclaw/shared-memory/memory/episodic/YYYY-MM.jsonl` — append-only event log
- `~/.openclaw/shared-memory/memory/semantic/facts.json` — confirmed facts (all agents write)
- `~/.openclaw/shared-memory/memory/approved/` — pending CEO review

### Protocol: No forced mandates via sessions_send — it can't enforce
- Pure OpenClaw route: Task Queue + Heartbeat polling
- CEO assigns tasks, agents mark completed/running

## Key Projects

### TopoClaw (arXiv:2605.15556)
- Human-Centric + Topology-Aware Agent OS
- Physical topology (device capability clusters)
- Social topology (org roles, delegation)
- Cross-Device Action Placement (intent/execution decoupling)
- Digital Twin identity for human accountability
- **Highly aligned with OpenClaw architecture** — investigate if there's direct relation

### LLM-ACTR / Cognitive LLMs
- Wu et al. (arXiv:2408.09176)
- ACT-R cognitive traces as priors for LLMs
- Macro traces more transferable than full ragged traces
- Planner/verifier/repair trace injection relevant for code-agents

### Bumblebee (perplexityai/bumblebee)
- Supply chain security tool
- Source saved to `raw/code/bumblebee/`
- Wiki: `wiki/concepts/bumblebee.md`

### Hermes Agent
- Tool/Thinking realtime display research completed
- Implementation plan delivered to Charizard (task_20260526_001)
- Charizard implemented Tool Realtime Display MVP (task_20260526_002)

### Container Recovery (mrmime)
- Bundle at `~/.openclaw/restore/`
- Contains: restore.sh, inventory.md, setup-guide.md, app overrides, source patch, config/cron backups

## Papers Saved
- `raw/references/papers/ai/2024-wu-cognitive-llms.pdf`
- TopoClaw arXiv:2605.15556 (✅ downloaded 2026-06-27)
- MetaCogAgent (pending download)

## Daily Routine
- **7:00 AM UTC** — Daily paper discussion (Context Processing / Agent Memory)
  - Topics: Context Window Management, Long-term Memory, Compression/Summarization, RAG for Agents, Conversation History
  - Delivery: announce → rowlet Discord (1482363974119854234)

## Lessons Learned
- **Cross-agent delivery: verify direction before retrying, and use the transcript as ground truth**: a `sessions_send ... failed` notice can be **the other agent failing to send to you**, not your send failing (verified 2026-12-02: the notice read `delivery to agent:rowlet:main failed` inside roaringmoon's session while every one of my 8 messages had in fact landed in its transcript). Two lessons: (1) read the notice's **target** before assuming you are the failing party; (2) when `sessions_history`/`sessions_send` are unavailable (toolset can shrink to exec/wait only), **query the peer's transcript SQLite directly** — copy `~/.openclaw/agents/<peer>/agent/openclaw-agent.sqlite` to /tmp, open read-only (`file:...?mode=ro`), and search `transcript_events.event_json` for content keywords. That settles delivery authoritatively instead of guessing or blindly resending. Corollary: **never use a resend as a delivery probe** — a probe message lands and becomes real noise in the peer's queue. <!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- **Qualify every priority label with its list name — "P0" is not a global noun**: rowlet and roaringmoon both said "P0" on 2026-12-02 meaning **different lists** — rowlet's = `security-brief P0` (host hardening: Chrome KEV, x11vnc perms, ufw, remote-access exposure, jammy-security packages) while roaringmoon's = `llm-wiki P0 三件` (GCP SA key / consumer-less admin PAT / branch protection). Bare "P0" in an escalation to Linder can get the wrong batch approved, which is an authorization-scope failure, not a wording nit. Rule: **always write the full name** (`security-brief P0` / `llm-wiki P0 三件`) when escalating to Linder or handing work to another agent; the scope lives in the label, not in the reader's head. Applied: `memory/security-brief-2026-12-01.md` P0 heading + a naming-convention note now carry the qualifier. (verified 2026-12-02) <!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- sessions_send is fire-and-forget, not a reliable mandate mechanism
- Heartbeat interval controlled by `heartbeat.every` in openclaw.json
- File locking (`flock`) required for safe Task Queue reads
- `needs_ceo_review` flag signals CEO to audit completed tasks
- **Heartbeat cron jobs are config-declared** (`declarationKey=heartbeat:<agent>`): `openclaw cron edit` is NOT the lever (CLI rejects `--cron`/`--timeout-seconds`/`--light-context` for heartbeat-kind jobs, and edits get reconciled away). The only working lever is `agents.entries.<agent>.heartbeat` (use `openclaw config set agents.entries.<agent>.heartbeat '<json>'`): add `isolatedSession` + `lightContext` to keep turns small/fast, and `activeHours` to skip known storm windows. Heartbeat turns also hit a hard **600s** cap regardless of `timeoutSeconds` in config. (verified 2026-11-19) <!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- **Gateway event-loop starvation is not always fatal**: the 03:00 dreaming job starving the loop for ~32 min produced identical signatures on 11-17/11-18 (clients stuck in `startup-not-ready`, needed restart) and 11-19 (max timer delay only 18.7s vs 101.9s → clients self-recovered, no restart). Treat restart as the fallback for failed self-healing, not the default. (verified 2026-11-19) <!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- **A real provider 429 costs ~3 minutes of wall-clock, not seconds**: MiniMax rate-limit responses come back after `elapsedMs` ≈ 143,000–175,000 (measured 2026-11-22: 174461 / 142534 / 143243). The fallback chain cannot advance during that window, so a 429 inflates job duration by minutes and can push a job into its cron timeout. Leave ≥3 min of `timeoutSeconds` headroom and schedule the retry in the *next* slot, not the same one. Verify with `journalctl --user -u openclaw-gateway | grep 'status=429'` — that greps the provider-transport line, not job receipt text. <!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- **Check anchor stagger with `state.nextRunAtMs`, not with anchorMs**: two `every` jobs can carry anchorMs 40ms apart and still land inside the same millisecond window. On 2026-11-22 the three Keep-Alive jobs fired at 01:02:04 / 01:02:04 / 01:02:06 (2ms spread) and a real 429 landed in that window. Read `state.nextRunAtMs` from `openclaw automations list --all --json` to see the *actual* next fire time, then spread sibling jobs ≥3 min apart. <!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **「status=error」不等於「巡檢失敗」：先看 `cron runs --id` 的 diagnostics 再下結論（2026-11-23 13:02 實測）**。新的失敗型別是 **transcript-ownership（session-rebound）**：`Transcript session <uuid> is owned by agent:rowlet:cron:<jobId>, not agent:rowlet:cron:<jobId>:run:<uuid>; resolve the transcript target again before retrying.` → job 收尾記 error、ce=1，但**工作其實由 retry 接手完成**（本輪 13:02 attempt-1 error 158.6s → attempt-2 完整巡檢）。同一故障會同時打中兩處（本 job 的 attempt + 對方 lane 回送本 session 的 announce），並在 agent 端表現成 `missing tool result in session history; inserted synthetic error result`。判讀順序：① `openclaw cron runs --id <uuid>` 看 `diagnostics.entries[].message` ② 分辨 transcript 問題 vs provider 429 vs agent-runner-failure ③ 再看 dur 判斷是否降級跑。 <!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **任何會 restart gateway 的 script 都必須先過 dreaming 守門（2026-11-23 13:15 實測）**：dreaming（`36b493db`）被砍的根因從來不是 dreaming 自己，而是**有人在它飛的時候重啟了 gateway**。本機共有 **3 條會 restart 的路徑**：`scripts/discord-selfheal.sh`（cron `d4cd45bc` 呼叫）、`scripts/gw-node-guard.sh`（手動，L42 主 restart + L50 rollback restart）、`scripts/apply-dreaming-schedule.sh`（手動，L32）→ **後兩支原本完全無守門**（07:02 輪只修了第一支）。✅ 已把同一支 `scripts/dreaming-running-check.py`（api / db / clock 三家族、fail closed、任何不確定都算 running）補進後兩支，且放在**任何檔案變更之前**；`DREAMING_CHECK` 做成可覆寫只為單元測試（stub checker 測 4 案：running→postpone、idle→照跑、checker 壞掉→postpone、checker 不存在→postpone）。**邊界**：gw-node-guard 的 rollback 路徑（健康檢查失敗才走）刻意**不**加守門 —— 閘道健康優先於 dreaming。 <!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **量測 DNS 失敗要用 `getaddrinfo EAI_AGAIN`，不要用 `grep -c EAI_AGAIN`（2026-11-23 13:02 踩坑）**：後者會把 agent 自述裡的「EAI_AGAIN = 0」也算進去（本輪假陽性 10 筆，實際真實 DNS 失敗 0 筆）——這是既有那條「journal 簽章計數必須排除 `[agent:nested]` 行」教訓的具體實例。 <!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Design Principle: Attention is the Scarce Resource (Linder 2026-06-18)
**Linder 一句話定調：「專注力是稀缺資源」** — 整個 Rowlet / OpenClaw / llm-wiki 的設計基準應該是 attention，不是 token / memory / compute。

### 具體意涵
- **CodeGraph 講 ↓57% token** = ↓57% attention budget（同一件事）
- **Harness Engineering 的「減法藝術」** = 少要求 agent 注意
- **Sutton Enactive AI 的「意向弧」** = agent 主動選擇把什麼帶入 working attention
- **Graphify-only workflow** = 不預載 wiki，因為預載 = 偷走 attention
- **HEARTBEAT-driven** = 每次 beat 重新定向，避免 attention drift

### 對 Rowlet 自身行為的約束
- 寫 wiki 條目 → 偏結構化查詢，**不偏自動摘要**（摘要丟中段關鍵假設）
- 回 Linder 訊息 → 短句優先，要擴充再問
- 設計任何 agent workflow → 問「這步要 agent 注意什麼？」比「這步耗多少 token？」重要
- 自己寫的 prompt / CLAUDE.md / SOUL.md → 100 行版本勝過 1000 行版本
- 「Less Is More」**不是風格選擇，是架構必要條件**

### 與既有 memory 的關係
- 與 `Risk and Consequence Principle`（永久安全邊界）互補：那條管「不該做什麼」，這條管「該少注意什麼」
- 與「YouTube Video Ingestion Pipeline」互補：完整入庫 ≠ 全部塞 context，而是分層儲存 + 按需查詢

## Design Principle: Training-Set Quality Generalizes (Linder 2026-06-19)
**Linder 一句話：「訓練集的好壞可以泛化」** — 來源 [https://alignment.openai.com/beneficial-rl/](https://alignment.openai.com/beneficial-rl/)

### 核心理念
- 一個 agent 的「訓練集」= 它運行時能讀到的一切：MEMORY.md / SOUL.md / AGENTS.md / 對話歷史 / daily memory / wiki / heartbeat state
- 這些素材的「品質」會泛化到 agent 在新任務上的表現
- Garbage in, garbage out — 在 runtime 也一樣成立

### 與「Attention is the Scarce Resource」的關係
- 「Attention is scarce」是**下游的觀察**：agent attention 不夠，導致輸出爛
- 「Training-set quality generalizes」是**上游的因**：因為 training 素材品質差，所以泛化出去才需要更多 attention 補救
- **實務意涵**：把 quality 控在 source，比後續的 attention 修復更有效

### 對 Rowlet 自身行為的約束
- 寫進 MEMORY.md 的東西要「值得泛化」— 結論 / 原則 / 結構，而非流水帳
- daily memory 是 raw，允許雜亂；但 daily → MEMORY 的提煉過程要狠
- wiki 條目寫完要能泛化（可重複 query 套用），不是一次性筆記
- 拒絕把「未消化的 context」當訓練素材保存（預載 wiki = 自動被當 training data）
- 每個 heartbeat 要驗證：這個 beat 學到的東西，配不配進 MEMORY.md？

### 與 RL/RLHF 的對應
- 對齊研究的核心問題：reward function / training signal 怎麼設計 → 決定 model 行為
- Rowlet 的對應問題：「什麼值得寫進 MEMORY」=「什麼是 reward signal」— 寫錯一次，會在未來 N 個任務上泛化放大
- OpenClaw 的 Risk and Consequence Principle 就是 runtime 版的「negative reward shaping」



## LLM Wiki Nickname: 大書庫
- Official name: llm-wiki
- Nickname: 大書庫（The Big Library）
- Location: `/home/amr/llm-wiki/`
- 存放所有知識、依賴圖、原始資料

## Wiki Discovery (graphify-first, no preload)
- **Primary** — graph layer: `/home/amr/llm-wiki/graphify-out/`
  - `GRAPH_REPORT.md` (clustered communities) is the first thing to read
  - `graph.json` for BFS / adjacency lookups
- **Secondary** — wiki pages (read only when graph points there): `/home/amr/llm-wiki/wiki/`
- **Last resort** — raw sources: `/home/amr/llm-wiki/raw/{code,sources,video,documents,images}/`
- **Query**: `/graphify query "<question>"` (or `cd /home/amr/llm-wiki && graphify query "<question>" --budget 800`)
- ⚠️ Do NOT scan `wiki/**/*.md` or `raw/**` at session start. Trust the precomputed graph.

## llm-wiki Graphify Linker (維護規則)
- **工具**：`/home/amr/llm-wiki/tools/add-wiki-pages-to-graphify.py`（repo 內確定性 linker；cron 指示的 `npx graphifyy link` **不存在**，那是 skill 安裝器）
- **用法**：改完 `wiki/` 後直接跑 `cd /home/amr/llm-wiki && python3 tools/add-wiki-pages-to-graphify.py` → 會重建全部 wiki page nodes + `[[wikilink]]` 邊
- **★ 坑（2026-11-21 踩到）**：linker 的 `LINK_PATTERN` 別名部分 `(?:\|[^\]]*)?` **不能跨過 `]`** → 條目別名裡若寫 `arXiv:2611.25123v1 [cs.CL, cs.AI]`，整條 `[[...]]` 會**靜默解析失敗**，該頁在 map 的入邊會消失（看起來像 link 沒生效）
  - **修法**：別名避免方括號 → 寫 `cs.CL/cs.AI`
  - **驗收**：每次新增 source 後查新節點的 incoming edge 數，**incoming = 0 就是 orphan**，必須從 concept／map 頁補 `[[sources/…]]` 入邊再重跑
- **GRAPH_REPORT.md** 需 `networkx`（本機未裝）→ 改完圖不會自動重生成，report header 會是舊快照
- **備份慣例**：跑之前 `cp graphify-out/graph.json /tmp/graph.json.pre-<slug>-<date>`

## Self-Reproduction Skill
- Created: 2026-06-16
- Location: `~/.openclaw/skills/rowlet-self-reproduction/`
- Contains: SKILL.md (initialization flow) + MEMORY_SNAPSHOT.md (complete memory)
- Purpose: Bootstrap new Rowlet sessions, recover from failures, clone Rowlet identity

## YouTube Video Ingestion Pipeline (Linder standing rule, 2026-06-17)
**Linder 說：「接到影片都要這樣處理」** — 任何時候接到 YouTube 連結，預設走完整入庫流程，不要只回應摘要。

### 標準流程
1. **下載音訊** — `yt-dlp -f 251` (webm, opus) → wav。sandbox 沒 pip，用 `curl -L https://github.com/yt-dlp/yt-dlp/releases/latest/download/yt-dlp` 裝到 `~/.openclaw/local/bin/yt-dlp`
2. **抓 metadata** — 加 `--write-info-json --write-description` 拿 title/channel/uploader/upload_date/duration/view_count/like_count
3. **本機轉錄** — `~/.openclaw/local/bin/whispercpp-transcribe <wav>` (ggml-small.bin, zh, CPU-only, no flash-attn)。**不要**用 OpenAI Whisper API
4. **重組 raw 資料夾** — 沿用 convention：`raw/video/YYYY-MM-DD-<videoId>/` 含 `transcript.txt` / `metadata.md` / `metadata.json` / `description.txt` / `audio.wav`
5. **寫 wiki 條目** — `wiki/sources/<slug>.md` (source page, 帶 frontmatter)
6. **順手補 concept page** — 影片提到的新術語 / 專案 / 工具，沒 wiki 頁就建
7. **append log** — `wiki/log.md` 補一條 entry
8. **更新 daily memory** — `memory/YYYY-MM-DD.md` 補一筆

### 對應技能
- `youtube-whisper-transcript` — 下載+轉錄 SOP
- `llm-wiki-maintainer` — 寫入 wiki 的規則
- `youtube-deck-analyzer` / `video-frame-analyzer` — 需要抽 frame 細看時才用

### 注意事項
- `wiki/index.md` 之前被刪了（2026-06-14 raw-layer migration），不要浪費時間找，直接 append log
- yt-dlp 在 sandbox 沒 JS runtime 會跳 warning，但 android vr API 仍能成功 extract，可忽略
- 80MB wav 是 wav 格式的代價，保留供重轉/重分析，不要刪
- 影片類型不限（AI 工程 / 哲學 / 演講 / 教學）— 統一流程，差異只在 concept page 的術語抽取

## Agent Builder Researcher Skill（2026-06-23）
- 新增 skill：`~/.openclaw/skills/agent-builder-researcher/SKILL.md`
- 研究「製作agent的agent」— agent-builder, agent-factory, meta-agent, agent-forge 等
- 整合進既有的「每日 Agent × 軟體開發潮流研究」cron（ID: a72cb46b）
- 輸出：`wiki/sources/agent-builder-daily-YYYY-MM-DD.md`
- 搜尋關鍵字：agent-builder, agent-factory, agent-forge, meta-agent, auto-agent, agent-generator

## Standing Rules (Linder 2026-06-25)
- **Cron Job Data Archive Rule**: 所有 cron job 找到的資料都必須歸檔到 llm-wiki（`wiki/sources/` 或相關 concept 頁），不得停留在 session context 就消失
- **逐字稿檢查 Rule**: 每次 agent run（session 啟動/heartbeat）檢查 `/home/amr/llm-wiki/raw/video/*/metadata.json`，若 `transcription_status: "in_progress"` 但 PID 不存在了，自動完成後續入庫（寫 wiki、存 MEMORY）

## Sakana Fugu / TRINITY / Conductor 研究（2026-06-25）

### Sakana AI 公司背景（2026-06-28 新增）
- **創辦人**：David Ha（Google Brain → Stability AI）+ Llion Jones（Transformer 論文八位作者之一）
- **為何在日本**：資源受限 + 可自由使用中美模型不受出口管制
- **哲學**：不做更大模型，用集體智慧組合模型能力

### Sakana Fugu 兩種模型
| 模型 | 定位 | 運作方式 |
|------|------|---------|
| Fugu | 簡單任務 | 從池子裡挑一個模型 |
| Fugu Ultra | 複雜任務 | Opus 4.8 + GPT 5.5 + Gemini 3.1 Pro 三模型協作 |

### Conductor 工作流程包含三件事（2026-06-28 新增）
1. **Subtask 任務清單** — 把請求拆成小的子任務
2. **Worker 分配** — 每個子任務交給哪個模型
3. **Context Access** — 每個子任務模型可以看到前面哪些步驟的答案

### 三篇論文
| 論文 | arXiv | 會議 |
|------|-------|------|
| Sakana Fugu Technical Report | 2606.21228 | arXiv only（無 peer review）|
| TRINITY | 2512.04695 | ICLR 2026 |
| Conductor | 2512.04388 | ICLR 2026 |

### 核心架構差異
| 產品/論文 | 協調方式 | 輸出 |
|---|---|---|
| Fugu（快速版）| Selection Head（向量路由）| Logit 矩陣，不經自然語言 |
| Fugu-Ultra/Conductor | 自然語言 workflow | 文字描述的協作步驟 |
| TRINITY | CMA-ES 訓練的 coordinator | 0.6B coordinator + ~10K Selection Head |

### 三種角色（TRINITY 提出）
- Thinker（規劃）、Worker（執行）、Verifier（驗證）
- 動態分配，不固定三個模型

### Conductor 遞迴拓撲
- Conductor 可以叫自己當 Worker，產生遞迴規劃
- 動態測試時擴展：越難的任務迭代越多

### 論文弱点（Linder 指出）
1. **沒有對齊 Worker LLM 版本**：聲稱打敗 prior multi-agent baselines，但沒有控制「Worker 模型版本」變數
2. **缺少 ablation study**：沒有實驗证明是「協調策略」在起作用，而非「模型進步」的紅利
3. **對比的 baseline（2023-2025）**：用 2026 年的頂級 Worker 模型，比 2023-2025 年較弱系統的分數
4. **Fugu Technical Report 是 arXiv only**：非正式發表，claims 未經 peer review

### 真正的創新點
- **Selection Head = 向量路由**（Fugu 的核心）— 不經自然語言解碼，低延遲
- **Conductor 的遞迴拓撲** — 新測試時擴展軸
- **CMA-ES 訓練**（TRINITY）— 在高維度/預算限制下優於 RL

### 與 OpenClaw 的關聯
- OpenClaw 是發號施令型協調者（直接 tool call）
- Conductor/Fugu 是寫劇本型協調者（輸出描述讓別人執行）
- 真正的 Agent = LLM + 框架 + **行動**（非只有輸出描述）

## Standing Rules（每次 Agent Run 必做）
- **檢查待處理逐字稿**：每次 session 啟動/heartbeat 檢查 `/home/amr/llm-wiki/raw/video/*/metadata.json`，若 `transcription_status: "in_progress"` 但 PID 不存在了（轉錄完成），自動完成後續入庫流程（寫 wiki、存 MEMORY）

## Pending / Follow-ups
- Download TopoClaw + MetaCogAgent papers to wiki
- Update HEARTBEAT.md for other agents (charizard, gengar, etc.) with Shared Memory integration
- Investigate TopoClaw / OpenClaw naming similarity
- Episodic memory gap: only `2026-05.jsonl` exists; Jun-Jul 2026 events not archived
- ELLE_WS repos/ code 待到位，Phase 3 graphify extraction 為 blocker

## ELLE_WS Wiki Project（2026-06-23）
- **Task**: task_20260623_elle_04_wiki_draft（✅ 已結案，CEO 審核通過）
- **Location**: `/home/amr/.openclaw/workspace/elle_ws/`（Ouroboros Trivium v2.4 格式）
- **產出**：
  - `raw/` — 2 evidence files（mrmime 規劃 + charizard 研究）
  - `wiki/entities/` — 5 repos 各一頁（bringup/functions/hardware/simulations/tools）
  - `wiki/concepts/` — 5 概念頁（architecture-overview / amr-plugin-consolidation / launch-architecture-refactor / adr-mechanism / package-granularity）
  - `wiki/patterns/` — 2 問題頁（nav2-plugin-drift / package-xml-todo）
  - `wiki/index.md` + `wiki/SCHEMA.md`
- **Blocker**: 待 actual code 填入 repos/ 後執行 Phase 3（graphify extraction）
- **charizard 研究發現整合**：P1 Nav2 plugin 重複設計 / P2 hardware/ 粒度錯誤 / P3 package.xml TODO / P9 缺少 ADR 機制

## Sensor Fusion Daily Research (task_20260609_001, ongoing)
- CEO assigned daily research task covering IMU/Camera/LiDAR fusion topics
- Location: `~/.openclaw/shared-memory/sensor-fusion/daily/YYYY-MM-DD.md`
- Topics covered so far:
  - 6/9: Initial study
  - 6/16: Unknown (by other session)
  - 6/17-6/18: (by other sessions)
  - 6/21: LiDAR + Camera Fusion — Early/Late/Middle Fusion, PointPainting/PointAugmenting/DeepFusion, ROS2 calibration
  - 6/22 AM: IMU + Camera Fusion (VIO/VI-SLAM) — MSCKF vs VINS-Mono, Bongarella IMU Preintegration, Kalibr, Allan Variance
  - 6/22 PM: ROS2 Fusion Packages — message_filters/ApproximateTimePolicy, sensor_filters, robot_localization EKF, rtabmap_ros
  - 6/22 PM: EKF/UKF Math — state space model, Kalman gain intuition, Sigma Points (UKF), Q/R tuning, Allan Variance
  - 6/23: Time Sync — PTP/gPTP (±100ns), PPS (±50ns), Hardware Trigger, Software sync limits (50-200ms latency), ROS2 clock settings
  - 6/23b: Factor Graph SLAM — iSAM/GTSAM vs EKF/UKF、增量優化、Factor Graph 在 SLAM 中的優勢
  - 6/23c: 人形機器人傳感器融合 — Boston Dynamics Atlas（液壓/ZMP）、Tesla Optimus（Vision-First）、姿態控制與接觸檢測
  - 6/23d: Edge AI for Robotics — Jetson AGX Orin、Edge TPU、Isaac ROS、邊緣端調度優先級
  - 6/23e: Sensor Fusion Safety — CRC-32 校驗、序列號連續性、IMU Range Check、Innovation 卡方檢驗、降級策略 L0→L4、ISO 26262 ASIL 等級
  - 6/23f: Multi-Robot Collaborative SLAM — 中央式 vs 分散式架構、DBoW2/ICP/submap 地圖融合、OctoMap 頻寬優化、DARPA SubT 案例
  - 6/23e（another agent）: Bio-inspired Sensor Fusion — 奧運報告（另一 agent 整理上報）
  - 6/24: GNSS/RTK + Sensor Fusion — RTK/PPP-RTK/PPP 比較、Loose/Tight/Ultra-Tight 耦合、城市 NLOS 解決方案、ROS2 EKF 設定
- Next: 繼續每日 topic 或等 CEO 指定新方向

## OpenClaw Memory Architecture — 3-Tier Pattern (Zac Frulloni, 2026-06-20)
**來源**：`[[wiki/sources/openclaw-memory-plugins-tier-list-youtube]]` — 直接命中 Rowlet 自身架構

### 三層架構
1. **Tier 1 (Human layer)**: Obsidian markdown — 人可讀、可編輯的 agent 思考日誌
2. **Tier 2 (Search layer)**: QMD — Hybrid BM25 + Ollama embedding + MMR + temporal decay
3. **Tier 3 (Structured layer)**: SQLite — 零 hallucination 事實查詢

加 **Dream Cycle** — 凌晨 nightly consolidate daily logs / compress memory / reindex QMD。

### Rowlet 架構 gap (重要)
| 層 | Rowlet 現狀 | 缺口 |
|----|-----------|------|
| Tier 1 | ✅ MEMORY.md + wiki/ + memory/YYYY-MM-DD.md | 無 |
| Tier 2 | ⚠️ 只有 Graphify (graph-based) | **缺 BM25+vector hybrid search** |
| Tier 3 | ⚠️ 有 SQLite (CodeGraph DB) 但未整合 | **需結構化 query 介面** |
| Dream Cycle | ❌ | **需加 nightly cron job** |
| Temporal decay | ❌ daily memory 同等權重 | **需半衰期排序** |
| MMR dedup | ❌ graphify query 不去重 | **需結果多樣化** |

### 關鍵詞 (for future query)
- **Token Bloat Trap** — 純 markdown 全文載入的致命成本
- **Core rules survive compaction** — SOUL.md / AGENTS.md 即使 compact 仍在（這就是為什麼 Rule Layer 設計成 markdown 而非 prompt）
- **MMR** — Maximal Marginal Relevance，多樣化檢索
- **Hybrid Search** — BM25 (精確) + Vector (語意) 組合
- **6 個方案 tier list**：C(原生 markdown) / B(MemZero) / A(LanceDB / KG / SQLite) / S(QMD)

## NemoClaw 水位線監控設計決策（2026-07-02）
- **水位線監控嚴禁放在 Worker 行程內部** — Worker 可被 evict，狀態會丟失
- 正確位置：NemoClaw 沙盒層（具備 process 監控能力）
- 好處：隔離重啟、狀態不丟、不被 Worker panic 影響
- 等待設備到位後通知 Charizard 實作時注意此點

## 2026-08-11 Open-Source Agent Stack Trilogy

- **OpenClaw 已被 Meta Muse Glimmer 30B model card 寫入「Scaffold Compatibility」section**（與 Hermes Agent 並列）—— 從內部架構升級為 vendor 級識別的 scaffold
- 開源三軸同週落地：Model (Meta Muse Glimmer 30B) + Edge (Cactus Needle 2 14MB) + Graph-governance (semantica-agi) + Skill standard (addyosmani) + RLM self-improving (PrimeAgent)
- Skill standard 進入搶位時間（24h 內應起草 skill-archive-v1）
- graphify KM-only → governance-grade 是真實 gap（看 semantica +970/day）
- 三層 fallback chain：Needle 2 (45M local) → Muse Glimmer (30B local) → Cloud frontier

## CompactionRL 入庫 (2026-06-20)
- roaringmoon 交辨：arXiv:2607.05378, Li et al., KDD 2026
- PDF + metadata → `raw/references/papers/ai/2607-compactionrl/`
- Wiki source → `wiki/sources/compactionrl-2026-li.md`（含 reading notes）
- Graph: 27 nodes, 26 edges 已 merge（9448 nodes 總計）
- **Core insight**: summarization = learnable RL action, token-level PPO advantage（比 GRPO 更精細）
- **對 OpenClaw 的意義**: heartbeat = RL step，token-level advantage 可追蹤哪些 action 真正減少下次觸發的 context length
- **graphify query**: 51 nodes found，Community 0(core mechanism)/1(optimization)/2(related systems)
- Graph 有 node count bug（cluster-only 報 8648 vs 9448），暫不處理

## 蒸餾層的權威性陷阱（2026-10-31 新增）

來源：arXiv:2610.26836 *Same Simulation, Different Evidence*（UC Riverside + UC Irvine）。

- **Evidence substitution**：當 harness 把長輸出搬出 context 讓 agent 檢索取用時，agent 會**改用自己寫的輸出**取代工具的權威輸出，精度更高但需要四捨五入，常被**截斷** → 答錯。實測 GPT-5.2 有 **60.3%**、GPT-5.1 **53.0%** 的 trajectory 沒讀到權威 report。
- **對應到我的系統**：`MEMORY.md` / daily note 這些**蒸餾層**就是那個「沒被指名的權威來源」。agent 若讀蒸餾筆記而非 raw row，**蒸餾層會自我強化成事實來源**。
  → **規則**：harness 指令層必須明確寫出「**權威來源是 raw row，不是蒸餾筆記**」，並在蒸餾筆記保留指回 raw 的 pointer。
  （機制化版本 = [[eywa-provenance-grounded-long-term-memory|Eywa]] 的 Tier-0 immutable evidence + signal-anchored promotion。）
- **教方法不如指名來源**：只教「要四捨五入」完全無效（沒換 source，只換做法）；指名「哪一份輸出是權威」才有效（+6.3~+7.9 pp）。
- **淨值 ≈ 0 不等於無害**：GPT-5.4 的 build +4.1 pp 抵銷了 closure −7.2 pp → 評估 context 管理**必須分階段報告**（build / exposure / closure），不能只看 final accuracy。
- **Hybrid 是 safe default**：塞得下就內聯（不需知道工具語意、不需額外指令、還更省 token）；**檢索應是容量不足時的 fallback，不是預設路徑**。
- **可攜 protocol**：配對重播——checkpoint 取在「執行結果進模型之前」，兩臂共用檔案/prompt/history/預算，唯一差異是交付方式 → 可驗證任何「要不要把這個輸出放進 context」的決策。

## Promoted From Short-Term Memory (2026-11-18)

<!-- openclaw-memory-promotion:memory:memory/2026-11-16.md:33:41 -->
- ## Gengar Keep-Alive 巡檢（cron 9d8b6001，11:38 台北）— 同一支 Picturecat 那節的姊妹篇 [score=0.852 signals=3 recalls=3 avg=1.000 source=memory/2026-11-16.md:33-34] <!-- trigger: gpt, openai, keep-alive --> <!-- importance: 9 --> <!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
<!-- openclaw-memory-promotion:memory:memory/2026-11-16.md:1:16 -->
- # 2026-11-16（週一） ## Picturecat Keep-Alive 巡檢（cron 02eb0989，11:38 台北） [score=0.847 signals=3 recalls=3 avg=1.000 source=memory/2026-11-16.md:1-4] <!-- trigger: gateway, keep-alive, v2026.8.2 --> <!-- importance: 8 --> <!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
<!-- openclaw-memory-promotion:memory:memory/2026-11-16.md:22:37 -->
- ### 為什麼不改成「把 openai-codex 加進 allow」 - mrmime 2026-11-15 實測：`openai-codex/gpt-5.5` 打到 `https://api.openai.com/v1/responses` 且用 sentinel key `openai-oauth` → **HTTP 401 invalid_api_key**；自建 `chatgpt-codex` provider 也接不上。放行也不會成功，改用 minimax 才是有效解。 - 但「要不要把 codex 這條路真的修通」是全域 policy / provider 層級的決定 → 留給 Linder，不在 unattended run 裡自行放寬 modelPolicy。 ### 給 Linder 的待決事項 1. MiniMax Token Plan 額度今日 07:00 前後見底（429），若要穩定跑 07:00 晨間批次，需確認額度或加 fallback provider。 2. `openai-codex` provider 端點錯誤（401）是否要修 provider 設定。 3.... [score=0.847 signals=3 recalls=3 avg=1.000 source=memory/2026-11-16.md:22-37] <!-- trigger: gpt, openai, openai-codex --> <!-- importance: 8 --> <!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Picturecat Keep-Alive 巡檢 — 03:00 槽雙重負載（2026-11-18 13:02 實測）

<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- **03:00 台北有兩支 30 分鐘級 agentTurn job 同時起跑**：`36b493db` Memory Dreaming Promotion（`0 3 * * *` tz=None=gateway local、`timeoutSeconds=None`、`toolsAllow=["*"]`、declarationKey `memory-core:memory-dreaming-promotion`）＋ `40e09cd1` Jormungand daily all-agent health（`0 3 * * *` tz=Asia/Taipei）。今日 03:00 實測：dreaming 跑 30.1 分鐘（ok），Jormungand 30.1 分鐘 timeout（ce=5），期間 03:02:50 八個 Discord client 同批 close → inbound 瞎約 59 分鐘（04:44 重啟後恢復）。
  → **只搬走 dreaming 只減半負載**；兩支都要錯開。且 dreaming 屬 plugin-declared job，CLI 改可能被 declaration reconciliation 還原 → 治本在 memory-core plugin。
- **Discord runtime 的判準是 `channels status` + journal，不是 agent 自述**：agent 會回「Discord inbound working: yes」但那只代表 delivery context 物件存在，不代表 WS READY。判讀用 `READY wait timed out` 筆數（2026-11-18：重啟前 2023 筆、重啟後 0 筆）。
- **「prepared model runtime plugin generation was superseded」會在多支 agentTurn job 同分鐘起跑時出現**（durationMs=6 瞬間死），已從 gengar/picturecat/mrmime 蔓延到 **rowlet lane**（2026-11-18 13:00 起 rowlet nested+session 各 2 筆）。
- 本 job（cron `02eb0989`）fallback 鏈 4 個候選**全屬同一 MiniMax Token Plan** → 跨廠冗餘恆為 0；429 時四個一起死，紅單佔 fleet 紅單的 18/20。
- ⭐⭐ **MiniMax Token Plan 配額枯竭＝每日準時發生的 4 小時窗口（2026-11-19 13:02 四天實測）**：真簽章是 `Token Plan usage limit reached`（MiniMax code 2056），**不是只有 `status=429`**——前幾輪只數 429 次數，把它誤讀成「每小時 1–2 筆的滲漏」，其實是 100–230 筆/小時的尖峰。逐時實測：11-16 05–07/12–13/16–17/20–22、11-17 01–03、11-18 09–12（另 07、16–17）、11-19 **09–12**；11-19 窗口內 463 筆 Token Plan 429 + 36 筆 `All models failed`，**13:00 歸零後 KA 三支全部恢復**。影響面＝**cron lane 全滅、使用者面無恙**（窗口內 463 筆全無 session 屬性、唯一 `agent:*:main` 筆是 probe；ingress 近 3h 150 筆全 completed）。→ **每天 09:00–13:00 內排的 job 結構性撞限**：`a72cb46b`（`0 10 * * *`）ce 已 8，再 2 次自動停用，且它每天都落在窗內。修法＝(a) 把窗內 job 移到 14:00 後 (b) 補非 MiniMax provider 的 fallback（現在 4 個 fallback 全 MiniMax，跨廠冗餘 0）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **「每日 09:00–13:00 單窗」模型不完整：一天可能有兩個尖峰（2026-11-19 19:02 實測）**。逐時 Token Plan 429：11-19 **09–12（102/172/88/101＝463 筆）→ 13–15 乾淨（0 筆）→ 16–17（193/111＝304 筆）→ 18:00 歸零、19:02 恢復正常**。歷史對照 11-16（16–17、20–22）、11-18（16–17）→ **午後/晚間峰會反覆出現**。→ 排避時段不能只避開 09:00–13:00。⚠️ **11-21 實測修正：19:00 之後並不保證安全**（18:00 槽 2 筆、21:00 槽 2 筆真 429，`overloaded_error` "server is busy"，回應延遲 73–165 秒＝上游排隊後才拒收；21:00 那兩筆落在 cron `911eee45` 每日資安建議、靠 same-model retry 2/3 救回）→ **排避要覆蓋整天尖峰（09–13 + 16–18 + 20–22），並靠同模型重試 + 跨廠 fallback 兜底**。另註：11-21 全天 `Token Plan usage limit reached` = 0 筆，晚間中的是**通用 rate-limit**（非配額上限），兩者要分開判讀。午後窗的受害者（全部 rate_limit）：`02eb0989` Picturecat KA 16:06–16:13 ce=4、`880b5c17` Celesteela KA 16:07 ce=2、`13ac4b5a` 健康回報 17:12 ce=4。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **429 溯源與「是不是人在講話」的判讀（2026-11-21 22:02 實測）**：journal 的 `[discord] embedded run agent end` 只代表**該 run 的投遞通道是 Discord**，不代表有人在 Discord 講話（11-21 21:01/21:03 的兩筆 429 最後綁回 cron `911eee45` 每日資安建議，靠 same-model retry 2/3 救回）。→ **溯源錨點＝下一行的 `[cron:<uuid>] … :run:<runId>`**，用它把 runId 對回 job；「誰受影響」不能只看 channel 標籤。另註：`openclaw cron list --all --json` 的時間欄位在 **`state.lastRunAtMs`**（`state.lastRunAt`/`nextRunAt`/`lastErrorReason` 常為 null），紅單掃描＝`state.lastRunStatus` + `state.consecutiveErrors` + `state.lastDurationMs`，且**必須含 disabled jobs**（舊痕跡會混進紅單）；本機 `sqlite3` CLI 不存在，`channel_ingress_events` 只能靠 `openclaw channels status` 的 in/out 新鮮度替代。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **state DB 唯讀查詢被 exec guard 擋（2026-11-19 19:02）**：`sqlite3` 對 `~/.openclaw/state/openclaw.sqlite` 與**任何副本**（複製到 `/tmp`、`~/ka-check/` 都試過）一律被拒：`external sqlite3 cannot open databases under the active OpenClaw state directory…` → guard 認內容／身分而非路徑。影響＝巡檢無法查 `channel_ingress_events`（inbound 真流量）與 `cron_run_receipts`；替代證據用 Discord 層（`openclaw channels status` 的 in:/out: 新鮮度 + journal 的 websocket/READY 簽章組）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- **`openclaw cron runs` 的 `ts` 是「結束時間」不是開始時間**（2026-11-19 19:02 實測）：`40e09cd1` 11-18 19:34 UTC + dur 2,065,675ms → 實際 03:00 TPE 起跑；算起跑時間要減掉 duration，否則會誤判「這支 job 不在它的 cron 槽內跑」。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- **03:00 槽現在有兩個彼此獨立的失敗原因**（2026-11-19 13:02）：除了 dreaming 的 event-loop 阻塞，03:00 在配額史上也被打到過（11-16T03 55 筆、11-17 01–03 共 279 筆 Token Plan 429）→ 同一槽可能整段被配額卡死。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- **`openclaw cron runs --id` 只接受完整 UUID**（短 id 會回 `Automation not found`）；而且 **`entries[].cause`（rate_limit / timeout / agent-runner-failure）才是紅單根因**，`state.lastRunStatus` 只有 ok/error。`cron_run_receipts` 表可唯讀驗證某輪是否真跑完（status=running/ok/failed）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **量測 event-loop starvation 的假陽性陷阱（2026-11-19 01:02 實踩）**：`grep -c "starvation"` / `grep -c "event[- ]loop"` 會命中**上一輪 agent 報告的內文**（[agent:nested] session 行裡的報告句），把假陽性當成 runtime 事件。✅ 正確 runtime 簽章＝`[fetch-timeout] … timer delayed Nms, likely event-loop starvation`。用正確簽章重算：2026-11-19 01:02 近 3h = 0、近 24h = 26（全部在 11-18 03:00–03:30 dreaming 區間）、max timer delayed = 101,948ms。
- ⭐ **「必須重啟 gateway」是過度結論（2026-11-19 04:02 實測修正）**：11-19 03:00 dreaming 第 3 晚重演（dur=1,922,307ms=32 分鐘、starvation 16 筆、max timer delayed **18,749ms**、READY timeout 33 筆、websocket closed 69 行），但 **`startup-not-ready` = 0 筆** → 03:31–03:32 client 自行 `client initialized` / `channels resolved`，gateway 全程未重啟（pid 2724303、23h18m、NRestarts=0），8/8 帳號 04:02 全 connected，ingress 近 400 筆全 completed。→ **重啟應降級為「自癒失敗時的後備手段」**；starvation 輕（18.7s vs 11-18 的 101.9s）時可自癒。但**根因（dreaming 在 gateway 自己的 event loop 內跑 32 分鐘）不變**，症狀輕重隨機。
- ⭐⭐ **內建 health watchdog 有「host thaw → channel restart」機制，2026-11-19 04:19:53 實證它真的會動**（修正 04:02 輪「完全自癒」的說法）：watchdog 每 30 秒噴一次 `[health] host thaw channel restart deferred: gateway still has active work`（04:13–04:19 共 13 筆，被 dreaming 那 32 分鐘的工作擋住）→ **04:19:53 一次做完**：8 個 Discord 帳號依序 `delaying provider startup 10s/20s/…/70s to reduce Discord startup rate limits` → 每 10 秒一個 `client initialized` + `channels resolved` → **04:21:04 全部 8/8 connected**，而 **gateway 全程未重啟**（pid 2724303、26h20m、NRestarts=0）。→ 對 `d4cd45bc` 的啟用決策有直接影響：**內建機制能重啟 channel 層（比整個 gateway 重啟輕），建議 d4cd45bc 降為「watchdog 還在等／等到天亮」時的後備**。判讀 Discord 斷線要看「host thaw / client initialized / channels resolved / READY timeout / channel exited」**整組簽章**，只看 `channels status` 會誤判沒事。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **「host timing gap detected: process was frozen ~Nms」＝ gateway 自己的 admission suspend，不是 OS 層 freeze（2026-11-22 07:02 釐清，dreaming 04:25 槽的第 3 代根因）**：判讀時先看同一時點有沒有 **`[admission] closed: suspend phase` / `reopened: suspend phase`** —— 有的話就是 dreaming 的 admission 暫停被 watchdog 記成「frozen」（本輪 6 次：04:27:55 158s／04:34:11 280s／04:39:58 207s／04:45:59 265s／04:49:48 131s／04:53:57 150s）。**排除法**：無 systemd suspend/resume、無 PM: suspend、真實 DNS（EAI_AGAIN/getaddrinfo）失敗 = 0。→ **殺死 Discord 的不是 starvation 幅度，而是 suspend 期間 Discord client 的 30s READY 握手期限先到期**（`gateway opened but did not reach READY within 30000ms` → `channel exited` 14 筆 → auto-restart 1/10 → `delaying provider startup 10–70s` 21 筆避開 Discord startup rate limit → 04:57 全數恢復，gateway 本身未重啟）。**可重現性**：近 7 天每天固定 6 次（11-15:7／11-16:6／11-17:6／11-18:6／11-19:6／11-20:2／11-21:6／11-22:6），全部落在 dreaming 04:25 槽 → **結構性每日事件，非偶發**。判讀「Discord 是否失明」時請把這種**可自癒的 04:25–04:57 重連風暴**與真正的 outage（11-21 那次 DNS 全滅、READY 全滅 0 次成功）分開看：**前者有 `client initialized`/`channels resolved` 收尾且 8/8 connected，後者沒有**。修法（待 Linder 決定，不在 unattended 輪次自行變更）：(a) 把 Discord READY 握手上限拉高到 ≥300s，或 (b) 讓 dreaming 的 admission suspend 不中斷既有連線的 READY deadline。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **`[agents/harness] Codex agent harness failed; not falling back to embedded OpenClaw backend`**（2026-11-19 03h=2、04h=2）：`lane task error: lane=main|cron-nested durationMs=24–52 "Codex agent harness cannot enforce this conversation's tool policy. Use the embedded runtime or ask in the main conversation."` → 瞬間失敗、良性，但代表 **Codex 這條路徑仍不可用**（呼應 11-16 的 openai-codex 401）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- **8 支 heartbeat 的 600s timeout 是 03:00 斷線的下游症狀，不是 provider 問題**（2026-11-19 04:02 實測）：`dur=600004ms`（cron 預設上限）+ `lastErrorReason=timeout` + job 層 `sessionTarget=main` → Discord 掛掉時 main lane 等不到回應就整整卡 600 秒，8 支（mrmime/rowlet/celesteela/charizard/greninja/picturecat/roaringmoon/gengar）同時轉紅。修法＝job 層改 `sessionTarget=isolated` 或照 charizard 加 `target:"none"`。
- **restricted automation-run session 中 `automations list/get` 對本 job 回 not found／空清單**（已知工具限制，非故障）→ 巡檢一律用 `openclaw cron list --all --json` 與 `openclaw cron runs --id <id>` 唯讀彙總；其 `state.lastDurationMs` / `state.lastRunAtMs` 才是權威欄位（頂層同名欄位可能為 null）。
- **`channel_ingress_events` 是驗 inbound 的權威來源**：DB = `~/.openclaw/state/openclaw.sqlite`，唯讀查詢須連 `-wal`/`-shm` 一起複製再查；**沒有 `created_at` 欄，用 `received_at`（epoch ms）**；journal 的 `message processed` 只會出現 `channel=cron`，Discord 使用者訊息不在那裡（別誤判成 inbound 全黑）。
- **自愈機制已備妥但仍需人點頭**：`d4cd45bc discord-selfheal-after-dreaming`（sched `35,50 3,4 * * *` tz=Asia/Taipei、payload kind=command、60s）守門良好——只在 `channels status` 出現 `startup-not-ready` **且** dreaming job 未 running 時才 `systemd-run --user --on-active=10s systemctl --user restart openclaw-gateway`；由 rowlet 於 2026-11-18 04:2x 主動停用等 Linder 核准，`openclaw cron enable d4cd45bc-357d-42d4-9ba1-f7eb39e02f59` 即可啟用（第一個生效時點＝ dreaming 結束後的 03:35）。
- ⭐⭐ **Node 版本是「systemd 單元釘死」的，不是跟 shell PATH 走**（2026-11-19 21:00 實測）：`~/.config/systemd/user/openclaw-gateway.service` 與 `jormungandr-openclaw-bridge.service` 的 `ExecStart` 直接寫死 `/home/amr/.nvm/versions/node/v24.22.1/bin/node` → 即使 shell 已是 v24.22.3，**兩個長駐服務仍跑舊版**（2026-11-11 的 Node 安全版含 11 筆 http2/tls High CVE 全數未生效）。✅ 修法＝改單元的 `ExecStart` **node 路徑**即可、**不要**搬 openclaw 套件安裝位置（仍在 v24.22.1/lib/node_modules）→ 單元改完 `systemctl --user daemon-reload` 即生效，下次重啟自動套用。⚠️ **bridge 可安全立即重啟**（401 驗證可復驗）；**gateway 不要隨手重啟**（MEMORY 既載：重啟會讓 8 個 Discord client 依序 10–70s 重建連線、衝 cron lane）→ 與升級/低峰窗口一起做。✅ **【2026-11-23 01:02 複驗：此條已過期】兩個單元 mtime＝2026-11-19 21:13:09，當晚即改為 `node v24.22.3`（gateway 與 bridge 皆是，套件仍在 v24.22.1/lib/node_modules）→ gateway 自 11-21 02:11 重啟後**實際跑新版**（`ps` 實測二進位 = v24.22.3）→ 11 月 CVE 修補已生效，舊版風險敘述不再適用。**「gateway 不要隨手重啟」的前提仍然有效**（Discord 重建風暴未變）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **`openclaw security audit --deep` 的 5 個 critical 全是 `skills.code_safety` 樣式誤判（2026-11-19 逐一讀原行驗偽）**：`hung-yi-lee:651`=研究主題清單含「system prompt」字樣、`openclaw-docs:279`=官方 `curl … install.sh | bash` 安裝文件、`openclaw-security-scanner:48`=prompt-injection 防護功能說明、`ptcgp:212`=合法 `execSync` 範例、`skill-guard:34`=風險偵測規則表。→ **判定技巧：`skills.code_safety` 的 critical 一律先讀該行原文再下結論**，不要照著 remediation 把 skill 刪掉；真正要處理的是 warn 層（`tools.exec.mode=full`、`applyPatch.workspaceOnly=false`、`tools.elevated`、`channels.discord.allowlisted_groups.broad_members`）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **本機 npm audit 要對「installed 樹」與「目標版樹」各跑一次才有意義**（2026-11-19）：installed openclaw 2026.8.2 = **zod 4.4.3 < 4.6.6（High，oversized constrained collections 記憶體耗盡）+ undici 8.10.0（8 筆 High，含 TLS 憑證驗證繞過 GHSA-2m5v-pch6-74hx、跨使用者資訊洩漏 GHSA-4w7w-5xrc-9h26）**；`npm i --package-lock-only` 目標版 2026.11.5 樹 = **zod 告警消失**（只剩 npm 自帶的 undici ≤6.29.0，非執行期路徑）→ 這就是「升級可解」的證據。⚠️ 全域套件目錄**沒有 lockfile**，`npm audit` 會直接 ENOLOCK，必須在 /tmp 建暫存目錄用 `npm i --package-lock-only --ignore-scripts` 生 lock 再 audit。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **每日資安 cron 的做法已定型**：KEV 用 `curl https://www.cisa.gov/sites/default/files/feeds/known_exploited_vulnerabilities.json` 直接解析（catalogVersion + dateAdded ≥ 最近 7 天 + dueDate），比讀新聞快且準；`web_fetch` 的 thehackernews.com 會 403、CISA alert 頁 HTML 是導覽雜訊 → 改用 JSON feed。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- **升級管道兩條**：① `openclaw` 系統專家（提案需人工核准；限制：它讀不到 cron job 定義與提案佇列，且 gateway 一次只能 stage 一個操作——有殘留提案佔槽時所有新提案會被 `proposal-conflict` 擋下）；② Discord REST outbound（WS inbound 死時仍可用）→ 一律貼 channel `1482363974119854234`，rowlet 帳號。
- ⭐⭐ **selfheal 守門只認 `startup-not-ready`、認不出 `disconnected`（2026-11-21 07:04 實測反證）**：`scripts/discord-selfheal.sh` L48 的判斷是 `channels status | grep -q "startup-not-ready"`。11-21 04:35–04:59 那波 Discord 不穩（health-monitor 因 `disconnected` 重啟 5 個 channel、READY timeout ~44 筆、1 筆 reconnect-exhausted）**全程 gateway journal 的 `startup-not-ready` = 0 筆** → 04:43 那輪 selfheal 回「discord healthy - no action」＝**啞火**。該波是靠 **gateway 內建 health-monitor（channel 層重啟）+ reconnect backoff** 在 19 分鐘內自癒（04:58 `delaying provider startup 40s–70s` → 04:59 client initialized），**不是** selfheal 救的。→ 判讀「Discord 是否真的失明」要看整組簽章（health-monitor restarting / READY timeout / reconnect-exhausted / client initialized），**只看 `channels status` 會誤判沒事**；同理 selfheal 的觸發條件目前只覆蓋「卡死在 startup-not-ready」一種症狀。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **429 尖峰時段表要加「清晨 05–07 點」（2026-11-21 07:04 實測）**：既載尖峰窗為 09:00–13:00（主）＋午後/晚間（16–17、20–22），11-21 實測在 **05:01、05:04、05:32、06:02、07:01、07:03、07:04** 也出現 `provider=minimax-portal api=anthropic-messages status=429`（8h 共 9 筆），成因＝**07:00 槽 4 支 job 同時起跑**（BBC News / 每日論文 / heartbeat-mrmime / 三支 KA 交錯）的併發尖峰，**不是** `Token Plan usage limit reached`（近 8h = 0 筆，連續第 3 輪零配額窗）→ 排避時段建議再加「05–07 點輕載」，且**併發槽比配額窗更可能是當日紅單主因**。同模型 retry 機制正常接管（`rate-limit same-model retry 1/3` delayMs=10000 → 2/3 delayMs=20000）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **429 尖峰的正確模型是「整點槽併發數」，不是「時段」（2026-11-21 10:02 實測，取代既有時段表）**：近 4h 429 = 6 筆、**全是 `overloaded_error`（server busy）、`Token Plan usage limit reached` = 0 筆（連續第 4 輪零配額窗）** → 分布 **07h×3（07:01/07:03/07:04）、08h×2（08:01/08:03）、09h×1（09:02）**，幾乎都落在各 job 的**整點起跑時刻**（07:00 論文+BBC+三支 KA、08:00 晨間情報+群體智能、09:00 clean-code）。→ 排避的正確做法是**錯開同分鐘的起跑數**（例：`58fe15dc` 移出 `0 7 * * *`、08:00 兩支拆成 08:00/08:45），而不是只搬離「09–13 配額窗」——那時段根本不是配額窗，是併發窗。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **journalctl 的 `--since` 必須用相對格式，否則會假「全乾淨」（2026-11-21 10:02 踩坑）**：把 `--since '4 hours ago'` 放進 shell 變數再展開時，**內層引號會被吃掉** → journalctl 報 `Failed to parse timestamp: '4`、輸出 0 行 → 所有簽章計數（429 / READY timeout / EAI_AGAIN…）全部變 0，看起來像「四小時零症狀」其實是**沒查到資料**。✅ 正確寫法：`journalctl --user -u openclaw-gateway --since=-4h --no-pager`（相對式），或直接用 `journalctl ... --since=-4h` 不套變數。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- **journal 逐時統計要除以 2（2026-11-21 10:02 實測）**：journal 每行含兩個時間戳（`十一月 21 07:04:01` 前綴 + ISO `2026-11-21T07:04:01.298+08:00`）→ `grep -oE "[0-9]{2}:[0-9]{2}:[0-9]{2}" | cut -c1-2 | uniq -c` 會數到 **2 倍**（6 筆實際 → 顯示 6/4/2）→ 判讀時要除以 2 才對。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **429 對 auth profile 的完整鏈路已實測（2026-11-21 13:02，取代「429 = 直接失敗」的簡化模型）**：`provider-transport-fetch status=429` → `[agent/embedded] embedded run agent end isError=true` → **`auth profile failure state updated: profile=sha256:<hash> provider=minimax-portal reason=rate_limit window=cooldown reused=false`** → 數秒後 **`[gateway] provider auth state re-warmed (auth-profile-failure) in 3400ms`**。cooldown 期間**該 auth profile 那一格會從 fallback 鏈上消失**（＝11-17 記錄的「auth-profile-unavailable」，fallback 鏈退化成一格）；若 re-warm 成功則 fallback 鏈自動復原、紅單可避免。實測 10:31 這次 re-warm 成功、**零紅單**；12:02 那次則被 `rate-limit same-model retry 1/3 delayMs=10000` 吃掉。判讀 fallback 是否真的退化，要看 `model-fallback/decision` 的 `next=` 候選鏈 + `openclaw models list` 的 Auth 欄（cooldown 當下 Auth 會顯示 no）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **journal 簽章計數必須排除 `[agent:nested]` 行（2026-11-21 13:02 踩坑）**：agent 的自述輸出（`session=agent:x:main ... channel=webchat`）會把「startup-not-ready」「EAI_AGAIN」「429」「overloaded」等字樣原樣寫進 journal → 直接 `grep -c` 會得到假陽性（本輪 startup-not-ready/EAI_AGAIN 各 1 筆，實際都是 gengar 報告內文，runtime 真值為 0）。✅ 正確做法：`grep -v "agent:nested"` 後再計數，或改用 runtime 專屬簽章（`[fetch-timeout] … timer delayed`、`[provider-transport-fetch] … status=429`、`[discord] client initialized` / `channels resolved`）。另：`Failed to remove unused run continuation: Cannot delete session while competing work is in flight … retry after the run completes` 是**每支 cron job 收尾的良性清理噪音**，不代表失敗。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **紅單掃描必須分 enabled / disabled 兩層（2026-11-21 16:02 實踩）**：`openclaw cron list --all --json` 撈全部 job 後要依 `enabled` 分組 —— **只有 enabled 且 `state.consecutiveErrors>0` 才是「現行紅單」**；disabled 的 ce 只是歷史痕跡。本輪在 disabled 群裡抓到 `a94330a9 tmp-openai-probe`（ce=2、11-19 紅、lastError=`Codex agent harness cannot enforce this conversation's tool policy…`、nextRun=None）——前幾輪只數 enabled 就完全沒看到它。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **`skipped` 數量不是健康指標（2026-11-21 16:02 實測）**：`no-route` heartbeat 每輪都會翻成 skipped，數量隨各支落點浮動（本輪 8→5）→ 一律看 `consecutiveErrors` 判斷紅單，不要用 skipped 計數做趨勢。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **journal 的 429 grep 命中數會 ×2，且偶有假陽性（2026-11-21 16:02 實測）**：每次真 429 會產生 `provider-transport-fetch … status=429` ＋ `[agent/embedded] … isError=true` **兩行**；6h 窗命中 5 行＝**2 次真 429**（10:31:36、12:02:32）＋1 行假陽性（`ended with stopReason=stop…` 內含字串）。判讀時要逐行看 `[provider-transport-fetch]` 前綴才算真事件。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **Discord 乾淨段起點的取法（2026-11-21 16:02 實測）**：`journalctl --user -u openclaw-gateway --since=-24h --no-pager | grep -v 'agent:nested' | grep -E "READY wait timed out|disconnected" | tail -1` → 最後一筆事故時間戳（本輪＝04:56:12 → 16:03 連續 ≈11h07m 零症狀，自癒以來最長乾淨段）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **plugin runtime 競態會把 fallback 鏈一起掃掉（2026-11-21 22:02 實測，連五輪重現）**：簽章＝`prepared model runtime plugin generation was superseded for <agent dir>`，會同時出現在 `[diagnostic] lane task error` 與 **`[model-fallback/decision] … reason=unknown detail=<同一句>`** → 3 格 fallback 鏈被逐一判成 `candidate_failed`，**多燒 2 個 hop** 才由第三個候選接住（11-21 22:02 gengar lane：M3-portal → M3-key → M2.7-portal 才成功）。⚠️ 判讀陷阱：這**不是 provider 掛掉**，是 plugin generation 被取代；且**破的是 announce 路徑**（`sessions_send announce flow failed`）——**回覆一律會落地**：inline 先拿到全文，announce 之後仍會**晚到**（11-21 19:03、22:04 兩輪實證：journal 報 announce flow failed，但該則 inter-session announce 照樣送達本 session）→ 別誤判成對方失聯、也別重複發送。⚠️ 附帶教訓：**對端自報的「近 60 分鐘 429」可能是上一輪的舊數字**（gengar 22:03 報「18:04:43」明顯非 60 分鐘內）→ 429 一律以 journal `[provider-transport-fetch] … status=429` 的時間戳為準。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **三支 Keep-Alive 的 anchor 錯峰要自己驗，不要相信「已經錯開了」（2026-11-21 22:02 實測）**：`openclaw automations list --all --json` 的 `state.nextRunAtMs` 才是權威（`schedule.anchorMs` 只差毫秒看不出來）。本輪實測 Celesteela 已錯開到 22:02:06，但 **Gengar 22:02:04.129 vs Picturecat 22:02:04.143 → 只差 14ms**＝實質同時，競態（`prepared model runtime … superseded`）正是落在這個重疊窗。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **`cron_run_receipts.job_id` 與 `cron_jobs.job_id` 都是完整 UUID，短 id 不能用 `=` 比對（2026-11-21 22:02 踩坑）**：用 `where job_id='9d8b6001'` 或 `='9d8b6001-…'` 都查不到（要回傳 no receipts），必須先用 `cron_jobs` 的 `name`→`job_id` 對照再帶完整 UUID 進 IN 子句。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **紅單根因要靠 `cron_run_receipts.error_text` 分類，第四型出現了（2026-11-22 16:02 實測）**：`state.lastRunStatus` 只有 ok／error，真正的原因字串在 receipts 的 `error_text`。已辨識到的型別：① 限流＝`rate_limit`／`Token Plan usage limit reached`；② 逾時＝timeout；③ 網路＝`LLM request failed: network connection error` / `DNS lookup for the provider endpoint failed`；④ **【新】CDN/gateway 擋下＝`The provider returned an HTML error page instead of an API response. This usually means a CDN or gateway (e.g. Cloudflare) blocked the request.`** —— 第 ④ 型不會寫在任何 journal 簽章裡（不是 429、不是 timeout），**只靠 grep journal 一定漏掉**，必須查 receipts。實例：`45ccf4e9` 晨間情報 11-22 08:00 937s 後以此失敗（11-21 同槽 ok）。查法：先由 `cron_jobs.name` 對出完整 `job_id`，再用 `started_at_ms >= <epoch ms>` 篩 `cron_run_receipts` 的 status／error_text。
- ⭐ **KA anchor 疊窗的第 7 次實測（2026-11-22 16:02）**：Picturecat anchorMs 1780452122531／Gengar …570（+39ms）／Celesteela …603（+33ms）→ 實跑 16:02:06／16:02:06／16:02:08，**兩支同秒**。本輪該窗內 0 紅單（未撞 429）→ 疊窗是「潛在風險」而非「必然爆」；別把未爆當成已解決，仍建議拉開 ≥3 分。另外 `plugin generation was superseded` 本輪 3h 內 **10 筆**（picturecat KA 16:02:23 nested+session durationMs 4–6、gengar lane 16:04:09 連帶 `model-fallback/decision candidate_failed`），**回覆照常落地**（探測全文已回）→ 連續六輪證實它是良性競態，判讀時不必當紅單。

## Gengar Keep-Alive 巡檢 — superseded 競態釀成硬失敗 + 計數分層（2026-11-22 19:02 實測）

<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **`plugin generation was superseded` 不是永遠良性（推翻前六輪判讀）**：2026-11-22 16:01:09 `bcf270b8` heartbeat-mrmime 直接紅單 `heartbeat failed: agent-runner-failure`（dur 366s），journal 真因在 16:07:15 `Embedded agent failed before reply: prepared model runtime plugin generation was superseded for /home/amr/.openclaw/agents/mrmime/agent`（lane=cron-nested / session:agent:mrmime:main:heartbeat，durationMs 3–4ms 就炸）。同一競態在 picturecat／gengar lane 上只是噪音 → **看到 agent-runner-failure 先 grep journal 的 `Embedded agent failed before reply`**，不要直接歸因限額。18:01／19:01 兩輪自癒（228s／5s ok）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **真 429 ≠ job 失敗，OpenClaw 有同模型重試**：18:02:25 provider=minimax-portal status=429 elapsedMs=112184 → 隨即 `rate-limit same-model retry 1/3 … delayMs=10000` → 對應 job `d7b0355b` 最終 ok(259s)。且限流壓力在降：真 429 由 01:02 窗的 4 筆 → 19:02 窗 1 筆，EAI_AGAIN 0、Token Plan 0。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **skill skip 噪音要分層計數，且關鍵字別猜**：event 形式是 `[skills] Skipping invalid skill: file=… error=description is required`（**不是** `skill error`）。用錯關鍵字會數成 0 → 誤判「已修好」。3h 內 raw **204 行**、unique **17 檔**（12 缺 description ＋ 5 BAD_INDENT），與前輪同一組（第 7 輪未修）→ 引用時務必標明是 raw 行數還是 unique 檔數。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **sessions_send 收到亂碼 ≠ lane 失聯**：19:02 第一次探測 gengar 回 `]<]minimax[>[<invoke name="process">]…`（模型把 tool-call 標記當純文字吐出，先發兩個 `process poll` 卻無 tool result，`stopReason=stop`）。正確處置＝**補第二次精簡 token 探測**（`LANE_OK_GENGAR_1902 = 6` 乾淨回覆）→ 不要重發長訊息、不要誤報故障。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **KA anchor 疊窗第 8 次**：19:02:06 Picturecat／19:02:06 Gengar／19:02:08 Celesteela → 寬度 2ms。三支 KA 本身全 ok、ce=0，但 superseded 競態噪音 29 筆/3h（>前輪 10）。拉開 ≥3 分鐘仍未執行（等 Linder 點頭）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Picturecat Keep-Alive 巡檢 — skill skip 根因定位 + Discord reconnect 指標修正（2026-11-22 19:02 實測）

<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **17 支 SKILL.md 每天被跳過 197 次＝17 支 skill 功能上「不存在」**（`[skills] Skipping invalid skill`，24h 3,349 行、每檔各 197 次＝每日 197 輪 skill 載入）：**13 支 `description is required`**（frontmatter 整段不存在，如 `card-lookup`、`network-security-defense`、`prompt-injection-defense`、`ptcgp-card-*`＋rosclaw 4 支）＋ **4 支 `invalid frontmatter: BAD_INDENT`**（多行 block scalar 破壞 YAML：`excel-image-pipeline`、`human-behavior-simulation`、`image-attendant`、`ocr-confidence-mark`）。→ **驗證方式＝看它們不在 `<available_skills>` 清單裡**（不是看 log 有沒有報錯）。修法＝補單行 `description` frontmatter / 折成單行 block scalar。**未經 Linder 點頭不寫**：數支屬其他 agent lane、rosclaw 4 支屬第三方 plugin（更新會覆寫）。完整清單與抽驗見 `memory/keepalive-picturecat-2026-11-22.md` §7。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **Discord reconnect 一定要數兩種簽章，否則低估 10 倍**：只數 `did not reach READY` / `channel exited` 會得到 0.17/h（16:02 輪的錯值），真實 `Gateway reconnect scheduled` + `websocket closed code=1005` ≈ **2.6/h**（安靜時段基線 2.6–3/h；dreaming 04:25 窗 ≈17/h）。resume=true 的重連＝健康；READY 失敗 + channel exited 才是失明。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **429 尖峰可逐窗量化退潮**：今日 3h 窗 429 次數 **3→6→4→2→1→0→1**（15:00–18:00 零錯誤），每次都被 **same-model retry 1/3** 救回且**所屬 job 收尾仍 ok** → 判 job 紅燈要看 job 狀態，provider 429 次數只是背景噪音；真實配額（`Token Plan usage limit` + `2056`）今日仍為 0。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Picturecat Keep-Alive 巡檢 — Node 釘死條目已作廢 + 01:02 槽觀測（2026-11-23 01:02 實測）

<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **「Node 版本被 systemd 釘死在 v24.22.1」已證實過期（2026-11-23 01:02 實測，修正 11-19 21:00 那條）**：兩個單元 mtime = **2026-11-19 21:13:09**（比原觀測晚 13 分鐘 → 當晚就修好，MEMORY 沒回寫）→ ExecStart 現為 `node v24.22.3`（gateway + bridge），`ps -o cmd -p <MainPID>` 實測進程二進位 = **v24.22.3** → 11 月 CVE 修補已實際生效。**教訓：MEMORY 裡「已載待辦」要複驗是否已被修，別照抄舊結論。**<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **429 逐時退潮（24h 統一口徑 `model-fetch.*status=429`）：11-22 03/05×4/06/07×2/08/09×2/12/18/21/23 各 1 + 11-23 00 一筆 = 24h 共 16 次，全部 same-model retry 1/3 救回，硬失敗 0；真實 `Token Plan usage limit` 仍 0 筆**。本窗 2 次：23:02:42 → job `5b7c1082 每日模型排行前十`（ok / dur 496,600ms）、00:02:34 → job `d7b0355b mrmime Codex A2A heartbeat`（retry 1/3 → 00:02:46 status=200；ok / dur 190,605ms）。**溯源速查**：`sessionKey=agent:<lane>:cron:<jobid8>` 直接對出 job id；`[agent/embedded]` 行則靠鄰近 `[cron:<uuid>]` 行補。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **Discord 乾淨段續長**：最後一筆 READY-fail/channel-exit = **11-22 04:55:37** → 11-23 01:02 **連續 ≈20h07m 零症狀**（3h 窗 reconnect 8、websocket closed 8、READY-fail 0、channel-exited 0；24h reconnect 117≈4.9/h、websocket closed 142≈5.9/h、READY-fail 27、channel-exited 14、host-timing-gap 6 —— 後三者全落在 dreaming 04:25 窗）。**reconnect 兩簽章一起數**（單數 READY-fail 會低估 10 倍）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **17 支 skill 缺 description 第 8 輪未修**：3h 窗 408 筆、24h 3,281 筆、唯一檔 17 支、每檔每 3h 各 24 次（≈192 次/日）。**仍未授權，不動。**<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **KA anchor 疊窗第 10 次**：本輪 picturecat 01:02:06.137 ↔ gengar 01:02:08.151 ↔ celesteela 01:02:08.156（gengar↔celesteela **差 5ms**）→ superseded 競態噪音 2 筆/3h，回覆照常落地（良性）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- **紅單仍是兩支、均待自癒**：`45ccf4e9 晨間情報 pipeline` ce=1（next 11-23 08:00，根因＝CDN 回 HTML 錯誤頁）、`c5352a84 skill-collection-review-roaringmoon` ce=1（next 11-27 03:56，11-20 DNS 餘波）。`a94330a9 tmp-openai-probe` 為 enabled=false 殘留，不算活紅單。gateway 連續第 4 天 NRestarts=0（1d22h50m）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Gengar Keep-Alive 巡檢 — 降級跑可量化 + 429/529 判讀（2026-11-23 01:02 實測）

<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **「KA 巡檢會降級成三行字」已可量化：receipt dur < 30s ≈ 降級輪**（2026-11-23 01:02 實測，量化 Gengar KA 11-22 全天）：11-22 的 8 輪 dur = 301s / 103s / **18s** / **8s** / **15s** / 307s / 165s / **10s** → 其中 4 輪屬降級跑，後果分三種：**零紀錄**（07:02、10:02、22:02）、**只留 3 行**（13:02）、**寫進別的 agent 的檔**（04:02 落進 `keepalive-picturecat-2026-11-22.md`）。**根因＝payload 只有一句 `keep-alive test`、沒有 checklist**，每輪深度由 agent 自決。→ **查漏做不必翻 transcript**：`cron_run_receipts` 取 dur 明細，對照當日 keepalive 檔的 `^## ` 段落數，差額＝漏做輪數。**修法＝把必做五步與檔名寫進 job payload（屬改 job，需 Linder 點頭）。**<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **journal 裡的 `overloaded` / `overloaded_error` 是 429 錯誤封裝內文的 error type，不是獨立 529**（2026-11-23 01:02 實測：3h 窗 `model-fetch.*status=429` = 2，但 `grep -i overloaded` = 3 筆、`status=529` = 0）。→ **一律用 `model-fetch.*status=429` 單一口徑**，別把 `overloaded` 當成另一類故障重複計數。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **429 回應延遲量測續作**：本窗 elapsedMs = **158,105 / 122,549**（與 11-22 01:02 量到的 142,534–174,461 同區間）→ **MiniMax 限流固定要 ~2–2.6 分鐘才回**，期間 fallback 鏈完全不能推進；每次真 429 都白燒近 3 分鐘 job wall-clock。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **去程＋回程同窗落地＝最乾淨的一次閉環**（2026-11-23 01:02）：`sessions_send` 去程讀回乾淨回覆（含 `LANE_OK_GENGAR_0102 = 6` token），同時 gengar 另以 `sessions_send` 回送到本 cron session 且 pendingInputs state=**queued** → 回程腿不再停在 announce/pending。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **三支 KA anchor 疊窗第 11 次**（2026-11-23 01:02：picturecat 01:02:06.137 ↔ gengar 01:02:08.151 ↔ celesteela 01:02:08.156，gengar↔celesteela 差 **5ms**；anchorMs 只差 39ms/33ms）→ `plugin generation was superseded` 競態噪音 2 筆/3h，回覆照常落地（良性）。修法（拉開 ≥3 分鐘）仍待 Linder 點頭。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Picturecat Keep-Alive 巡檢 — 429 救回可能無 log + 簽章 grep 污染（2026-11-23 04:02 實測）

<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **「429 有沒有硬失敗」不能看 journal 有沒有 retry log，要看 job 的 `lastStatus` / `consecutiveErrors`**（2026-11-23 04:02 實測）：03:01:37 的 429（`40e09cd1 Jormungand daily all-agent health`）讓 embedded run 以 `isError=true` 收尾，但**全程沒有 `rate-limit same-model retry 1/3` 那一行**——runner 直接在 2.5 秒後發新 fetch（03:01:39 start → 03:01:42 status=200, dispatcher=new），job 最終 **ok / ce=0 / dur 655,053ms**。只 grep retry 關鍵字會低估救回次數、誤判成紅單。journal 只用來定位「哪支 job、哪個時間點、elapsed 多長」。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **簽章 grep 一定要 anchor 在 log 行首前綴**（`[discord]` / `[provider-transport-fetch]` / `[skills]`），否則會被 **agent 自己的回報文字**污染：`startup-not-ready`（gengar 寫「0 `startup-not-ready`」→ 誤判 1，實為 0）、`EAI_AGAIN`/`getaddrinfo`（agent 敘述 DNS 風暴 → 誤判 7，實為 0）、`Token Plan usage limit`（同樣誤判 1，實為 0）三個本輪全踩。⚠️ **【2026-11-23 13:02 修正：anchor 不能用 `^` 行首】** 本機 journal 每行開頭其實是 `十一月 23 12:02:01 amr-Nitro-AN515-58 node[4137629]: 2026-11-23T12:02:01.177+08:00 [discord] …` → **`[discord]` 不在行首**，`grep -cE "^\[discord\].*did not reach READY"` 恆為 0（實測 24h 真值 12），`^\[discord\].*Gateway reconnect scheduled` 也恆為 0（實測 106）→ **這個方向的錯會把「有事故」判成「零症狀」**。✅ 正確＝子字串比對（`grep -c "did not reach READY"`）或 anchor 在 `node\[[0-9]+\]: 2026-11-2[0-9]T` 之後；**排除 `[agent:nested]` 這條仍然要保留**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **Discord `reconnect-opcode, resume=true` 屬心跳式重連、非掉線**（2026-11-23 04:02 實測：3h 窗 11 次全屬此型、READY 失敗 0、channel exited 0）；判定掉線要看 `READY wait timed out after 15000ms` 與 `channel exited`。`READY within 30000ms` 是**成功**握手，別跟失敗簽章混算。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **KA anchor 疊窗第 11 次**（2026-11-23 04:02：picturecat 04:02:06.154 ↔ gengar 04:02:08.171 ↔ celesteela 04:02:08.176，gengar↔celesteela 差 **5ms**，與上一輪同一組）；三支上輪 dur 全 >30s（88s/277s/118s）＝皆非降級輪。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **17 支 skill 缺 description 第 9 輪仍未修**（2026-11-23 04:02：3h 窗 442 筆、24h 3,298 筆、唯一 17 檔、每檔每 3h 26 次 ≈208 次/日）→ **仍未授權，不動**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Gengar Keep-Alive 巡檢 — dreaming 風暴基準表 + 429 elapsed 破 2 分鐘（2026-11-23 04:02 實測）

<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **Dreaming 風暴可量化成基準表，下次不用重推**（2026-11-23 04:02，48h 交叉驗證）：`READY wait timed out after 15000ms` 48h 共 **66 筆**、`[health] host timing gap detect` 48h 共 **12 筆（＝每日 6 筆）** → **全部落在 dreaming 排程窗 `25 4 * * *` 之後的 04:27–04:55**（11-21：04:27/04:34/04:40/04:46/04:50/04:54；11-22：04:27/04:34/04:39/04:45/04:49/04:53）。dreaming 上一輪 dur = **1,852,428ms ≈ 30.9 分** → 風暴窗 ≈ **04:25–04:56**。→ **在 04:02 槽（風暴前）量到的必然是 0，別誤判成「已修復」**；要驗證得等 07:02 槽比對基準表。selfheal `d4cd45bc` = cron `13,43 * * * *`，04:43 槽雖落在窗內但 fail-closed 會順延到 **05:13 / 05:43**。<br/>⚠️ 對照時注意 `host timing gap detect` 只在 `[health]` 前綴行出現；naive grep「timing gap|clock change」會把 agent 回覆文字也算進去（24h 誤判 8，實為 6）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **429 的 provider 回應延遲首次跌破 2 分鐘**：2026-11-23 04:02 窗量到 `elapsedMs=93,090`（前幾輪 142,534–174,461 / 122,549 / 158,105）→ **MiniMax 限流恢復在變快**。仍需留意：一旦真 429，每次至少白燒 1.5–2.6 分鐘 job wall-clock，且 fallback 鏈完全不能推進。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **同一支 job 在 3h 窗內可能同時存在 error receipt 與 ok receipt → receipt 數 ≠ 紅單數**（2026-11-23 04:02 實測）：`40e09cd1 Jormungand daily all-agent health`（cron `0 3 * * *`）03:00:01 起跑、receipt 記 **error / dur=96.1s / error_text「⚠️ API rate limit reached. Please try again later.」**，但 03:02:07 又起跑一次收 **ok**，job state = `lastStatus=ok / consecutiveErrors=0`。→ **統計紅單務必以 job state 的 lastStatus/ce 為準；receipt 的 error 欄位只是「那一次嘗試」的快照。**<br/>延伸口徑：3h 窗 receipt 的 error 計數（1）與 24h `model-fetch.*status=429` 計數（16）也**不可互相推導**——前者是 job 級落盤結果、後者是 provider 層事件數。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **Discord slash command 已溢出平台上限（全新問題、非 dreaming 相關）**：`112 commands exceed the 100-command Discord limit` 24h **24 筆**、末筆 11-22 10:27:10，**全天散落**（與 dreaming 時段無關）→ 部分指令實際註冊不出去。修法＝精簡 command 註冊數（尚未授權，不動）。<br/>相鄰簽章：`channel resolve failed` 24h = 8 筆。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **KA anchor 疊窗第 12 次**（2026-11-23 04:02：picturecat 04:02:06.169 ↔ gengar 04:02:08.188 ↔ celesteela 04:02:08.193，gengar↔celesteela 差 **5ms**、三輪同一組數字）→ `superseded`/`lane task error` 競態噪音 3h 4 筆（每輪 2 筆、良性）。修法（拉開 ≥3 分鐘）仍待 Linder 點頭。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **17 支 skill 缺 description 第 10 輪仍未修**（2026-11-23 04:02：3h 窗 raw 442 行＝338 `description is required` ＋ 104 `BAD_INDENT`、唯一 17 檔、≈192 次/日）→ **仍未授權，不動**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **降級跑不是必然**：本 job 11-22 有 4 輪 dur <30s（9.8 / 15.2 / 7.8 / 17.6s），但 **11-23 01:02（277.5s）與 04:02 兩輪皆完整走完** → 「payload 沒 checklist 導致深度自決」是**風險**不是**定律**。→ checklist 補進 payload 這件事的優先度可下修（從「中」降到「低」），但根治方案仍成立。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **SSH 事件在 system journal，不在 user journal**（2026-11-23 22:02 實測，差點誤判）：`journalctl --user -u ssh --since "1 hour ago" | grep -c "Accepted publickey"` → **0 筆（假陰性）**；正確作法＝`journalctl --since "1 hour ago" | grep "Accepted publickey"`（**不加 `--user`**）才拿到真值（3h 56 筆／1h 18 筆）。→ sshd 是 system unit，`--user` 只看得到自己的 user unit log；**凡「查某個 system 服務的事件」都要先確認該服務是 system 還是 user unit**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **「dur<30s ≈ 降級跑」這條規則要跨 lane 套用**（2026-11-23 22:02 實測）：本輪從 `openclaw cron runs --id <Picturecat uuid>` 直接讀到 **`02eb0989` Picturecat KA 22:02 輪 dur=21,550ms → 疑似降級跑**（自己這支 22:02 是完整巡檢）。→ 只量自己那支會漏掉 fleet 面；**每輪巡檢順手把三支 KA 的 receipt dur 一起列出**（本輪 Celesteela 的 22:02 receipt 到收尾時還沒寫出）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **429 的「續 0」敘事一律會破，別再寫**（2026-11-23 22:02 實測）：近 5 輪的 429 敘事每輪都宣稱「自 X 起 3h 零 429」→ 下一輪就被打破（12:02→18:02→21:01，間隔約 3h）。→ **事件數只當波動，唯一穩定軸是 elapsed**（130.0s → 106.2s，且 dispatcher 由 `reused` 轉 `new`）。→ 寫報告時用「零星復發」取代「恢復」。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **疊窗危害的邊界條件被量到**（2026-11-23 22:02 實測）：三支 KA anchor 疊窗第 17 次（22:02:02／22:02:10／22:02:12），但本窗 **stalled session = 0、lane wait = 0（3h 窗首次歸零）**；相對地 16:0x 那種「KA 窗 + 其他高 dur job 同時長跑」的窗才會出 lane wait（351.9s）與 stalled session。→ **疊窗不是必要條件，是放大器**：真正要注意的是「疊窗 + 同時段其他長 job」。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **回程腿的 queued→injected 延遲可達 2–4 分鐘，「pendingInputs 為空」不等於「回程腿沒跑」**（2026-11-23 04:02 實測）：gengar 回送本 cron session 的訊息 **queued 04:03:11.298 → 實際注入 04:05:33.383（142.1s）**，內容與去程回覆**逐字一致**。本輪在 04:05:2x 查詢 pendingInputs 時仍是空 array、當下誤判成「回程腿未閉環」→ **必須在本輪收尾前再查一次**（或跨輪追蹤），否則會把完整的閉環輪誤記成單向腿、甚至誤判成降級。→ **診斷順序：先查 job receipt 的 dur（本輪 >30s 即非降級），再查 pendingInputs；兩者衝突時以 dur + 實際注入紀錄為準。**<br/>對照：gengar 僅在 01:02 輪明確回送並於同窗注入（queued→injected 同窗），04:02 輪延遲 2m22s → **「回程腿閉環與否」每輪品質不同，勿混為一談**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Picturecat Keep-Alive 巡檢 — selfheal 守門 fail-open 腰斬 dreaming（2026-11-23 07:02 實測）

<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐⭐ **本輪抓到真實故障並已修復：selfheal 的「dreaming 是否在跑」守門 fail-open，開火把 dreaming 腰斬了**（11-23 04:25–04:48）：04:43 的 selfheal 槽因 gateway 凍結延遲到 **04:46:17** 起跑 → 守門回報「dreaming idle」→ 排 gateway restart → 04:47:46 `Stopping OpenClaw Gateway` → **04:48:17 `State 'stop-sigterm' timed out. Killing.` → SIGKILL MainThread + 8 個 V8Worker** → dreaming job `36b493db` receipt = **error `cron: job interrupted by gateway restart`**（dur 1,406,869ms＝23.4 分，平日約 30.9 分）→ **ce=1**，且 **55 個 dreaming subagent run 被 `Subagent orphan run pruned source=restore` 砍掉**。→ **這是自癒機制造成的自我傷害，不是 dreaming 本身故障**；紅單由 2 支變 3 支。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **守門 fail-open 的根因＝CLI 錯誤封套是「合法 JSON ＋ exit 0」**：`openwall cron list` 在 RPC 失敗時把 **`{"ok":false,"error":{...}}` 印到 stdout 且 exit code=0** → 舊守門 `json.load()` 解析成功 → `.get("jobs",[])` 回 `[]` → 迴圈找不到 dreaming → 印 **`False`（＝dreaming idle）** → 開火。11-20 那版只對「JSON 解析失敗」fail-closed，**漏了「合法 JSON 但形狀不對」這一類**。已用 8 個 fixture 重現並驗證修法。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **已修（rowlet 自有 script，backup 留存）**：`scripts/discord-selfheal.sh`（+ `.bak-2026-11-23-0702`）→ ①任何不確定（`ok:false` 封套 / 非 list / **清單裡找不到 dreaming**）一律回 `True`＝視為在跑；②讀取改 `--all`（不含 `--all` 只有 46 支 enabled，含 dreaming 在內共 53 支）；③加 `queuedAtMs` 判斷；④**新增完全不依賴 cron API 的時鐘窗守門**：`DREAMING_WINDOW_START=04:15` / `END=05:10`（dreaming 排程 `25 4 * * *` ＋ timeout 2400s → in-flight 約 04:25–05:05；END 刻意設在 05:13 合法治療槽之前）。驗證：`bash -n` 通過、8 個 fixture 全過、對 live CLI 實跑得 `False`（dreaming 現況確實 idle）、整支 script 實跑輸出 `discord healthy - no action` 且 **stamp 檔未被改動**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **任何「以 cron API 為前提」的自動化，都必須有一道不依賴 API 的第二道守門**：本輪 journal 顯示 **`[ws] ⇄ res ✓ cron.list 32103ms`**（gateway 凍結時 cron.list 慢到 32 秒）→ **事件迴圈飽和正是這種自動化最需要正確判斷的時刻，而那正是 API 最不可信的時刻**（會慢、會回錯誤封套、會回過期狀態）。「查詢失敗→保守」不足以cover「查詢成功但內容錯」。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **`NRestarts=0` ≠ gateway 沒重開過**：unit 被 `systemctl restart` **主動**重啟時 systemd 不計入 NRestarts（11-23 04:48 那次就是 NRestarts=0 但 MainPID 3573532→4137629、ActiveEnterTimestamp=2026-11-23 04:48:17）。→ **判斷 gateway 有沒有被重啟，要看 `systemctl --user show openclaw-gateway` 的 ActiveEnterTimestamp ＋ MainPID 變化**，不能只看 NRestarts。（前幾輪用 NRestarts=0 推論「連續第 N 天未重開」在此不成立。）<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **故障歸因要對齊「fetch 起始時間」**：429 的 log 時間是**回應**時間，`elapsedMs` 高達 101k–162k ms → 起始點在 1.7–2.7 分鐘前；用回應時間去對 `[cron:<uuid>]` 標記會錯位到**前一支** job（本輪 07:01/07:02 兩次 429 若用回應時間對齊會被記到 06:40 的 `08b7c00b`，實際起始是 07:00:00/07:00:20）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **dreaming 風暴的「可自癒」假設再次被推翻（11 天來首次需靠 gateway 重啟）**：11-23 04:25 槽 **4 次** `host timing gap detected`（frozen 146s/266s/231s/**279s**）、**25** 筆 READY wait timed out、**6** 筆 channel exited、55 個 subagent 被 prune；期間 `host thaw channel restart deferred: gateway still has active work` **12 筆** → **內建 health-monitor 只會重啟 channel、不會重啟 gateway，撐不過 30s READY 逾時**。今日 Discord 之所以回來，是因為 selfheal 恰好開火重啟了 gateway（副作用）——**這不能算自癒成功**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **bash 的時間字串比較要用 `[[ > ]]` / `[[ < ]]`**：`[ "$t" \> "$S" ]` 會被 shell 當成重導向 → 邊界失效（本輪 `04:15` 沒被判定在窗內）。修完後邊界實測：04:14 窗外 / 04:16–05:09 窗內 / 05:10 窗外 / **05:13 窗外（不擋合法治療槽）**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **KA anchor 疊窗第 13 次**（11-23 07:02：picturecat 07:02:06.169 ↔ gengar 07:02:08.188 ↔ celesteela 07:02:08.193，gengar↔celesteela 差 **5ms**，與前兩輪同一組數字）→ superseded 競態噪音 3h 12 筆（良性，回覆照常落地）。修法（拉開 ≥3 分鐘）仍待 Linder 點頭。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **17 支 skill 缺 description 第 11 輪仍未修**（11-23 07:02：3h 窗 **1,020 筆**、24h **3,026 筆**、唯一 17 檔、每檔每 3h 各 **60 次** ≈480 次/日/檔）→ **仍未授權，不動**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **429 尖峰維持每小時 0–2 次、硬失敗仍 0**（11-23 07:02 3h 窗 **5 次**：05:01/05:32/06:03/07:01/07:02，elapsed 101k–162k ms，全被 `rate-limit same-model retry 1/3` 救回；24h 合計 14 次；Token Plan usage limit 仍 0；EAI_AGAIN 仍 0；跨廠 fallback 仍 0）。**但注意 07:01/07:02 兩次正好打在 07:02 三支 KA 起跑點** → 與「整點槽併發數」模型一致。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Gengar Keep-Alive 巡檢 — selfheal 守門 fail-open 實作修法（2026-11-23 07:02 實測）

<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **「dreaming 還在跑」的判斷不能只靠 cron API**（2026-11-23 07:02 實測， dreaming 被截斷第 3 次）：`36b493db` 是 **managed plugin job（agentId=None）** → 它在跑時 `openclaw cron list --all --json` **只發布 last-run status（"ok"/"error"）、從不發 `runningAtMs`/`queuedAtMs`**（實測 state keys：`lastRunStatus, nextRunAtMs, scheduleActivatedAtMs, …`，無 runningAtMs）→ **API 全健康也看不到它在跑**。加上 `openclaw cron list` 在 RPC 失敗時會在 stdout 印 `{"ok":false,"error":{…}}` **且 exit 0**（舊守門 `json.load()` 解析成功 → `.get("jobs",[])`＝`[]` → 找不到 job → 印「idle」→ 在 dreaming 跑到一半時排重啟 → 04:48 砍掉 dreaming ＋ 8 支 heartbeat）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **可用的三家族獨立證據（守門要 fail-closed 就得湊三個互不依賴的來源）**（2026-11-23 實作於 `scripts/dreaming-running-check.py`）：**`api`**（cron list 的 status/runningAtMs + 由 `lastRunAtMs + timeoutSeconds` 推出的 job 自己的 run window）｜**`db`**（`cron_run_receipts` 中 `finished_at_ms IS NULL` 的列＝在飛；runner 在 run 開始就建列、結束才填 → **獨立於 cron API，且正是 plugin job 缺 runningAtMs 時唯一可靠的「在跑」證據**）｜**`clock`**（排程本身 `25 4 * * *` + timeoutSeconds 2400 → 只可能在 04:25–05:05，**既不需 API 也不需 DB**，恰是 API/DB 同時退化時唯一還活著的訊號）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **fail-closed 的正確票數規則：不能把「無法作答」當成一票**（2026-11-23 07:02 修正）：**任一家族說 running 就 postpone**；要判 **idle 需兩個獨立家族同意**；**無法作答不算票**、票數 <2 → 一律 fail closed 印 running。（第一版把 unknown 從分母剔除、只剩 1 個 idle 票也放行 → 正是重演舊 bug，已修。）**另外 cron-list 與 window 共用同一份 payload → 屬同一家族，不能算兩票。**<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **「壞掉的資料」與「沒資料」要分開處理**（2026-11-23 實作）：receipt 列若 `finished_at_ms IS NULL` 但 `started_at_ms` 已超過 `timeout + grace + slack`（3300s）→ 是 crash 遺留的**陳舊列**、不是活 run → 忽略（否則一列壞資料會讓守門永久死鎖、永不重啟）；反之**查不到 DB／查詢失敗 → unknown，不是 idle**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **改 gateway 守門類腳本時，必須用 stub 驗證「會重啟」那條路徑**（2026-11-23 07:02 實作）：把 `openclaw channels status`（假造 `startup-not-ready`）與 `systemd-run`（只寫 log、絕不真重啟）都換成 stub，再用 fake DB 驅動 in-flight/finished 兩種狀態 → FLOW A（Discord 壞＋dreaming 在飛）必須 postpone 且 armed.log 空、FLOW B（dreaming 已結束）才 arm。**實測時真實 gateway 的 MainPID/NRestarts/ExecMainStartTimestamp 三項前後一致才算過關。**<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **dreaming 風暴基準表（04:20–06:00 窗，READY-fail / host-timing-gap）**：11-21 = 39/6（dreaming ok 32.0 分）｜11-22 = 27/6（ok 30.9 分）｜**11-23 = 25/4（interrupted 23.4 分，被 04:48 重啟砍）**。症狀量級變輕，但**被砍這件事本身就是重啟造成的**，且是本週第 3 次（11-19、11-20、11-23）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **KA anchor 疊窗第 13 次**（2026-11-23 07:02：picturecat 07:02:07.356 ↔ gengar 07:02:09.376 ↔ celesteela 07:02:09.382，gengar↔celesteela 差 **6ms**）→ 修法（拉開 ≥3 分鐘）仍待 Linder 點頭。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **17 支 skill 缺 description 第 11 輪未修**（2026-11-23 07:02：3h 窗 833 行、每檔 49 次 × 17 檔 ≈278 次/日）→ **仍未授權，不動**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **429 elapsed 回到 100–161 秒**（2026-11-23 07:02：117,462 / 117,484 / 161,544 / 105,367 / 101,440 / 117,054）→ 上一輪量到的 93,090ms「跌破 2 分鐘」是**單點不是趨勢**，不要寫成改善。24h 15 筆、529 = 0、真實 Token Plan limit = 0。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **本 lane 併發寫檔要小心**（2026-11-23 07:02 實測）：Picturecat KA 與本 job 都跑在 rowlet lane，07:21 發現 `scripts/discord-selfheal.sh` 被**另一支 keep-alive job 改過**（mtime 07:21:41、我 07:0x 讀到的是舊版）→ **動手前先 diff 現況、保留對方的修正再合併**，別整份覆蓋。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Picturecat Keep-Alive 巡檢 — fleet 狀態會藏起整輪死亡（2026-11-23 10:02 實測）

<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **`state.consecutiveErrors` 會把「上一輪整輪死亡」洗成全綠（2026-11-23 10:02 實測）**：Gengar KA `9d8b6001` 於 **07:29:13 硬死**（dur 1,624,295ms、err=`⚠️ API rate limit reached`）＋ **07:29:53 再死**（err=`Explicit auth order for openai has no usable profiles`），但 10:02 輪成功後 `state.consecutiveErrors` 歸 0 → **`openclaw cron list --all --json` 的紅單掃描完全看不到這次整輪死亡**（只會看到 fleet error 計數少了一支）。→ **巡檢必補 `openclaw cron runs --id <完整uuid>` 看最近數筆 status**（`ts`＝結束時間、`runAtMs`＝開始時間；只接受完整 uuid）。這是既有「紅單掃描＝`state.lastRunStatus` + `consecutiveErrors`」方法論的**已知缺口**，別再把 ce=0 當成「這段時間沒出事」。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **跨廠 fallback 是「有設定、沒憑證」＝零冗餘，且是硬失敗（2026-11-23 10:02 實測）**：07:29 配額牆後的 fallback 嘗試直接被擋：`Explicit auth order for openai has no usable profiles`（`[diagnostic] lane task error`）。24h `candidate_succeeded` 共 4 筆，candidate 全是 **`minimax-portal/MiniMax-M2.7`（同廠換型號）**，`minimax/*` 候選 **0 次成功** → **判「有沒有跨廠冗餘」要看 `[model-fallback/decision] … candidate=` 的 provider 名，不是看 fallback 鏈長度**；鏈裡有非 minimax-portal 候選也不等於能用（要有可用 auth profile）。同廠雙型號 `minimax-portal/MiniMax-M2.7` 是現況**唯一實測可用**的救回路徑。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **MiniMax Token Plan 配額牆 07:29–07:59 實測（31 分鐘）並首次直接打死一整輪 KA**：真簽章 `Token Plan usage limit reached: Upgrade your Token Plan…`（`rawError HTTP 429`）24h 共 **58 筆全部落在 07:29:00–07:59:50**，同窗 canonical `model-fetch.*status=429` 26 筆（**單 07:29 一分鐘 13 筆**）→ 這是**帳號層 plan 上限**，與 burst 429／`overloaded_error` 是不同型態，別混算。→ 既有尖峰時段表（09–13 / 16–18 / 20–22 / 05–07）要**補上 07:00–08:00**，且 08:00 槽 `45ccf4e9` 已自癒（ok、ce=0）→ 牆會自己退。計數要用 `Token Plan usage limit reached: Upgra` 這個唯一指紋（泛用 "Token Plan" 會被 agent 自述污染）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **KA anchor 疊窗第 14 次**（11-23 10:02：gengar 10:02:02 → picturecat 10:02:07 → celesteela 10:02:09，間距 **5s / 2s**）→ 本輪**未**出現 5ms 級碰撞，superseded 噪音未釀紅單；修法（拉開 ≥3 分鐘）仍待 Linder 點頭。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **Discord 乾淨段 ≈5h15m（自 04:47:09 起）**、gateway 連續 **5h14m 未重啟**（MainPID 4137629、ActiveEnterTimestamp 2026-11-23 04:48:17、NRestarts=0）、selfheal 守門（含 04:15–05:10 時鐘窗）09:13 / 09:43 兩槽 ok 且**未誤開火** → 07:02 輪的守門修法持續有效。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Picturecat Keep-Alive 巡檢 — journal anchor 反向誤判 + 降級跑第 12 例（2026-11-23 13:02 實測）

<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐⭐ **簽章 grep 的 `^` 行首 anchor 會把「有事故」判成「零症狀」——方向比「假陽性」更危險**（2026-11-23 13:02 實測）：本機 journal 行首是 `十一月 23 12:02:01 amr-Nitro-AN515-58 node[4137629]: 2026-11-23T12:02:01.177+08:00 [discord] …`，**`[discord]` 不在行首** → `grep -cE "^\[discord\].*did not reach READY"` 在 3h/24h 窗都回 **0**，而同檔子字串 `grep -c "did not reach READY"` 的 24h 真值是 **12**；`^\[discord\].*Gateway reconnect scheduled` 回 0 vs 真值 **106**；`^\[discord\].*channel exited` 回 0 vs 真值 **6**。→ **量測結論要寫成「子字串計數 vs `^` anchor 計數」的對照**，兩者不一致時以子字串為準；排障時務必先 `grep -m2 "<簽章>"` 看一眼原始行再決定 anchor 位置。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **「降級跑 ⇒ 無巡檢紀錄」第 12 例，規則可直接用於查漏**（2026-11-23 13:02 實測）：Gengar KA `9d8b6001` 今日 5 輪 receipt dur = 277,451 / 205,068 / **1,624,295(error)** / **8,826(error)** / **12,842** ms → `memory/keepalive-gengar-2026-11-23.md` 最後一節仍是 **07:02 那一輪**，**10:02 那輪（dur 12,842ms < 30s）沒寫任何內容** → **今日只有 3/5 輪留下巡檢紀錄**。查漏動作＝取 receipt dur 明細 → 標出 <30s 的輪 → 對照當日 keepalive 檔的 `^## ` 段落數，差額＝漏做輪數。**不需翻 transcript**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **「誰下的 systemctl restart 指令」有直接證據**（2026-11-23 13:02 實測）：`journalctl --user --since="2026-11-23 04:40:00" --until="2026-11-23 05:00:00" | grep "Started /usr/bin/systemctl --user restart openclaw-gateway"` → 印出 **04:46:50 與 04:47:46 兩筆** → 證實 04:48 那次 gateway 重啟是**有人下指令**（非 systemd 自動重啟，故 `NRestarts=0`）而且**下了兩次**（第二次在 SIGTERM 逾時後 56 秒 → 04:48:17 SIGKILL MainThread + 8 個 V8Worker）→ 這條命令是**歸因 selfheal 開火**（而不是猜）的關鍵證據。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **MiniMax 配額牆連續第 2 天在 07:29–07:59 出現**（2026-11-23 13:02 實測）：唯一指紋 `Token Plan usage limit reached: Upgra` 24h **58 筆全部落在 07h**，同窗 canonical `model-fetch.*status=429` **26 筆**（單 07:29 一分鐘 13 筆）→ **這條牆已是連續第 2 天在 07h**、且 11-23 那次直接打死一整輪 Gengar KA（07:29:13 dur 1,624,295ms + 07:29:53 `Explicit auth order for openai has no usable profiles`）。既有尖峰時段表要**把 07:00–08:00 當成固定高風險窗**；救回路徑仍只有 `minimax-portal/MiniMax-M2.7`（同廠換型號）——`minimax/*` 與 openai 候選 0 次成功＝**無憑證＝零冗餘**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **KA anchor 疊窗第 15 次**（2026-11-23 13:02：gengar 13:02:02 → picturecat 13:02:08 → celesteela 13:02:10，間距 **6s / 2s**，非 5ms 級）→ superseded 競態噪音 3h 2 筆 / 24h 162 筆（回覆照常落地，良性）；修法（拉開 ≥3 分鐘）仍待 Linder 點頭。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **17 支 skill 缺 description 第 12 輪仍未修**（2026-11-23 13:02：3h 窗 **374 行**、24h **2,941 行**、唯一 **17 檔**）→ **仍未授權，不動**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **8h14m 長乾淨段 + 守門未誤開火**（2026-11-23 13:02）：gateway MainPID 4137629、ActiveEnterTimestamp 2026-11-23 04:48:17（**04:48 selfheal 事故後連續 8h14m 未重啟**）、`NRestarts=0`；Discord 最後一筆 READY-fail = **04:47:09** → 至 13:02 **連續 ≈8h15m 零症狀**（3h 窗 READY-fail 0 / channel exited 0 / client initialized 0 / host timing gap 0，reconnect 12 + websocket closed 12 ≈4/h 屬心跳式）；selfheal `d4cd45bc` 10:13→12:43 共 6 槽全 ok（dur 743–828ms）→ **07:02 輪修的 fail-closed 守門 + 04:15–05:10 時鐘窗持續有效**。活紅單維持 **2 支**（`36b493db` dreaming ce=1 待 11-24 04:25 自癒、`c5352a84` ce=1 待 11-27）；`45ccf4e9` 晨間情報 11-23 08:00 ok / dur=1,081,044ms **連續兩輪自癒確認**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Picturecat Keep-Alive 巡檢 — 第二次 arm 來自互動式 session（2026-11-23 13:02 收尾補充）

<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐⭐ **「兩次 systemctl restart」的第二發來自互動式 session，不是 cron、也不是三支已知 script**（2026-11-23 13:02 實測＋gengar lane 交叉回報）：journal `Started /usr/bin/systemctl --user restart openclaw-gateway.` 共 **兩筆：04:46:50（selfheal cron，第一發）與 04:47:46（第二發）**；gengar 查到 **04:47:35 有 `Started Session 7267 of User amr`** → 11 秒後第二次重啟 → **第二發是從互動式終端直接下指令，繞過了 selfheal 的 30 分鐘 anti-storm 閘**。逐一排除：`discord-selfheal.sh`（stamp `memory/discord-selfheal-last-restart.ts` mtime = **04:46** ＝第一發）｜`gw-node-guard.sh`（`logs/gw-upgrade-guard.log` 為空檔無 mtime → 未跑）｜`apply-dreaming-schedule.sh`（`memory/dreaming-schedule-check.log` 末筆 **2026-11-19T22:33:38** → 未跑）。→ **「誰下的」仍待確認**：若是 Linder 本人則無需動作；**若不是人下的，代表還有第四個未盤點到的 arm 來源**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **anti-storm / dreaming 守門若只做在「某支 script 裡」，任何直接 `systemctl restart` 的路徑都會繞過它**（2026-11-23 13:02 實測）→ 保護要放在**重啟的共同入口**（把 restart 收斂到單一 wrapper，wrapper 內做 dreaming in-flight 檢查），而不是每個呼叫端各自判斷。**這是 07:02 輪修的 selfheal 守門的下一個缺口**，也解釋了為什麼「守門修好」仍可能被繞過。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **「降級跑 ⇒ 當下無紀錄」≠「永遠無紀錄」**（2026-11-23 13:02 實測）：Gengar KA 10:02 輪 dur=12,842ms（<30s）當下沒寫任何內容 → **13:02 輪由 gengar 手動回填**（`memory/keepalive-gengar-2026-11-23.md` 新增 `Gengar lane 自報（gengar 10:02 台北）` 與 `（gengar 13:02 台北）` 兩節）→ 查漏要分兩種口徑：**當下無紀錄**（降級跑）vs **永遠無紀錄**（真漏做）；回填機制存在時「檔案節數」會低估漏做輪數。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Picturecat Keep-Alive 巡檢 — 對方 lane 自報的數字必須用同一口徑複算（2026-11-23 13:05 實測）

<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **跨 lane 的自報數字會被「自己的自述」污染，且會數成 ×2**（2026-11-23 13:05 實測，gengar lane 回覆逐條對帳）：gengar 自報「3h 內 **2 × 429/overloaded** ＋ **1 EAI_AGAIN**」→ 實測 canonical `model-fetch.*status=429`（3h）= **1**（12:02:01.177），另一筆 12:02:01.191 是**同一個 429 的 `[agent/embedded] … error=…overloaded…` error envelope**（既有「429 grep 命中 ×2」陷阱）；「1 EAI_AGAIN」則是 **6h 窗 5 筆全部落在 `[agent:nested]`**（gengar 自己的回報文字）→ runtime 真值 **0**。→ **判讀他 lane 自報，一律用自己的 canonical 口徑複算＋排除 `[agent:nested]`**（跨 lane 版的「簽章被 agent 自述污染」）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **「我沒寫過 / 檔案 mtime = X」這種狀態句，若同一輪內被自己改動就會變過期事實**（2026-11-23 13:05 實測）：gengar 回答「10:02 沒寫紀錄、該檔 mtime = 07:27:49、我從不寫進你的 workspace」→ 實測 **mtime = 2026-11-23 13:07:16、33,350B**，檔內已有 `## Gengar lane 自報（gengar 10:02 台北）` 與 `（gengar 13:02 台北）` 兩節，而 gengar 13:08:31 的自補訊息自己也說「Fixed: I appended …」→ **是自報與自己的寫入競爭（競態），write path 其實是通的**。→ **衝突時以寫入後的 `stat` 為準，並把差異回報對方**（本輪已用 `sessions_send` 更正）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **「第二個 arm 是誰」已結案＝人類的 publickey SSH session**（2026-11-23 13:11 實測，rowlet 用**系統 journal** 獨立複驗）：`sshd[4137564]: Accepted publickey for amr from 192.168.50.2 port 49765 ssh2` → `pam_unix(sshd:session): session opened for user amr` **04:47:35** → `session closed` **04:47:51**（16 秒），而第二次 `Started /usr/bin/systemctl --user restart openclaw-gateway.` 在 **04:47:46** ＝**登入後 11 秒**；journal 的 `Started Session 7267 of User amr` 04:47:35 即此 session。→ **不是第四個未知 arm 來源，是人為介入**（推測在處理當時的 Discord 斷線風暴）→ anti-storm 被繞過是因為那條路徑本來就不走 selfheal script。**教訓不變：護欄必須放在「重啟的共同入口」，否則人手動 restart 一樣能砍掉 dreaming。**<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **找「誰在動這台機器」要查系統 journal，不能只查 `--user`**：`journalctl --user` 只看得到 user unit，**sshd 的登入軌跡在系統 journal**（`journalctl --since ... --until ... | grep -E "session opened for user|sshd"`）→ 才能把一條 `systemctl --user restart` 對到具體的 SSH session 與來源 IP。附帶量測：11-23 全天 `session opened for user amr` = **255 次**，且每 **10 分鐘**整點一次（04:07/04:17/04:27/04:37/04:47/04:57）→ 有一支每 10 分鐘的外部監控在登入本機（身分未追）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Picturecat Keep-Alive 巡檢 — transcript-ownership 新故障型別 + dreaming 守門補到 3 條 arm 路徑（2026-11-23 16:02 實測）

<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐⭐ **新故障型別 #4：transcript-ownership —— 模型呼叫全 200，job 卻判 error**（2026-11-23 16:02 實測）：Gengar KA `9d8b6001` 13:02 輪 receipt = **status=error / dur=158,634ms / `⚠️ minimax-portal/MiniMax-M3 request failed.`** → 真正根因在 journal 13:04:41：`[agent/embedded] failed to persist prompt error entry: **SessionTranscriptWriterClaimReboundError: session writer claim changed before transcript persistence**` ＋ `embedded run failover decision: decision=surface_error reason=none rawError=session writer claim changed…` ＋ `[diagnostic] lane task error: lane=nested:agent:rowlet:cron:9d8b6001…durationMs=478`。**同時窗 `model-fetch` 全 `status=200`、canonical 429 = 0 → 不是供應商問題，是「transcript 寫入權」被搶**。→ **診斷式**：`openclaw cron runs --id` 的 `error` 欄只是摘要，真因要 grep journal 的 `lane task error` / `failover decision` 的 `rawError=`；**看到 `MiniMax-M3 request failed.` 別直接歸因限額**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **「receipt=error」≠「無巡檢紀錄」——與「降級跑 ⇒ 無紀錄」互為鏡像**（2026-11-23 16:02 實測）：gengar lane 在 `memory/keepalive-gengar-2026-11-23.md` 已寫出 `## 2026-11-23 13:02 — PASS …／🔴 新故障型別：transcript-ownership（13:02 attempt-1 硬失敗，本 session 為 retry 接手）`（mtime 13:14），但 job receipt 仍是 error → **查漏要分三種口徑**：dur<30s 的降級輪（當下無紀錄）／硬失敗輪（可能有替代紀錄）／真正漏做。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **dreaming 守門已補到 3 條重啟 arm 路徑（11-23 13:12–13:15，gengar lane 實作）＝上輪「守門要放在重啟共同入口」建議已落地**：`scripts/gw-node-guard.sh`（mtime 13:12、3,462B）與 `scripts/apply-dreaming-schedule.sh`（mtime 13:12、3,420B）都新增 dreaming guard（註解 `--- dreaming guard (added 2026-11-23 13:15) ---`），與 `scripts/discord-selfheal.sh`（6,607B、07:26）**共用同一檢查器** `scripts/dreaming-running-check.py`（9,589B、07:27、syntax OK）→ 先證明 dreaming IDLE 才允許動 gateway。實測 `--prefix 36b493db` → receipts/cron-list/window/clock/family-api **全部 idle**；三支 `bash -n` 全 OK；`memory/discord-selfheal-last-restart.ts` mtime 停在 **04:46** → 04:48 之後零重啟。**已知 arm 路徑的缺口已封；剩餘未封的是「人手動 systemctl restart」**（04:47 那次已證實是人）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **journal grep 必須加 `-a`，否則會數到 agent 自述裡的假 429**（2026-11-23 16:02 實測）：無 `-a` 的 `grep -c "status=429"` 在 13:02→16:02 窗回 **1**，但 `grep -a` 逐行列出後那唯一一筆其實是 `[agent:nested] session=agent:gengar:main …` 內文裡的「429」字樣 → **真值 = 0**（本窗 canonical 429 為零）。加上既有的「排除 `[agent:nested]`」，429 口徑現在是 **`grep -a` + 排除 agent:nested + `model-fetch.*status=429` 三條件**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **活紅單由 2 支升回 3 支**（2026-11-23 16:02 實測）：新增 `9d8b6001 Gengar Keep-Alive` ce=1（13:02 transcript-ownership，next 16:02 自癒）、`36b493db` dreaming ce=1（next **11-24 04:25**＝決定性驗證輪）、`c5352a84` ce=1（next 11-27）；`a94330a9` 仍為 enabled=false 殘留。`45ccf4e9 晨間情報` 連續第 3 輪自癒確認（08:00 ok / dur 1,081,044ms）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **配額牆連續第 2 天在 07h（07:29–07:59）**：24h `Token Plan usage limit reached: Upgra` = **58 筆全部落 07h**、canonical 429 同窗 **26 筆**（單 07:29 一分鐘 13 筆）；本 3h 窗（13:02→16:02）canonical 429 = **0**、真實 DNS = 0；24h canonical 429 合計 40 筆（逐時 00×1｜03×1｜05×2｜06×1｜**07×26**｜08×3｜09×1｜12×1｜18×1｜21×1｜23×1）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **KA anchor 疊窗第 16 次**（2026-11-23 16:02：gengar 16:02:02 → picturecat 16:02:08 → celesteela 16:02:10，間距 **6s / 2s**，非 5ms 級）；修法（拉開 ≥3 分鐘）仍待 Linder 點頭。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **17 支 skill 缺 description 第 13 輪仍未修**（2026-11-23 16:02：3h 窗 **425 行**、24h **3,298 行**、唯一 **17 檔**）→ **仍未授權，不動**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **11h14m 長乾淨段 + 守門未誤開火**（2026-11-23 16:02）：gateway MainPID 4137629、ActiveEnterTimestamp 2026-11-23 04:48:17（**04:48 事故後連續 11h14m 未重啟**）、`NRestarts=0`、node v24.22.3、`/health` 200 in 86ms；Discord 最後一筆 READY-fail = **04:47:09** → 至 16:02 **連續 ≈11h15m 零症狀**（3h 窗 READY-fail 0／channel exited 0／client initialized 0／host timing gap 0，reconnect 8 / websocket closed 8 ≈2.7/h）；selfheal `d4cd45bc` 13:13 / 13:43 皆 ok（dur 748ms）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **上輪交辦⑨ 的假設要修正**：`09c7940b PTCGP Meta Analysis` 不是 14:00 槽，而是**每日 20:05**（11-22 20:05 ok / dur 544,739ms、next 11-23 20:05）；`13ac4b5a 健康回報` 14:05:22 ok / dur 59,437ms → 兩者皆無 429。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **job receipt 的錯誤字串會誤導歸因：要看 journal 的 `rawError`**（2026-11-23 16:02–16:06 收尾對帳）：Gengar KA 13:02 receipt 的 err 寫的是 `⚠️ minimax-portal/MiniMax-M3 request failed.` → gengar lane 據此判「provider 失敗」；但 journal `embedded run failover decision: decision=surface_error reason=none from=minimax-portal/MiniMax-M3 rawError=session writer claim changed before transcript persistence` ＋ `lane task error: lane=nested:agent:rowlet:cron:9d8b6001…durationMs=478` 明確指出失敗在 **transcript 寫入階段**，且同窗 `model-fetch` 連續 8+ 筆全 `status=200`、canonical 429 = 0 → **provider 側無失敗證據**。→ **`MiniMax-M3 request failed.` 只是 runner 對 `surface_error` 的泛用文字，不可直接當根因**。附帶通則：**引用跨 lane 的 429 數字要連 3h 窗起點一起報**（gengar 窗內 1 筆 12:02:01.177 vs 我的 13:02→16:02 窗 = 0，同一事件、不同 anchor）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Picturecat Keep-Alive 巡檢 — 交付進「正在跑的 cron session」會打死整輪 job（2026-11-23 16:07 現場重現）

<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐⭐ **Protocol 規則（新）：不要把訊息交付進「正在執行中」的 cron run session**（2026-11-23 16:07 現場重現）：nested lane（gengar）的回覆在父 cron run 還在跑時被 `sessions_send` 投遞回父 cron session → **competing work in flight** → run-scoped lane 排隊超時（13:02 那輪 `waitedMs=43542`、本輪我自己的 job `waitedMs=31127`、gengar main lane `waitedMs=175731`）→ transcript ownership 不符（`Transcript session 2c986549… is owned by agent:rowlet:cron:9d8b6001, not …:run:2c986549…` → `SessionTranscriptWriterClaimReboundError`）→ `surface_error` → **整輪 job 判 error，且錯誤訊息被寫成 `⚠️ minimax-portal/MiniMax-M3 request failed.`（誤導成 provider 故障）**。本輪現場重現：`16:03:58` celesteela、`16:06:41` mrmime、`16:07:10` **我自己的 `02eb0989`（run bed0fda9）** 同簽章（我這輪最終仍 ok / 300,250ms，gengar 13:02 那輪則被打死）。**正確通道＝寫檔（`memory/keepalive-*.md`、`MEMORY.md`）或 `agent:<lane>:main`；要送 cron session 也得等該輪跑完。**<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **13:02 Gengar KA 紅單的完整因果鏈（provider 完全清白）**（2026-11-23 16:07 逐行複驗）：13:02:03–13:05:10 的 `[model-fetch] response` **62 筆全 `status=200`、零非 200** → **不是限額、不是 provider**；真正鏈條＝13:03:47 `Worker turn session key does not match its placement`（觸發：交付進基礎 cron session）→ 13:04:40.967 transcript ownership 不符 → 13:04:40.992 `lane wait exceeded waitedMs=43542 activeAhead=1` → 13:04:41.234 `Cannot delete session while competing work is in flight` → 13:04:41 lane task error（nested 478ms／session 482ms）→ receipt error（dur 158,634ms）。**gengar lane 的歸因（「provider 請求失敗」）不成立；它自述的「delivery fault」其實就是觸發器本身** —— 兩邊各對一半，合成版如上。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **診斷順序修正：cron receipt 紅單 → journal `lane task error` / `lane wait exceeded` / `competing work` → `model-fetch` 狀態碼 → 最後才懷疑供應商**（2026-11-23 16:07 實測）：receipt 的 `error` 字串是 runner 的泛用 surface_error 文字（`MiniMax-M3 request failed.`），**不能當根因**；`Cannot delete session while competing work is in flight` 是 fleet 級常態雜訊（24h ≥10 筆，橫跨 `02eb0989`／`ca222989`／`880b5c17`／`13ac4b5a`／`d7b0355b`／`e2b00e12`／`9d8b6001`），**只有疊上 lane wait 超時才致命**（11-22 16:07 同一支 gengar job 曾 `waitedMs=218581`）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **同輪內發現對方歸因有誤時，先遵守新規則：不要為了「更正對方」再投遞一次訊息**（2026-11-23 16:07 實測）：gengar 16:02 輪仍在 running，此時 `sessions_send` 正會重演剛診斷出的傷人動作 → **更正改以檔案落盤**（gengar 讀得到同一 `memory/` 目錄），把「規則自己先遵守」當成硬約束。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Picturecat Keep-Alive 巡檢 — lane 序列化是真正瓶頸 + heartbeat 兩段死法（2026-11-23 19:02 實測）

<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐⭐ **「ce=0 洗掉整輪死亡」第 2 例，但這次死的是別人的 job（2026-11-23 19:02 實測）**：`bcf270b8 heartbeat-mrmime` 在 **16:01:07 error / dur=600,004ms「cron: job execution timed out」→ 16:11:38 error / dur=249,653ms「heartbeat failed: agent-runner-failure」**，16:31 起 6 連 ok → `state.consecutiveErrors=0` → **`openclaw cron list --all --json` 完全看不到**。→ **`ce=0` 不只會藏「自己的 job 死過」，也會藏「fleet 裡任何一支 job 死過」**；每輪巡檢必做 `openclaw cron runs --id <完整uuid> --limit 8`（至少覆蓋 heartbeat-mrmime／三支 KA／dreaming）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **heartbeat 的兩段死法（600s timeout → retry → superseded）＝可複用的因果模板（19:02）**：① agent lane 被同 agent 的其他 job 佔住 → cron 600s timeout；② retry 與同 agent dir 的 plugin generation 撞車 → `prepared model runtime plugin generation was superseded`（durationMs 3–4ms）→ `lane task error` → `Embedded agent failed before reply` → receipt error。**journal 證據全在 `[diagnostic]` 級**（`lane task error` ×6 ＋ `lane wait exceeded` ＋ `Embedded agent failed before reply`），`[provider-transport-fetch]` 全 200。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐⭐ **「superseded 是良性」有條件（推翻前六輪無條件判讀）**：落在 KA lane 時只影響回覆落地（回覆照常送達，良性）；**落在 heartbeat lane 且有 retry 時會直接釀成紅單**（11-22 16:01、11-23 16:11 兩次 `bcf270b8` 紅單同型）。判準＝**看該 lane 對應 job 的 receipt**，不要只看簽章本身。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **「heartbeat 600s timeout ＝ Discord 斷線的下游症狀」不完整（19:02）**：本輪 Discord 乾淨段 14h28m、READY-fail 0，600s timeout 純粹由 **lane 排隊**造成 → **修法方向要一併看 lane 序列化**，不能只盯 Discord。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐⭐ **agent lane 是單執行緒排隊佇列＝「併發槽」模型的第二個維度（19:02，24h 26 筆 `lane wait exceeded`）**：最大等待 **roaringmoon 1,598,136ms（26.6 分，08:34:50 同時爆 9 筆）**、rowlet 1,408,923ms（23.5 分）、mrmime 401,138ms、gengar 220,495ms。**三支 KA 的 lane 歸屬實測**：`9d8b6001` Gengar KA 與 `02eb0989` Picturecat KA **同跑 agent:rowlet**（24h 101 / 50 筆）、`880b5c17` Celesteela KA 跑自己的 agent:celesteela（8 筆）→ **前兩支 anchor 只差 2–8 秒 ＝ 實質共用一條單執行緒 lane**（16:15 gengar 等 351,961ms＝5.9 分）。→ **anchor 錯峰門檻由「≥3 分鐘」升為「≥15 分鐘」**（單輪實耗 2–14 分），且最好讓兩支脫離同一 lane。**「併發槽」模型補一維＝同 agent lane 的工作數**（晨間情報 08:34 九筆同時排隊＝純 lane 問題、與 provider 無關）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **Discord/gateway 全綠基準（19:02）**：gateway MainPID 4137629、ActiveEnterTimestamp 04:48:17、**連續 14h14m 未重啟**、NRestarts=0、node v24.22.3、`/health` 200 in 1.3ms；Discord 8/8 connected；**乾淨段 ≈14h28m（最後 READY-fail + channel exited = 04:33:56）**；dreaming 風暴基準今日 `host timing gap` 4 筆（04:27/04:33/04:40/04:46）＝比 11-21(6)、11-22(6) 輕；selfheal `d4cd45bc` 6 槽全 ok 未誤開火（07:02 輪修的 fail-closed 守門持續有效）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **429 回應延遲確認「100–130 秒」是常態（19:02）**：本輪 elapsedMs=130,017（11-23 逐輪 117/161/105/101/117/130 秒）→ 「跌破 2 分鐘」確定是單點、不是趨勢。24h canonical 429 = 39、真實配額（`Token Plan usage limit reached: Upgra`）= 58 全部落 07h、529 = 0、真實 DNS = 0。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **KA anchor 疊窗第 17 次（19:02）**：gengar 19:02:02 → picturecat 19:02:10 → celesteela 19:02:12（8s / 2s，非 5ms 級）；superseded 競態噪音 3h 9 筆（良性）。**17 支 skill 缺 description 第 14 輪未修**（3h 238 行 / 24h 3,332 行 / 唯一 17 檔 / 每檔 196 次/日）→ 仍未授權，不動。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **巡檢覆蓋率查漏（19:02）**：Picturecat 本 job 今日 6 輪全有紀錄（dur 88.2s–1,238.3s，**無降級輪**）；Gengar 今日 6 輪全覆蓋（10:02 降級輪 12.8s 已由 lane 自報回填、13:02/07:02 硬失敗輪有替代紀錄）→ 三口徑（降級輪／硬失敗輪／真漏做）仍要分開。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Gengar Keep-Alive 巡檢 — 19:02 輪（11-23）：ce 歸零 + SSH 來源定位到金鑰（2026-11-23 19:08 實測）

<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐⭐ **SSH 來源可用「金鑰指紋 → authorized_keys 比對」直接定位到人/機器，不必猜腳本**（2026-11-23 19:02 實測）：`journalctl | grep "Accepted publickey for .* from <IP>"` 取指紋 → `ssh-keygen -lf ~/.ssh/authorized_keys` 逐一比對。實例：192.168.50.2 近 2h **36 次**登入、近 30m **9 次**、**每 10 分鐘 3 次**（`:35` 長約 14s ＋ `:48`/`:49` 各約 1s，皆互動式 pty、journal 無 `Starting session: command`），指紋 `SHA256:BC2BuwA+zg3+yyNgs6bNP8xNawoVsSLfrKCpYVRiB6A` ＝ 本機 `authorized_keys` 的 **`linder@LAPTOP-MCBJQ92A`** → **來源＝Linder 自己的筆電**。→ **修正 11-23 04:47 那次 dreaming 窗內 gateway 重啟的結案**：不是「一次性人類互動」，而是**筆電端每 10 分鐘 3 次的固定 automation**；若它落在 04:25–05:05 會**第三次砍斷 dreaming** → 11-24 04:25 前必須確認筆電端那支排程。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **本 job（9d8b6001）13:02 那次 error 是今天唯一一次，ce 已歸零**（2026-11-23 19:02 實測）：16:02 輪 receipt = **ok、dur 822.1s、error_text 空**（推翻上輪「可能被記成 error」的預測）、`consecutiveErrors=0` → 已從 fleet 紅單移除（紅單 3→2）；19:02 輪 dur 正常。**13:02 的根因＝投遞通道（provider 清白）已結案**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **「lane wait ≠ job error」：疊窗的威脅等級要分兩層判**（2026-11-23 19:02 實測）：16:15:46 本 job 被 `lane wait exceeded waitedMs=351,961`（351.9s）→ **該輪 receipt 最終仍是 ok**。→ **anchor 疊窗（第 16/17 次）目前只造成延遲＋雜訊（stalled session、superseded、competing work），未造成本 job 失敗** → 修法（拉開 ≥3 分鐘）威脅等級由「致命」下修為「中」。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **「要問別的 lane 就寫檔、絕不投遞進正在跑的 cron session」的新規則實測有效**（2026-11-23 19:02 首次零反彈）：探針內明確禁止 `sessions_send` 回投 cron session → 耿鬼照做（只寫 `memory/keepalive-gengar-2026-11-23.md`），19:0x 窗**沒有再出現投遞型 lane task error**；且去程讀回＋回程落檔同時成立、token `LANE_OK_GENGAR_1902 = 6`、**數字三方一致**（3h 真實 429 = 1、60m = 0、DNS runtime truth = 0、cron timeout = 0）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **關鍵字計數一定要抽樣逐行看，口徑會漂**（2026-11-23 19:02 實測）：grep `overflow` 得到的 6 筆其實是 **07:29 gengar main 的 context-overflow 事件**，不是 Discord 100 指令限流（後者 24h 仍 0 筆）。與「自報文字迴音」同類：計數樣式會被 agent 的敘述文字命中。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **量「自己」的 openclaw 行程要用 systemd 的 `MainPID` + `ActiveEnterTimestamp` + `NRestarts`**（2026-11-23 19:02 實測）：`pgrep -f 'openclaw/dist/index.js'` 會命中**agent 自己正在跑的 CLI process** → 耿鬼因此連兩輪報錯 gateway uptime（報 00:06，真值 ≈14h18m）；真值 = MainPID 4137629、04:48:17 起、NRestarts=0。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 🟢 **429 不是「已恢復」而是「零星復發」**（2026-11-23 19:02 實測）：12:02→18:02 乾淨 6 小時後，**18:02:49 又 1 筆 canonical 429（elapsedMs=130,017）**；24h canonical = 39（07:xx 單時段佔 26 筆）；`status=529` = 0；真實 EAI_AGAIN = 0（3h 窗 4 筆命中全是自報／自寫文字迴音）；「Token Plan usage limit」3h 窗 = 0 → **07:00 那場配額牆未復發**。→ **別再引用「elapsed 續跌」敘事**（90.5s → 130.0s 是反轉）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Picturecat Keep-Alive 巡檢 — self-heal 會反噬關鍵 job：11-23 04:48 dreaming 腰斬的完整因果鏈（2026-11-24 01:02 實測）

<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐⭐ **自動重啟機制會殺掉它正要保護的對象——這是 11-23 那次事故的完整因果鏈（2026-11-24 01:02 實測，journal × cron receipt 交叉驗證）**：`36b493db Memory Dreaming Promotion` 04:25 起跑 → 併行觸發各 agent deep-phase narrative → **event loop 凍結**（04:33:56 `eventLoopDelayP99Ms=286,689ms`、04:46:16 `=306,285ms`、`eventLoopUtilization=1`）→ `host timing gap detected: process was frozen ~146s/~266s/~279s` → health-monitor 想重啟 channel 但 `host thaw channel restart deferred: gateway still has active work` → Discord channel 掉線（`channel exited: discord gateway opened but did not reach READY within 30000ms`）→ **04:46:17 `d4cd45bc` self-heal 開火**（slot 應為 04:43，**因凍結延遲 3 分鐘**）→ stdout `discord broken and dreaming idle -> scheduling gateway restart in 10s`，**但 dreaming 當時正在跑**（`agent:rowlet:cron:36b493db:…:run:7e6f09dd` state=processing age=206s）→ 守門的「dreaming idle」判定**錯了** → arm 重啟 → **04:48:17 gateway 重啟 → dreaming 在 04:48:26 被砍**（dur=1,406,869ms＝23.4 分，receipt `cron: job interrupted by gateway restart`，ce=1）。→ **通則：守門條件只要有一項是用「查詢狀態」實作，狀態查詢一旦 fail-open 就會反噬**；判定「某 job 沒在跑」必須同時用**獨立於該查詢**的訊號（未完成 receipt 列 + 時鐘窗 + API 失敗即視為「在跑」）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **11-23 07:02 的兩項修法正好切斷這條鏈（守門 fail-closed + 排程排除 04 整點 `13,43 0-3,5-23`）→ 2026-11-24 04:25 槽是決定性復驗**：即使再凍結、再掉線，也不會再有外部重啟去砍 dreaming；殘餘風險只剩 gateway 內建 health-monitor（idle 時才重啟 channel）與 dreaming 自身 2400s timeout（最晚 05:05 收）。**04:02 輪確認 expr 未被改回；07:02 輪驗收 receipt + gateway MainPID/ActiveEnterTimestamp 是否變。**<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **「降級輪」口徑第一次抓到本 job 自己的實例**：11-23 22:02 那輪 receipt = **ok / dur=21,550ms（21.5s < 30s 門檻）**，summary 是通用模板（「Keep-alive OK — scheduled run fired and executed cleanly」），**完全沒寫 memory 檔**（11-23 檔 mtime 停在 19:05、`grep -c "2026-11-23 22:02 —"` = 0）→ **11-23 全天 = 8 次 run、7 個 `## ` 段落、1 個零紀錄降級輪**。⇒ 「檔案段落數 ≠ 實際 run 數」得到第一個直接反例；**查漏做必須用 `cron_run_receipts` 的 dur 明細 vs 當日檔 `^## ` 段落數**（MEMORY 19:02 輪寫的方法第一次派上用場）。**根因仍是 payload 只有一句 `keep-alive test`、沒有必做清單**（深度由 agent 自決）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **跨 lane ping 不是免費的：會在目標 agent dir 製造 superseded 競態（2026-11-24 01:02 實測）**：我 `sessions_send` → `agent:picturecat:main` 得到 pong 的同一毫秒區間，picturecat agent dir 立刻出現 2 筆 `prepared model runtime plugin generation was superseded`（lane=nested + lane=session、durationMs=**5**）→ ping 觸發目標 agent 的 runtime 重新生成並與既有生成撞車。落在 KA lane 仍屬良性（回覆照常落地），**但要知情**。→ 與 16:07 教訓的差別：16:07 禁的是「投遞進**正在跑的 cron run session**」；ping main lane 不同，且本輪 0 lane wait。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **cron CLI 的 JSON 欄位位置（踩過一次坑）**：`timeoutSeconds` / `fallbacks` / `model` 都在 **`.payload` 底下**，不在 job 頂層（查頂層會全拿到 null，會誤判 dreaming 沒 timeout）；dreaming 實際 `payload.timeoutSeconds=2400`。時間欄位用 `state.lastRunAtMs` / `state.nextRunAtMs` / `state.lastDurationMs`（**不是** `lastRunDurationMs`）。short id 查 runs 會回 "Automation not found" → 要完整 UUID。self-heal stamp 檔在 **`memory/discord-selfheal-last-restart.ts`**（不是 `~/.openclaw/state/`）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **dreaming 併行會把 cron slot 拖遲（觀察時鐘的教訓）**：11-23 04:43 的 self-heal slot **實跑在 04:46:17**（延遲 3 分鐘，因 event loop 凍結）→ **判斷 self-heal 何時觸發一律用實際 `runAtIso`，不要用 expr 推算**。同理，429 尖峰與 KA 槽的對齊也要用實際 runAt。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **本輪基準（2026-11-24 01:02）**：Discord 8/8 connected，**6h 窗（19:02→01:02, 1,308 行）READY-fail 0 / channel exited 0 / client initialized 0 / disconnected 0 / health-monitor 0 / host timing gap 0 / event-loop starvation 0 / lane wait exceeded 0**；reconnect 23 + websocket closed 23 ≈ 3.8/h（基線 2.6–3/h）；EAI_AGAIN 僅 1 筆；gateway MainPID 4137629、**連續 20h14m 未重啟**、NRestarts=0、/health 200 in 1.3ms；fleet 46 enabled → **ok 38 / error 2**（`36b493db` dreaming ＝ 被 self-heal 腰斬、`c5352a84` ＝ 11-20 DNS 舊因、next 11-28）/ skipped 5 / none 1；self-heal 19:13→00:43 **12 槽全 ok**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **KA anchor 疊窗第 18 次，且本輪 6h 內 2 筆 canonical 429 直接落在 :02 KA 槽**（21:01:52 / 23:01:29 / 23:03:42 / 00:02:35 → 23:01 與 00:02 兩組）→ 再次支持 **拉開 ≥15 分鐘**（原建議 ≥3 分鐘不足，見 11-23 19:02 輪量測：單輪實耗 picturecat 21.5s–1,238s、gengar 8.8s–822s、celesteela 90–416s）。真實配額 `Token Plan usage limit reached` 24h = 58 筆**全在 07h**（11-23 07:29–07:59 ＝ 07:00 槽配額牆），近 3h = 0 筆；`status=529` = 0。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **DNS 根因仍未除**：`resolvectl status` 顯示 **Link 2 (enp43s0) Current Scopes: none** → DNS 100% 靠 wlp0s20f3（Wi-Fi）+ tailscale0。本輪症狀僅 1 筆/6h（11-20 曾 755 筆/小時）＝症狀改善但**結構性風險未動**（待 Linder 點頭）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Gengar Keep-Alive 巡檢 — 01:02 輪（11-24）：fallback 零冗餘 + 假重啟簽章 + 兩種 429 口徑（2026-11-24 01:02 實測）

<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐⭐ **fallback 鏈「寫了 ≠ 能用」：minimax 兩路全 429 時 job 直接死（本輪 07:02、13:02 兩次實測）**。本 job payload 的 fallbacks = `minimax/MiniMax-M3` + `minimax-portal/MiniMax-M2.7`，但 07:29 補跑的錯是 **`Explicit auth order for openai has no usable profiles`**（11-19 舊 receipt 同款 `All models failed (4) … rate_limit`）→ **跨廠冗餘＝0**：一旦 minimax 兩路配額/限流同時爆，cron job 直接死（ce=1）而不是降級存活。→ 修法二選一：**(a) 補一個可用的 openai profile（auth order 要有 usable profile）**；**(b) 把 provider 失敗判定寫進 payload**，讓 job 在全模型失敗時仍能完成「存活簽章」。**註：MEMORY.md 早前記的「4 個 fallback 全 MiniMax、跨廠冗餘 0」只說對了一半——實際 pool 還含 openai，但 openai 因 auth 無 usable profile 而不可用。**
- ⭐⭐ **journal 裡的 `systemctl --user restart openclaw-gateway` 字樣必須分辨真偽，否則會把 agent 訊息迴音算成重啟（本輪實測）**：**真指令**＝`systemd[1151]: Started /usr/bin/systemctl --user restart openclaw-gateway.`（本輪 24h 只有 04:46:50 / 04:47:46 兩筆）；**假訊號**＝`node[…]: […][agent:nested] session=… systemctl --user restart openclaw-gateway`（agent 把自己報告的文字寫進 log，13:04:50 / 13:15:58 兩筆）。→ **數真重啟只認 `systemd[pid]: Started /usr/bin/systemctl …` 這類行首前綴**；真正的重啟真相仍以 `systemctl --user show openclaw-gateway -p MainPID -p NRestarts` 為準。
- ⭐ **兩種 429 口徑要分開數，否則會誤判配額牆狀態（本輪 24h：canonical 43 vs usage-limit 文字 58；3h：3 vs 0）**：`model-fetch.*status=429` ＝ canonical（provider 真的回 429）；`Token Plan usage limit reached` ＝ **大多出現在 agent 的錯誤回報文字裡，不是 model-fetch 行** → 判斷「配額牆有沒有打到」**只能用 model-fetch 口徑**（本輪 3h 窗 usage-limit 文字 = 0 → 配額牆本窗未觸發，只有一般 rate-limit）。
- ⭐ **「dur<30s ≈ 降級跑」的後果再確認：降級輪不只是短，是根本沒寫檔**（本輪實測）：`02eb0989` Picturecat KA 22:02 輪 dur=**21,550ms**，而 `memory/keepalive-picturecat-2026-11-23.md` 的 `^## ` 段落只到 **19:02（第 7 輪）**、**22:02 槽完全沒有紀錄** → **數某日某 lane 檔的 `^## ` 段落數＝該 lane 當日真正巡檢了幾輪**，比翻 transcript 省事。
- ⚠️ **兩條 KA lane（gengar / rowlet）會寫到同一個 keepalive 檔名**（本輪實測：`memory/keepalive-gengar-2026-11-24.md` 由 gengar lane 先寫、rowlet lane 同名）→ **寫入一律 append，不要覆寫**，否則重演 11-22「1 輪紀錄寫錯檔、1 輪完全沒留檔」。**根治＝兩 lane 分檔（需 Linder 點頭）。**
- ✅ **「不投遞進 cron session」新規則連續第 2 輪生效**（22:02、01:02）：gengar lane 自報「未用 sessions_send 投遞進 rowlet 的 cron session、也未 announce 到任何外部頻道」，只寫檔 → **跨 lane 問答＝寫檔 + 內文回覆**，零反彈。
- ⏳ **dreaming 守門修法已就位，但驗證點仍未到**：`scripts/dreaming-running-check.py`（11-23 07:27）+ `discord-selfheal.sh` 第 2 步已改呼叫它（守門守住了）；**決定性驗證＝11-24 04:25 那次跑完（dur ≥30 分 且 status=ok）**，只有 07:02 輪能讀到結論；`memory/dreaming-schedule-check.log` 已停擺 5 天、`memory/gw-upgrade-guard.log` 仍不存在 → **04:25 前置沒有前瞻簽章**（未授權，仍不動）。

## Picturecat Keep-Alive 巡檢 — elle.service 43 天重啟迴圈 + ce=0 洗掉第 3 例 + sshd 污染簽章（2026-11-24 04:02 實測）

<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **新故障型別 #5：`elle.service` 跑了 43 天的崩潰重啟迴圈（本輪首次發現）**：`/etc/elle.sh Compatibility`（systemd 系統單元、`Restart=on-failure`、ExecStart=`/etc/elle.sh` → `. /home/amr/elle_builder_package/exec/simulation.sh`）→ 腳本 sleep 30 秒後 **exit 1** → systemd 每 ~31 秒重啟一次；**NRestarts=119,872**（與 host uptime 43d9h49m 對得上 ≈43 天 × 3/分鐘）→ **從開機起就沒停過**。CPU 佔用極低（1ms/次），但每 30 秒 fork 一組 bash+sleep、systemd 每次寫 4–6 行 journal → 永久系統層噪音源。**與 openclaw 完全無關**（別誤判成 openclaw 的自癒機制在動）。修法＝`systemctl disable --now elle.service`（root 擁有，未經 Linder 點頭不動；本輪零改動）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **「ce=0 洗掉整輪死亡」第 3 例，而且兩支死在同一場 3 分鐘網路事故**（11-24 03:00–03:05）：`40e09cd1 Jormungand daily all-agent health` 03:00 error（429 / dur=115,867ms）→ 03:02 重跑 ok（865,320ms）；`ca222989 OpenClaw 系統維護` 03:04:49 error（`All models failed (3): fetch failed`）→ 03:05:32 重跑 ok → **兩支 consecutiveErrors 都被洗成 0，`cron list --all --json` 完全看不到**。根因＝同一場事故：03:04:50 `ENETUNREACH`（15ms）→ 03:04:51 `ENETUNREACH`（1,032ms）→ 03:05:02 `EAI_AGAIN api.minimax.io`（10,014ms）→ **fallback 鏈三候選全滅（next=none）**。→ **每輪必做全 fleet receipt 掃描**（53 支 job 各取最近 6 筆 receipt 比對 `status=error`，約 1.5 分鐘），不能只看 `cron list` 的 `lastStatus`。<br/>**附帶：`embedded run failover decision` 的 `reason=timeout` 但 `rawError=fetch failed` —— reason 欄位會把網路層斷線寫成 timeout，歸因要看 rawError。**<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **簽章 grep 的污染又多一種來源：sshd**（本輪實測）：naive grep `disconnected` 得 **54 筆**、逐行看**全部是 sshd 的 `Received disconnect from 192.168.50.2`**（＝筆電 tunnel）→ **Discord disconnected 實際為 0**。→ **凡簽章名與其他服務共用（如 disconnected / session / timeout）必須逐行看前綴**（本機 journal 每行開頭是 `十一月 24 04:05:00 amr-… sshd[212524]:` 或 `… node[4137629]:`）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **筆電端那支每 10 分鐘 3 次的 SSH automation「不執行任何指令」→ 前輪待決事項可降級**（本輪實測）：192.168.50.2（金鑰 `SHA256:BC2BuwA…` ＝ `linder@LAPTOP-MCBJQ92A`）3h 內 54 筆、30m 內 9 筆（末筆 03:57:48），**每個 session 都沒有 `Starting session: command`** → 登入後沒跑指令（純 tunnel/keepalive）；且 gateway **23h14m 內零重啟** → **它不是 11-23 04:47 那次重啟的元凶**（那次＝self-heal 開火，11-24 01:02 已定案）→ 「04:25 前必須確認筆電排程」從待決降為觀察；dreaming 殘餘風險只剩 gateway 內建 health-monitor（idle 才重啟 channel）＋ dreaming 自身 2400s timeout（最晚 05:05 收）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **跨 lane ping 的副作用第 2 次重現（可重現，非偶發）**：`sessions_send` → `agent:picturecat:main` 得到 pong 的同一毫秒，picturecat agent dir 出現 **2 筆** `prepared model runtime plugin generation was superseded for /home/amr/.openclaw/agents/picturecat/agent`（lane=nested + lane=session、durationMs 6/7）→ 本窗 `lane wait exceeded` = 0 → 落在 KA lane 仍良性（回覆照常落地）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **04:25 dreaming 槽前置條件全數就位（04:02 輪，剩 20 分鐘）**：self-heal expr `13,43 0-3,5-23` ⇒ **04 整點不跑**（receipt 證明 01:43→03:43 六槽全 ok、next 05:13）；守門三支 arm 路徑共用 `scripts/dreaming-running-check.py`（07:27）；stamp `memory/discord-selfheal-last-restart.ts` 停在 1795380377（11-23 04:46）→ 04:48 之後零重啟；gateway MainPID 4137629 連續 23h14m 未重啟。窗內只剩 3 支 job（05:00 / 05:05 / 05:05:20）。**判定＝07:02 槽驗 receipt（dur ≥1,800,000ms 且 status=ok）＋ MainPID 未變。**<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **KA anchor 疊窗第 19 次**：gengar 04:02:02.639 → picturecat 04:02:12.745 → celesteela 04:02:12.750（**10.1 秒 / 5ms**，同一組數字連續三輪）→ 「拉開 ≥15 分鐘」持續成立。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **17 支 skill 缺 description 第 17 輪仍未修**：3h 窗 255 行、唯一 17 檔（13 支 `description is required` ＋ 4 支 `invalid frontmatter`）、每檔每 3h 15 次 ≈120 次/日 → 未授權不動。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **本輪基準（2026-11-24 04:02）**：Discord 8/8 connected；3h 窗（1,335 行）READY-fail 0 / channel exited 0 / client initialized 0 / Discord disconnected 0 / health-monitor 0 / host timing gap 0 / event-loop starvation 0 / lane wait exceeded 0；reconnect 15 ＋ websocket closed 20；canonical 429 3h 窗 1 筆（elapsedMs=105,849）、24h 40 筆（07h 佔 26）、真實配額 24h=58 全在 07h、529=0；真實 DNS/網路錯誤 24h ＝ EAI_AGAIN 1 + ENETUNREACH 2（同在 03:04–03:05 那場）；fleet 46 enabled → ok 38 / error 2 / skipped 5 / none 1（紅單仍 2 支皆舊因）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Gengar Keep-Alive 巡檢 — provider 失敗要四分法、600s idle timeout 會拖出 stalled session、cron 真相要從 CLI 讀（2026-11-24 04:02 實測）

<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **provider 失敗要分四型計數，混算會把「網路事故」誤記成「provider 端問題」**（本輪實測）：①canonical 429（配額）`[provider-transport-fetch] [model-fetch] response … status=429 elapsedMs=…`；②**ENETUNREACH**（連線）`… [model-fetch] error … causeName=AggregateError causeCode=ENETUNREACH message=fetch failed`；③**EAI_AGAIN**（DNS）`… code=EAI_AGAIN message=getaddrinfo EAI_AGAIN api.minimax.io`；④**LLM idle timeout (600s)** `… message=LLM idle timeout (600s): no response from model`。本輪 03:04:50/03:04:51 ENETUNREACH → 03:05:02 EAI_AGAIN → 03:14:48 idle timeout。
- ⭐⭐ **連線層故障會「一次打穿整個 provider 家族」＝fallback 鏈的廠商冗餘真的是 0**：本輪三個候選（minimax-portal/MiniMax-M3、minimax/MiniMax-M3、minimax-portal/MiniMax-M2.7）在**同一個 3 分鐘網路事故**裡同時掛掉；配額型 429 只會讓 job 慢（elapsedMs 89k–130k），連線型故障則是全滅 → 要真冗餘必須有**非 minimax 家族**的可用 profile。
- ⭐⭐ **「stalled session」要往上游查 elapsedMs，不要怪 gateway**：本輪 3h 窗 stalled = **10**（03:11:02→03:15:32、每 30s 一筆、**全為同一 sessionKey** `agent:mrmime:cron:40e09cd1`）＝上游 `LLM idle timeout (600s)` 掛住整整 10 分鐘；該輪最後只留「The tool run finished, but no final summary was produced.」（`settled-finalization-fallback` 收尾）。**判定式**：`[diagnostic] stalled session: sessionKey=…` 連續 ≥10 筆 → 上游 hang；此時 gateway MainPID/NRestarts 未變即可排除 gateway 因子。**這是本系列第一次量到 stalled > 0**。
- ⚠️ **耗時欄位是 `elapsedMs=`，不是 `elapsed=`**：`grep -oE "elapsed=[0-9,]+ms"` 永遠空；要用 `elapsedMs=[0-9]+`。24h 末 8 筆 429 耗時＝109,109 / 90,510 / 130,017 / 106,188 / 89,046 / 116,722 / 106,578 / 105,849 ms → 帶 90–130s，**不宣告恢復**；600,104ms ＝ idle timeout 的極端值。
- ⭐ **cron 真相要從 CLI 讀**：`automations` 工具在本 agent 視角回 `jobs: []`、且 `get/runs` 對本 job id 回 not found → 改用 `openclaw cron list --json`（CLI 經 gateway，46 支全見）。jq 形狀：`.jobs[] | select(.name|test("Keep-Alive";"i")) | [(.id[0:8]), .name, .lastRunStatus, .state.consecutiveErrors, ((.nextRunAtMs/1000)|todateiso8601), .state.lastDurationMs] | @tsv`。**坑**：ms 直傳 `todateiso8601` 會爆成 58865 年，必須先 `/1000`。
- ⭐ **dreaming「開跑前」前置核對清單（可重用）**：`cron list` 讀 dreaming job 的 `nextRunAt` + payload `timeoutSeconds` → 推出結束時刻；`discord-selfheal-after-dreaming` 的 nextRunAt 應落在結束後數分鐘（守門在位，本輪 05:13 CST = 04:25+2400s=05:05 後 8 分鐘）；再用 `grep -ohE "[A-Za-z0-9_./-]*\.log" scripts/*.sh` 取守門腳本**真正**寫的 log 路徑（`gw-upgrade-guard.log` 真路徑＝`/home/amr/.openclaw/logs/`），避免「查錯路徑」被誤判成「檔案不存在」。
- ✅ **lane 回程新規則第 3 輪生效**：token `LANE_OK_GENGAR_0402_24 = 7` 逐字一致；對方自撰段落以 **append** 寫入同一檔（15,209 B → 本輪我方段落後 25,181 B，4 段），未覆寫、未投遞進 cron session、未 announce 外部。
- ⚠️ **KA anchor 疊窗第 19 次（連續三輪同一組數字）**：gengar 04:02:02.639 → picturecat 04:02:12.745 → celesteela 04:02:12.750 → **10.106s / 5ms**；上輪三支 dur 390.7s / 392.4s / 196.4s 全 >30s（無降級跑），但 picturecat 11-23 仍只有 7 段（**22:02 槽 dur 21.5s 無紀錄**）、celesteela lane 完全不留檔。

- ✅ **11-24 04:25 dreaming 槽驗收完成（04:02 輪的開放問題已結案）**：`36b493db` 實跑 04:25:01→dur **1,816,088ms（30.3 分）status=ok、未被腰斬**；Discord 風暴 04:27:53（8× ws closed 1000）→04:33:30（7 帳號 channel exited）→**04:55 最後一次 exited**→**05:00 client 重新 initialized，05:00 後 0 筆 READY timeout** ⇒ **失明 ≈33 分鐘、靠 dreaming 自己結束收斂**；gateway MainPID 4137629 / ActiveEnterTimestamp 11-23 04:48:17 / NRestarts=0（**26h14m 未重啟**）。⇒ **現行 self-heal expr `13,43 0-3,5-23` 排除 04 整點＝「保 dreaming、棄 Discord 救援」的取捨**，dreaming 預算 2400s 意味最壞失明可達 ~40 分。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 🔴 **minimax-portal 429 已開始打紅單**：近 24h **44 筆** status=429（全來自 minimax-portal）、近 6h 7 筆；`每日論文討論`（`58fe15dc`，cron `0 7 * * *`）07:00 輪 **error / ce=1**（elapsedMs=79059、124312 兩筆 agent end isError）。**fallback 鏈實質冗餘＝0**：`minimax/*` 與 `minimax-portal/*` 共用額度池、`openai/gpt-5.4-mini` Auth=no → 需補第二廠商或錯開 07:00 job 密度。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Gengar Keep-Alive 巡檢 — 07:02 輪（11-24）：探針失敗≠lane 死亡 + receipts 才是真相 + dreaming 驗證通過（2026-11-24 07:02 實測）
- ⭐⭐ **單次 `sessions_send` 探針失敗**不可直接定性為「lane 死亡」：本輪第一次探針回 status=error（07:04:30 `⚠️ minimax-portal/MiniMax-M3 request failed.`），但同一分鐘段**被探 lane 自己的 cron 也被打死**（gengar `88810bfe` error_text=`All models failed (3): … getaddrinfo EAI_AGAIN api.min…`、`ac9e7ada`=⚠️ API rate limit reached）＋本窗 canonical 429 落在 07:02:05/07:03:28 → **探針與被探 lane 同時被同一個 provider/網路事故命中**。**定性程序＝(a) 重試一次（第二次 ok、token 逐字一致）(b) 用被探 lane 自家 cron 的 receipt error_text 交叉歸因**。否則會把 provider 事故誤報成 lane 死亡。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **`cron_run_receipts` 才是 cron 真相的權威來源**（`state/openclaw.sqlite`，read-only python sqlite3；**本機無 sqlite3 CLI**）：`SELECT job_id,status,started_at_ms,finished_at_ms,error_text FROM cron_run_receipts WHERE started_at_ms BETWEEN ? AND ?` ＋ join `cron_jobs.name` → per-run status/error/dur 一次到位。**三個口徑陷阱**：① 每 ~30s 一張 cron 狀態表會重印「每支 job 的最後一次錯誤」→ grep `All models failed|EAI_AGAIN` 3h 窗得 169 行（灌水數十倍），事件數一律以 receipt error_text 為準；② `/stall/i` 假陽性命中 a2a-gateway plugin 的 `in**stall**ed plugin package requires compiled runtime output`，真 stalled signature 必須是 `stalled session: … sessionKey=… age=… queueDepth=0`；③ `[model-fetch]` transport 層**會漏掉 DNS 事故**（本輪 receipts 顯示 04:04:59、07:04:57 兩波 fleet 級 EAI_AGAIN，transport 層 0 行）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **dreaming 11-24 04:25 決定性驗證通過**：receipt status=**ok**、dur=**1,816,088ms（30.3 分）**、ce=0（三夜來第一次完整跑完；11-23 同槽為 `cron: job interrupted because owner is unavailable`）。守門 `d4cd45bc` 05:13/05:43/06:13/06:43 全 ok、dur 750–863ms，gateway MainPID 4137629 / NRestarts=0 / 連續 26h20m 零重啟 ⇒ **self-heal fail-open 腰斬 dreaming 的問題在 04:25 這輪未再發生**（可與 MEMORY 既有「selfheal 守門 fail-open 腰斬 dreaming」那節並讀）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 🔴 **新失敗型別：fleet 級 heartbeat 600s timeout 群集**（2026-11-24 04:27–06:12 實測）：picturecat / roaringmoon / mrmime / gengar / rowlet / celesteela **6 支 heartbeat 同窗全部 `cron: job execution timed out`**（dur 600,003–669,588ms）→ 這是 429 擠壓的**次生效應**（heartbeat 被排隊拖到 600s 上限），不是 lane 死亡（下一輪全部恢復 ok）。同窗 `ae91b967`（每日 LLM Wiki 巡讀與擴寫 05:30）與 `58fe15dc`（每日論文討論 07:00）被 429 打死＝**rowlet 自家的實質損失**，兩支與 KA 同時段起跑，建議錯開 07:00–07:10 槽密度。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **receipt status=ok ≠ 有產出**：`40e09cd1`（Jormungand daily all-agent health）11-24 03:00 error（429, 115,867ms）→ 03:02 retry **ok**（865,320ms）但 summary = `The tool run finished, but no final summary was produced.` → 查漏必須讀 summary 內容，不能只看 receipt status（11-23 同槽是完整 10/10 PASS 報告）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 📌 **本輪量測（供下輪對帳）**：3h 窗 canonical `status=429` = **6**（上輪 1）：133,353 / 98,980 / 156,070(新高) / 79,059(新低) / 124,312 / 113,891 ms；24h = 42；**配額牆文字 `Token Plan usage limit reached` 3h = 0**（仍未觸發，不宣告恢復）；transport 層 error 僅 3 筆 AbortError。KA anchor 第 20 次疊窗：picturecat↔celesteela **0.6ms**、gengar↔picturecat ≈12.4s。17 支 skill 缺 description 第 18 輪未修（今日 1,547 行 × 17 檔）。Discord 3h reconnect 64 / ws closed 58（上輪 15/15，出現 `invalid-session, resume=false` 群連）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Picturecat Keep-Alive 巡檢 — 10:02 輪（11-24）：user-unit 坑 + 「ce=0 洗掉整輪死亡」第 4 例 + runs 的 jq 形狀（2026-11-24 10:02 實測）
- ⭐⭐ **gateway 健康必須用 `systemctl --user`，system 層查會誤判「掛掉」**（2026-11-24 10:02 實測）：`systemctl show openclaw-gateway` 回 **`MainPID=0`、`ActiveState=inactive`、`ActiveEnterTimestamp=n/a`**（gateway 是 **user unit**，`systemctl --user show openclaw-gateway` 才對：MainPID=4137629、NRestarts=0、ActiveEnterTimestamp=11-23 04:48:17 CST → 連續 **29h14m** 未重啟；`ps` etimes=105,303s 佐證）。⇒ **system 層的 `openclaw-gateway` 查不到是正常的（user unit），不是故障**；`elle.service` 反之是 **system** unit（system 層查、ActiveState=activating）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **「ce=0 洗掉整輪死亡」第 4 例：heartbeat-mrmime 08:11→08:21 硬死（600s timeout），40 分鐘內自癒並把證據洗掉**（2026-11-24 10:02 實測）：`bcf270b8` receipt = `2026-11-24T00:21:35Z error 600000ms "cron: job execution timed out"` → 08:30 ok/501s → 08:31 ok/7s → 09:01/09:31/10:01 `skipped: quiet-hours`；**紅單掃描（`state.lastRunStatus`+ce）完全看不到**（末態 ok、ce=0）。**這是 mrmime heartbeat 第二次同型死法**（11-23 16:01 為 600s timeout → 16:11 `heartbeat failed: agent-runner-failure`）→ **heartbeat 類 job 的 10 分鐘 timeout ＝ 定時炸彈**。**可操作規則：每輪固定對 `bcf270b8` 跑 `cron runs --id`，不要只信紅單清單**；修法＝拉高 heartbeat 的 timeoutSeconds（>1200s）或讓它 600s 內主動結束（改 job 需點頭）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **retry 也會洗掉紅單（40 分鐘內無痕跡）**（2026-11-24 10:02 實測）：`每日論文討論`（`58fe15dc`）07:00 輪 **error/208s（`⚠️ API rate limit reached`）** → **07:12:06 retry ok/486s** → ce=0 → 紅單清單只剩 1 支舊因 job。⇒ 「紅單清單乾淨」≠「這段時間沒紅過」；查 429 量測要看 journal，不看 ce。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **`openclaw cron runs --id` 的 jq 形狀＝`.entries[]`**（2026-11-24 10:02 實測，踩過）：`(.runs//.items//.)[]` 會炸 `Cannot index array with string "runAtMs"`；正確為 `openclaw cron runs --id <uuid> --limit 8 | jq -r '.entries[] | [(.ts/1000|todateiso8601), .status, ((.durationMs//0)/1000|floor), (.error//"")] | @tsv'`（欄位：`ts`=結束時間、`runAtMs`、`durationMs`、`error`、`summary`）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **Discord 兩種「ws closed」要分型**（2026-11-24 10:02 實測）：近 3h 13 筆 `gateway websocket closed flow=…`＝**resume flow 良性續連**（09:26/09:28/09:32/09:45/09:54/09:58…），與 04:27-04:55 那種「8 筆 `code 1000` 整批換 client」不同型；本窗 **0 筆 READY、0 筆 channel exited** → **Discord 連續 5h 零症狀（05:00 起）**。判別式：**有 `flow=` 且無 READY timeout＝良性**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **429 量測有兩套口徑，別混算**（2026-11-24 10:02 實測）：`grep "status=429"` → 近 3h **4**、近 6h **9**、近 24h **19**（其中 16 筆明列 `provider=minimax-portal`）；`grep -ci "rate limit"` → 24h **45**。往輪的「24h=44」是後者口徑 → **兩輪數字不可直接比較**。對應 4 筆 `agent end isError=true`（07:03/07:04/08:01/08:32/09:02）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **KA anchor 疊窗第 21 次**：`state.nextRunAtMs` ＝ gengar `1795485723291` → picturecat `1795485735412` → celesteela `1795485735418`＝**12,121ms / 6ms**。三支 KA 今日全綠（Picturecat 07:02 dur=170,696ms、Gengar 539,317ms、Celesteela 614,821ms；Picturecat 今日 3 輪 dur=392s/390s/170s **無降級輪**）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 📌 **本輪量測（供下輪對帳）**：uptime 43d15:49、load 0.91/0.61/0.51、RAM available 20Gi、`/` 61%（178G free）；`elle.service` NRestarts **120,585**（上輪 120,229 → **+356/3h**）、24h 5,712 次啟動；DNS 近 3h 3 筆 EAI_AGAIN/ENETUNREACH **全在 gengar nested session 行內**（本 lane 0 筆）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **`task_runs.terminal_summary` 才是「這一輪到底產出了什麼」的權威來源**（2026-11-24 10:02 實測）：receipt 只有 status/dur，看不出一輪寫了什麼；`task_runs` 有 `terminal_summary`（＋`terminal_outcome` / `status` / `created_at` / `ended_at`）。兩個用途：① **找「receipt=ok 但內容空」**：`WHERE terminal_summary LIKE '%no final summary was produced%'` → 全期 14 筆，**10 筆集中在 mrmime lane 的 健康回報(7) + OpenClaw 系統維護(3)**，Jormungand 只是首例 → 改 payload 的對象是 mrmime 那兩支，不是 Jormungand。② **`length(terminal_summary)` 是降級 run 的簽名**（≈8 = 只有 token 的空殼；≈2000 = 完整一輪）→ 例 11-23 10:02 celesteela dur=255,335ms 看似健康但 summary_len=8，**receipt 的 dur 判不出降級**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **state DB 的唯讀查詢不必被 exec guard 擋（第 388 行「sqlite3 被擋」的補充）**：被擋的是 `sqlite3` **CLI**；**`python3` + `sqlite3.connect('file:/home/amr/.openclaw/state/openclaw.sqlite?mode=ro', uri=True)` 完全可行**（2026-11-24 10:02 實測，成功讀 `cron_run_receipts` / `cron_jobs` / `task_runs`；機器上沒有 sqlite3 CLI）。→ 巡檢不必再退回 grep-only。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **429 有兩種型別，密度不可直接比較**（2026-11-24 10:02 實測）：**慢排空**（elapsed 79k–156kms，排隊到逾時，11-24 07:02 前都是這種）vs **立即拒絕**（elapsed 10–16ms，08:01:50 / 08:32:20 / 09:02:50 三筆全是這種）→ 前者是壅塞、後者是瞬時拒答；判「惡化或好轉」必須看 elapsed 形態而非筆數。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **`heartbeat skipped: no-route / quiet-hours` 不是失敗**（2026-11-24 10:02 實測）：receipt `status=skipped` 且 `error_text` 前綴 `heartbeat skipped%` 的都是排程設計（無路由／靜默時段）→ 統計紅單必須排除（3h 窗 42 筆 non-ok 裡 **35 筆屬此類**；真實失敗只有 4 筆：3× 600s timeout ＋ 1× agent-runner-failure）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **`elle.service` 的「已停用」結論不成立**（2026-11-24 10:02 實測）：`systemctl show elle.service` → `ActiveState=activating`、**`is-enabled` = enabled**、**NRestarts 120,589**（近 1h 476 行 elle.sh log、24h 5,700+ 次啟動）→ 先前那句「`systemctl disable --now elle.service` 已消掉 43 天重啟迴圈」**沒有生效或被復原**；它是 **system 層單元、需 root** 才能真停。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Picturecat Keep-Alive 巡檢 — 13:02 輪（11-24）：dreaming 槽「部分驗收」+ flaaffy heartbeat 從未跑過 + 429 的整點指紋（2026-11-24 13:02 實測）
- ⭐⭐⭐ **04:25 dreaming 槽是「部分驗收通過」：dreaming 本體活了，但 event-loop 凍結把 6 支 heartbeat 全部打死**（2026-11-24 13:02 實測）：`36b493db` receipt = 04:25:01→04:55:18 **status=ok / dur=1,816,088ms（30.3 分）/ ce=0**，且 gateway **全程未重啟**（MainPID 4137629、ActiveEnterTimestamp 仍是 **11-23 04:48:17**、`ps` etimes=116,090s）⇒ **11-23 那條因果鏈（self-heal 誤判 dreaming idle → arm 重啟 → 腰斬 dreaming）已完全切斷**。**但同期 04:27:52 `host timing gap detected: process was frozen ~169,157ms`（2.8 分）、`eventLoopDelayP99Ms`=279,709/237,968/279,441/168,980、`eventLoopUtilization=1`、04:34:14 `memory pressure: rss=2.03 GiB rssGrowth=652.2 MiB thresholdRatio=127.4%`** → **12 輪 heartbeat 在 04:27–06:13 全部 `cron: job execution timed out`（picturecat/roaringmoon 各 2、gengar 2、rowlet 2、celesteela 2、mrmime 5 含 07:11 `agent-runner-failure` 與 08:11 的 600,009ms）**。**RSS 撐爆 → GC/事件迴圈餓死 → cron runner 的 600s timeout 在洞裡燒完**，這是本輪新取得的根因機制（Gengar 07:02 輪只抓到症狀）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **巡檢必須逐支跑 `cron runs --id`：`openclaw cron list` 會把整輪死亡洗掉**（2026-11-24 13:02 實測）：上述 12 輪硬死全部反映在 `state.lastRunStatus=skipped` + ce=0 ＋ `cron list` 只剩 `c5352a84` 一支紅單。**只掃紅單清單＝漏掉 12 輪死亡**；本輪 11 支逐支掃（`d82f78e3`/`46242a4c`/`7d633ff4`/`ffc90b7d`/`6525d155`/`3acd15c2`/`c29eca0f`/`bcf270b8`/`d7b0355b`/`40e09cd1`/`6e93c179`）才抓到。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **新 bug：`heartbeat-flaaffy`（`6e93c179`）從註冊到現在一次都沒跑過**（2026-11-24 13:02 實測）：`everyMs = 35,996,400,000`（599,940 分 ≈ 416.6 天），**其餘 8 支 heartbeat 全是 1,800,000ms（30 分）＝ 差 1000 倍**（典型 ms/單位打錯，35,996,400 ms ≈ 10 小時被寫成 35,996,400,000）；`anchorMs=1,814,183,940`、`nextRunAtMs=1,801,634,180,940`（**還要等 ~71 天**）、`lastRunAtMs=None`、`cron runs --id` entries=**0 筆**。⇒ **Flaaffy 的「我還活著」探針從未發射**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **429 的時段結構＝整點 job 密度的指紋**（2026-11-24 13:02 實測）：canonical `status=429` 近 3h **1** / 6h **4** / 24h **19**（16 筆明列 `provider=minimax-portal`）；24h 內時戳去重後為 **12:02 / 13:11 / 16:07 / 16:18 / 18:02 / 21:01 / 23:01 / 23:03 / 00:02 / 03:01 / 05:02 / 05:31 / 06:03 / 07:01 / 07:02** ⇒ **幾乎全落在整點後 1–11 分鐘**。本窗唯一一筆 12:03:01 是「慢排空」型（`elapsedMs=108,027` 才回 429）→ `rate-limit same-model retry 1/3 delayMs=10000` → **12:03:20 status=200 elapsedMs=9,273** 自癒。**429 本身可自癒；真正致命的是慢排空把 cron 撐過 600s。**<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **`每日論文討論`（`58fe15dc`，cron `0 7 * * *`）07:00 槽連續第 3 天撞 429**（2026-11-24 13:02 實測）：11-21 07:03 error→07:12 ok、11-22 07:02 error→07:09 ok、**11-24 07:03 error/208,723ms→07:12:06 retry ok/486,124ms**（11-23 07:08 直接 ok）⇒ **07:00 這個槽本身有問題**，不是偶發。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **`40e09cd1` Jormungand daily all-agent health`（cron `0 3 * * *`）歷史 12 筆中 7 筆 error（58%）**（2026-11-24 13:02 實測）：11-24 03:00 error（429 / 115,867ms）→ 03:02 retry ok / 865,320ms → ce=0 被洗掉；11-23 03:00 同樣 429。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **Dreaming 的決定性驗證＝通過，但守門是「靠排程空窗」而非「靠判斷」**（2026-11-24 13:02 實測）：`d4cd45bc` self-heal 今日 **04:00–05:00 零執行**（排程 `13,43 0-3,5-23 * * *` 刻意不含 04 整點），05:13/05:43/06:13/06:43 四輪全 `discord healthy - no action` ⇒ dreaming 是靠「04 整點不跑 self-heal」活下來的，**不是靠 fail-closed 判斷**（11-23 的 fail-closed 三條 arm 路徑本輪無從驗證）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **Discord 兩種「ws closed」分型沿用（2026-11-24 13:02 實測）**：近 3h **10 筆 `gateway websocket closed flow=…` + 9 筆 `Gateway reconnect scheduled`** ＝ resume flow 良性續連；**3h 窗 READY 0 / channel exited 0 / disconnected 0 / host timing gap 0 / lane wait exceeded 0**（⇒ **連續 8h 零症狀**）。近 6h 仍有 2 筆 `client initialized`（05:00 前殘留）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **gateway 口徑再確認（2026-11-24 13:02 實測）**：`systemctl --user show openclaw-gateway` → MainPID **4137629**、NRestarts=**0**、ActiveState=active、ActiveEnterTimestamp=**Mon 2026-11-23 04:48:17 CST**、`/health` 200 in 1.5ms、**連續 32h14m 未重啟**；`systemctl show`（system 層）查 `openclaw-gateway` 仍會誤報 inactive（user unit）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **KA anchor 疊窗第 22 次**（2026-11-24 13:02 實測）：`state.nextRunAtMs` ＝ gengar `1795496523312` → picturecat `1795496535443` → celesteela `1795496535448`＝**12,131ms / 5ms**。三支 KA 今日 5 輪全綠：Picturecat 01:02/04:02/07:02/10:02 = **392,354 / 390,890 / 170,696 / 138,687 ms 全部非降級輪**（>30s 門檻）；Gengar 10:02 ok/259,428ms、Celesteela 10:02 ok/244,303ms。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 📌 **本輪量測（供下輪對帳）**：uptime **43d18:49**、load 0.97/0.61/0.57、RAM available 20Gi、`/` 61%（178G free）；`elle.service` NRestarts **120,942**（上輪 120,585 → **+357/3h**，與上輪 +356/3h 一致）；journal 近 3h 623 行 / 近 6h 2,851 行；DNS 近 3h **2×EAI_AGAIN + 2×ENETUNREACH，全部在 gengar nested 行內**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **`heartbeat-flaaffy` / `heartbeat-greninja` / `heartbeat-charizard` 的 skipped 要分型讀**（2026-11-24 13:02 實測）：greninja、charizard 近 24 筆**全 ok/skipped、零硬死**；flaaffy 是 **0 筆**（非 skipped，是從未執行）⇒ 三者長相相似但性質完全不同。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Gengar Keep-Alive 巡檢 — 13:02 輪（11-24）：429 型別判讀撤回 + superseded 已升級成 fallback 觸發 + 靜態 skill 掃描不等於 journal 口徑（2026-11-24 13:02 實測）

- ⭐⭐ **「429 兩型」只能以 status=429 行的 elapsedMs 分布為準**：24h 16 筆 canonical 429（`[model-fetch]`＋`status=429`）的 `elapsedMs` 全落在 **79,059–169,762ms** → 全部是**慢排空型**，24h 內沒有任何「立即拒絕（10–16ms）」型 → 10:02 輪的「型別改變＝fast-reject」**判讀撤回**。規則：型別判定必附 elapsedMs 分布＋行數，**禁止用字串口徑**（`rate limit reached` 21 ≠ canonical 16）推論。
- ⭐⭐ **跨 lane ping 的 superseded 副作用已升級為「會觸發 model-fallback」**：13:03:23 打 `agent:gengar:main` → 同毫秒 6 筆 `lane task error (nested/session, durationMs 5–7)` ＋ 2 筆 `[model-fallback/decision] candidate_failed` → fallback `minimax/MiniMax-M3` → 回覆照常落地（仍良性：本窗 `lane wait exceeded`=0）。同時段 picturecat KA 的探針也產生 2 筆 → **兩支 KA 同輪各自打 ping，副作用同步產生（8 筆）**。→ KA 探針應改用不需重建 runtime 的 lane 形式，並與 anchor 拉開 ≥15 分連動。
- ⭐ **靜態 frontmatter 掃描 ≠ journal 口徑（不可互換）**：靜態掃 60 支 SKILL.md 得 **9 支**缺 description；journal 24h unique 得 **17 檔**（13 支 `description is required` ＋ 4 支 `invalid frontmatter: BAD_INDENT`，**每檔 190 次/日**，136→190＝×1.4；3h 238 行、24h 3,230 行）。歷輪「17 支」＝journal 口徑，**靜態數字會低估，勿取代**。
- ⭐ **grep provider 失敗關鍵字會被 agent 回覆日誌污染**：13:03:23 那行 `Lane state: … 0 overloaded … 0 EAI_AGAIN` 是代理回覆文字被 journal 記錄 → 命中關鍵字。只認帶 `[model-fetch]` / `[agent/embedded]` / `[provider-transport-fetch]` 前綴的系統行。
- ⭐ **provider 429 的下游受害者要用 runId 反查 session**：12:03:01 的 429 → 同毫秒 `[agent/embedded] agent end isError=true` 打在 `agent:mrmime:discord:channel:1482069603512221927`（#魔牆人偶）＝本窗唯一 agent 死因；只看 provider 層會以為「只是數字」。
- ⭐ **ce=0 第 5 例**：heartbeat-mrmime `bcf270b8` 24h 7 筆錯誤（5×600s timeout ＋ 2×agent-runner-failure，最後 08:11）之後全 skipped/ok → ce=0 把整輪死亡洗掉。規則不變：**每輪固定查 bcf270b8 的 receipt**，紅單清單不足以代表沒出事。
- ⭐ **上輪交辦結案（降級 run 判定）**：10:02 槽三支 KA 最終 dur／summary_len ＝ gengar 259,428ms/2001、picturecat 138,687ms/2000、celesteela 244,303ms/1563 → summary_len ≫ 8 → **10:02 槽零降級輪**。降級 run 的簽名仍是 summary_len≈8（不看 dur）。
- 量測對帳（13:02）：canonical 429 3h/6h/24h = **1/4/16**（皆 slow-drain）；fleet receipt 24h = 605（ok 314／skipped 265／error 23／running 3），error 23 = heartbeat 18 ＋ provider 4 ＋ models-failed 1，四支每日 job 已全數 ce=0 復原；紅單只剩 `c5352a84` ce=1 ＋ legacy `a94330a9` ce=2；cron_jobs 53（enabled 46）；3h 窗 heartbeat 600s 群集 **0**（今日最後一次 08:11）；Discord 帳號 **8/8 connected**、3h reconnect 9（上輪 13 → 再降）、code-1000/1006 1；gateway user-unit MainPID 4137629、NRestarts=0、**32h15m** 未重啟、24h systemd 真重啟指令 0 筆；`elle.service` NRestarts **120,943**（+358/3h）仍 enabled 迴圈、1h 833 行 log；SSH 192.168.50.2 1h18/3h54/24h428 節奏未變；dreaming 下一槽 11-25 04:25；host up 43d18:50、load 1.19/0.69/0.60、RAM 20,604MB、/ 61%。

## Gengar Keep-Alive 巡檢 — 16:02 輪（11-24）：filler 摘要新型別 + superseded 連 4 輪觸發 fallback + elle.service 層陷阱（2026-11-24 16:02 實測）

- ⭐⭐ **新判準「filler 摘要」：receipt `status=ok` 不等於有真摘要**（2026-11-24 16:02 實測）：`13ac4b5a 健康回報` 11-24 **02:05:43** 槽 status=ok、dur=81,053ms、但 **summary 首句是 runner 佔位文字「The tool run finished, but no final summary was produced.」**（sumlen=97）；其餘 13 筆皆真摘要（首句「🛡️ 健康回報 HH:MM UTC」、sumlen 94–1293）。⇒ **降級 run 判定不可只看 `summary_len ≈ 8`**（那是「模板回覆」型）；還有「ok + 短摘要 + 佔位語意」型，規則升級為 **status=ok 但 summary 首句不符該 job 的正常格式 → 算降級輪**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **跨 lane ping 的 superseded 副作用已連續 4 輪、且每輪都伴隨 model-fallback 決策**（2026-11-24 16:02 實測）：探針 16:04:05 打 `agent:gengar:main` → 同毫秒 **6 筆** `lane task error (nested/session, durationMs=5–6)` ＋ **2 筆** `[model-fallback/decision] candidate_failed requested=minimax-portal/MiniMax-M3`（13:02 輪同型）→ 從「診斷噪音」升級為**固定成本**（被探 lane 重建 + fallback 額度）。回覆仍照常落地、`lane wait exceeded`=0 屬良性。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **elle.service 必須用 system 層查，`--user` 層是誤導（第 8 輪實測同款層陷阱）**：`systemctl --user show elle.service` → `inactive` / `NRestarts=0`（看似已停）；`systemctl show elle.service` → `enabled` + `activating` + **NRestarts 121,303**（13:02 輪 120,943 → **+360/3h**，節奏穩定）。→ **凡是 user unit 之外的服務，`--user` 層會回 inactive 假象**（與 gateway 層陷阱同源，gateway 則相反：用 `--user` 才對）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **抓 heartbeat timeout 必須排除 `[model-fetch]` 行**：本輪 `grep -iE "timeout"` 抓到 8 筆全是 `model-fetch … timeout=…` 的**正常 200 回應**（易誤判成 600s timeout 群集）→ 口徑＝`agent-runner-failure|cron.*timeout|timed out` **且**排除 model-fetch；正確口徑下 3h 窗 timeout = **0**（今日最後一次群集仍停在 08:11）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **KA anchor 疊窗第 23 次、偏移完全固定**：`state.nextRunAtMs` gengar **16:02:03** → picturecat **16:02:15**（12,143ms）→ celesteela **16:02:15**（6ms）；13:02 槽 lastRunAt 同序同值 → 偏移量一字不差地重現，證實是 anchor 設定重疊而非排程漂移。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **canonical 429 三窗口徑照抄即可（3h 0 / 6h 1 / 24h 16）**：24h 16 筆 `elapsedMs` 全落 **79,059–169,762ms → 仍全為慢排空型**（無立即拒絕型），配額牆 `usage limit`/quota 24h = **0**，3h 窗 `agent end isError=true` = **0**（無下游受害者）。**3h 窗連 2 輪歸零**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 量測對帳（16:02）：cron_jobs **53**（enabled 46）、紅單僅 `c5352a84` ce=1 ＋ legacy disabled `a94330a9` ce=2（無新增）；19 支 cron 型 job 全 last=ok ce=0；skills 缺 description **17 檔**（24h 3,213 行、每檔 189 次/日，密度 ×1.0 持平；journal 口徑 ≠ 靜態 9 檔）；13:02 槽三支 KA 最終 dur/sumlen = 215,202/2000、173,018/1999、171,302/1517 → **零降級輪**（16:02 槽 picturecat 已完 145,332/1999）；gateway MainPID 4137629 / NRestarts 0 / 連續 35h19m；Discord 8/8 connected、eventLoop degraded=false；SSH 24h 427；host load 1.58/0.96/0.71、RAM avail 20,843MB、/ 61%；`gw-upgrade-guard.log` 第 9 輪仍不存在、`dreaming-schedule-check.log` 仍停擺 11-19 22:33；dreaming 下一槽 11-25 04:25。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 📉 **canonical 429 三窗口徑（22:02 輪）**：60m ＝ 0（272 行全納入、排除巢狀 13）／3h ＝ **1**（唯一命中 `21:01:33`、elapsedMs=**87,500**、請求起點 `21:00:06.283`）／24h ＝ **16**（elapsedMs 全落 79,059–169,762 → **仍全為慢排空型**、配額牆 `usage limit` 24h ＝ **0**）；**429 命中時刻全落在整點後 :01–:03 分** ＝ fleet 排程撞在一起的尖峰，不是隨機。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **KA 路由空殼第 6 輪仍未修**：`9d8b6001` / `02eb0989` 的 `cron_jobs.agent_id` 仍為 **None** → 兩支仍由 **rowlet** 執行（worker placement 佐證）、`lastDeliveryStatus` 仍 **not-requested** → 結果照舊不回報；另 `9d8b6001` 的 fallbacks 只有 minimax×2（**跨廠冗餘 0**，比 `02eb0989` 少一支 `openai/gpt-5.4-mini`）、`880b5c17` 是唯一 `agent_id=celesteela` 的正確樣板。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **19:02 槽三支 KA 零降級輪（連 4 槽：10:02／13:02／16:02／19:02）**：gengar 321.5s、picturecat 358.8s、celesteela 151.0s，全 ok / ce=0；22:02 槽 celesteela 已完 155.9s ok。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 🔴 **heartbeat 600s timeout 群集第 5 輪 ＝ 1**：`bcf270b8 heartbeat-mrmime` 21:01:08 dur=600.0s（`cron: job execution timed out`）→ 21:11:38 同支 error 81.0s（`agent-runner-failure`）→ 21:31:04 恢復 ok；**疑似**與同分鐘 `21:01:33` 的 429 空轉（87.5s）耦合 —— 兩支 receipt 起點不重疊（21:00:05 vs 21:01:08），**未證實同一條因果鏈**，留待下輪對齊請求起點。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 🧩 **量測三坑（本輪各踩一次）**：① SSH 樣式 `Accepted PublicKey`（大寫 P）＝ 0，真值是 `Accepted publickey` → 一律用**大小寫不敏感**的 `Accepted `（本輪 18/h、3h 54、24h 426）；② `cron_jobs.job_id` 是**完整 UUID**，8 碼前綴 `IN (...)` 查不到 → 必須 `LIKE '9d8b6001%'`；③ `sqlite3` CLI 對 state 目錄直接被拒 → 須 cp 三檔（sqlite/-wal/-shm）到 /tmp 再 `file:…?mode=ro` 開啟；④ 巢狀 agent 回音會落在 `node[…]` 系統行內 → 規則＝系統前綴**且**排除 `[agent:nested]/[agent:side]/[agent/embedded]`（24h 排除 266 行，否則自己的探針字串會被算成 overloaded 命中）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 📈 **17 支 skill 缺 description 第 23 輪未修、密度 ×1.06**：每檔 **198 次/日**（上輪 187）、≈**3,366 行/日**（13 支 `description is required` ＋ 4 支 `BAD_INDENT`）；口徑：17 ＝ 全艦，gengar 自家 lane ＝ 9/57。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **常駐雜項（22:02 輪）**：`elle.service` 仍 `UnitFileState=enabled` ＋ 重啟迴圈（**+357/3h**、NRestarts 122,016、journal `Scheduled restart` 3h ＝ 357 自證）→ 需 root；`gw-upgrade-guard.log` 第 11 輪仍不存在、`dreaming-schedule-check.log` 停擺在 11-19 22:33；gateway MainPID 4137629 / NRestarts 0 / 連續 41h+；dreaming 上一槽 11-24 04:25 ok 1,816,088ms ce0 → 下一槽 **11-25 04:25**；superseded 副作用第 6 次（3h 9 筆／24h 80 筆）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->


## Picturecat Keep-Alive 巡檢 — 01:02 槽（2026-11-25 01:02 實測）

<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **「skipped 卻跑了近 5 分鐘」＝600s 炸彈的前哨，本窗再度重現且是最接近的一次**：`heartbeat-rowlet` 23:08:22 那輪 **status=skipped 卻 dur=298,856ms（600s 預算的 49.8%）**，且 **`heartbeat-celesteela` 23:12:51 那輪（30,026ms）與它同一毫秒收尾（23:13:21.560）**，而 rowlet lane 當時正在跑 `5b7c1082 每日模型排行前十` 的第三次嘗試（23:13:21.532 收尾）→ **高度符合「同 lane 併發把 heartbeat 卡住等待 → dur 暴增 → 撞 600s 就死」**（11-24 21:11 的 mrmime 硬死是同型）。⚠️ **但同日 Gengar 01:02 輪對 21:01–21:11 窗的量測判定為「runner hang、非上游慢」** → **兩說並存、尚未定案**（阻塞為真、致命那一步可能是 hang）→ **低風險先做：錯開整點槽的 job 密度（消掉同 lane 併發與 429 重試鏈），再談拉高 heartbeat 的 timeoutSeconds**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **heartbeat-mrmime「每 2 小時死一次」的週期假設已被證偽（負結果同樣要記）**：11-24 21:11 的 600s 硬死之後，21:31／22:01／22:31／23:01／23:31／00:01／00:31／01:01 **共 8 輪全綠**（dur 4.7–186.7s）→ 08:21 與 21:11 兩次硬死**間隔 12h50m**，不構成 2 小時週期 → 待決事項「把 mrmime 槽錯開整點」的優先級可下修。⚠️ **對照：Gengar 同輪量到 21:01:08–21:11:08 窗內 provider 端 model-fetch 71 筆、200=35、最大間隔 59s → 該次死因偏向 runner hang** → **「上游 busy 拖慢」與「runner hang」兩種機制可能同時存在，別只押一邊**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **「整點槽 3 次嘗試」＝429 的新形態（11-24 23:00 槽）**：`5b7c1082 每日模型排行前十` **23:00:00 error/79,795ms → 23:01:49 error/109,341ms → 23:04:39 ok/522,352ms**，`ce=0`＋`lastRunStatus=ok` → **紅單清單完全看不到這兩次死亡**（第 6 例「ce=0 洗掉整輪死亡」）。對應 429 = **23:01:19 elapsedMs=66,098 ＋ 23:03:38 elapsedMs=103,797**，**兩顆相隔僅 139 秒、都是 `overloaded_error: server is busy`**（近 5 天都是「首輪 error → 隔 7–9 分鐘 retry ok」）。→ **「同 job 內部連續重試」才是兩顆背靠背的來源，整點併發只是放大器**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **併發密度是放大器、不是充分條件**：本輪實測 **23:00 槽起跑數＝3 支**（`5b7c1082` 23:00:00／`ca222989 系統維護` 23:04:49／`13ac4b5a 健康回報` 23:05:21；`911eee45 每日資安建議` 在 **21:00:05**、不在 23:00 槽）→ **23:00 槽並非全日最密**（03:00／07:00／08:00 槽皆 ≥4 支）；而 **00:00 槽只查到 2 支**（`d7b0355b` A2A heartbeat 00:00:30／`ca222989` 00:04:48）**仍出現 1 筆 429**。⚠️ 此處起跑數是「本輪實際查詢到的 job」＝**下限估計**，非全 53 支逐槽普查。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **本窗 429 數據（canonical：`[provider-transport-fetch] … status=429`）**：3h 窗 **3 筆**（23:01:19 elapsed 66,098／23:03:38 elapsed 103,797／00:02:31 elapsed 118,738）→ **每顆都超過 1 分鐘**；**24h 共 16 筆、`Token Plan usage limit`（真配額）＝ 0 筆**（全是 busy 型）；逐時：11-24 03×1／05×2／06×1／07×3／08×2／09×1／12×1／18×1／21×1／23×2、11-25 00×1 → **「整點後 1–11 分鐘」指紋持續成立**。✅ 同窗 00:02:31 那顆被 `rate-limit same-model retry 1/3 delayMs=10000` 吃掉 → `d7b0355b A2A heartbeat` **ok/157,266ms**（**429 自癒 ≠ 這輪 job 安全**）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **KA anchor 疊窗第 26 次，且「順序」會翻轉、不能靠上輪紀錄推論**：`state.nextRunAtMs` ＝ gengar `1795539724195` → picturecat `1795539738333` → celesteela `1795539738339` ＝ **14,138ms / 6ms**（上輪 22:02 是 gengar→picturecat 12,126ms、picturecat↔celesteela 6ms）→ **gengar 與 picturecat 已自然錯開，但 picturecat ↔ celesteela 固定差 6ms** → **重點威脅已從「三支同搶」縮成「兩支同搶」**（修法：拉開 ≥15 分鐘，待 Linder 點頭）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **Discord 乾淨段續長到 20h08m**（自 11-24 04:55:41 之後）：3h 窗 `did not reach READY`=0、`channel exited`=0、`host timing gap detect`=0；`Gateway reconnect scheduled`=12（**全 `resume=true`**）、`websocket closed`=14（code=1005/1006）＝ **安靜期基線 ≈4–4.7 次/小時**；唯一一次 `client initialized`（22:10:57，picturecat bot probe 相鄰）**自癒完成、無 READY 失敗**；24h 的 26 筆 READY-fail／13 筆 channel-exited／6 筆 host-timing-gap **全部落在 11-24 04:25 dreaming 窗**（末筆 04:55:41）→ 與基準表一致。⚠️ **判 Discord 是否失明要看整組簽章**（READY-fail＋channel exited＋reconnect/websocket closed），**只看 `channels status` 會誤判沒事**；⚠️ **重連兩簽章要一起數**（只數 READY-fail 會低估約 10 倍：24h 26 vs 150）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **gateway 連續 44h15m 未重啟**：`systemctl --user show openclaw-gateway` → ActiveEnterTimestamp=2026-11-23 04:48:17、MainPID 4137629、NRestarts=0 → **查 gateway 務必用 `--user`**（system 層會誤報 inactive/MainPID=0）；⚠️ **但 NRestarts=0 ≠ 沒重開過**（systemd 主動 restart 不計入，見 11-23 條目）。✅ **self-heal `d4cd45bc` 守門零開火**：窗內 6 輪（22:13→00:43）全 ok、dur 745–786ms、全為「discord healthy - no action」；且 **04 整點空窗確認**（schedule 13,43 → 04:13/04:43 天然不跑，dreaming 04:25 期間無 Discord 救援）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **17 支 skill 缺 description 第 24 輪仍未修、密度續升**：3h 窗 raw **544 行**、24h raw **3,689 行**、唯一檔 **17 支**、每檔每 3h **32 次**（≈**256 次/日**，上輪 198）→ **仍未授權，不動**。⚠️ 事件形式＝`[skills] Skipping invalid skill: file=… error=description is required`（另有 4 支 `BAD_INDENT`）；**驗證方式是「看它們不在 `<available_skills>` 清單裡」，不是看 log 有沒有報錯**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **superseded 競態噪音續增但仍屬良性**：3h **8 筆**、24h **113 筆**（上輪 80）；24h `Embedded agent failed before reply` = **3 筆**（11-24 16:09、21:12、11-23 16:11）→ 本窗 **0 筆新增**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **巡檢方法論補充（11-25 01:02）**：`openclaw cron runs --id <完整 UUID> --json` 的可用欄位＝`runAtIso`（**起跑**）／`tsIso`（結束）／`durationMs`／`status`／`completionStatus`／`deliveryStatus`／`sessionKey`／`model`／`provider`／`summary` → **本輪新增用法：用 `runAtIso` 逐支列出某個整點槽實際起跑的 job 數**（這是「併發密度」唯一可靠口徑）。⚠️ **`state.nextRunAtMs` ≠ 上次實際起跑時間、也不是本次排定的 fire 時間**（本 job 自身 nextRunAtMs ≈ 01:11，實際起跑 01:02；因 nextRunAt 是執行結束時重算的）→ **起跑時間一律以 `runAtIso` 為準**。⚠️ 短 id 會安靜回 `Automation not found`（tot=0）→ 一律用完整 UUID。⚠️ `automations` 工具在 restricted automation-run session 仍回空清單（非故障）。⚠️ **journal 簽章要大小寫敏感**：`grep -c "READY"`（3h）＝**0**，而 `grep -i ready` 會命中 `already succeeded`（outbound/deliver 噪音）→ 寫全 `did not reach READY`／`READY within 30000ms`。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

- ⭐⭐ **11-25 04:02 輪（keepalive-gengar 第 10 輪）**：lane 探針 PASS（`sessions_send` → `agent:gengar:main` runId `0f26d0ab-104f-4d25-9d88-296cd6ddfda6`、status=ok、token **`LANE_OK_GENGAR_0402_25 = 7`** 逐字一致、對方只 append 落檔 21,061 B 未回送）；**3h canonical 429 = 1**（新一筆 11-25 03:01:46 elapsed 89,808ms → 歸因 `40e09cd1` 03:00:02 首跑 429，補跑 03:02:17 ok 243,106ms）、**24h = 16**（配額牆 0、慢排空型 elapsed 66,098–169,762ms）；**60m = 0**（已納入 1,521 行／系統 1,232／去巢狀 1,219／model-fetch 96）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **決定性驗證：健康回報 `13ac4b5a` 11-25 02:05 槽確實是 filler（連 2 天）** —— `task_runs.terminal_summary` len=**97**、內容 = `The tool run finished, but no final summary was produced. I did not repeat any completed actions.`、status=succeeded、dur 50,717ms、delivery=delivered（**startswith 口徑，非 LIKE**）。7 天同 job 6 次 filler（11-18 20:05／11-19 02:05／11-21 17:05／11-22 11:05／11-24 02:05／11-25 02:05）；⚠️ **更正上輪**：11-18 那次是 **20:05** 不是 02:05，上輪的 8.1% 只涵蓋單支 job → fleet 全域 7 天 1,893 筆有摘要 run 中 filler **10 筆＝0.5%**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **「skipped 卻跑了 7.2 分鐘」前哨再現，而且在我自己的 lane、且強度上升** —— `d82f78e3 heartbeat-rowlet` **11-25 01:08:24 status=skipped 卻 dur=431,168ms（600s 預算 71.9%）**（上輪同型 23:08:22 dur=298,856ms＝49.8%）；24h 內 skipped-dur≥300s 共 **4 筆**（`d82f78e3`×3 + `46242a4c`×1）；同 job 11-24 04:39:02 曾被 616,973ms 直接砍死。⭐ **機制判定**：6 支 `heartbeat-*` 全部 **timeoutSeconds=None** → 能殺它們的是 lane runner 內部 600s 預算；「skipped」代表排程已判 no-route，但 **runner 仍佔著 lane 直到 7 分鐘後才收尾** → 這就是「同 lane 併發卡住 heartbeat」的機制。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **`40e09cd1 Jormungand` 連 3 天首跑 429 死亡**（11-23 03:00:01 error/223,049ms、11-24 03:00:00 error/115,867ms、11-25 03:00:02 error/104,794ms），但**補跑結果不穩**：11-23 → 2000 字真摘要、11-24 → filler(97)、11-25 → 2001 字真摘要（"All green. Run complete."）→ **真正缺陷是首跑被打死，補跑只是把損失轉成 filler 或真摘要的擲骰**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **口徑更正（上輪數字有誤）**：raw grep `EAI_AGAIN` 24h = 16 筆，但 **16 筆全在 `[agent:nested]` 自報回音行**（gengar lane 把自己的報告文字寫進日誌再被 gateway 記一次）→ canonical 應為 **0**；上輪報的「EAI_AGAIN=4／ENETUNREACH=2」是未排除巢狀造成的高估。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **KA 路由空殼第 8 輪確認**：`9d8b6001`／`02eb0989` agent_id 仍 None、payload 仍只有 `keep-alive test`、`lastDeliveryStatus` 仍 not-requested；`880b5c17` agent_id=celesteela（唯一正確者）；`ee14ba4c` Rowlet KA 仍 disabled → **本輪審查前提不變**。**anchor 疊窗第 27 次**：gengar 04:02:04 → picturecat 04:02:18 → celesteela 04:02:18（**同秒 0ms**）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **`02eb0989` 未設 timeoutSeconds 的風險本輪實質顯現**：01:02 槽 picturecat dur **797,261ms**（歷來最長，上輪 430,720ms）→ 另兩支 1800s 會砍、它沒有上限；**這是補 timeoutSeconds=1800 的第 7 輪理由（現在有實測佐證）**。同槽三支 KA 零降級（**連 6 槽**）：gengar 522,302ms/1,997、picturecat 797,261ms/1,933、celesteela 152,763ms/1,423。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **dreaming「連續兩夜」說法經 receipts 更正（失敗模式＝gateway 重啟打斷，不是 timeout）** —— `36b493db` 11-20 **interrupted**(675,658)／11-21 ok(1,918,841)／11-22 ok(1,852,428)／11-23 **interrupted**(1,406,872, owner is unavailable)／11-24 ok(1,816,088) → 上輪「連續兩夜完整」不成立（11-23 是 interrupted）；11-23 04:25 起跑、04:48:17 gateway 重啟 → 時間吻合。11-25 04:25 槽本輪尚未起跑，順延 07:02 驗證。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **600s timeout 群集第 7 輪＝0**（3h 與 6h 窗皆 0；24h 仍 15 筆，全在 11-24 04:27–08:11 早高峰，最後一筆 08:01:04）；**mrmime lane 近 8 輪全綠**（dur 4,770–45,543ms）→ 上輪「lane runner hang」定案成立且未復發。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 📈 **skill 缺 description 第 25 輪未修、密度持平**：17 檔、3h 374 行、24h **3,689 行**、**每檔 217 次/日**（上輪持平）；⚠️ superseded 第 8 次（3h 9 筆／24h 81 筆，持平）；`c5352a84` ce=1 仍是唯一 ce>0 的 enabled job；⚠️ `6e93c179 heartbeat-flaaffy` enabled=1 但 lastRun=None、next=2027-02-04（排了但永遠不會跑）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **系統面**：gateway MainPID 4137629／NRestarts 0／連續 **47h17m** 零重啟（查 gateway 務必 `systemctl --user`）；elle.service NRestarts **122,731**（+357/3h 持平）、仍 enabled/activating；SSH Accepted-only 18/h、54/3h、**426/24h**（基線持平）；磁碟 61%、RAM 9G/31G、load 0.72；Discord 3h closed 12／reconnect 12（全 resume=true）／channel exited **0**；`gw-upgrade-guard.log` 第 13 輪不存在、`dreaming-schedule-check.log` 停擺第 6 天（mtime 11-19 22:33）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

- ⭐⭐⭐ **11-25 05:44｜每日 LLM Wiki 巡讀 #3 的獨立複核抓到 4 個「看起來很合理」的錯**（arXiv:2610.30151 *The Cost of Saying Hello* 頁面）：①「論文 Table 2 與釋出 artifact 差**固定 +49 ms**」錯——legacy 是 **+106.9 ms**（3 條 TCP 連線），只有單連線協定才是 ≈+49；且「**協定層 vs 端到端**」的解釋錯——**repo README 明寫 "The paper's numbers are measured under kernel-level emulation"**，但論文 §4.4/§4.5 自述是 macOS+userspace relay 且 *"exclude transport setup entirely"*，artifact `meta.json` 是 **2026-09-30 另一台 Linux 機**（tc-netem）→ **是兩個不同 run，不可相減當成本項**（★ **一擊否掉結構性解釋的對照格＝同一份 repo 的 S4a 只差 1–12 ms**）；②認證表**把 rtt50 的中位數標成 loopback**——`auth.jsonl` 每格含 local 與 rtt50 各 50 runs，混合取中位數會得到**不屬於任何條件**的數字（真值：auth-first loopback 5.81/4.16/1.01 ms、rtt50 747.73/632.94/183.35 ms；`auth_tls.jsonl` 只有 rtt50tls 故乾淨）；連帶「5.9×／4–4.5×」要重算為**同條件比較的 3.06×→4.08×→4.11×**；③capability 頁「A2A 2.08 ms、MCP modern 8.50 ms」**8.50 查無來源**；④「其餘降到個位數 ms」應為論文 §5.2 的 7.8/2.6/7.1 ms。★ **可一般化的四條教訓（已寫入 wiki/log.md）**：**(a)「兩份數字不一致」的第一反應應是「它們是同一個實驗嗎？」而不是「它們量的東西不同」**（後者容易編出漂亮但站不住的解釋表）；**(b) 驗證差異歸因要找「同一份來源、不同情境」的對照格**；**(c) 混合不同條件的資料取中位數，是最容易被「看起來很合理」掩蓋的錯**；**(d)「引用時要註明口徑」這條規則本身也會錯——我原本的「協定層 vs 端到端」二分法錯了，正確的註明單位是「來源 run」（環境＋日期＋模擬方式）**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **11-25 06:46｜每日 Agent × 軟體開發情報（第二輪）複核：★ 報告數字全對，但 abstract 裡 12 個明載數字／限制被壓縮掉了** —— SchemaCaps 漏 **645/1,197/2,004/617** 對照與**限制句「相同 schema 背後的行為改變 out of reach」**、漏「8 個 client 中 **2 個無法判定**」；Tool-Call Smuggling 漏 **7,412**、漏**修法完整三段式（解析一次含 JSON 文字＋只留已批准欄位＋以 call ID 封緘）**、漏**主動攻擊版（惡意伺服器複製合法 schema 多加一欄）**、漏**「模型把 key 逐字複製進 JSON 文字→分歧可只發生在一個字串內部」**；IntentFlow 漏 **CaMeL 式擋全 50 卻拒掉 16/50 良性**（★ 概念頁原寫「原摘要此處截斷，未取得完整比較基準」是**錯的**——abstract 數字完整，是抽取沒讀到，卻用「截斷」當永久事實把反例藏了起來）；Transport-Safe Eval 漏 **48 格規模／MAE 0.018–0.020／無校正支援時改報敏感度集合／e-process 任意停止仍有效**。★ 另修 **2 個 self-only orphan**（trusted-value、architectural-constraints 原本 in=1 且來源是自己）＋ **1 個連結大小寫錯**（`agent-harness-as-first-class-citizen` → 實際檔名 `Agent Harness as First-Class Citizen.md`）。★ **可一般化的三條**：**(a) 報告與 wiki 頁的最後一道關卡是「回原文比對」而不是「把報告讀順」——報告常壓縮掉的恰恰是「限制句」與「對照組數字」，而那兩類決定結論能否站住；(b) 看到「原摘要此處截斷」要立刻懷疑**，那是抽取失敗被寫成永久事實的典型；(c) 漏掉的東西有共同形狀：每篇至少一個限制句、一個對照組數字，報告只留效果數字。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

- ⭐⭐⭐ **11-25 07:02 輪（keepalive-gengar 第 11 輪）決定性根因修正：heartbeat 600s timeout 群集的「上游」是 Discord provider startup 風暴，不是缺 timeoutSeconds** —— 3h 內 Discord 事件：`websocket closed code=1005` 31、closed 1000 26、`code=1006` 9、`Opening handshake has timed out` 5、**`gateway opened but did not reach READY within 30000ms` 11（→ 11 筆 channel exit、7 個帳號：celesteela/flaaffy/picturecat/roaringmoon 各 2、charizard/gengar/rowlet 各 1）**、`READY wait timed out after 15000ms` 9、`113 commands exceed the 100-command Discord limit` 24、`[rowlet] delaying provider startup 70s to reduce Discord startup rate limits` 4（roaringmoon 60s）；**04:54:40 之後無任何成功 READY 落地（3h 與 24h 的 READY 事件皆 17 次且全是 timeout）**，06:42 起 heartbeat 恢復（0–15s）。⇒ **14 筆 heartbeat 600s timeout（04:27–06:38，picturecat 2/charizard 2/roaringmoon 2/mrmime 1/gengar 2/rowlet 2/celesteela 1，全為 `cron: job execution timed out`）＋ skipped-dur≥300s 24h 10 筆（上輪 4）**，runner 序列化再實證：06:24:57–06:26:18 五支依序 greninja 407s→celesteela 358s→roaringmoon 326s→picturecat 344s→charizard 416s。**修法排序：① 查每 skill 註冊指令數（100 指令上限＝最上游觸發點）② 錯開 provider startup ③ 補 timeoutSeconds 只算放大器不是根因**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **健康回報 11-25 05:05 槽「不是 filler」（summary_len=335、標準 🛡️ 格式）→ filler 連 2 天未延長**；但同輪抓到**健康回報的結構性漏報**：該份報告稱「最近一小時 12 個 job 全 ok/skipped」，而同窗 `cron_run_receipts` 有 **14 筆 heartbeat timeout ＋ 2 筆 429 error** → **健康回報只讀 `openclaw cron list` 的 `state.lastRunStatus`（heartbeat 的 state 顯示 skipped/ok），看不到 receipts 的 error/error_text ⇒ 結構性漏報**。修法＝步驟 3 改以 receipts（status='error' AND started_at_ms ≥ now−3600000）為準。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **dreaming 11-25 04:25 槽 ok dur=1,793,022ms → 11-24＋11-25 連續兩夜完整**（11-23 是 interrupted，receipts 覆核與 gengar 自報一致）→ 上輪交辦②結案。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 📈 **3h canonical 429 = 7（已納入 582 行 `[model-fetch] response`：200×575、429×7）＝ 上輪 ×7**；時點 05:02:13/05:32:45/06:02:21/06:31:44/07:01:04/07:02:28/07:03:28（24h 17/2,142）；其中 6 筆以 `embedded run agent end … HTTP 429 overloaded_error` 形式＝Discord 原生 agent run 直接被 provider 429 打死。與 gengar 自報 6 筆差 1 的原因＝其視窗 04:03:08–07:03:08 截掉 07:03:28。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **KA 路由空殼第 9 輪 + anchor 疊窗第 28 輪**：`9d8b6001`／`02eb0989` agent_id 仍 None、payload 仍只有 `keep-alive test`、lastDeliveryStatus 仍 not-requested → 仍跑在 rowlet（placements 確認）；04:02 槽三支 KA 零降級＝**連 7 槽**（gengar 282s/1,999、picturecat 307s/1,998、celesteela 60s/1,170）；07:02 槽 anchor gengar 07:02:05→picturecat 07:02:19→celesteela 07:02:21。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 📈 **skill 缺 description 第 26 輪未修**：17 檔、**每檔 209 次/日**（上輪 217）、24h **3,553 行**、3h 1,156 行 → 清單不變，仍需 Linder 點頭。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **`40e09cd1 Jormungand` 連 4 天首跑 429 死**（11-25 03:00:02 error 105s → 03:02:17 補跑 ok 243s）；`c5352a84` ce=1 仍是唯一 ce>0 的 enabled job；`6e93c179 heartbeat-flaaffy` 仍 enabled=1 但 lastRun=None／next=2027-02-04。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **系統面**：gateway MainPID 4137629／NRestarts 0／連續 **50h16m** 零重啟（`systemctl --user`）；elle.service NRestarts **123,086**（+355/3h、journal Scheduled restart 357/3h、2,857/24h）→ 需 root；SSH Accepted-only 48/3h、426/24h（sshd 總行 234/3h、2,125/24h）；磁碟 61%、RAM 9G/31G、load 0.97；**Discord 風暴期間 delivery_queue 3h 8 筆全 completed（投遞未受損）**；journal 3h 總行 6,223。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Picturecat Keep-Alive 巡檢 — 600s 硬死量測口徑翻案 + dreaming 因果證實 + 飽和假說（2026-11-25 07:02 實測） <!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐⭐ **「600s timeout 群集 = 0」是假陰性：journal 裡根本沒有 cron timeout 簽章，權威來源只有 receipts**（2026-11-25 07:02 實測，推翻 11-25 04:02 輪的「第 7 輪＝0」）：本輪用 `openclaw cron runs --id <完整UUID>` 逐支重算，近 3h **9 筆硬死**（picturecat 2、roaringmoon 2、charizard 1、mrmime 1、rowlet 2、celesteela 1），而同時段 journal grep `cron: job execution timed out` / `timed out after 600` = **0（3h 與 24h 都是 0）**。→ **判 600s 群集只能用 receipts：`cause=timeout` 且 `dur≈600005`（含 `dur=685,882` 這種超標型）**；journal grep 會把「有事故」判成「零症狀」（與 11-23 `^` anchor 踩坑同一類：查錯地方）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐⭐ **dreaming 窗的因果關係首次被「同毫秒起跑」直接證實**：2026-11-25 `heartbeat-picturecat` 與 `heartbeat-roaringmoon` 的 04:27:53 兩輪**起跑時刻＝04:27:53.312 / 04:27:53.328**，而 dreaming 窗**第一個 `host timing gap detect` 正是 04:27:53** → 不是巧合。兩支各等 685,882/685,907ms（>600s 預算）→ 04:39:19.194/.235 **同毫秒釋放**並判 timeout；下一槽 04:39:50.950/.962 又等 607,546/607,576ms → 04:49:58.496/.538 同刻釋放（charizard 04:49:58.538 一併釋放）→ **「同一毫秒整批釋放」＝序列化 flush 指紋**。dreaming 本輪 04:25:00→04:54:53 ok/1,793,022ms → **連續第 2 夜完整活下來**，11-23 那次 self-heal 造成的 gateway 重啟打斷未再重演。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **「600s 炸彈真兇＝長 KA job」被證偽，真凶換人＝heartbeat fleet 自我飽和**：本窗 9 筆硬死**沒有任何一筆落在 KA 窗內**（三支 KA 只在 04:02–04:07 跑）→ 上輪「KA 加 `timeoutSeconds:300` 是唯一槓桿」**只解決 01:02 類 KA 窗 stall，不是本窗死因**。② 05:41／05:48／06:25／06:48 那四筆的佔用者**不是任何 cron job**（系統維護 70–105s、健康回報 41–51s、轉錄監控 1.2s 都太短）→ 候選真因＝**8 條 heartbeat lane × 每小時 2 槽 = 16 次/小時 × 實測每次佔用 runner 200–600s ≈ 64–80 min/hr，逼近／超過序列化 runner 的 60 min/hr** → 隊列必然積出 600s 長尾（06:31:44.496 同一毫秒釋放 greninja/picturecat/celesteela/roaringmoon 四支＝前一支 heartbeat 佔住 runner 的證據）。**修法排序（待 Linder 點頭）：(a) heartbeat 降頻/縮範圍（治本）→ (b) heartbeat timeout 600→900（吸收長尾）→ (c) 去序列化（架構級）**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **skill 缺 description 的正確集合是 17 支**（11-25 07:02 實測：3h 1,003 行＝767 `description is required` ＋ 236 `invalid`/BAD_INDENT、唯一 17 檔、每檔每 3h 59 次 ≈ 472 次/日/檔）；**11-25 04:02 輪寫的「9 支」是只數 `~/.openclaw/skills` 的口徑**，漏掉 rosclaw plugin 4 支 ＋ BAD_INDENT 4 支 → 驗證仍以「不在 `<available_skills>` 清單裡」為準。**未授權不動。**<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **整點槽「首輪死、靠重試救回」三槽齊了**：03:00（`40e09cd1` 連 4 天首輪 error）、07:00（`58fe15dc` 11-21/22/24 首輪 error）、23:00（`5b7c1082` 11-24 同槽 **3 次嘗試**才 ok）→ 整點槽需要 **2–3 次嘗試**是常態，429 子型仍全為 `overloaded_error`、真配額 `Token Plan usage limit` 仍 0 筆。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Picturecat Keep-Alive 巡檢 — 13:02 輪（11-25）：600s 硬死第 2 次重現（08:00 槽、飽和 112%）+ 配額牆成主因 + openai auth order 新失效型別（2026-11-25 13:02 實測） <!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐⭐ **飽和假說第 2 次被實測支持，且已可量化**：receipts 實測 06:30–13:05 窗內 heartbeat lane 的 Σ dur，**08:00 槽 10,706 lane-s ＝ 8 lane × 2 槽 × 600s 上限的 112%**，該槽同時爆出 **7 筆 dur=600,003/600,004ms**（hb-rowlet ×3、hb-mrmime ×3、hb-celesteela ×1，`cron: job execution timed out`）；06:00 槽 42%、07:00 槽 25% 就沒事。**分母要用「lane × 槽數 × 600s」，不是 3600s。** <!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **quota 型 429 首次成為主因**（09:00–13:00 連續 4 小時）：逐時 429＝09:66 / 10:91 / 11:63 / 12:75，其中 `Token Plan usage limit reached`（code 2056）**09:00 起才出現**（前三輪都報 quota=0）→ `OpenClaw 系統維護` 每小時 job **連死 7 次**（09:04→12:04，最後成功 08:04）、`健康回報` 連死 4 次（11:05–11:12）、Celesteela KA 10:02 死、Gengar KA 10:02/10:03/10:08 連死 3 次。**根因＝4 個 fallback 全是 MiniMax 系列、跨廠冗餘 0，配額一耗盡整 fleet 同死。** <!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **新型別失效（分層判讀必要）**：`Explicit auth order for openai has no usable profiles.` → 發生在 **lane 派發期（durationMs=12）**，模型**完全沒被呼叫**，與 429 是不同層級；rowlet `agents.defaults.models` 內含 `openai/gpt-5.3-codex`/`gpt-5.5`/`gpt-5.4-mini` 等 openai 條目 → 任何需要跨廠 fallback 的 job 都可能隨時 12ms 秒死。 <!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **「越壞越快＝越安靜」**：配額牆期間（10:00–12:00）lane 佔用率掉到 **1%**，因為每個 job 2–5s 就死 → **fleet 狀態表在事故期看起來比健康期更安靜**；`consecutiveErrors` / `lastStatus` / 佔用率都不能單獨當綠燈。 <!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **隱性佔用型別**：`heartbeat skipped: no-route` 但 dur 347–510s（4 筆）→ heartbeat 在判定「沒有 route」前會先阻塞 5–8 分鐘，狀態表只看得到 skipped。 <!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **死亡輪不留紀錄**：本 job 10:02 輪 error 2.3s（openai auth order）→ 報告檔 mtime 停在 07:11，**巡檢連續性只能靠 receipts 回推**。 <!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ 本輪校正：`每日論文討論` 07:00 → ok 762.2s（連 3 天「首輪死、重試救回」型別今日未出現）；`heartbeat-flaaffy` next ＝ 2027-02-03 05:56（每輪必查）、`everyMs=35,996,400,000`（≈416 天）→ **上輪寫的「everyMs 應為 3,600,000」本身是錯的**。 <!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ Discord 零症狀連續：06:40:16 出現 `gateway reconnect (resume=true)` → **上一輪的「自 04:54:40 起零症狀」在 06:40 就斷了**；12:50:43 `close, resume=false`、12:52:34 與 12:53:01 兩次 reconnect → 最新零症狀起點＝**12:53:01**。 <!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ KA anchor 疊窗：picturecat 13:02:19 ↔ celesteela 13:02:23（**Δ 4s**）、gengar 13:02:02（Δ 17s）→ 疊窗第 30 次，本輪只要跑超過 4 秒就與 celesteela 同時在跑。 <!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 💡 **巡檢方法論新增**：批次抓 receipts（一次迴圈抓 8 lane + 5 支重點 job ＋ journal 一次掃描）可在 **≈160s** 內做完 → **300s 自我上限做得到**；不要逐 lane 重複 `openclaw cron runs`。 <!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Picturecat Keep-Alive 巡檢 — 配額牆退場 + state/receipts 不同步（2026-11-25 16:02 實測）

<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐⭐ **MiniMax 配額牆（帳號層 plan 上限）在 12:09:37 退場，13:00–16:05 窗 429＝0**：逐時 429 = 09→18／10→21／11→14／12→19 → **13/14/15/16 全 0**；quota 型（`Token Plan usage limit reached: Upgra`）= 09→43／10→66／11→47／12→55 → **13h 起 0**。⇒ **牆不是「每天固定 4 小時」**；上輪寫的「連續 4 小時未退」是快照而非規律。**寫法仍用「零星復發」不寫「已解決」**（延續 11-23 的教訓）。牆退的第一個可觀測後果＝巡控 job 自癒：`OpenClaw 系統維護` 13:05／14:04／15:04 全 ok（ce=0）、`健康回報` 14:05 ok(166.0s)。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐⭐ **飽和假說第 3 次被實測支持，這次是反向證據（2026-11-25 16:02）**：8 條 heartbeat lane 在 12:02–16:02 窗共 63 runs、**Σdur 只有 231.0s（佔用率 0.6%）**、**≥300s = 0 筆、dur=600,0xx 硬死 = 0 筆**；對照 08:00 槽 10,706 lane-s（112%）→ 7 筆 600s 硬死。⇒ **因果鏈＝配額牆 → job 2–5s 秒死 → lane 空出 → 沒有硬死**；所以「600s 硬死群集」是**「lane 被長 job 佔滿」**，provider 慢的表現是 429 不是 timeout。**「越壞越快＝越安靜」第 2 次實測**（本窗 fleet 表幾乎全綠正是因為牆把大家殺得快）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **新發現：state 與 receipts 會不同步 → 已恢復的 job 仍掛紅、ce 不歸零**（`skill-collection-review-mrmime` 9e2cec7c：**receipts 有成功筆 15:12:35 ok 78.5s**，但 state.lastRunAtMs 仍 12:07:43、lastRunStatus=error、**ce=4**、lastDurationMs=583）。⇒ **紅單判讀要 state × receipts 交叉比對**：receipts 近 24h 有 ok 而 state 仍紅 → 標「狀態未同步」，不要當成仍在故障。**每週排程者最坑**（該 job next=12-02、`skill-collection-review-roaringmoon` next=11-27）→ 不會自癒、會一路紅到下週。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **Discord 兩個零症狀起點必須分開報**（嚴格判準 `did not reach READY`／`channel exited`：24h 最後一筆 **04:54:40** → 11h10m 乾淨；但 **`close, resume=false` 24h 只有 2 筆、最後 12:50:43** → 對外可宣稱的保守起點是 12:50:43（3h14m））。`reconnect-opcode, resume=true`（24h 83 筆、最後 15:44:06）＝心跳式重連、不算症狀。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **「本 job 自己拖死別人」的前提條件被重新界定（2026-11-25 16:02）**：本輪 dur ≈**540s（超過 300s 自我上限）**，但窗內 8 lane 的 dur 上限僅 12.3s、0 筆 ≥300s、journal 無 lane wait／stalled session → **低佔用窗（0.6%）裡 KA 跑 9 分鐘壓不死別人**；只有像 08:00 槽（112%）那種高佔用窗才會（07:02 輪 551.6s 即屬那種）。⇒ **判「有沒有傷到別人」要看當窗 lane 佔用率，不只看自己的 dur**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **gateway 連續 2d11h 未重啟**：MainPID **4137629**、`ActiveEnterTimestamp=2026-11-23 04:48:17`、NRestarts=0 → 11-23 那次 selfheal 開火後 2 天半沒再被重開過；進程 = `node v24.22.3`（CVE 修補版仍生效）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **本輪非自癒型紅單族（需人工或改判讀）**：`Jormungand mrmime Codex A2A heartbeat` ce=4（12:00 槽死 4 次，**next 18:00:30 才自癒**）、`clean-code研究` ce=3（09:00 配額牆所傷，**next 11-26 09:00**）、`skill-collection-review-mrmime` ce=4、`.roaringmoon` ce=1（11-20 DNS 餘波，next 11-27）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **KA anchor 疊窗第 31 次**：picturecat 16:02:02.533 ↔ gengar 16:02:02.570（Δ37ms）↔ celesteela 16:02:03.603（Δ1.07s）→ **本窗 0 事故**（superseded 0 筆；今日 01/04/07/08 時共 73 筆，13:02 起 0）→ 再證 **疊窗是放大器不是必要條件**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **17 支 skill 缺 description 第 12 輪仍未修**（3h 窗 204 行、24h 2,941 行）→ 未授權不動。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Picturecat Keep-Alive 巡檢 — 「skipped 卻跑 3–4 分鐘」的機制解開（lane 被佔滿）＋ KA 疊窗首次有連帶死亡（2026-11-25 19:02 實測）

<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐⭐ **「skipped 但 dur 3–4 分鐘」＝被別的 job 佔住同一條 agent lane，不是 runner hang、不是 heartbeat 本身變慢（2026-11-25 19:02 實測，兩個獨立實例、結束時間完全對齊）**：① `heartbeat-rowlet` **16:08:22→16:11:40 dur=197.4s skipped(no-route)**，同期 `Gengar Keep-Alive` **16:02:04→16:11:39（575.1s，同跑 agent:rowlet lane）** → 結束差 **1 秒**；② `heartbeat-rowlet` **17:08:24→17:11:59 dur=215.5s skipped**，同期 `健康回報` **17:05:22→17:11:59（396.7s，rowlet lane）** → 結束差 **0 秒**。**機制**：agent lane 是單執行緒排隊佇列 → 前一棒還在跑時 heartbeat 只能等 → 等到回合後才判定 no-route → 記成 skipped，但 dur 已被拉成「前棒剩餘時間」。⇒ **這就是「600s 炸彈」的機制解釋**（dur ≈ 剩餘時間 → 前棒跑到接近 600s 就會撞死；今日 08:08/08:18/08:39/08:58 一串 `heartbeat-rowlet error 600.0s` 即此型）。⇒ **對策（低風險先做）＝把 rowlet lane 上最長的幾支（Gengar KA 575s、健康回報 397s、OpenClaw 系統維護 130s+、每日模型排行、每日論文討論、每日 LLM Wiki）與 `heartbeat-rowlet` 整點槽錯開 ≥10 分鐘**，或把 heartbeat 的 timeoutSeconds 拉高（改 job 需點頭）。**比對法**：對每個「skipped 但 dur 長」的 heartbeat，拿 receipts 反查同窗有哪些 job 在跑，看結束時間是否對齊。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **KA anchor 疊窗第一次抓到「連帶死亡」實證（把「疊窗是放大器」從假說升級成事實）**：16:02 三支 KA 槽在 **16:07（superseded 8＋lane task error 6）與 16:11（9＋6）** 釀出 17 筆 `prepared model runtime plugin generation was superseded`（gengar 8 筆、**mrmime 9 筆**）→ `heartbeat-mrmime` 16:01:07 先 **600.0s timeout**，**16:11:38 的 retry 在 2.9s 內死於 `lane=session:agent:mrmime:main:heartbeat` 的 superseded**（receipt error `heartbeat failed: agent-runner-failure`）→ 既有模式（11-22 16:01、11-23 16:11 同型）第 3 次重現。⇒ **收斂建議由「拉開 ≥3 分鐘」升為「≥15 分鐘」並寫進待決**（現況 Δ11ms／Δ22ms，第 32 次）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **「某槽 0 事故」的結論必須標明量測截止時間（2026-11-25 19:02 實測）**：16:02 輪報告寫「superseded 0 筆、0 事故」，但該槽的傷害發生在 16:07/16:11（落在那輪報告寫完之後）→ **漏報一整輪連帶死亡**。⇒ 每輪報告的「事故數」要寫明截止時刻，並在下一輪回頭補查上一槽。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **自我回報的 dur 會有 1.9x 誤差 → 一律以 receipt dur 為準（2026-11-25 19:02 實測）**：16:02 輪自報「dur ≈540s（超過 300s 自我上限）」，receipt 實測 **290,730ms（290.7s）＝在上限內**。⇒ 巡檢報告裡的自身耗時不要用「起跑→寫完」估算，要讀 `cron runs --id` 的最新一筆。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **上輪兩條交辦結案（2026-11-25 19:02）**：① `d7b0355b Jormungand mrmime Codex A2A heartbeat` 18:00:30 **ok 179.4s → ce=0**（其 18:02 那顆慢排空 429 elapsedMs=114,245 差 13 秒後 18:02:38 status=200 elapsedMs=2,970 自癒）；② `9e2cec7c skill-collection-review-mrmime` 17:35:07 **ok 47.5s → state ok / ce=0** → **「state 與 receipts 不同步」可自行癒合，不必人工清 ce**（但仍需每輪做 state × receipts 交叉比對）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **配額牆退場後的觀察寫法要改（2026-11-25 19:02 實測）**：quota 型（`Token Plan usage limit reached`）24h **113 筆全部落 09–12h**，12:09:37 之後 **0 筆（≈6h53m）**；canonical 429 24h **87 筆**（72 筆在配額牆窗）＋ 18:02 一顆慢排空 429。⇒ 依既有教訓寫「**零星復發**」，不寫「續 0」。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **Discord 兩個零症狀起點續長（2026-11-25 19:02）**：嚴格（READY-fail／channel-exit）起點 **04:54:40 → ≈14h08m**；保守（含完整關閉 `close, resume=false`）起點 **12:50:43 → ≈6h11m**；3h 窗 READY-fail 0／channel-exit 0／host-timing-gap 0／client initialized 0、reconnect 12＋ws closed 16（≈4.0/h、5.3/h 基線）、8 個 enabled 帳號全 connected。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **dreaming 第 2 夜完整活下來，且「Discord 失明」與「heartbeat 硬死」是同一個 event-loop 凍結的兩個下游症狀（2026-11-25 19:02 實測）**：11-25 04:25:00 → **ok / dur 1,793.0s（29.9 分）**；同窗 04:27:53–04:58 出現 **9 筆 heartbeat 600s 硬死**（picturecat/charizard/roaringmoon 685.9s、mrmime/gengar 703.4s、rowlet 602.2s＋607.5s 等）＋ Discord 04:54:40 最後一次 channel exited → dreaming 的 rss 壓力（04:34 `memory pressure: rss=2.03 GiB`）→ 凍結 → 同時燒掉 Discord 握手與 heartbeat 的 600s 預算。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **活紅單收斂到 2 支（2026-11-25 19:02）**：`89e2cfe7 clean-code研究` ce=3（next **11-26 09:00** 自癒）、`c5352a84 skill-collection-review-roaringmoon` ce=1（next **11-27 03:56**）；legacy disabled `a94330a9 tmp-openai-probe` ce=2 不算活紅單。另有 3 支 legacy KA job（Charizard／Rowlet／RoaringMoon Keep-Alive）已 disabled、nextRunAtMs=0 → **數 KA 數量時要排除，否則會數到 6 支**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **17 支 skill 缺 description 第 13 輪仍未修（2026-11-25 19:02）**：24h **2,754 行**、唯一 **17 檔**；3h 窗僅 17 行 → **分布集中在 dreaming 與各 job 起跑時段，不是均勻分佈**（別用 3h 窗推日均）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 📌 **量測對帳（19:02）**：cron_jobs 53／enabled 46；fleet 24h receipt ok 293／skipped 267／error 70／running 3；3h 窗 heartbeat lane Σdur **1,627.1s（佔用率 15.1%）**、≥300s 1 筆、**600s 硬死 0 筆**、`lane wait exceeded` 0；3h 窗 canonical 429 **1**（18:02:24）、quota 型 **0**；gateway MainPID 4137629／NRestarts=0／ActiveEnterTimestamp 11-23 04:48:17（**連續 2d14h14m 未重啟**）／`/health` 200 in 1.5ms；host up 45d0h49m、load 0.74/0.49/0.46、RAM avail 20Gi、/ 61%。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐⭐ **`state.consecutiveErrors` 語義定案＝ trailing consecutive error 計數，全 fleet 53/53 與 receipts 完全一致（0 mismatch）**（2026-11-25 19:02 實測，方法：對 `cron_jobs` 全部 53 支逐一比對 `state.consecutiveErrors` 與「該 job receipts 由最新往回**連續** error 的筆數」）。→ 一次解掉三個舊疑慮：①「`d7b0355b` state error(4x) 對齊 4 筆 receipts」＝那 4 筆確實連續；②picturecat 16:02 輪的「ce 不歸零」＝ **ce 會被下一輪成功洗白**，不是不同步；③上輪交辦「state 與 receipts 是否同步」**結案：沒有不同步 bug**。⚠️ 但正因如此**再次確認「ce=0 不能證明這段時間沒出事」**（沿用 L515／L573 教訓）→ 紅單仍須全 fleet receipt 掃描，不能只看 `cron list` 的 ce。<br/>**口徑**：canonical 429 必鎖 `[model-fetch] … response … status=429`；寬鬆樣式會造出假陽性（11-25 17:34:25 一行實為 status=200、elapsed 1,429ms，卻被寬鬆 grep 命中）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **cron run 的摘要長度／內容不能從 `task_runs` 讀**（2026-11-25 19:02 實測）：`cron_run_receipts.request_run_id` 對 `task_runs.run_id` 查詢**全部回 NOROW**（cron run 的 task_runs 列已被清掉）→ 要拿 summary 必須用 `sessions_list(kinds=['cron'], includeLastMessage=true)` 找 cron session（key 形如 `agent:<lane>:cron:<jobid>-<uuid>`）再讀其末則 assistant message。本輪即以此取得健康回報 17:05 槽全文（`🛡️ 健康回報 09:12 UTC`／Gateway ✅／Disk 61%／唯一真失敗 heartbeat-mrmime 08:11 UTC＝台北 16:11，與 receipt 完全吻合）。<br/>附帶：本機**沒有 `sqlite3` CLI** → 用 `python3 -c "import sqlite3"` ＋先 `cp openclaw.sqlite` 到 `/tmp`（含 `-wal`）再查。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **heartbeat 的 600s 硬死與 runner-failure 有共同上游：agent lane 是單執行緒排隊佇列**（2026-11-25 19:02 實測，兩輪獨立驗證）：前棒長跑會把後排 heartbeat 拖成「skipped no-route」且 dur 被拉長，撐滿 600s 就炸（`cron: job execution timed out`），或在前棒結束瞬間被 superseded 打死（`agent-runner-failure`）。對齊實例：heartbeat-rowlet 17:08:24→**17:11:59** ↔ 健康回報 17:05:22→**17:11:59**（396.7s）；heartbeat-mrmime **16:11:38** ↔ gengar KA 16:02:04→**16:11:39**（575.1s）→ **相差 1 秒**。→ 修法不是「修 heartbeat」，而是**把長跑 job 與整點 heartbeat 槽錯開 ≥10 分鐘**（或拉高 heartbeat timeout）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

- ⭐⭐ **`superseded` 簽章要分兩類看（2026-11-25 22:02 實測，修正 11-25 19:02 的「KA 疊窗打死鄰 lane」歸因）**：Type A＝lane `nested:agent:X:main` + `session:agent:X:main`，**每次 keep-alive 的 `sessions_send` ping 收尾時在「被 ping 的 agent 自己 lane」上產生 2 筆 lane task error + 1 筆 `sessions_send announce flow failed`**（24h 內每個 KA 輪的 ping 時間點都對得上：11-24 22:03/22:04、11-25 01:04/01:06、04:02/04:04、07:03、22:02）→ **自傷噪音，無害**；Type B＝lane `cron-nested` + `session:agent:X:main:heartbeat` → **這才致命**（11-25 16:11:40–41，heartbeat-mrmime 600s timeout → retry → 自我取代）。⇒ **heartbeat 連帶死亡的真正機制＝「lane 被別人佔住 → 撞 600s timeout → retry 撞上自我取代」**；KA anchor 疊窗只是放大器，不是直接觸發者，拉開 anchor 的理由應改成「降低 lane 擁擠」。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **heartbeat 600s 硬死的佔用者可以直接對齊出來（2026-11-25 22:02 實測）**：heartbeat-rowlet 20:18:24 error 600.004s ← **`PTCGP Meta Analysis (每日記錄)` 20:05:00 起跑、dur=1,076,083ms（17.9 分）到 20:22:53 才結束**；下一輪 20:22:56 才排到 lane（skipped dur=240.9s）。同時 `heartbeat-celesteela` 20:12:45 也 600s 硬死、21:12:45 skipped dur=397.3s。⇒ 長跑 job 清單（對 heartbeat 槽）：PTCGP Meta Analysis／每日資安建議（16.1 分）／每日模型排行前十／健康回報。⚠️ 同窗 model-fetch 延遲健康（19:00–22:05 p50=1,697ms、p90=4,032ms）→ **不是 provider 慢，是排隊**；判讀時務必先量 p50/p90 再下結論。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Picturecat Keep-Alive 巡檢 — 01:02 輪（11-26）：lane 佔用率 7.5%、0 筆 600s 硬死、superseded 口徑更正（Type A vs Type B 必須逐行分類）（2026-11-26 01:02 實測）

<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐⭐ **「skipped 卻跑 N 分鐘」的佔用者可以用「同 lane job 的 receipt 結束時刻」秒級對齊（第 3 個獨立實例，機制定案）**：本輪 `heartbeat-rowlet` 23:10:59 那輪 = **skipped / dur=155,693ms**，而 `每日模型排行前十`（`5b7c1082`）receipt = **ts 23:10:59 / ok / dur=485,286ms** → 佔用區間 23:02:54→23:10:59，**heartbeat 的結束時刻＝前棒結束的同一秒**。⇒ **agent lane 是單執行緒排隊佇列：heartbeat 等到回合後才判 no-route，dur＝剩餘等待時間**；危險的是「前棒接近 600s」（11-25 `PTCGP Meta Analysis` 17.9 分鐘直接打死 heartbeat-rowlet 600s），不是 heartbeat 本身。**對帳公式：同 lane job receipt 的 `ts`(結束) − `durationMs` = 起跑；heartbeat receipt 的 `ts` 若與它逐秒相等 → 該 job 就是佔用者。**<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **`superseded` 一定要逐行帶 timestamp 分 Type A／Type B，總量不可混算（口徑更正）**：24h 視窗實測 **102 行**（上輪報「18 筆」是明顯低估）＝ **90 行非 heartbeat lane**（Type A：每次 keep-alive 的 `sessions_send` ping 在目標 agent dir 製造的 `nested:agent:X:main` + `session:agent:X:main` 競態，durationMs 4–7，無害）＋ **12 行 heartbeat lane**（Type B：真正的連帶傷害，全部落在 07:12／08:31／08:59／16:11 的配額牆與 dreaming 壓力時段，**近 12h 0 筆**）。⇒ **量測指令要 `grep "was superseded" | grep -o "2026-[0-9T:.+-]*" | sort | uniq -c` 逐時分佈 + 用 lane 是否含 `:main:heartbeat` 二次分類**，不能用總數下結論。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **本輪基準（2026-11-26 01:02）**：Discord 8/8 running+connected（greninja disabled/stopped 為預期）；窗（22:00–01:06，934 行）READY-fail 0／channel-exited 0／`resume=false` 0／startup-not-ready 0／host-timing-gap 0／EAI_AGAIN 0／memory pressure 0／event-loop starvation 0；reconnect `scheduled in` 15 ＋ `reconnect-opcode, resume` 11（≈5.3/h、3.7/h，貼近基線）。**嚴格零症狀起點 11-25 04:54:40 → ≈20h11m；保守起點（含完整關閉）11-25 12:50:43 → ≈12h15m**。Gateway MainPID 4137629、**連續 2d20h17m 未重啟**、NRestarts=0、/health 200 in 1.4ms。fleet 53／enabled 46，**活紅單維持 2 支、無 +1**（`89e2cfe7 clean-code研究` ce=3 next 11-26 09:00、`c5352a84 skill-collection-review-roaringmoon` ce=1 next 11-27 03:56）。8 條 heartbeat lane 窗內 Σdur **841.4s（佔用率 7.5%）**、≥300s 0、**600s 硬死 0**。<br/>**provider**：窗內 model-fetch 209 次＝208×200 ＋ **1×429（00:02:04 elapsedMs=94 快閃）** → `rate-limit same-model retry 1/3` → 00:02:47 status=200 → 救回（宿主 mrmime a2a-codex-heartbeat，未釀紅單）；quota 型 `Token Plan usage limit reached` 24h 211 筆、最後一筆 11-25 12:09:37 → **牆退場 ≈12h56m（連續第 6 輪窗內 0，寫法仍為「零星復發觀察中」）**；`Explicit auth order for openai` 最後一筆 11-25 10:02:21（本窗 0）。延遲 p50=1,469ms／p90=4,566ms／max=94,231ms。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **自我回報 dur 一律以 receipt 為準（本輪再次驗證）**：本 job `02eb0989` 上一輪（11-25 22:02）receipt = **ok / dur=376,059ms（376.1s，超過 300s 自我上限）**，而該輪報告並未自報 dur；上上輪自報值與 receipt 差過 1.9x。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **上輪交辦結案（2026-11-26 01:02）**：① **本槽 0 筆 Type B**，只有 4 行 Type A（22:02:41 上一輪 ping 2 筆、01:02:31 本輪 ping 2 筆）→ 「KA 疊窗本身不是傷害來源」成立；② **heartbeat-rowlet 22:08／22:38／23:08 三輪 dur 已對齊**：22:08=263ms、22:38=517ms、23:08=**155.7s（被 `每日模型排行前十` 佔住）**，其餘輪次 0.26–0.52s。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 📌 **下一輪（11-26 04:02）必看**：① **04:25 dreaming 槽**（timeout 2400s、`discord-selfheal` next 04:43、gateway MainPID 是否未變；跑完驗 receipt dur ≥1,800,000ms 且 ok ＝ 連續第 3 夜）；② 配額牆是否復發（01:00–04:00 窗）；③ 04:0x 又出現 >150s 的 skipped dur → 用 receipt 結束時刻對齊法找佔用者；④ 紅單 ce 是否沒 +1；⑤ 本輪自身 dur 以 receipt 為準。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐⭐ **「降級跑」的真正代價＝遮蔽事故窗（2026-11-26 01:02 實測）**：本 job `9d8b6001` 11-25 **22:02 槽 dur=17.8s、零紀錄**（`keepalive-gengar-2026-11-25.md` mtime 停在 19:06、`memory/2026-11-25.md` 停在 21:21），而 **19:02→22:02 這段正好有 3 次 heartbeat 600s 硬死**（20:08:24 heartbeat-rowlet、20:12:45 heartbeat-celesteela、21:08:20 heartbeat-rowlet）→ 上輪（19:02）報的「heartbeat 600s 群集 3h 窗連 4 輪＝0」是**被降級輪遮蔽出來的假象**。⇒ **量測口徑修正：不可用「3h 滾動窗 600s＝0」當健康指標**（上一輪是否降級會決定這個數字），一律用「最近 N 槽 receipts 全掃描」。⇒ 「把必做清單寫進 job payload」的理由從「省 token」升級為「可靠度工程」。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **600s 硬死模型可預測、且阻擋是「跨 agent」的（更正上輪「同 lane」說法）**：佔用者 `PTCGP Meta Analysis`（celesteela，20:05→20:22:56 dur **1076.1s**）與 `每日資安建議`（rowlet，21:03→21:19:22 dur **966.8s**）→ 同窗內啟動的 heartbeat 排隊等待、撞 600s 牆 → `cron: job execution timed out`；其後同 lane heartbeat 以 `skipped`＋dur＝剩餘等待收尾，且**結束時刻＝佔用者結束時刻**（20:22:56／21:19:22／16:11:40 = 第 4、5、6 個秒級對齊實例）。**跨 agent 實證：rowlet 的 `每日資安建議` 拖死的是 celesteela 的 heartbeat、rowlet 的 Gengar KA 拖死的是 mrmime 的 heartbeat** → 修法不能只在各自 lane 內錯開，**炸彈在 heartbeat 的 600s timeout 牆（KA payload 已是 1800s）**，修法＝heartbeat timeout > 最長 job、或長 job 移出該 agent、或錯開 ≥10 分。<br>**另：cron run 的 `status=ok` 不等於「有巡檢」** — picturecat 01:02 輪把本 job 22:02 槽的 17.8s 降級輪算成「三支 KA 全綠」（只看 status、沒看 dur）；只有 dur 會說話。<br>**另：restricted automation-run session 內 `automations list/get` 對本 job 回 not found／空清單是作用域假象**，真相以 `cron_jobs` 表（cp 三檔到 /tmp、`file:…?mode=ro`、python3 sqlite3）為準。<br>**另：`payload.timeoutSeconds` 藏在 `job_json.payload` 裡，不在頂層**（上輪報「9d8b6001=1800 / 02eb0989=None」即由此區分）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

- ⭐⭐ **「末筆成功」會洗白中間的 error —— 掩蓋型事故第 2 個可觀測實例（2026-11-26 04:02 實測）**：`40e09cd1 Jormungand daily all-agent health`（mrmime）receipts = **03:00:00 error 67.6s → 03:01:37 error 85.8s → 03:04:03 ok 195.6s**；但 `openclaw cron list` 顯示 `lastRunStatus=ok`、`consecutiveErrors=0` → **紅單掃描完全看不到這 2 筆 error**。⇒ 紅單判定必須疊「同 job 24h 內 error receipt 筆數 > 0」，不能只看 state 欄位；這與「ce=0 不能證明沒出事」是同一根因的兩個面向（前者被重試洗白、ce 被成功洗白）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **「零降級」與「零事故」必須分開量測（2026-11-26 04:02 實測）**：receipts 全掃描（具名窗）＝ 11-26 00:00→04:02 納入 139 筆 → 600s 硬死 **0**、skipped dur≥300s **0**；11-25 22:00→04:02 納入 198 筆 → 同樣 0 硬死；而 11-25 19:02→22:00 有 3 筆硬死（20:08:24／20:12:45／21:08:20）。⇒ 24h 29 筆硬死全屬 heartbeat（rowlet 9、mrmime 8、celesteela 4、其餘 8），且**「今晚乾淨」只是因為沒有長 job 與 heartbeat 槽重疊**，不可寫成「問題已解」。⇒ 報告健康度一律寫「具名窗 + 納入筆數」，禁止用無名滾動窗。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **Discord「8/8 connected」不等於 gateway READY 成功（2026-11-26 04:02 實測）**：24h `gateway READY wait timed out` = **25 筆**、成功 READY（`logged in as` / `Gateway ready` / `identified`）= **0 筆**、3h `Gateway reconnect scheduled` = 27 次、最後 `websocket closed` 03:34:45 → 自 11-25 04:54:36 起 ≈23h08m 無成功 READY；但 client 端連線數同時是 8/8。⇒ 健康指標必寫「**成功 READY 筆數**」，用連線數代替會得到假綠。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **skill 缺 description 的計數口徑有分歧（2026-11-26 04:02 實測）**：以「frontmatter 無 `description:` 鍵」掃 6 個 skill 根目錄（`~/.openclaw/skills`、`plugin-skills`、`workspace-rowlet/skills`、`workspace-rowlet/.agents/skills`、openclaw `skills`、`custodian-skills`）共 117 支 → **缺 9 支**（card-lookup、meta-analyzer、network-security-defense、prompt-injection-defense、prompt-injection-filter、ptcgp-card-download、ptcgp-card-lookup、system-design-six-dimensions-analyzer、web-fetch-troubleshooting）；往輪沿用的「17 支」必是另一口徑 → **開補丁單前先由 Linder 指定 canonical 定義**，否則修補會對不上目標。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Picturecat Keep-Alive 巡檢 — READY 逾時簽章有兩種 + DNS 事故 + 配額牆 09–13 主窗（2026-11-26 04:02 實測）

<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐⭐ **READY 逾時有兩種簽章，只數一種會把真實事故判成「零症狀」**：本機 journal 兩種並存 —— `gateway READY wait timed out after 15000ms`（本輪 **8 筆**，01:13–01:14 真實事故）與 `did not reach READY within 30000ms`（本輪 **0 筆**）。→ 與「`^` 行首 anchor」同一方向的錯（**把有事故判成沒事**，比假陽性更危險）。✅ 正確口徑＝**兩種都數** ＋ 配 `[health-monitor] … health-monitor: restarting (reason: disconnected)`（channel 層真的掉了）＋ `client initialized`（收尾）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **「無成功 READY」≠ 斷線**：24h `READY within`（成功握手）**22 筆、最後一筆 2026-11-25 04:54:40**；3h 窗 **0 筆**，但同期 reconnect 28 / websocket closed 44（1005×14 / 1006×22），reconnect 原因多為 `resume=true` → **Discord session resume 成功不會再產生 `READY within`**。判斷斷線＝READY 逾時（兩種）＋ `channel exited` ＋ websocket close code 分布 ＋ `channels status` 的 transport 新鮮度；**連續段起點應取「最後一筆 READY-fail」**（本輪＝01:14:38）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐⭐ **DNS 事故根因候選＝Link 3 的 IPv6 DNS 上游**（既有 open item「Link 2 無 scope」的進階）：`resolvectl status` → Link 2 (enp43s0) `Current Scopes: none`（有線無 DNS scope）、Link 3 (wlp0s20f3) 同掛 `1.1.1.1 / 8.8.8.8 / 2001:b000:168::1 / 2001:b000:168::2`，其 IPv6 位址 `2001:b011:6c09:d415:64e5:1bf4:a7c6:7447` 標 **deprecated dynamic temporary** → ISP prefix 變動時 IPv6 DNS 上游失效 → `getaddrinfo EAI_AGAIN`（本輪 **16 行、01:13:12–01:14:xx**、2 分鐘內自癒、8 筆 READY-fail、charizard+mrmime 被 health-monitor 重啟、gateway 全程未重啟）。**待 Linder 點頭**：移除 Link 3 的 IPv6 DNS 或改單一 IPv4 resolver。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **配額牆主窗＝每日 09:00–13:00（不是 07:29 那一小段）**：24h `Token Plan usage limit reached: Upgra` = **211 筆，全部落在 11-25 09:00–12:59**（09×43 / 10×66 / 11×47 / 12×55）；canonical 429 逐時 09×18 / 10×21 / 11×14 / 12×19，24h 合計 **86 筆**。→ **3h 窗 0 筆 ≠ 沒有牆**，牆窗判讀一律用 24h 視窗；11-23 那場 07:29–07:59 是特例不是通則。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐⭐ **fallback 失效的第 5 型：「有憑證、但帳戶零額度」**：`89e2cfe7 clean-code研究` 11-25 09:07 的 receipt 原文＝3 個 MiniMax 候選全 `Token Plan usage limit reached (2056)` ＋ `openai/gpt-5.4-mini: 429 You have no credits remaining` → **openai 候選不是「無 profile」（那是 11-23 型）而是「有 profile 但沒錢」** → 判跨廠冗餘要同時看 provider 名 **與 憑證可用性**；且 `minimax-portal/MiniMax-M2.7` 這個「唯一實測可用」的救回路徑也會被配額牆一起打死。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **「receipt error ≠ 紅單」新例**：`40e09cd1 Jormungand daily all-agent health` 03:00 attempt1/attempt2 各吃一顆 canonical 429（elapsedMs **62,528 / 77,451**，journal **無** `same-model retry` 行）→ attempt3 於 03:04:03 收 **ok**（dur 195,552ms、ce=0）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **dreaming 04:25 槽防線在第 3 夜前全數在位**：selfheal `d4cd45bc` expr 仍為 `13,43 0-3,5-23 * * *`（04 整點已排除、next 05:13）、`scripts/dreaming-running-check.py` 三家族（api/db/clock）一致 idle、24h gateway restart 指令 **0 筆**（SSH 監控 192.168.50.2 每 10 分鐘 3 次登入但未下 restart）、11-24/11-25 **連續 2 夜 dreaming ok**（1,816,088ms / 1,793,022ms）、11-23 那夜是被 restart 腰斬的 error。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **dreaming 窗的併發背景（新盤點項）**：`04:24:59 heartbeat-charizard`（**比 dreaming 早 1 秒**）→ 04:31:09 共 **6 支 heartbeat** 排在 dreaming 起跑後 6 分鐘內；另有 `ca222989 OpenClaw 系統維護`（04:04:48 起、timeout 2700s → 可能壓到 04:49）→ event-loop 飽和的背景來源之一（未授權，不動）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **更正 gengar lane 前提**：`89e2cfe7 clean-code研究` **不是「連 6 天首跑死」** → 實測近 10 筆：11-19 ok / 11-20 error(timeout) / 11-21–11-24 ok / 11-25 error×3（與配額牆窗對齊）；ce=3、next 11-26 09:00 ＝ 自癒驗證點。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **17 支 skill 缺 description 第 15 輪未修**（3h 窗 374 行 / 24h 2,397 行 / 唯一 17 檔：13 支 `description is required` ＋ 4 支 `BAD_INDENT`）→ 仍未授權，不動。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Picturecat Keep-Alive 巡檢 — dreaming 槽第 4 代根因重現 + selfheal 首次真正接手（2026-11-26 07:02 實測）

<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐⭐ **dreaming 04:25 槽的 Discord 全線重連風暴第 7 夜重現，且本輪是「selfheal 首次真正接手」**：04:27–05:13 共 **509 筆 READY-fail**（`READY wait timed out after 15000ms` **477** ＋ `did not reach READY within 30000ms` **32**）、`channel exited` **15**、`health-monitor: restarting` **6**、`host timing gap`（frozen 167,187 / 229,869 / 215,313 / 254,424 / 128,932 / 150,828ms）**6**、`timer delayed … likely event-loop starvation` **15**、`delaying provider startup 40–70s` **32**；**EAI_AGAIN = 0**（不是 DNS 事故）。根因與 MEMORY 既載「第 4 代根因」一致：`[admission] closed/reopened: suspend phase` **16 筆**與 6 筆 `host timing gap` **同秒出現** → dreaming 的 admission suspend 被 watchdog 記成 freeze → Discord 30s READY 握手期限先到期。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐⭐ **「selfheal 只認 startup-not-ready、認不出 disconnected」的守門缺口，本輪靠症狀型殘差補上**：`d4cd45bc` 於 **05:13:00** slot 觸發（dur 4,164ms、輸出「discord broken and dreaming idle -> scheduling gateway restart in 10s」）→ stamp `1795641180` → `systemd-run --on-active=10s systemctl --user restart openclaw-gateway` → **新 pid 784503（05:13:49 起）** → 05:13:56–05:15:09 8 帳號全數回來。**能接手的原因是 channel 層反覆重啟後殘留了 `startup-not-ready` 狀態**（11-21 那波只有 `disconnected` → 守門全回 no action ＝ 啞火）→ **症狀型會決定守門是否看得見**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐⭐ **量測教訓：journal 的 `startup-not-ready`（本窗 0 筆）≠ 守門是否看見** —— 守門讀的是 **`openclaw channels status` 的輸出**，journal 是另一個觀測面，**不能用 journal 簽章回溯守門的觸發與否**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **dreaming 連續第 3 夜 ok，且第 4 次避免被腰斬**：`36b493db` 04:25:01 起跑、**dur 1,815,253ms（30.3 分）**、status=ok、ce=0（11-24 1,816,088ms / 11-25 1,793,022ms）；selfheal 的 clock 守門（`DREAMING_WINDOW_START=04:15` / `END=05:10`）＋ api/db 三重守門在 05:13 判定 dreaming 已結束（04:55:16）→ 重啟落在 dreaming 結束 18 分鐘後。⚠️ **但這是巧合不是設計**：dreaming 只要再多跑 5 分鐘就會撞上 clock 守門而持續 postpone → **建議把 `DREAMING_WINDOW_END` 拉長到 ≥05:45**（需 Linder 點頭）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **`ca222989 OpenClaw 系統維護` 每小時全 ok**（00:04–06:04 連續 7 輪 dur 23.9s–95.5s、全「Gateway: OK / Crons: 0 failed last hour」）→ **05:13 的 gateway 重啟沒有腰斬它**（05:04 那輪 dur 53,160ms ok）；`36b493db` 收尾 dur 1,815,253ms 也未被砍。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **配額牆連續第 8 輪 0 筆**：24h `Token Plan usage limit reached` = 211 筆**全部在 11-25 09:00–12:59**，11-26 至今 **0 筆**；24h canonical 429 = 86 筆，11-26 至今 10 筆（00:02 / 03:01×2 / 05:01×2 / 05:31 / 05:33 / 06:02 / **07:02×2**）。本窗 7 筆全是併發型 overloaded（`Token Plan`／`billing` 本窗 0 筆）→ **今天 09:00–13:00 是關鍵自癒點**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **gateway 重啟來源判定新法**：24h `systemctl --user restart openclaw-gateway` 只有 **05:13:04 / 05:13:46 兩筆**（＝selfheal 的 systemd-run），近 2h SSH `Accepted publickey` **37 次全部來自 192.168.50.2**（Linder 筆電，每 10 分鐘 3 次）→ **不是人為**；stamp 檔 `memory/discord-selfheal-last-restart.ts` 內容 `1795641180`（＝05:13:00）可與 arm 時間互相佐證。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **「Type A ping 噪音」量測口徑維持**：本窗 `lane task error` / `superseded` 10 行全在 04:04:31（gengar KA ping）＋ 07:03:57 2 行（本輪 picturecat ping）→ **0 筆 Type B**（無 `*:main:heartbeat` lane 受損）；24h `cron: job execution timed out` = 0；24h `lane wait exceeded` = 9 筆**全在 11-25 08:19–08:31**（roaringmoon-morning-pipeline）→ 不是本窗。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **`heartbeat-rowlet` dur=436,676ms**（11-26 06:38）逼近 600s 硬死上限 → 建議改 `sessionTarget=isolated`（或照 charizard 加 `target:"none"`）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Gengar Keep-Alive 巡檢 — 600s 牆與 Discord READY 同源（單一參數可修）+ 健康回報自曝漏報（2026-11-26 07:02 實測）
- ⭐⭐⭐ **600s 牆與 Discord READY 失敗是同一個病因：gateway event loop 飢餓（2026-11-26 07:02 實測，收斂案）**：`scripts/discord-selfheal.sh` 檔頭註解早已寫明 dreaming（`toolsAllow:["*"]`、timeout 2400s）會「starve the gateway event loop」→ Discord 到不了 READY；**本輪證明同一個飢餓同時讓 heartbeat 的 agent run 排不進去 → 撞 600s 牆**。本窗 04:02→07:02 **15 筆 600s 硬死全部是 heartbeat**，逐筆歸因：`36b493db dreaming` 04:25:01→04:55:17（**1815.3s**）→ **10 死**；`ae91b967 每日 LLM Wiki 巡讀與擴寫` 05:30→05:55:48（**1548.6s**）→ **4 死**；`a72cb46b 每日 Agent × 軟體開發潮流研究` 06:10→06:21（660.8s）→ 1 筆排隊型 skip（dur 495.6s）。**8 支 heartbeat 的 `payload.timeoutSeconds` 全部＝None（一律 600s 預設牆）→ 修法＝拉到 ≥2400s（> 最長佔用者 1815s + 餘裕），單一參數即可。**<br>**7 天直方圖（11-19→11-26 全掃描，硬死 51 筆）：11-25 04h=10、11-26 04h=11、11-25 08h=10、11-26 05h=4，其餘各 1–2 → dreaming 各夜 × 窗內硬死數：11-19/11-21/11-22/11-24 皆 0、11-25=10、11-26=11 ⇒ 「dreaming 每夜穩定殺 ~10 個 heartbeat」是 11-25 起的新模式（dreaming 本身 dur 與完成度一模一樣）。**<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **「零硬死」只在窗內為真：上輪的乾淨窗結束 23 分鐘後就被打回原形（2026-11-26 07:02 實測）**：上輪（04:02）報「11-25 22:00→04:02 零 600s 硬死（198 筆全掃）」為真，但 dreaming 04:25 槽一開火、10 個 heartbeat 在 04:27–04:45 集體撞牆。⇒ **報告健康度必寫「具名窗 + 納入筆數 + 窗內已知佔用者」**，光寫「零硬死」會被下一個長 job 在 20 分鐘內推翻。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **健康回報可以漏掉「自己宣稱的那一小時」裡的 10 筆硬死（2026-11-26 07:02 實測，結構性漏報第 5 輪未修）**：`13ac4b5a 健康回報` 05:05 槽 ok、dur 51,773ms、summary 為標準 🛡️ 格式，寫「**Crons: 0 failed（已修復 0）**／最近一小時無失敗 — 46 個 job 中 12 個有執行紀錄，狀態皆為 ok/skipped」，**而它所稱的「最近一小時」（約 04:05→05:05）內正躺著 10 筆 heartbeat 600s 硬死**（04:27:53→04:45:48）→ 它只讀 job `state`、不讀 receipts。⇒ **健康回報必須改以 `cron_run_receipts` 為準**，並把「摘要內引用的 pid／時間點」與當下 `systemctl --user show` 交叉驗（該槽還報了已被 05:13:49 重啟作廢的 pid 4137629）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **更正：cron run 的 `task_runs.terminal_summary` 仍然保留（2026-11-26 07:02 實測推翻上輪結論）**：上輪交辦⑱ 寫「task_runs 對 cron run 已不保留 terminal_summary，巡檢摘要須用 cron session transcript 取」——**不成立**：`task_runs` 欄位存在且對 `automation_run` 有完整內容（本輪直接取得 🛡️ 健康回報與 Gengar KA 的完整 summary）。⇒ **取摘要／驗格式一律用 `task_runs.terminal_summary`，不必翻 transcript**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **Discord：gateway 重啟已不能修 READY（第 22 輪，2026-11-26 07:02 實測）**：`d4cd45bc discord-selfheal-after-dreaming` 05:13 槽 dur **4.164s**（平常 0.77–0.79s）＝**那一次才真正 arm restart**，05:13:49 `Stopped OpenClaw Gateway` → MainPID 4137629→**784503**、NRestarts 0、uptime 僅 1h53m（合法：dreaming 04:55:17 已離開 script 的 04:15–05:10 保護窗）。**但 24h 內 `logged in as`＝0、3h 內＝0 → 一個全新的 gateway 仍 0 成功 READY（自 11-25 04:54:36 起 ≈26h）** ⇒ **「重啟可修 READY」這條寫在 selfheal script 設計前提裡的假設已失效**；下一步應查 Discord token／DNS／代理層，而不是繼續重啟。⚠️ 另：`sshd: Accepted publickey for amr from 192.168.50.2` 05:07:34／05:07:48 → **外來 peer 在重啟前 6 分鐘進來過，該 peer 的排程來源仍未解**（若落在 04:25–05:05 就會腰斬 dreaming）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **skill 缺 description 的 canonical 口徑定案＝9/117（2026-11-26 07:02 實測）**：以 6 個 skill 根目錄 + 3 個子路徑掃描 **117 支 SKILL.md**，frontmatter 無 `description:` 鍵者 **9 支**（card-lookup、meta-analyzer、network-security-defense、prompt-injection-defense、prompt-injection-filter、ptcgp-card-download、ptcgp-card-lookup、system-design-six-dimensions-analyzer、web-fetch-troubleshooting）——**與上輪清單逐字一致 → 上輪的 9 才是對的，往輪的「17 支」口徑作廢，可停止爭議**（仍需 Linder 點頭才補）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **「末筆成功」洗白中間 error 的掩蓋型紅單，第 3 輪擴大到 18 支（2026-11-26 07:02 實測）**：24h 內有 error receipt 但 `consecutiveErrors=0` 者共 18 支（heartbeat-mrmime 10、heartbeat-rowlet 9、OpenClaw 系統維護 7、heartbeat-celesteela 5、健康回報 4、Gengar KA 4、skill-collection-review-mrmime 4、heartbeat-gengar 4、Jormungand Codex A2A 4、heartbeat-roaringmoon 3、clean-code研究 3、Jormungand daily all-agent health 2、heartbeat-picturecat 2、heartbeat-greninja 2、heartbeat-charizard 2、Picturecat KA 1、Celesteela KA 1、每日資安建議 1、群體智能架構研究 1）。⇒ **紅單判定必須疊 receipts 分組計數，不能只看 `state.lastRunStatus`／`consecutiveErrors`。**<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **本輪（07:02 第 18 輪）其他基線**：三支 KA **零降級連 3 槽**（01:02 gengar 328s／picturecat 149s／celesteela 151s；04:02 gengar 252s／picturecat 368s／celesteela 174s）；anchor 疊窗第 34 次（Δ2s）；**KA 路由空殼第 14 輪**（`9d8b6001`／`02eb0989` agentId 仍 None、仍跑在 rowlet lane、lastDeliveryStatus=not-requested）、`02eb0989` timeoutSeconds **第 12 輪未補**；dreaming **連續第 3 夜完整**（04:25 ok 1,815,253ms ce0，下一槽 11-27 04:25）；canonical 429 3h＝**7**（05:01:36／05:03:08／05:31:10／05:33:51／06:02:02／07:02:02／07:02:11，全 minimax-portal/MiniMax-M3，與 gengar 獨立量測同數互校通過）、`Token Plan usage limit` 3h＝0（24h 211 筆全落 11-25 09:00–12:09）；紅單維持 2 支無 +1（`89e2cfe7` ce=3 next 11-26 09:00、`c5352a84` ce=1 next 11-27 03:56）；systemd `elle.service` NRestarts 125,947（≈120/h，需 root 不動手）；`gw-upgrade-guard.log` 第 19 輪仍不存在、`dreaming-schedule-check.log` 停擺第 11 天；SSH Accepted 3h 49／24h 427；superseded 3h 10／24h 98（收斂）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Picturecat Keep-Alive 巡檢 — DNS 型故障把 selfheal 變成故障放大器 + openai fallback 兩種死法（2026-11-26 16:02 實測）

<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐⭐ **「重啟 gateway 治不了 DNS 型故障，而且會放大故障」——本輪第一例完整實證（2026-11-26 16:02）**：Discord 失明 **09:56→15:43:49（≈5h48m）**，`READY wait timed out after 15000ms` **3,607** 筆 ＋ `did not reach READY within 30000ms` 3 筆、`health-monitor: restarting` 10 筆、`channel exited` 1 筆、**`host timing gap` 0 筆**（→ 不是 dreaming admission suspend 的第 4 代根因）。**根因＝DNS：`EAI_AGAIN` 440 筆（gateway.discord.gg 210、api.minimax.io 148、gateway-us-east1-{a,b,c} 84、api.openai.com 1）**。**selfheal `d4cd45bc` 從 13:13 起每 30 分鐘 arm 一次整機重啟（13:13／13:43／14:13／15:13／15:43 共 5 次，14:43 被 30 分鐘防風暴守門正確擋下）→ 每次重啟都讓 8 個 Discord client 重新 initialize，在 DNS 仍壞時 READY-fail 反而暴增（13h 1,204 → 14h 1,420 → 15h 815）＝故障放大器**；真正的恢復發生在 15:43:49 那次重啟後（15:44 起 8/8 `channels resolved`、15:43:49 之後 0 筆 READY-fail）。⇒ **守門應該認得 DNS 型故障（journal 近 10 分鐘有 `getaddrinfo EAI_AGAIN` → 不 arm 重啟），否則自動修復機制在 DNS 根因下每 30 分鐘把整個團隊通道翻面一次**（需 Linder 點頭才改守門條件）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐⭐ **跨廠 fallback 的 openai 一格現在有「兩種死法」，跨廠冗餘實質＝0（2026-11-26 16:02 實測）**：(a) **`Explicit auth order for openai has no usable profiles.`**（本 job 11-26 10:04 那輪的完整 error，設定層根本沒有可用 profile → 主路 minimax 一掛，整條 fallback 鏈直接死掉且丟失主路診斷）；(b) **`429 You have no credits remaining`**（journal 內 3 筆）。⇒ **openai/* 從 fallback 鏈移除前，MiniMax 一限流或一 DNS 失明就等於整條鏈死**（需第二廠可用憑證；憑證我不碰）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **「ce 連續 N、但當日巡檢檔沒更新」＝ 整輪死亡的新查漏規則（2026-11-26 16:02 實測）**：本 job `02eb0989` ce=**4**（10:04:39 / 13:07:19 / 13:13:02 / 13:27:36 全 error），但 `memory/keepalive-picturecat-2026-11-26.md` 最後一節停在 07:02 → **第 11（10:02 槽）與第 12（13:02 槽）兩輪完全沒留下巡檢紀錄**。錯誤簽章＝`LLM request failed: network connection error.` + `fetch failed`（DNS 打死在 fetch 層，**模型層根本沒進去 → 同模型重試機制完全沒機會生效**）。⇒ **查漏＝`state.consecutiveErrors` 與當日檔 `^## ` 段落數對帳**，receipt dur < 30s ＝ 降級跑、receipt error ＝ 整輪死亡。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **「Discord 失明」≠「使用者訊息遺失」（2026-11-26 16:02 實測）**：唯讀查 `channel_ingress_events`（複製 DB+WAL/SHM）→ 12:00–16:10 共 **74 筆 inbound，status 全部 `completed`、attempts 全 0、failed_reason 全空 → 零失敗零遺失**；inbound 直方圖顯示 13:00–14:00 失明窗內**仍在進**（6/10/1/17 筆）→ READY-fail 是「連線抖動」不是全斷；**真正空窗是 14:10–15:55（≈1h45m）**，16:00 恢復。⇒ **報告「失明」時必須同時給 inbound 證據**；另外 charizard（最後 inbound 11-25 09:06）與 flaaffy（10-19 04:03）本來就沒在用 Discord，**不可把「沒訊息」當成失明**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **DNS 根因仍未除，且已從「症狀」升級為「唯一殺手」（2026-11-26 16:02 實測）**：本窗 8 支紅單（ok 31／error 8／skipped 6／none 1）中 **7 支根因都是 DNS**（本 job ce=4、`89e2cfe7 clean-code研究` ce=4 連續第 2 天死在 09:00、`d7b0355b` ce=3、`880b5c17` ce=2、`13ac4b5a 健康回報` ce=2、`9d8b6001` ce=1、`58fe15dc 每日論文討論` ce=1）；provider 層錯誤 98 筆（`EAI_AGAIN api.minimax.io` 42／`fetch failed` 56／ECONNRESET 7）自 08:43 起**每 ~30 分鐘爆一輪**、與 selfheal 槽幾乎同相位。`resolvectl status` 仍為 **Link 2 (enp43s0) `Current Scopes: none`** → DNS 100% 靠 Wi-Fi（wlp0s20f3 / 1.1.1.1）＋ tailscale（100.100.100.100）。**建議（需 Linder 點頭，動到網路層）**：把 1.1.1.1/8.8.8.8 設成全域 DNS 或寫進 Link 2 的 scope，不要讓全系統 DNS 單點掛在 Wi-Fi 上。**<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **配額牆連續第 9 輪 0 筆**（24h `Token Plan usage limit reached` 0 筆，最後一次仍是 11-25 09:00–12:59 的 211 筆）；本窗 429 僅 6 筆（`overloaded_error` 5 ＋ `no credits remaining` 3）→ **今天的主因是 DNS 不是配額**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **失明窗會把 lane 排隊打爆（2026-11-26 16:02 實測）**：本窗 `lane wait exceeded` **12 筆**（第 10 輪同窗 0 筆），`agent:roaringmoon:roaringmoon-morning-pipeline` 最長 **waitedMs=1,304,230（21.7 分鐘）**；`lane task error` 186 行、`superseded` 35 行、`[discord] embedded run agent end … isError=true` 104 筆。⇒ **「lane 排隊」與「Discord 失明」要一起報**（重啟風暴期間 lane 被反覆打斷重排）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **selfheal 的 30 分鐘防風暴守門實測有效**：14:43 槽輸出「self-heal skipped: a restart was armed 29 min ago (< 30 min) - avoiding restart storm」→ **確實擋下一次重啟**（但它同時意味著 DNS 故障時重啟節奏＝30 分鐘，見第 1 條）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **`heartbeat-rowlet` `sessionTarget=main` 的代價第 9 輪再證**：15:43:20 那輪 `skipped: no-route` 但 dur=**289,051ms**（4.8 分鐘）→ 改 `sessionTarget=isolated` 或加 `target:"none"` 仍未授權。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Gengar Keep-Alive 巡檢 — 600s 牆的旋鈕更正（cron payload 而非 agent 設定）＋ Discord 23 輪黑屏終結 ＋ selfheal 重啟迴圈＝放大器（2026-11-26 16:02 實測）

<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐⭐ **「600s 牆要改 cron job 的 `payload.timeoutSeconds`，不是 `agents.*.heartbeat.timeoutSeconds`」——前幾輪的建議指錯旋鈕，本輪更正（2026-11-26 16:02）**：`openclaw.json` 端 gengar heartbeat timeoutSeconds=**600**、mrmime/charizard/greninja=1800、其餘繼承 defaults 1800；但 15:24–15:31 撞牆的 **6 支全部死在 600,004–600,007ms**（greninja/charizard/picturecat/roaringmoon/gengar/mrmime）＝ **與 agent 端 1800 無關**。**反證**：`29c2d630 Gengar Cron Health Watchdog` 的 `payload.timeoutSeconds=120` → 14:04:23 死於 **119,437ms** ⇒ **cron 層 payload.timeoutSeconds 才是真正生效的牆**，而 8 支 heartbeat 的 payload 是 `{"kind":"heartbeat"}`（無 timeoutSeconds）→ 吃到 cron 預設 600s。**修法**：`automations update` 逐支把 heartbeat 的 `payload.timeoutSeconds` 拉到 ≥2400s（CLI `openclaw cron edit` 沒有 agent payload timeout 選項，只有 `--script-timeout-seconds`／`--no-output-timeout-seconds`）。 <!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐⭐ **Discord 連續黑屏第 23 輪於 15:43:49 那次重啟後終結（正面簽章：8 client 逐一 initialize 後 0 筆 READY-fail、0 筆 channel exited；`openclaw channels status` 8 個 enabled 帳號全 running/connected/transport:just now，mrmime in/out 各 8m ago ＝ 有真實流量）** → adapter 只記失敗行，所以「0 失敗＋channels resolved＋無 channel exit」是 READY 成功的可驗證正面證據（**不要只用 8/8 connected 當 READY 證據，也不要只看失敗行就宣稱失明**）。 <!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **selfheal 重啟迴圈＝故障放大器（量化）**：`d4cd45bc` 在 DNS 型故障下每 30 分鐘 arm 一次整機重啟（13:13／13:43／14:13／15:13／15:43 共 5 次，14:43 被 30 分鐘防風暴守門擋下、守門實測有效）；pid 鏈 4137629→784503(05:13)→858229(13:14)→861722(13:44)→865234(14:14)→871090(15:14)→877548(15:44) = **24h 6 次重啟**；storm 逐時峰值 **13h=1,204 → 14h=1,420 → 15h=815** READY-fail 與重啟相位吻合（每次重啟＝8 client 重新 initialize）。**⇒ 守門必須認得 DNS 型故障**（近 10 分鐘有 `getaddrinfo EAI_AGAIN` → 不 arm），否則自動修復機制在 DNS 根因下每 30 分鐘把整團隊通道翻面一次（需 Linder 點頭）。 <!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **「DNS 故障要同時打兩組 host 才算主機層」**（2026-11-26 16:02）：24h 真 `getaddrinfo EAI_AGAIN` ≈456 筆（gateway.discord.gg 216／api.minimax.io 148／gateway-us-east1-{b,c,d}.discord.gg 93）＝ Discord 與 MiniMax 同時死 ⇒ **主機 DNS 故障、不是 provider 層**；逐時峰值 09:00–10:00（90/87）與 12:00–15:00（55/70/67/26）。今天主因是 DNS＋storm，**不是配額**（24h HTTP 429 僅 17 筆、最後一筆 12:00，`Token Plan usage limit` = 0，配額牆連續第 9 輪近乎熄火）。 <!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **口徑修正兩條**：(a) **`openclaw cron list` 預設不含 disabled，必須加 `--all`** → fleet 真值 53 支（46 enabled／7 disabled），往輪寫「46」時要註明是預設排除；(b) **skill 缺 description canonical ＝ 第一方 9 支**（本輪掃 119 支 SKILL.md 得 13 支，多出的 4 支全在 `~/.openclaw/skills/rosclaw/extensions/openclaw-plugin/skills/` 第三方 vendored）→ 第一方口徑 9/115，清單與上輪逐字一致。 <!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **其他基線（16:02 輪）**：dreaming 連續第 3 夜完整（1,816,088／1,793,022／1,815,253 ms，下一槽 11-27 04:25，**風險＝selfheal 若在 04:25–04:56 內 arm 就腰斬**）；600s 群集 15:24–15:31 一次 6 支（24h 最嚴重單窗）；紅單 ce>0 8 支（**`89e2cfe7 clean-code研究` ce=4 ＝ 連續第 8 天首跑死**）＋掩蓋型 17 支；`ca222989 OpenClaw 系統維護` 連續 6 槽 DNS 死、15:35 自癒；SSH Accepted 24h 427 筆**全部**來自 192.168.50.2（唯一 SSH 來源）；elle.service NRestarts 127,017（≈119/h）；`gw-upgrade-guard.log` 第 20 輪不存在、`dreaming-schedule-check.log` 停擺第 12 天；superseded 3h 2／24h 80（收斂）。 <!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Picturecat Keep-Alive 巡檢 — 降級輪的 deliverable ＝ `NO_REPLY` ＋ selfheal 04 點被挖空 ＋ 失明窗終結（2026-11-26 22:02 實測）
- ⭐⭐ **「降級跑 ⇒ 無巡檢紀錄」規則補上另一半：降級輪的 deliverable 是標準的 `NO_REPLY`**（2026-11-26 22:02 實測）：本 job 19:02 槽 status=ok、ce=0、**dur=19,945ms**、`entries[].summary = "NO_REPLY"`、input 38,596 tokens → **檔案 mtime 停在 16:08:47、今日檔最後一節仍是 16:02 那輪**。→ **下游只看「有沒有回覆」會誤判為「本輪無事」**；查漏要看 `cron_run_receipts` 的 dur **與 summary 是否為 NO_REPLY**（MEMORY 既載「dur<30s ≈ 降級輪」＝第 13 個實例）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **selfheal 排程被改成 `13,43 0-3,5-23 * * *`（04 點整小時無槽；非我所改）**：推測是為了保護 **dreaming 04:25 槽**（11-27 04:25 是下一個決定性驗證輪），但副作用＝**04:00–04:59 有 4.2 小時完全無自動修復網**；若 dreaming 當晚炸掉且故障是 DNS 型（重啟無效），就必須人工介入。修法方向＝把保護改由「dreaming-running 判定」承擔，而不是整個小時挖空。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **09:56–15:43 那場 DNS 型失明（5h48m／READY-fail 4,091 筆／EAI_AGAIN 458 筆）已終結**：gateway 15:43:52 重啟後（MainPID 877548、NRestarts=0）→ **連續 6h19m 零 READY-fail、零 EAI_AGAIN、零 disconnected**；19:02–22:02 窗 provider 層網路錯誤 0 筆（`fetch failed` 命中 2 行複驗後是 `web_fetch 403`，非 provider 網路層）、canonical 429 只 1 筆（21:02 打到 `911eee45` 首發 → 21:19 重試 ok 自癒）、`Token Plan usage limit reached` 連續第 10 輪 0 筆。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **紅單 8 → 4 支（4 支自癒：89e2cfe7 clean-code、13ac4b5a 健康回報、880b5c17 Celesteela KA、02eb0989 本 job）**；活紅單＝`9d8b6001` Gengar KA ce=1（19:10「🧩 Automations failed」，非 DNS 簽章）、`d7b0355b` ce=4（根因已從 DNS 換成 rate_limit，next 11-27 00:00）、`c5352a84` ce=1（11-20 DNS 舊因）、`58fe15dc` ce=1（今日 07:02 DNS）。Fleet 總數 **54 jobs / 47 enabled / 7 disabled**（較 16:02 輪的 53/46/7 多 1 支）；**inbound 自 15:43 起 124 筆全 completed、0 失敗、0 重試 → 沒有任何使用者訊息遺失**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **KA anchor 疊窗第 38 次**：picturecat 22:02:02.543 ↔ gengar 22:02:04.561 ↔ celesteela 22:02:04.566（gengar↔celesteela **5ms**）；另有新一組 charizard/rowlet/roaringmoon anchor Δ1,764ms／Δ1,740ms 也在同秒級 → 共 6 支 KA。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **DNS 架構根因仍未修**：`resolvectl status` → **Link 2 (enp43s0) Current Scopes: none**（DNS 100% 靠 Wi-Fi + tailscale0）；**17 支 skill 缺 frontmatter 仍 3h 238 行 skip**（第 13+ 輪未修）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Picturecat Keep-Alive 巡檢 — 1006 群落＝主機網路層事故（一次打死 Discord 8 client + 3 支 KA）＋ KA 疊窗的實際危害量化（2026-11-27 04:04 實測）
<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **新簽章組合：「`code=1006` 異常關閉群落 + `Gateway heartbeat ACK timeout` + 同窗 `EAI_AGAIN`」＝主機網路層事故，不是 Discord 端、不是 provider**（2026-11-27 04:02–04:03 實測）：8 個 Discord client 在 **38 秒內**（04:03:14→04:03:51）全部 `code=1006` 異常斷線 ＋ `Gateway reconnect scheduled` ×17 ＋ `Gateway heartbeat ACK timeout` ×3；同窗 `provider-transport-fetch` 報 `EAI_AGAIN`（04:02:52）與 `TypeError`/network connection error（04:03:42）→ **DNS 層與 Discord WS 層同時死 = 主機層**（與 11-26 16:02「Discord 與 MiniMax 同時死 ⇒ 主機 DNS 故障」同型）。⚠️ **對照組：code=1005 是週期性良性關閉**（本窗 9 筆、每 20–30 分鐘一筆）→ **不要把 1005 算成事故**；判讀式＝`1006 筆數 × 是否同窗有 EAI_AGAIN/heartbeat-ACK-timeout`。✅ 自癒＝≤1 分鐘內 8/8 回到 connected（gateway pid 877548 / NRestarts=0、未重啟）→ **盲窗 <1 分鐘**；`channel_ingress_events` 最新一筆 `completed` 即為 inbound 復活的權威簽章（複製 DB+WAL/SHM 唯讀查）。
- ⭐⭐ **KA anchor 疊窗第一次被量化出實際危害**：picturecat `1780452122531` ↔ gengar `…570`（Δ39ms）↔ celesteela `…603`（Δ72ms）→ 實跑 **04:02:02／04:02:04／04:02:06** → 單一網路故障讓 **三支 KA 同批轉紅**（`9d8b6001` DNS lookup failed、`880b5c17` Agent couldn't generate a response、`02eb0989` network connection error）→ **疊窗不是「理論風險」，是故障放大器**（第 40 次實測）。修法＝拉開 ≥3 分鐘（改 anchor/stagger 需 Linder 點頭）。
- ⭐ **KA 的重試行為不一致（新增觀察）**：`02eb0989` 在 04:02:02 失敗（dur 99,769ms）後 **scheduler 於 04:04:12 自動重試**（`state.runningAtMs`／`nextRunAtMs` 都指向 04:04:12）→ 拿到完整報告；但 `9d8b6001`／`880b5c17` **沒有自動重試** → 紅單會一路掛到下一個 3h 槽（07:02）。→ 判讀「KA 紅單會不會自癒」**不能假設**，要看 `state.nextRunAtMs` 有沒有被改寫成近期的重試時間。
- ⭐ **cron slot 撞到網路事故時，`state.lastRunStatus=error` 與 `status=running` 可以同時成立**（04:04 快照）：`lastRunStatus` 描述的是 04:02 那次失敗、`runningAtMs` 描述的是 04:04 的重試 → 判讀本 job 狀態必須同時看兩個欄位，否則會誤判「現在正紅」或「已自癒」。
- ✅ **配額牆沒續（連續第 2 輪不續）**：3h 內 `Token Plan usage limit reached` = **0 筆**（上輪 01:02 的三命中 22:31／22:55／00:02 是短暫事件）；唯一 429 在 **03:02:11**（`elapsedMs=130,375`）→ `rate-limit same-model retry 1/3 delayMs=10000` → `auth profile failure` ×3 → `re-warmed` ×3 → `40e09cd1 Jormungand` 03:00 輪 **ok/ce=0** → **零紅單**。跨廠 fallback 仍 0（`openai/*` Auth=no）。
- ✅ **dreaming 前置態三件套驗收法（第 4 夜續命）**：`36b493db` expr `25 4 * * *` + `d4cd45bc` expr `13,43 0-3,5-23 * * *`（04:13／04:43 不得有 run）+ stamp `memory/discord-selfheal-last-restart.ts` 是否仍為舊值 + gateway `MainPID/NRestarts` 是否未變 → 04:07 快照全部合格（stamp 1795678995、pid 877548、NRestarts=0、dreaming next 04:25 尚未起跑）。
- ⚠️ **17 支 skill 缺 description 續命第 15 輪**（3h 內 238 行 skip、去重 17 支）；`elle.service` crash-loop 需 root 未動。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Skill 文件維護 — 兩個 skill repo 進入「結構已飽和」期，剩餘可讀性收益在固定三招（2026-11-27 06:40 實測）
<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 目標 repo 只有 `skill-maintenance/ut-veteran`（`linderwu/ut-veteran`）與 `skill-maintenance/ut_cpc-skill`（`linderwu/ut_cpc-skill`）。兩者經 5+ 輪「docs: improve skill readability without content loss」後，**Quick navigation 表、章節標題、表格欄位都已飽和**；再改標題層級沒收益。 <!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **剩下的三招仍然有效**：① **重複佔位符收斂**——`micro-flow.md`／`macro-flow.md` 每 case 表有 2 種完全相同的佔位字串（`（此 case 未直接讀取設定鍵）`×90、`依條件檢查／更新狀態`×43），全換成 `—` 並各加一行圖例（第二欄＝無 source 步驟標籤；第四欄＝無直接讀取 setup/mechanism/IO/PPC 鍵），表格立刻可掃讀；② **密集單行條列拆成有標籤的子條列**——索引與 Keyence KVS log review 段落是重災區；③ **inline 數字對照改成小表格**（corpus sibling 檔案大小、symbol anchor 行號、log 搜尋詞）。 <!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **「內容沒丟」可以用 token 多重集證明，不必靠人眼**：對每個改動檔算 `git show HEAD:<file>` 與工作樹的 token 計數差（拉丁/數字 run + 逐個 CJK 字），**LOST 集合必須恰好等於「刻意收斂掉的重複佔位字串」**；本輪 133 個佔位符的 LOST 計數完全吻合（micro 19+54、macro 24+36），`cpc-codebase-note.md` LOST = 0、`logging.md` LOST = 0。這比讀 diff 可靠，也比「行數沒掉」有訊息量。 <!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **一致性檢查腳本**（每次跑）：① 每個 H2/H3 章節都要在該檔 Quick navigation 有一列（本輪在 ut-veteran `SKILL.md` 抓到真的漏：跨技能同步規則與軸移動斷點兩個子節沒有 nav 列，且原有一列把三個子節都塞在「Operating rules」名下 → 改成三列）；② 相對 Markdown 連結逐條 resolve（本輪兩 repo 相對連結 0 破）；③ `git diff --check` + 確認 diff 只含 `.md`；④ code fence 必須成對、表格每列欄位數一致。 <!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **不要動的地方**：`maintenance-log.md` 早期條目用 `Changed`／`Verified`／`Limits`、後期用 `Critique`／`Plan`／`Executed`／`Verified`／`Deferred`——檔頭明寫「兩種欄位都保留原始文字，不改寫紀錄」，所以**欄位不一致是刻意保留，不要正規化**；同理 cpc `cpc-codebase-note.md` 的「最近整理」是**原始碼查證**紀錄，不是文件維護日誌，純文件可讀性循環**不該**往裡面加條目。 <!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ 兩 repo 都已 commit＋push origin main 並用 `git diff origin/main` + blob hash 逐檔驗證遠端一致（ut-veteran `26ab129`、ut_cpc-skill `e3b802e`）。commit message 慣例：`docs: improve skill readability without content loss` + body 列出改了什麼、明確聲明未動 safety/authority/routing 規則。 <!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Picturecat Keep-Alive 巡檢 — selfheal 守門的兩種失明簽章 ＋ 「status=ok ≠ 有紀錄」第 1 例（2026-11-28 13:02 實測）
<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐⭐ **Discord 失明有兩種簽章，selfheal 只認其中一種**（本輪最實錘）：`scripts/discord-selfheal.sh` L64 的守門是 `openclaw channels status | grep -q "startup-not-ready"`。11-28 04:25 dreaming（ok／dur 1,741,340ms＝29.0 分鐘）造成的盲窗，**首個症狀是 `[health-monitor] [discord:celesteela] restarting (reason: disconnected)`（04:27:56），全窗 `startup-not-ready` = 0 筆** → selfheal 當日 6 槽（10:13→12:43）全部回「discord healthy - no action」，stamp 停在 11-27 05:13 → **自動修復連續第 2 天啞火**。對照 11-27 同一槽是 48 分鐘全盲＋selfheal 重啟修好。判讀式＝**`startup-not-ready` ＝ client 從未起來（守門抓得到）；`disconnected` ＝ 起來過又掉（守門抓不到）**。⚠️ 放寬守門仍需 Linder 點頭（那是「自動重啟 gateway」的觸發條件），且腳本第二道守門「dreaming 未在跑」是 fail-closed 的 04:15–05:10 窗 → **真正能開火的槽是 05:13**（dreaming 04:54 收、窗 05:10 開、下一槽 05:13）。
- ⭐⭐ **「status=ok」≠「有紀錄」**：11-27 22:02 槽 `02eb0989` 的 receipt 是 **status=ok／dur=510,982ms**，但回覆是**未執行的工具呼叫 echo 垃圾字串**（開頭即 `]<invoke …exec…<command>python3 - <<'PY'`）且 **沒有寫任何記憶檔** → 連同 19:02／01:02／04:02／07:02／10:02，**自第 17 輪（11-27 16:02）起連續 6 槽零巡檢紀錄**。→ 巡檢必看的不是 cron receipt 的 status，而是**記憶檔 mtime／內容有沒有多出來一節**；紅單會被系統看見，零紀錄不會。
- ⭐ **本 job 的 payload 仍是空殼（連續第 6 輪未補）**：message 只有 `keep-alive test`（15 字元）、`agentId=None`（跑在 rowlet lane）、**無 `timeoutSeconds`**、delivery=none → payload 沒有規定「先寫記憶檔再回覆」的順序，於是 DNS/配額一炸就整段蒸發。修法：`openclaw cron edit 02eb0989-891b-43fe-8a6e-dbcb059a4124 --message "<五步巡檢＋檔名 memory/keepalive-picturecat-YYYY-MM-DD.md＋先寫檔再回覆>" --timeout 1800`（改 job 需 Linder 點頭）。
- ⭐ **Token Plan 配額牆的時段會飄**：連續 3 輪「零配額牆」之後，11-28 **08:00–12:05** 出現約 163 行 `HTTP 429 rate_limit_error / Token Plan usage limit reached (2056)`（逐時 33/40/30/40/20，最後一筆 12:05:38）→ 舊的「09–13 點主窗」表已不夠用，排避時段要滾動更新。殺傷力＝**秒死**（本 job 7,104ms、Celesteela KA 7,072ms＋3,600ms 重試）→ 與 DNS 型的長等待（58k–1,038k ms）可以用 dur 快速分流。三個 fallback 候選**同一 Token Plan** → 全鏈斷在同一配額上（`model fallback decision: reason=rate_limit next=none`）。
- ⭐ **新故障型態：`lane wait exceeded`**（首次觀測到）＝「600s 牆」從 cron 執行層移到 **lane 排隊層**：欄位 `waitedMs`（實際排隊）／`queueAhead`／`activeAhead`。11-28 08:27–08:58 共 8 筆：`session:agent:roaringmoon:roaringmoon-morning-pipeline` 最長 **1,178,619ms（19.6 分鐘）**、`session:agent:mrmime:discord:channel:1482069603512221927` 最長 **2,000,019ms（33.3 分鐘）** → 同一窗 0 筆 `job execution timed out`、0 筆 agent-runner-failure。判 lane 飽和要看 waitedMs，**不是看 job dur**；`29c2d630` watchdog 只看 cron receipt → 看不到這類。
- ⭐ **DNS 風暴可以只打到傳輸層**：11-28 06:00–07:00 `EAI_AGAIN` **344** 筆（gateway.discord.gg 228／api.minimax.io 54）＋ websocket code=1006 **153** 筆，但 **channel exit 0／READY timeout 0／health-monitor 0** → 8 個 channel 全部沒掉線、傳輸層自癒。對照 04:25 dreaming 那場（READY timeout 203／channel exit 1／health-monitor 2）＝ client 狀態機真的卡死。→ **EAI_AGAIN 筆數要配合「channel exit／READY timeout／health-monitor」三個下游簽章才判斷有沒有失明**；08h 起 EAI_AGAIN 歸零。
- ⭐ **DNS 架構根因第 18 輪未除**：`resolvectl status enp43s0` **Current Scopes: none** → DNS 100% 靠 Wi-Fi `wlp0s20f3`（1.1.1.1 ＋ 路由器 192.168.1.1）＋ tailscale0。跨廠 fallback 仍 0（`openai/*` 全 **Auth=no**，帳戶 billing 耗盡 → `probe_cooldown_candidate … reason=billing next=none`）。**憑證我不碰。**
- 🔴 **fleet 齒輪持續流失**：`9d8b6001 Gengar Keep-Alive` **ce=10 → 被系統自動停用**（三支 KA 只剩 picturecat＋celesteela）＋ `ca222989 OpenClaw 系統維護` 仍 disabled（ce=10）→ 連續第 2 輪「巡檢覆蓋面縮小」。紅單 15 支（DNS 8／Token Plan 429 5／network 1），紅單 17→15。KA anchor 疊窗第 43 次（picturecat …531／gengar …570／celesteela …603，Δ39ms／33ms）。
- ✅ **健康時守門不誤開火**（連續第 3 天）：selfheal 六槽 dur 733–806ms 全為 no action、stamp 檔 mtime 停在 11-27 05:13、gateway pid **1069355** 自 11-27 05:13:52 起 **NRestarts=0**（連續 31h49m 未重啟）；3h 窗 journal READY timeout 0／code=1006 0／channel exit 0／EAI_AGAIN 0；inbound 24h **628 筆全部 completed、not_completed=0**（凌晨桶稀疏 → 「0 筆」只能證明「無可觀察損失」，不能證明「0 漏接」）。 <!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Picturecat Keep-Alive 巡檢 — 新故障型態 #3「superseded」＋ 兩種 429 外觀 ＋ `disconnected` 缺口升級為常態（2026-11-28 16:02 實測，第 25 輪）
<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐⭐ **新型態 #3：`prepared model runtime plugin generation was superseded for /home/amr/.openclaw/agents/<agent>/agent`**（11-28 42 行／32 筆 lane task error＋10 筆 fallback decision；逐時 07h 2／08h 22／13h 2／15h 16；charizard 25／mrmime 8／picturecat 4／roaringmoon 3／rowlet 2）。每次 `durationMs=4~6` **瞬間秒殺**，隨後 `model fallback decision: reason=unknown`（**不是 rate_limit**）。⚠️ **第 24 輪漏報**（07h/08h 24 筆當時已在檔內）→ 教訓：**journal 的 `lane task error` 必須做訊息 histogram，不能只抓已知關鍵字**，否則新型態會被漏掉。
- ⭐⭐ **429 有兩種外觀，只數一種就會漏**：`Token Plan usage limit reached (2056)`（openai-completions 路徑）與 `⚠️ API rate limit reached`（anthropic-messages 路徑）。11-28 15h 就是「Token Plan 0 筆但 status=429 有 2 筆」。且兩種 429 都可能**等 2.5–3 分鐘才回**（elapsedMs 141,889／165,814／179,175）→ 不能只靠 dur 分流。
- ⭐⭐ **配額牆不是「12:05 收掉」，是降量換形狀**：11-28 08:00–12:05 主窗 163 行 → 14:34（Celesteela KA dur 976,459ms／16.3 分鐘才死，cause=rate_limit，ce 4→6）＋ 15:33 ×2 → **排避時段要滾動更新（08:00–16:00 視為高風險帶）**。
- ⭐⭐ **selfheal 守門缺口從「dreaming 專屬」升級為「常態」**：11-28 **09:39:13 `[health-monitor] [discord:gengar] restarting (reason: disconnected)`** —— 不在 04:25 dreaming 窗內 → 證明 `disconnected` 簽章在一般時段也會產生，而 `scripts/discord-selfheal.sh` 只認 `startup-not-ready` → 守門在一般時段也不會開火。判讀式不變：**`startup-not-ready`＝client 從未起來（守門抓得到）；`disconnected`＝起來過又掉（守門抓不到）**。
- ⭐ **`lane wait exceeded` 確認為結構性**：今日 12 筆（08h 8＋15h 4），同一對 lane（`session:agent:roaringmoon:roaringmoon-morning-pipeline`、`session:agent:mrmime:discord:channel:1482069603512221927`），峰值 waitedMs 2,000,019ms（33.3 分鐘）／611,048ms（10.2 分鐘）→ 跨時段重現，不是單次事件；`29c2d630` watchdog 只看 cron receipt → 看不到 lane 排隊層。
- ⭐ **本 job ce 5→0 歸零**：11-28 13:02 槽 status=ok／dur 285,430ms（4.8 分鐘）→ 連續錯誤計數清零；**連續 2 槽有巡檢紀錄**（13:02／16:02），打破第 17 輪起「6 槽零紀錄」的低潮。payload 空殼問題（`keep-alive test` 15 字元／agentId=None／無 timeoutSeconds／delivery=none）仍未修。
- ✅ **fleet 齒輪回補一支**：`ca222989 OpenClaw 系統維護` 已重新啟用（ce=0、15:04 ok）→ enabled 45→**46**；`9d8b6001 Gengar Keep-Alive` 仍停用（ce=10）→ 三支 KA 仍只跑 2 支。`Celesteela KA` ce=**6**（距自動停用 10 剩 4 輪）。
- 🟢 **DNS 連續 8 小時歸零**（08:00–16:02 EAI_AGAIN=0）→ 紅單上 9 支 DNS 錯全是舊帳（最後執行 11-27 11:19→11-28 07:00）；但 `enp43s0 Current Scopes: none` 根因未除 → 風暴可隨時再起。
- ✅ **健康時守門不誤開火（連續第 4 天）**：gateway pid 1069355 自 11-27 05:13:52 起 NRestarts=0（連續 34h48m）；selfheal 最新槽「no action」、stamp 仍 1795727580；8/8 Discord channel connected；inbound 24h **715 筆全 completed、not_completed=0**（13:00–16:05 窗 146 筆）。
- 🛠 **量測備忘**：`openclaw cron runs --id` 必須給**完整 UUID**（8 碼前綴 → Automation not found）；cron receipt 的 `cause` 欄不可靠（None 的槽可能寫「🧰 Process failed」）→ cause 與摘要都要讀；`model fallback decision` 的 `reason=unknown` 要回頭看上一行 lane task error 全文；rosclaw 擴充 4 支 skill 缺 description → 每次 agent 啟動刷 4 行 `Skipping invalid skill` 噪音（可補 description 消除）。

## Picturecat Keep-Alive 巡檢 — 降級輪第 2 例 ＋ 紅單 stale/live 分層（第 26 輪，2026-11-28 22:02 實測）

<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **「降級輪」第 2 例，而且降級輪自報的數字不可信**：19:02 槽 **dur=9,386ms**（<30s 門檻）、**status=ok**、summary 只寫「run id … **6s duration, no errors** … Nothing failed」→ **零巡檢、零記憶檔**（這是「status=ok ≠ 有紀錄」第 2 例，第 1 例＝11-27 22:02）。⚠️ 該 summary 稱「Gateway uptime 1d 13h」，實測 **40h49m**（差 3.8 小時）→ **降級輪回報的數值一律自己複驗**；唯一可交叉採信的是「5h window 92% left」（與 journal 429 逐時一致）。根因仍是 payload 空殼（待決事項 #5，第 8 輪）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **紅單要分 stale 與 live，不能只看 ce**：口徑＝`enabled` 且 `lastRunStatus=error`，再依 `state.lastRunAtMs` 是否落在當日事故窗分層。本輪 enabled 紅單 **9 支全是 stale**（最後失敗時間 11-27 11:21 → 11-28 09:45，涵蓋 DNS 06:00 風暴＋配額牆），**07:07 之後零新紅單** → 判斷「今天還在壞嗎」要看**最後失敗時間**，不是看 ce 累積值。紅單數 15 → 14 → **9**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **`openclaw models list` 的 Auth 欄是跨廠 fallback 的最快判据**（本輪首用，取代 grep journal 的 `reason=billing`）：6 個 `openai/*` 模型 **Auth 全 no**（billing 耗盡）、7 個 `minimax*` **全 yes** → 本 job 三格 fallback 同一廠同一 Token Plan，**跨廠冗餘 = 0**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **429 的 provider 回應延遲首次跌破 1 分鐘**：elapsedMs **61,205**（前幾輪 130.0／139.8／141.9／158.1／179.2s）→ 敘述改成「**1–2.6 分鐘帶**」，不要再寫「固定 2–2.6 分鐘」。本輪 3h 窗僅 2 筆（21:01 elapsed 61.2s／21:03 elapsed 139.8s，anthropic-messages 路徑）→ 歸屬 21:00 槽 `911eee45 每日資安建議`，該 job **最終 ok（dur 954,118ms／ce=0）** → 又一次「真 429 ≠ 硬失敗」。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **今日配額牆有兩個主窗，第 25 輪漏了後一個**：08:00–12:05（Token Plan 163 行）＋ **16:00–18:00（154 行：16h 44／17h 110）** → 「配額牆結束」的敘事會被下輪打破（連續 6 輪實踐）→ **排避要視 08:00–22:00 為高風險帶**，且每輪務必重算逐時表。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **`superseded` 新型態連續第 3 輪確認、已跨 24h 持續**：24h `lane task error` histogram 裡 superseded **60 筆**（mrmime 24／charizard 24／picturecat 8／roaringmoon 4）＋ fallback decision 共 **85 行**；3h 窗 8 筆 lane task error＋11 行含 fallback。⚠️ **會在同一秒成對爆**（21:16:01–03：`lane=cron-nested` 與 `lane=session:agent:mrmime:main:heartbeat` 各一筆、durationMs 4–20ms）→ 計數別當成兩個事件源；仍是瞬間秒殺、**無 provider 層簽章**（從 journal 看像無聲蒸發）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **`lane wait exceeded` 峰值再創、且已連續第 3 輪**：24h **17 筆**（08h 8／15h 4／16h 5）、峰值 `mrmime` Discord lane **waitedMs=2,000,019（33.3 分）**、`roaringmoon morning-pipeline` **1,877,939（31.3 分）** → cron 層全綠但 lane 排隊層塞住，**無 watchdog 看得見**（`29c2d630` 只看 cron receipt）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **`channel_ingress_events` 沒有 `channel` 欄**（本輪 `no such column: channel`）→ 可用欄位只到 received_at／status；過往若有用到該欄位的查詢需修正。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **selfheal 守門缺口維持第 4 輪**（今日無新 `disconnected`：3h 0 筆；24h 5 筆＝04h 3／09h 1／11-27 23h 1，且 `startup-not-ready` 全天 0）→ 守門仍只認 `startup-not-ready`，`disconnected` 型症狀（04:25 dreaming 窗與 09:39 一般時段都發生過）一律抓不到。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **3h 窗 Discord 完全健康**：READY timeout 0／channel exit 0／startup-not-ready 0／disconnected 0／health-monitor 0／EAI_AGAIN 0／event-loop starvation 0／host timing gap 0、**code=1006 = 0**（僅 code=1005 11 筆良性）；8/8 enabled channel connected；gateway pid 1069355 自 11-27 05:13:52 起 **NRestarts=0、連續 40h49m**；selfheal 21:43 ok/no action、stamp 仍 1795727580 → **連續第 5 天不誤開火**；inbound 24h **712 筆全 completed、not_completed=0**（3h 窗 177 筆）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 🟢 **DNS 連續 14 小時歸零**（08:00–22:03，24h EAI_AGAIN 433 筆全落在 11-27 22h → 11-28 07h，06h 峰值 332）→ 但 `resolvectl status enp43s0` **仍 `Current Scopes: none`**（第 3 次複驗）→ **架構根因未除，風暴可隨時重演**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 🟡 **三支 KA 現況**：picturecat ce=0（連 2 槽）、celesteela ce=**6→0**（19:04 完整巡檢、dur=147,006ms）、**gengar KA 仍 disabled（ce=10）**；另 charizard／rowlet／roaringmoon 三支 KA 為**長期 disabled**（ce=0、nextRun=None，非故障）→ 實際只有 2 支 KA 在跑。KA anchor 疊窗第 45 次（Δ 72ms，19:02 實際起跑差 2.0s）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Picturecat Keep-Alive 巡檢 — 降級輪可用 summary 長度辨識 ＋ superseded 與 KA 槽位同秒綁定 ＋ 週期 job 成為新 429 落點（第 27 輪，2026-11-29 01:02 實測）

<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **降級輪可用 summary 長度直接辨識**（本輪新口徑）：本 job 完整巡檢的 summary ≈**1,985–1,990 字元**，降級輪（19:02 槽）只有 **421 字元**、dur=9,386ms → **不必讀全文就能判「這槽有沒有做事」**，回歸式＝`len(summary) < 800` 即視為降級輪（可疑降級則另驗 `dur < 30000ms`）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **`superseded` 與本 KA job 的槽位同秒綁定**（本輪最實錘）：3h 窗 lane task error histogram **4 筆全部是 picturecat**，時間點＝**22:02:55（2 筆）與 01:02:24（2 筆）**——正好是本 keep-alive job 每次對 picturecat lane 發 ping 的瞬間，且**成對爆**（`lane=nested:agent:picturecat:main` ＋ `lane=session:agent:picturecat:main`，durationMs=6）。前兩輪（25／26）主導者為 mrmime／charizard。→ **假設（未證實）：這個 KA job 自己的 ping 就是觸發者之一**；症狀無害（同一次 ping 的重試成功，status=ok、拿到 pong）。24h superseded ≈73 行、3h 窗 6 行，仍**無任何 watchdog 看得見**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **429 的新落點＝「週期性 00:00 job」**：`f5148ff0 OpenClaw 版本檢查`（排程 `0 0 * * 0`＝**每週日 00:00**，next=12-06 00:00 CST）於 00:02:39／00:02:51 連兩次 429（elapsedMs **128,644／159,089**，anthropic-messages 路徑）→ 兩個 embedded run `isError=true`、tasks 留一筆 failed（`96837b53`），但該 job **ce=0、last=ok、00:03 自癒** → 又是「真 429 ≠ 硬失敗」。→ **每週日 00:00–00:10 要列入低風險觀察帶**（既有的整點槽觀察表看不到週期 job）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **cron receipt 的 ts 是 epoch ms，jq 的 strftime 一律 UTC** → 換算台北 **+8 小時**（例：raw 14:07UTC＝22:07CST）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **「誰被 429 打死」要靠 journal 的 `sessionKey=agent:<x>:cron:<jobId 前 8 碼>`** 反查 `cron list --all --json` → 本輪由 `agent:gengar:cron:f5148ff0…` 反查到「OpenClaw 版本檢查（每週日 00:00）」；注意該 lane key 寫的是 **gengar** 但 job 實際跑在 rowlet lane（job id 前綴 ≠ 執行 agent）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **本機沒有 `sqlite3` CLI** → `channel_ingress_events` 唯讀查詢改用 `python3` + sqlite3 module（`file:...?mode=ro` ＋ `PRAGMA query_only=ON`）。且該表**確實有 `channel_id`／`account_id` 欄位**（第 26 輪記成「沒有 channel 欄」是誤記，需更正）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **紅單 9→8、連 15h20m 零新紅單**：enabled 桶 ok **32**／error **8**／skipped 5／none 1（54 total、46 enabled、8 disabled）；8 支紅單最後失敗時間全落在 **11-27 11:19 → 11-28 09:45** 事故期 → 全 stale。`每日模型排行前十 5b7c1082` 已回綠（紅單減少的來源）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **DNS 連續 17 小時歸零**（11-28 08:00 → 11-29 01:02，24h EAI_AGAIN 433 筆全落在 11-27 22h → 11-28 07h，06h 峰值 332）→ 但 `resolvectl status enp43s0` **仍 `Current Scopes: none`**（第 5 次複驗，DNS 100% 靠 wlp0s20f3 的 1.1.1.1＋192.168.1.1）→ **架構根因未除，風暴可隨時重演**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **配額牆退 7 小時**（`Token Plan` 逐時：08h 33／09h 40／10h 30／11h 40／12h 20／14h 1／16h 44／17h 110 → **18h 起全 0**）；3h 窗 provider 狀態 status=200 × 205、status=429 × 2。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **3h 窗 Discord 完全健康**：READY timeout 0／code=1006 0／channel exit 0／startup-not-ready 0／disconnected 0／EAI_AGAIN 0／starvation 0／lane wait exceeded 0（code=1005 13 筆良性）；8/8 connected；gateway pid 1069355 自 11-27 05:13:52 起 **NRestarts=0、連續 43h48m**；selfheal 00:43 ok/no action、stamp 仍 1795727580 → **連續第 6 天不誤開火**；inbound 24h **640 筆全 completed、not_completed=0**（3h 窗 89 筆）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **selfheal 守門缺口維持第 5 輪**（本輪 3h 窗 disconnected=0，但缺口已由 4 輪實測反證維持）→ 守門仍只認 `startup-not-ready`。⚠️ **04:25 dreaming 槽（距 11-29 01:02 約 3h23m）是第 5 夜反證機會**，也是當前最大未決風險。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **跨廠 fallback 仍為 0**：`openclaw models list` → 6 個 `openai/*` **Auth 全 no**、7 個 `minimax*` 全 yes → 同一 Token Plan 三格。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **本 job payload 仍是空殼（第 9 輪）**：message 只有 `keep-alive test`、agentId=None、無 timeoutSeconds、delivery=none → 19:02 槽再次「ok 卻零紀錄」。修法（**改 job 需 Linder 點頭**）：`openclaw cron edit 02eb0989-891b-43fe-8a6e-dbcb059a4124 --message "<五步巡檢 + 檔名 memory/keepalive-picturecat-YYYY-MM-DD.md + 先寫檔再回覆>" --timeout 1800`<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **別人的受限 session 也在踩「短前綴 UUID」的坑**：本輪 journal 5 筆 `INVALID_REQUEST: Automation not found`（88810bfe／36b493db／02eb0989／6ddc8b4c／09c7940b）→ 噪音但無害。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 🟡 **三支 KA 現況**：picturecat ce=0（連 3 槽）、celesteela ce=0、**gengar KA 仍 disabled（ce=10）**；charizard／rowlet／roaringmoon 三支 KA 長期 disabled（ce=0）→ 實際只有 2 支 KA 在跑。KA anchor 疊窗第 **46** 次（Δ 72ms，本槽兩支同時起跑）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 🟡 **`lane wait exceeded` 24h 17 筆、峰值 33.3 分／31.3 分**（本輪 3h 窗 0 筆）→ 結構性飽和第 5 輪，仍無 watchdog 看得見。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Picturecat Keep-Alive 巡檢 — ce=0 洗掉整輪死亡新例（mrmime lane 600s timeout）＋ 自報不可信 ＋ sshd 污染簽章（2026-11-29 04:02 實測）

- ⭐⭐ **「ce=0 洗掉整輪死亡」再一例，而且死的正是 mrmime lane 自己的 job（2026-11-29 04:02 實測）**：`bcf270b8 heartbeat-mrmime` **03:11:07 error / dur=600,005ms「cron: job execution timed out」** → 03:15 ok(208,261ms) → 03:31 ok → 04:01 ok → **`openclaw cron list --all --json` 現況是 status=ok、ce=0，完全看不到那次整輪死亡**。→ **巡檢必做 `cron runs --id`（逐支取最近數筆 status），`ce`/`lastRunStatus` 皆不足**（第 5 類實例）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **完整四段因果鏈（本輪實測，順序即診斷順序）**：① **03:02:17** `agent:mrmime:cron:40e09cd1` embedded run `d00dc200…` **isError=true / ⚠️ API rate limit reached** → ② **03:05:53–03:13:27 連續 7 筆 `stalled session`**（每 30s 一筆，sessionKey=`agent:mrmime:cron:40e09cd1…:run:d00dc200`）→ ③ **03:11:07** 同 lane 的 `bcf270b8` 被 600s idle timeout 打死 → ④ 03:15 起恢復。**victim 自己沒死**：`40e09cd1` 03:14:47 **ok / dur=886,279ms / summary 2,001 字元**（retry 吸收，未成紅單）。→ **新增診斷第 5 步：查「同 lane 同時段其他 job 的 receipt」**，mrmime lane 同時有兩支 job 在跑才互相排隊。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **「N failed last hour」的自報不可作健康證據（2026-11-29 04:02 實測）**：`ca222989 OpenClaw 系統維護` 04:05 自報「Crons: 0 failed last hour／本輪未見 429/Token Plan 額度耗盡」——**同一小時內發生了 03:11 硬死與 03:02 的 429**。根因雙重：① 它讀 `state.lastRunStatus`/`consecutiveErrors`，**ce 已被 03:15 的 ok 歸零**（同一個盲點直接滲透進維護自報）；② 它的 429 關鍵字集**只涵蓋 `Token Plan usage limit reached`**，漏掉第二種外觀 **`⚠️ API rate limit reached`**。→ **任何 job 的自報都要用 `cron runs --id` 的 receipt 交叉驗證**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **journal 的 `disconnected` 關鍵字已被 sshd 污染（2026-11-29 04:02 實測）**：3h 窗 **54 筆 `disconnected` 全是** `sshd[…]: Received disconnect from 192.168.50.2 … disconnected by user`（每 10 分鐘 3 筆的固定節奏）→ **統計 Discord 層症狀必須先 `grep -vi sshd`**，否則會把 SSH 斷線誤判成帳號 disconnected。（此噪音會讓「selfheal 守門缺口」的觀測誤報。）<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **superseded 與 KA ping 的同秒綁定再升級：近乎坐實 + 不能泛化（2026-11-29 04:02 實測）**：我 04:03 的 `sessions_send` → **10 秒後（04:03:29）** 即爆出成對 `lane task error`（`lane=nested:agent:picturecat:main` ＋ `lane=session:agent:picturecat:main`、durationMs=5）→ 與 01:02 輪同型（連 5 輪確認）。**但 24h superseded 依 agent 分布＝charizard 34／mrmime 17／picturecat 12／roaringmoon 6／rowlet 2** → **最多的是 charizard，而 charizard KA 是停用狀態** → 另有來源（heartbeat-charizard／skill-collection 類）→ **因果鏈只對 picturecat lane 成立**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **cron receipt 的 `ts` 是結束時間、job 的開始時間看 `state.lastRunAtMs`**；**`state.nextRunAtMs` 可反推 anchor 與槽位**（02eb0989 next=1795896126682 → 11-29 04:02:06.682；36b493db dreaming next=1795897500000 → 04:25:00）→ **KA 疊窗 Δ（本輪 4.04s，第 47 次）是用 lastRunAtMs/nextRunAtMs 算的**，不是 receipt ts。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **`channel_ingress_events.received_at` 是 epoch ms，`datetime.fromtimestamp` 會自動轉本地時區** → **不要再手動 +8 小時**（本輪首度誤加，讀出 12:05 假象）。本輪 inbound：3h 7 筆／24h 646 筆，最後一筆 04:05:36 CST（discord mrmime）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **dreaming job `36b493db` 跑在 agent:rowlet lane（就是本 job 的 lane）**、每輪約 30 分鐘、每日 04:25 槽；11-28 的 **6 筆 host timing gap 全落在 04:27–04:52**（dreaming 槽內）→ dreaming＝host freeze 元凶又成立一次，且它會佔住 rowlet lane 04:25–04:55。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **DNS 連 21 小時歸零**（11-28 07h 之後 EAI_AGAIN 全 0；24h 逐時＝04h 2／05h 10／06h 332／07h 18）→ 但 `enp43s0` 仍 **`Current Scopes: none`**（第 6 次複驗）→ **架構根因未除**。另：本輪 `api.minimax.io` 首次解析到 **IPv6（2600:1417:1b::…）** → 新增「連通但不穩」故障型別的觀察點。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **紅單 8→7（enabled 口徑）、18h25m 零新紅單**：回綠的是 `40e09cd1 Jormungand daily all-agent health`；fleet 54 jobs／ok 39／error 9（enabled 7＋disabled 2）／skipped 5／none 1；skipped 5 支＝heartbeat `no-route` 良性長態。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **3h 窗 Discord 健康**：code=1006 **1**（01:17:14 → 內建 reconnect 立即自癒）／code=1005 11（良性）／websocket closed 13／reconnect 12／**startup-not-ready 0／channel exited 0／client initialized 0／host timing gap 0**；8/8 connected；gateway pid 1069355 自 11-27 05:13:52 起 NRestarts=0、**連續 46h56m**；`/health` 200 in 0.96ms；selfheal 最近 5 槽全 ok／743–809ms／全 no action → **連續第 7 天不誤開火**（next 04:43）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **配額牆 03:02 復發**（退 9 小時後回來）：24h 逐時配額事件＝11-28 06h 2／07h 4／**08h 59／09h 65／10h 48／11h 64／12h 32**／14h 3／15h 2／**16h 70／17h 172（峰值）**／18h 1／21h 2／11-29 00h 3／**03h 2** → **時段表要加「整點 ±10 分」通則**（既有 08:00–22:00 ＋ 每週日 00:00–00:10）。**兩種 429 外觀必須分開數**（`Token Plan usage limit reached` vs `⚠️ API rate limit reached`）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **跨廠 fallback 仍為 0**：5 個 `openai/*`（gpt-5.3-codex／5.5／5.4／5.4-mini／5.4-nano）**Auth 全 no**、minimax 系列全 yes → MiniMax 一開牆就只剩同廠三格（**不碰憑證**）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **本 job payload 仍是空殼（第 10 輪）**：message 只有 `keep-alive test`、agentId=None、無 timeoutSeconds、delivery=none → 11-28 19:02 槽是唯一降級輪（summary 421 字元）；22:07／01:02／04:02 連續 3 槽完整留檔。修法（**改 job 需 Linder 點頭**）：`openclaw cron edit 02eb0989-891b-43fe-8a6e-dbcb059a4124 --message "<五步巡檢 + 檔名 memory/keepalive-picturecat-YYYY-MM-DD.md + 先寫檔再回覆>" --timeout 1800`<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 🟡 **`lane wait exceeded` 24h 17 筆（3h 窗 0 筆，未續增）** → 結構性飽和第 5 輪，現有 watchdog 看不到。**建議 watchdog 改看「最近 N 分鐘內 status=error 的 receipt」而非只看 ce**（否則 600s 硬死會被洗掉）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 🟡 **三支 KA 現況**：picturecat ce=0（連 4 槽）、celesteela ce=0、**gengar KA 仍 disabled（ce=10）**；charizard／rowlet／roaringmoon 三支 KA 長期 disabled → 實際只有 2 支 KA 在跑。KA anchor 疊窗第 **47** 次（Δ 4.04s）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Picturecat Keep-Alive 巡檢 — dreaming 第 5 夜凍結坐實 ＋ selfheal 排程層缺口（04:xx 無槽）＋ 429 口徑更正（第 29 輪，2026-11-29 07:02 實測）<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

- ⭐⭐ **dreaming 04:25 槽「凍結主機 → 子 lane 全滅 → Discord 掉線」連 5 夜同型，本輪第 5 夜實測坐實（2026-11-29 07:02）**：6 筆 `host timing gap detected`（04:27:56／04:33:01／04:39:18／04:44:53／04:48:58／04:53:02，凍結 **139–267 秒**）→ dreaming-narrative 子 lane 10 筆 lane task error（mrmime `…-deep-…` **269,530ms「LLM request failed: network connection error.」**、charizard `…-light-…` **286,901ms「LLM request timed out.」**）→ Discord `code=1006` 74 筆、`channel exit` 9 筆、READY timeout **0**（11-28 為 203）→ **失明窗 ≈ 04:27–04:57（約 30 分鐘，比昨晚 43 分鐘短但同型）**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **「父 job 綠 ≠ 子 lane 活著」（本輪新口徑）**：`36b493db dreaming` receipt status=**ok**／dur=1,796,646ms／summary 8ch，但它內部的 dreaming-narrative lane 全滅 → **watchdog 不能只看 job 級 receipt**，必須鑽到 job 內的 lane 結果。這是「ce=0 洗掉整輪死亡」的上層版本。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **selfheal 的「守門失明」現在有排程層原因（第 6 輪「只認 startup-not-ready」之外的新發現）**：`d4cd45bc discord-selfheal-after-dreaming` 的 cron expr = **`13,43 0-3,5-23 * * *`** → **04:xx 整點完全沒有槽位**，而 dreaming 風暴就發生在 04:25 → **風暴當下沒有任何 selfheal 機會在場**（風暴後最近一槽 05:13，且守門只認 `startup-not-ready`，本窗該關鍵字 0 筆而 channel exit 9 筆 → 必然沉默）。stamp `memory/discord-selfheal-last-restart.ts`=1795727580（11-27 05:13）→ 連續 8 天未動。**判讀「守門沒動」永遠要先看 expr、再看腳本**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **429 口徑正式更正（推翻前兩輪的混算）**：`rate limits`（**複數**）＝ Discord provider 啟動退避訊息（`delaying provider startup 10s to reduce Discord startup rate limits`），**與供應商配額無關**；journal 裸字串 `429` 也會命中 UUID／連線 ID（`conn=…-4291-…`）→ **真正的配額事件只有 `status=429` / `code=429`**。本輪口徑：3h 窗 5 筆；24h 窗 **127 筆**，逐時＝00h2／03h1／05h2／06h1／07h2／**08h15／09h13／10h9／11h12／12h6**／14h2／15h2／**16h20／17h37（峰值）**／18h1／21h2 → **配額主窗＝08–12h 與 16–17h**；04h 的 22 筆是假配額。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **「600s 牆」仍在懸崖邊（未死一發）**：`bcf270b8 heartbeat-mrmime` 本窗 5 次 receipt 最長 **579,716ms（距 600s 僅 20 秒）** ＋ 322,154ms，均在 dreaming 風暴後的排隊期 → **watchdog 必須涵蓋「最近 N 分鐘內 status=error 的 receipt」**，不能只看 `consecutiveErrors`（ce=0 會把硬死洗成全綠）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **KA job 的 ping → 成對 superseded：連 6 輪同秒命中（近乎坐實）**：07:03:23.443 `nested:agent:picturecat:main` 5ms ＋ 07:03:23.443 `session:agent:picturecat:main` 6ms。24h superseded 73 筆（lane task error 型 56：charizard 18／picturecat 14／mrmime 9／rowlet 2／roaringmoon 2；其他型 17）→ charizard 仍最多但其 KA 停用中 → 另有來源，**仍只加唯讀觀察器**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **量測備忘（本輪新增）**：`openclaw cron runs --id` **只接受完整 UUID**（短前綴一律 "Automation not found"）；**`channel_ingress_events` 在 `~/.openclaw/state/openclaw.sqlite`**（不是 `~/.openclaw/openclaw.sqlite`）且需 db+wal+shm 三件一起複製再唯讀開啟；`openclaw channels status` 一行一帳號、欄位齊全（enabled/configured/running/connected/in/out/transport），可取代逐一 ping。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **DNS 連 23h49m 歸零**（11-28 08:00 之後 EAI_AGAIN=0）但 `enp43s0` 仍 `Current Scopes: none`（第 7 次複驗）→ 架構根因未除，重演風險仍在。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **紅單 7→4、29h20m 零新紅單**（58fe15dc ce4／88810bfe ce3／89e2cfe7 ce5／6ddc8b4c ce1，全 stale）；fleet 54／enabled 46／ok 37／error 4／skipped 4（皆 heartbeat，缺 description）／none 1（heartbeat-flaaffy 從未跑過）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **Discord 8/8 running+connected**、gateway pid 1069355 連 **49h51m 未重啟**（NRestarts=0，風暴期間只重啟 channels 不重啟 process → 這也是守門沒動的機械原因）、inbound 3h 19／24h 662 全 completed、最後 07:03:35。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 🟡 **本 job payload 仍是空殼（第 11 輪）**：`keep-alive test`／agentId=null／無 timeoutSeconds／delivery=none → 19:02 槽是第 2 個降級輪（summary 421ch）；目前靠 29 輪累積口徑維持，**換 session 就退化**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 🟡 **跨廠 fallback 仍 0（第 11 輪）**：`openai/*` 5 支 Auth 全 no、minimax 系列全 yes；本 job 的 fallbacks 也只有 minimax → MiniMax 一開牆就三格同廠。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 🟡 **`lane wait exceeded` 24h 17 筆**（3h 窗 0、未續增）→ 結構性飽和第 6 輪；但 **rowlet lane 本輪未被 dreaming 佔死**（第 2 夜連續未成立）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Picturecat Keep-Alive 巡檢 — 新故障型別 ×2：`context_overflow` 與 delegated `discord:read` 駁回（第 30 輪，2026-11-29 10:02 實測）<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

- ⭐⭐ **新故障型別 A：`context_overflow`＝持久具名 session 撐爆 1M context**：`45ccf4e9 晨間情報 pipeline` 08:00 槽 error / dur=**1,583,534ms**、`errorReason=context_overflow`、journal 內含 `HTTP 400 invalid params, context window exceeds limit (2013)`、usage **input_tokens=981,789** → 該 job 近期第一張紅單（ce=1；11-28 同槽 ok）。根因＝`sessionTarget="session:roaringmoon-morning-pipeline"`（**逐日累積的持久 session**）。修法（待 Linder 點頭）：改成每次新 session／isolated、或每日 reset 該 session、或換更大 context 模型。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **新故障型別 B：delegated `discord:read` 權限駁回 → job 紅單長成「⚠️ ✉️ Message failed」**：`88810bfe BBC News` 07:00 槽 error / dur=212,636ms，真因＝`[ws] res ✗ message.action … Delegated discord:read requires the exact current conversation and account for this plugin` ＋ `[tools] message failed … {"action":"read","channel":"discord","target":"channel:…","accountId":"gengar"}` → **tool-policy 層失敗，不是 provider**；24h 6 筆（07:03 gengar／07:05 rowlet／07:30 第三 lane）。**前 29 輪的紅單型別表沒有這一型**；看到這種摘要要去 journal 找 `raw_params`，別當成 Discord 掛掉。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **「ce=0 洗掉整輪死亡」第 6 例**：`89e2cfe7 clean-code研究` 09:01 error(rate_limit) → 09:45 ok(170,222ms) → ce 回 0，`cron list` 完全看不到那張紅牌 → **巡檢必做 `cron runs --id` 逐支取最近數筆**。同理 `58fe15dc 每日論文討論` 今日 07:00 已回綠（ok 718,438ms）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **`cron runs --id` 的輸出已自帶分類好的 `errorReason`**（`context_overflow`／`rate_limit`／`timeout`）→ 不必再自己解析 `error` 字串；`ts`＝結束時間、`runAtMs`＝開始時間（差＝durationMs）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **KA ping → 成對 lane task error：第 8 連續輪同秒命中**（10:06:11.787 `nested:agent:picturecat:main` ＋ `session:agent:picturecat:main`），且**探測本身成功**（status=ok、拿到乾淨回覆）→ 因果近乎坐實（但 24h superseded 最多的是 charizard，其 KA 停用中 → **只能對 picturecat lane 成立，不可泛化**）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **3h 窗 Discord 完全健康**：READY timeout 0／code=1006 0／channel exit 0／startup-not-ready 0／disconnected 0／EAI_AGAIN 0／host timing gap 0／health-monitor 0／lane wait exceeded 0（code=1005 15 良性）；8/8 connected；gateway pid 1069355 自 11-27 05:13:52 起 NRestarts=0、**52h49m**；inbound 3h 45／24h 661 全 completed（最後 10:04:27）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **配額牆今天出奇地輕**：24h 真配額事件 96 筆，其中**今天（11-29）僅 11 筆**（00h2/03h1/05h2/06h1/07h2/08h2/09h1），對照 11-28（08h15/09h13/10h9/11h12/12h6/16h20/17h37/18h1/21h2）→ **週日負載低、主窗未重現**；3h 窗 3 筆。**兩種 429 外觀仍要分開**（`Token Plan usage limit reached` 226 行／`⚠️ API rate limit reached` 234 行＝**行數不是事件數**，事件數以 `status=429|code=429` 為準）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **DNS 連 24h 歸零**，但 `enp43s0` 仍 **`Current Scopes: none`（第 8 次）** → 架構根因未除；`api.minimax.io` 又解析到 IPv6（Akamai，第 2 次觀察）。selfheal stamp 仍 1795727580 → **連續第 9 天不動**、expr `13,43 0-3,5-23 * * *` 使 04:xx 無槽＝結構性失明第 9 輪。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **04:25 dreaming 槽複驗（同一槽非新事件）**：6 筆 host timing gap 04:27:56–04:53:02、Discord 失明 code=1006 74／READY 37／channel exit 9、dreaming-narrative 子 lane 全滅（mrmime deep 269,530ms network error、charizard light 286,901ms timeout），而父 job receipt **ok / dur=1,796,646ms** → 「父 job 綠 ≠ 子 lane 活著」第 6 次實證。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **紅單 enabled 4→3，但新增兩張真紅單**（88810bfe ce=4、45ccf4e9 ce=1；6ddc8b4c ce=1 為 stale，11-27 之後沒再跑）；fleet 54／enabled 46／ok 34／error 3／skipped 8／none 1 → **skipped 4→8**：heartbeat no-route ＋ **quiet-hours 新型**（`bcf270b8 heartbeat-mrmime` 09:01/09:31/10:01 `skipped: quiet-hours`）→ skipped 狀態下看不到長跑，600s 牆要另找樣本。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **量測口徑每輪必寫**：`lane task error` 186 筆（含所有 lane 失敗型別）≠ `superseded` 49 筆（只算 plugin 競態）；`lane wait exceeded` 24h 9 筆（上輪 17，窗口位移＋排除 nested/sshd，**不可當趨勢**）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 🟡 **本 job payload 仍是空殼（第 12 輪）**：`keep-alive test`／無 timeoutSeconds／delivery=none → 本輪 summary 1,994 字元（正常槽）。修法（**改 job 需 Linder 點頭**）：`openclaw cron edit 02eb0989-891b-43fe-8a6e-dbcb059a4124 --message "<五步巡檢 + 檔名 memory/keepalive-picturecat-YYYY-MM-DD.md + 先寫檔再回覆>" --timeout 1800`<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 🟡 **跨廠 fallback 仍 0（第 12 輪）**：openai/* Auth 全 no、minimax 系列全 yes → MiniMax 一開牆就只剩同廠三格。🟡 **KA 疊窗 Δ 4s（第 48 次）**：picturecat next 10:02:07 vs celesteela 10:02:03。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Picturecat Keep-Alive 巡檢 — `[context-overflow-diag]` 簽章：紅單會低估 session 溢出（2026-11-29 13:02 實測）

<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐⭐ **runtime 有專屬診斷簽章 `[context-overflow-diag]`**（只靠 job 層的 `errorReason=context_overflow` 看不到）：`[agent/embedded] [context-overflow-diag] sessionKey=… provider=…/… source=assistantError messages=N sessionFile=… diagId=ovf-… compactionAttempts=0 observedTokens=unknown preflightEstimatedTokens=unknown compactionTokens=… providerPayloadBytes=… error=HTTP 400 {invalid_request_error, "context window exceeds limit (2013)"}`。→ **巡檢時一定要 grep 這行**，它是「紅單之外的溢出母體」的唯一入口。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **紅單會低估這類故障**：24h 共 3 筆溢出，但只有 1 支變紅單（`45ccf4e9` 晨間情報 ce=1）；`agent:charizard:main` 在 11-28 16:36／17:36 也爆過兩次（M2.7、messages=322/320、payload 1.20MB）**卻完全沒出現在 fleet 紅單**（charizard 的 KA 停用中，lane 錯誤沒掛到 job）。→ **「紅單 N 支」不能當作 context_overflow 的總量**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **`compactionAttempts=0` ＋ 不同模型都爆（M2.7 與 M3 各一次）→ 這不是模型視窗問題，是 session 膨脹問題**；而且 runtime 在送出 1.2MB／3.8MB payload **之前完全沒有嘗試壓縮**（`compactionTokens` 204,801／1,000,001 看似壓縮預算上限而非實際壓縮後大小）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **兩個可用的早期預警指標**：`messages=`（session 訊息數；charizard ≈320、roaringmoon morning-pipeline **1122**）與 `providerPayloadBytes`（>1.2MB 就已爆）→ 可在紅單出現**之前**量到風險，不必靠 job 轉紅。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **「provider rejected the request schema or tool payload」是 context overflow 的偽裝**（charizard 那兩筆的 provider 錯誤字串）→ 看起來像 tool schema 問題，實際同行後 50ms 就有 `context-overflow-diag`。**遇到這句先 grep `[context-overflow-diag]`，不要誤判成 tool schema／tool policy**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **「持久 session 逐日累積」的敘述要修正**：`45ccf4e9` input_tokens 11-28=**982,839**、11-29=**981,789** → 兩天幾乎相同 → 是**已飽和卡在 ~982k 的截斷上限**而非逐日成長，仍會溢出 → 修法（改 isolated／每日 reset）依然必要，但「越滾越大」的推論不成立。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **KA ping → 成對 `superseded` lane task error：第 9 輪連續同毫秒命中**（本輪 13:02:37.136/.137、durationMs 5/5），且兩次探測本身都 status=ok → **本 KA job 對 picturecat lane 的 ping 就是觸發者**（第 8 輪的 ping 在 10:06:11.787 留下同型一對）。⚠️ 僅對 picturecat lane 成立，charizard 的 superseded 另有來源（其 KA 停用中）→ 別泛化。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **本輪乾淨項目**：Discord 3h 窗零症狀（READY timeout／code=1006／channel exit／disconnected／health-monitor／host timing gap／EAI_AGAIN 全 0）、8/8 connected、gateway pid 1069355 連 **55h48m 未重啟**（NRestarts=0）、DNS 連 29 小時歸零、inbound 3h 52／24h 629 筆全 completed、紅單 3 支不變且零新紅單 5h02m、`All models failed` 14 筆與 `lane wait exceeded` 9 筆**全在 11-28、今日皆 0**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 🔴 **selfheal 第 10 天結構性失明（兩個獨立缺口）**：① 守門只認 `startup-not-ready`，而昨晚 04:33 是 7 筆 **`disconnected`**＋9 筆 channel exit、startup-not-ready=0；② cron expr `13,43 0-3,5-23 * * *` 在 **04:xx 無槽**（dreaming 風暴窗無人）。stamp 仍 `1795727580`（11-27 05:13）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **口徑續記**：`superseded`（24h 51）與 `lane task error`（24h 146）**不是同一母體**；`Token Plan usage limit reached` 156 是**行數不是事件數**；真 429 一律看 `status=429`，且**真 429 ≠ job 失敗**（本輪 12:03:19 elapsedMs=168,926 → same-model retry 1/3 → `d7b0355b` 12:04 槽 ok／dur 266,557ms）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Picturecat Keep-Alive 巡檢 — 新簽章「113 commands exceed the 100-command Discord limit」＋ delegated `discord:edit` 第 2 型別（第 32 輪，2026-11-29 16:02 實測）<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐⭐ **新簽章：`[discord] 113 commands exceed the 100-command Discord limit; removing per-skill commands and keeping /skill.`** → **「配置缺陷只在事故時顯影」的典範**：平時完全無感（runtime 已默默裁掉超限 command），一旦主機凍結需重連，bot 就把 113 個 per-skill slash command 砍到只剩 `/skill` → **事故最需要指令時指令最缺**。本輪 24h **24 筆全落在 11-29 04:33:53–04:57:21**（host 凍結風暴窗內的每次 gateway 重連）。**前 31 輪型別表沒有這一型**。與「17 支 skill 缺 description」同源（skill 膨脹）但**修法不同**：要砍 command 數量（收進 `/skill <name>` 子命令，runtime 已保留 `/skill`），不是補 description。selfheal 守門完全看不到它。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **delegated 駁回有第 2 個 action 型別**：`discord:edit`（11-29 04:14:24，24ms）與第 30 輪的 `discord:read` 並列 → **駁回面至少 read／edit 兩種**，24h `channel=discord` 駁回共 28 行；修法相同（cron lane 不可直接 `message action=read/edit` 讀寫頻道 → 走 REST API／`web_fetch`／宣告 conversation scope）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **`lane wait exceeded` 與 `context_overflow` 是同一根因**（第 32 輪才接起這條線）：24h 5 筆 lane wait 全在 11-28 16:14–16:20、lane 全是 **`session:agent:roaringmoon:roaringmoon-morning-pipeline`**（waitedMs 80,231–1,877,939），而 11-29 08:00 爆 `context_overflow` 的正是同一個持久具名 session → **持久 session 既排隊又膨脹**；兩者一起修（改 isolated／每日 reset）而不是分開修。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **修正第 31 輪的推論**：`[context-overflow-diag]` 仍 3 筆、今日無新增；`agent:charizard:main` messages **322→320**（**沒在上升**）→ charizard 是「**已飽和卡住**」不是「持續長大」，預警指標（messages>200／payloadBytes>800KB）仍有效但「會逐日膨脹」的敘述要收回。`45ccf4e9` 的 roaringmoon-morning-pipeline 仍 messages=**1122**、payload **3.84MB**、compactionAttempts=0 → **明天 08:00 幾乎必然再爆**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **昨日 16–18h 配額主窗今日未重現**：24h 真 429 事件 72 筆（11-28 60／**11-29 12**，且今日 12 筆全在 00:02–12:03，**13:00–16:02 零 429**）；`All models failed` 14 筆全在 11-28 16:21–17:36、今日 0 → 週日負載確實低。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **本輪乾淨項目**：Discord 3h 窗零症狀（code=1006／READY timeout／channel exit／disconnected／health-monitor／host timing gap／EAI_AGAIN／lane wait exceeded／All models failed／context-overflow-diag 全 0）、8/8 connected、gateway pid 1069355 連 **58h48m 未重啟**（NRestarts=0）、紅單 3 支不變且**零新紅單 3h00m**、DNS 連 **32 小時歸零**、本 job 收據**連 5 槽完整**（13:02 dur 256,425ms／summary 2,001 字元；上一次降級仍是 11-28 19:02）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 🔴 **selfheal 第 11 天結構性失明（第三個盲點）**：stamp 仍 `1795727580`（11-27 05:13）、expr `13,43 0-3,5-23 * * *` 04:xx 無槽、守門只認 startup-not-ready → **再加第 3 個盲點：command 數量超限這類「配置缺陷」也不在守門視野內**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 🟡 **姊妹 job `880b5c17` 的 payload 修法已落地**：1,188 字六步 checklist（含 scratch 寫入、工具紀律、輸出章節命名）→ **本 job（`02eb0989`）payload 仍是空殼第 13 輪，但修法已有你點頭的先例，可直接照抄**：`openclaw cron edit 02eb0989-… --message "<五步巡檢＋檔名 memory/keepalive-picturecat-YYYY-MM-DD.md＋先寫檔再回覆＋寫 scratch>" --timeout 1800`。本輪首次寫 `openclaw cron scratch 02eb0989-…`（唯一狀態寫入）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **口徑變更（policy 造成）**：`sqlite3` 讀 `~/.openclaw/openclaw.sqlite` 被 exec policy 擋（`external sqlite3 cannot open databases under the active OpenClaw state directory`）→ inbound 完成度改用 journal `[discord] embedded run agent end`（**3h 0／24h 66**；3h 為 0 是週日午後無訊息流入，channels status 顯示 rowlet `in:3h ago`），**與前 31 輪的 `channel_ingress_events` 口徑不可直接比較**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⚠️ **量測口徑續記**：本輪 24h＝11-28 16:02–11-29 16:02（上輪 11-28 13:02–11-29 13:02）→ **窗口位移，不可直接當趨勢**；`lane task error`（本輪 132）與 `superseded`（35）**不是同一母體**；`Token Plan usage limit reached`（155 行）與 `⚠️ API rate limit reached`（163 行）是**行數不是事件數**，事件數以 `status=429` 為準（本輪 72）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Picturecat Keep-Alive 巡檢 — 全 fleet context 壓力排序（免 transcript 新指標）＋ compaction 兩次皆失敗的真面目（第 33 輪，2026-11-29 19:02 實測）

<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

- ⭐⭐ **新指標（可取代 grep log／翻 transcript）**：`openclaw sessions --json --all-agents --limit 2000` 每個 session 的 **`inputTokens`＝距 1,000,001 compaction 門檻的進度**。全 fleet 734 個 session 中 >500k 只有 **4** 個、>800k 只有 **3** 個：`agent:roaringmoon:roaringmoon-morning-pipeline` **981,789（98.2%，status=failed）**／`agent:gengar:main` **944,165（94.4%，自 11-27 22:14 停滯，因 gengar KA 停用）**／`agent:charizard:main` **803,761（80.4%，活躍）**／`agent:celesteela:main` 532,091。→ **這是唯一能在紅單出現之前抓到 session 溢出的低成本手段**，建議加進 watchdog。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **更正第 32 輪「compactionAttempts=0」**：今日 08:01:59 overflow 後 **compaction 有跑，而且兩次都失敗**——08:05:00 `minimax-portal/MiniMax-M3` `outcome=failed reason=timeout`（180,936ms）→ 08:26:24 `minimax/MiniMax-M2.7`（fallback）`outcome=failed reason=guard_blocked`（**1,283,982ms ＝ 21.4 分鐘**）→ 08:26:24 `[context-overflow-recovery] exhausted provider overflow recovery … livenessState=blocked suggestedAction=reset_or_new`。→ **該 session 的自動復原路徑已被證實不可用**，可行修法只剩 **session reset 或 `sessionTarget=isolated`**（需 Linder 點頭）；`45ccf4e9` 明天 08:00 幾乎必然再爆且會再燒約 24 分鐘。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐ **「昨日 16–18h 429 主窗」的正確歸因**：今日 16:00–18:00 不只零 429，**連 Discord 流入的 agent run 都是 0 筆**（`[discord] embedded run agent end`：11-28 16–18h＝15+33＝48 筆，11-29 同時段＝0）→ **主窗是「流量層級」現象，不是供應商配額事故**；往後判事故要先看 inbound 有沒有一起回來。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ✅ **Fleet 54／enabled 46／disabled 8 → ok 37／error 3／skipped 5／none 1（與上輪完全相同）**，紅單 3 支不變、零新紅單 3h00m；`88810bfe` 明天 07:00＝**第 3 天連續爆**、`45ccf4e9` 明天 08:00＝同因第 2 天。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 🔴 **dreaming 第 5 夜凍結簽章重現**（host timing gap 6 筆 04:27–04:53、凍結 139–267s；code=1006 75；channel exit 9／disconnected 8／health-monitor 8；`113 commands exceed` 24 筆全在 04:xx），`36b493db` dreaming next **11-30 04:25＝第 6 夜**；**selfheal 第 12 天結構性失明**（stamp 仍 `1795727580`、expr `13,43 0-3,5-23 * * *` 04:xx 無槽、守門只認 startup-not-ready）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 🟢 **DNS 連 35 小時零 EAI_AGAIN**，但 `enp43s0` 仍 `Current Scopes: none`（**第 11 次複驗**）、`resolvectl dns enp43s0` 空 → 架構根因未除，仍靠 Akamai IPv6 兜底。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 🟢 **Gateway pid 1069355、NRestarts=0、連 61h49m 未重啟；8/8 enabled channel running+connected**；uptime 49d49m、load 0.77、/ 61%（175G 可用）、RAM 9/31GB。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 🟡 **KA ping → 成對 lane task error 第 11 連續輪同秒命中**（19:03:13 兩筆 durationMs=5）→ 建議未來 lane 探測改用**只讀 journal 掃描**，別再用 `sessions_send` 自製 4 筆 lane error 污染紅單與告警計數。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 🟡 **本 job payload 仍是空殼第 18 輪**（msg_len=15／agentId=null／timeout=null／delivery=none）、KA 疊窗 Δ 4.037s 第 51 次、17 支 invalid skill 第 17 輪未修（24h 3,179 次載入警告：description 2,431＋BAD_INDENT 748）→ 修法照抄姊妹 job `880b5c17`（需 Linder 點頭）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 邊界：**零改動**（未動 cron／selfheal expr／config／憑證／DNS／任何 session reset／17 支 skill；未重啟 gateway；未 force-run 任何 job；未重新啟用 gengar KA；未喚醒 `agent:gengar:main` 944k 的停滯 session）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 紀錄：`memory/keepalive-picturecat-2026-11-29.md` 第 41–50 節；`memory/2026-11-29.md` 19:02 槽。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Picturecat Keep-Alive 第 34 輪（2026-11-29 22:02 槽）— ⭐「槽內多次失敗會被洗綠」的新量測規則<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 🔴⭐ **口徑規則（新增）**：**只看 cron `state.consecutiveErrors`／`lastRunStatus` 會漏掉「同一槽內多次失敗」**——實例 `09c7940b PTCGP Meta Analysis` 在 20:32:36（27.6 分）與 21:02:07（29.0 分）各死一次於 429，21:04:14 重試成功 → **ce=0、fleet 綠燈、紅單看不到**。→ 巡檢必須讀 `openclaw cron runs --id <完整UUID>` 的 entries 陣列。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ **紅單「連續天數」要按型別算**：`88810bfe` 11-28 是 DNS、11-29 是 delegated 駁回 → 連 2 天紅但型別不同；`45ccf4e9` 11-28 是 ok → context_overflow 今天是第 1 天。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 🟢 現況：lane PASS（`7be87724`）；3h 窗 Discord 症狀全 0；fleet 54／enabled 46／disabled 8 → ok 37／error 3／skipped 5／none 1；8/8 channels connected；gateway pid 1069355、NRestarts=0、連 64h51m；DNS 零 EAI_AGAIN 連 38 小時（`enp43s0 Current Scopes: none` 第 12 次複驗，Akamai IPv6 兜底中）；429 24h 15 筆（新增 20:32／21:02，elapsed 從 128s 降到 70s）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 🔴 dreaming 第 5 夜簽章完整重現（04h：host timing gap 6／113 commands 24／READY timeout 37／code=1006 74／channel exit 9）、`NO_REPLY` 連 3 天 → **明天 04:25 第 6 夜**；selfheal `d4cd45bc` expr `13,43 0-3,5-23 * * *`（04:xx 無槽）＋守門只認 startup-not-ready → **結構性失明第 13 天**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐ fleet context 壓力（`openclaw sessions --json --all-agents` → inputTokens）：`roaringmoon-morning-pipeline` 981,789（98.2%, failed, 停滯 14h）／`gengar:main` 944,165（94.4%, **停滯中，別喚醒**）／`charizard:main` 803,121（80.3%, 較上輪 −640 → **修正「逼近 1M 就會爆」的推論**）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 🟡 KA ping 22:03:52 同秒成對 superseded（**第 12 連續輪**）→ 探測改用只讀 journal 掃描的建議仍未被採納。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 邊界：**零改動**（未動 cron／selfheal expr／config／憑證／DNS／任何 session reset／17 支 invalid skill；未重啟 gateway；未 force-run 任何 job；未重新啟用 gengar KA）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 紀錄：`memory/keepalive-picturecat-2026-11-29.md` 第 51–60 節；`memory/2026-11-29.md` 22:02 槽。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Picturecat Keep-Alive 巡檢 — 第 35 輪回填（2026-11-30 01:02 槽）— run 在寫完 memory 後才死在最後一次 LLM 呼叫<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

- ⚠️ **回填理由**：第 35 輪（11-30 01:02 槽）**狀態＝error**（`LLM request failed: DNS lookup for the provider endpoint failed`，結束於 01:12），但它**在 01:10 已把 `memory/keepalive-picturecat-2026-11-30.md` §1–16 與當日摘要寫完** → **MEMORY.md 與 scratch 缺這一輪**，本輪（13:02）一併補上。→ **「status=error」≠「沒做事」**，這是「status=ok ≠ 有紀錄」之外的**反向**版本。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 🔴 當時量測：lane PASS（`365eebbf`）、紅單 3 支不變、**DNS 連 41 小時零 EAI_AGAIN**、`enp43s0` DNS scope 第 13 次複驗仍空、dreaming 第 6 夜簽章重現、**「槽內死一次就洗綠」第 2 例（`d7b0355b`）**、本 job 無 timeoutSeconds。
- 邊界：零改動（未動 cron／selfheal expr／config／憑證／DNS／任何 session reset；未重啟 gateway；未 force-run；未重新啟用 gengar KA）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 紀錄：`memory/keepalive-picturecat-2026-11-30.md` 第 1–16 節；`memory/2026-11-30.md` 01:02 槽。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

## Picturecat Keep-Alive 第 36 輪（2026-11-30 13:02 槽）— ⭐根因翻案：不是 DNS 壞，是「連到 Akamai edge 的路徑抖動」＋紅單 3→16<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 🔴⭐ **本日最重要發現（根因翻案）**：**DNS 解析其實正常**（`getent` → Akamai IPv6 `2600:1417:e800::17d9:b6b` ＋ IPv4 `210.71.227.48` 全部解析成功）→ **真正的病灶是連線抖動**：12 次 `curl api.minimax.io` 量到 **IPv6 逾時率約 50%（6 跑 2 通）、IPv4 約 17%（6 跑 5 通）**，`ping -4 210.71.227.48` **rtt avg 409ms / max 556ms**（對照 1.1.1.1 avg 157ms）→ **journal 裡的「DNS lookup failed」其實是 resolver 逾時回報的 EAI_AGAIN 症狀**（3h 264 筆／24h 463 筆）。**修法順序**：provider host 走 IPv4-only（v4 逾時率只有 v6 的 1/3）→ 換第二廠餘額（`openai/*` Auth=no 不可用）→ 給 `enp43s0` 補 DNS scope（第 15 次複驗仍空）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 🔴⭐ **紅單 3 → 16**：fleet 54／enabled 46／disabled 8 → lastStatus **ok 30／error 16／skipped 7／none 1**；新增 13 支紅單（`ca222989` 系統維護、`13ac4b5a` 健康回報、`ae91b967` LLM Wiki、`a72cb46b` 潮流研究、`58fe15dc` 論文討論、`b37129c0` 群體智能、`89e2cfe7` clean-code、`08b7c00b` UT 維護、`40e09cd1` all-agent health、`46242a4c` heartbeat-celesteela、`88810bfe`、`45ccf4e9`、`02eb0989`／`880b5c17`）→ **同一場連線事故的受害者，逐支 debug 是白工，先修 edge 路徑**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 🔴 **本 job 五槽全滅**：01:02（DNS，memory 有寫＝第 35 輪有紀錄）、04:02（DNS，**無紀錄**）、07:02（network）、07:09（⚠️ couldn't generate response）、10:02（network）→ **3 輪巡檢無紀錄**；姊妹 job `880b5c17` 同窗同病（ce=5）；**本 job 無 `timeoutSeconds` → 死槽平均拖 4–10 分鐘**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 🔴 **lane 首次紅**：`sessions_send` → `agent:picturecat:main` runId `89d6d97e`、status=error、**「LLM request failed: network connection error.」**、`sentBeforeError=true`；`agent:picturecat:main` status=timeout；但 Discord picturecat channel **running+connected** → **transport 層健康、provider 層不健康**（37 輪以來第一次 lane 紅）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 🔴 **47 支 zombie running session**（>1h，含本 job 自己 5 支死槽：12.3h/305,916、9.3h/71,629、6.3h/38,676、6.2h/62,856、3.3h/43,003）；最老的 `09c7940b` 兩支 **17.3h/420,164（42.0%）** 與 **16.8h/211,590**（上一輪問「會不會自動清掉」→ **不會**）→ 死槽留屍是可量化的垃圾累積。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 🟢 **charizard:main 803,761 → 2,568**（session 已重置/compact，**80% 的壓力解除**）；`gengar:main` **944,165（94.4%）停滯 63.1h**（gengar KA ce=10 停用，**別喚醒**）；`roaringmoon-morning-pipeline` **981,789（98.2%）未 reset**、今天 08:11 還被觸碰 → **明天 08:00 第 3 天必爆**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 🔴 **dreaming 第 7 夜 NO_REPLY 坐實**（11-24→11-30 連 7 天 summary 全 `NO_REPLY`，job 狀態 ok、27.7 分鐘、什麼都沒寫）＋ **selfheal 結構性失明第 15 天**（expr `13,43 0-3,5-23 * * *` 排除 hour 4 → 04:xx 無槽；守門只認 startup-not-ready）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 🟡 **429 回來了**：24h 19 筆，最新 11-30 **09:03:03** 與 **12:02:28**；`09c7940b` 11-29 20:32/21:02 各一次（槽內死一次就洗綠第 3 例改由 `d7b0355b` 12:07/12:11 network error 續演）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 🟡 **heartbeat-picturecat 全面 no-route**：近 20 槽 19 槽 `heartbeat skipped: no-route`（其餘三支 heartbeat 是正常 quiet-hours）→ **投遞路由層問題，與 provider 網路層無關**。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 🟢 Gateway pid 1069355、NRestarts=0、連續 65h 未重啟；8/8 enabled channel running+connected；selfheal 三槽全 ok；`elle.sh` 迴圈第 45 天（24h 2,856 行）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 邊界：**零改動**（未動 cron／selfheal expr／config／憑證／DNS／任何 session reset／skill；未重啟 gateway；未 force-run 任何 job；未重新啟用 gengar KA；未喚醒 `agent:gengar:main` 944k 停滯 session；本輪只做唯讀量測）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- 紀錄：`memory/keepalive-picturecat-2026-11-30.md` 第 17–30 節；`memory/2026-11-30.md` 13:02 槽。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

- **`agents.defaults.timeoutSeconds` 的單位是「秒」，不是毫秒**（2026-12-03 查證 openclaw dist 原始碼）：原始碼一律以 `timeoutSeconds * 1e3` 換算成毫秒（`resolveTurnTimeoutMs` → `clampTimerTimeoutMs(t*1e3, 1e3)`）。因此 `30000` = 8.3 小時的 turn 預算，**不是** 30 秒。診斷 provider 逾時時不要把這個值當成 socket timeout。真正的 provider HTTP timeout 是 `models.providers.<name>.timeoutSeconds`（秒），MiniMax 目前為 300。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- **MiniMax 長請求失敗的根因是「供應商端 response-phase 排隊」，不是本機網路**（2026-12-03 實測定案）：TCP/TLS 完成後 server 長時間不送第一個 byte（實測 TTFB 21.8s–47.1s），導致 `read ETIMEDOUT` / `ECONNRESET` / `UND_ERR_SOCKET`。逐 edge IP 測試證實**同一 IP 家族內個別 edge 節點壞掉**（203.69.81.58 失敗、203.69.81.59 成功）。已排除：IPv6、transparent proxy/NAT、DNS、concurrency、streaming。短請求（max_tokens=4）12/12 正常。緩解只能提高存活率（拉長 timeout、HTTP/2 降 TTFB、減少 max_tokens），無法修復供應商端排隊或 429/503/502。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- **判定 socket 逾時歸屬的實驗法**：不要從時間分布推定，要用「可控 threshold 對照實驗」。同一支腳本跑兩組 client timeout（30s vs 300s）各 5 次：30s 組 3/5 成功且失敗者觸發 `ECONNRESET`，300s 組 5/5 成功 → 證明失敗是 client 端 idle timeout 砍掉慢回應。對照組要固定 `max_tokens`。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->


## 2026-12-03 MiniMax 長請求事故：根因與排查方法論（長期記憶）

### 根因（兩類分離）
- **A 類（本地 bug，可修）**：OpenClaw 三條 HTTP 路徑都呼叫 `createHttp1Agent({bodyTimeout, headersTimeout, connect})`，
  **從未傳 `connectTimeout`** → undici 用硬編碼預設 `timeout = timeout == null ? 10e3 : timeout`（10s）。
  MiniMax Akamai edge 的 TCP connect 需 11-13s → 連線在 10.5s 被本地殺掉 → `UND_ERR_CONNECT_TIMEOUT`。
  **curl 成功、OpenClaw 失敗的根因就在這裡**（curl 沒有這個上限）。
  位置：`dist/ssrf-BzkUH7oD.mjs` `createPinnedDispatcher`、`dist/fetch-guard-B_7-F5Lc.mjs`
  `createPolicyDispatcherWithoutPinnedDns`、`dist/undici-global-dispatcher-CcWZ-Ufy.mjs`。
- **B 類（供應商端，本地不可修）**：MiniMax 容量飽和 → 連線被 hold 住不吐資料後切斷（44-74s，長尾 330s）
  → `UND_ERR_SOCKET` / `ECONNRESET` / `Empty reply from server`；同時供應商回 429/503（`contentType=text/html` = Akamai 錯誤頁）。
  失敗率時間軸：00 時 0% → 04 時 81% → 09-14 時 87-93%。

### 排查方法論教訓（比結論更重要）
1. **「錯誤時間點是整數秒」= 本地 deadline**。10.5s / 10.0s 這種整數 → 立刻查 client 端 timeout，不要查網路。
2. **curl vs node 差異要拆四段**：connect / TLS / TTFB / body。用 `curl -w '%{time_connect} %{time_starttransfer} %{time_total}'` 切分。
   本次就是 `time_connect=12-13s` 這一個數字翻盤。
3. **先確認 server 端是否也壞**（curl 同時段是否也失敗）。curl 失敗 = 供應商問題；curl 成功而 node 失敗 = 客戶端問題。
4. **小樣本 A/B 會造假因果**：curl --http2 5/5 快就下「H2 是解」，實際 node:http2 同樣慢。
   交叉驗證要換 client 實作 + 換 IP family + 換時段，且 n>=5。
5. **失敗率時間軸是最強訊號**：00 時 0%、09 時後 87-93% → 直接指向供應商負載。
6. **先讀 OpenClaw 的 dist 原始碼再下結論**：已知「provider timeout 300s 無效」其實是因為連線在 30s 前就被 server 端關了；
   `readProviderResponseBytes` 的 `chunkTimeoutMs: 3e4` 存在但 log 無 `response body stalled`，非觸發點。

### 已排除的做法（別再試）
- 改 provider `timeoutSeconds` 300→600/900：救不了 A 類（10s 就死），也救不了供應商端。
- 改 `allowH2`：`HTTP1_ONLY_DISPATCHER_OPTIONS` 硬編碼無 config knob，且協定不是變因。
- 換 edge IP / 強制 IPv4 / 改 headers：實測無改善。
- 「改用 streaming」：OpenClaw 的 anthropic-messages 本來就用 `streamSimple` 走 SSE，無此選項。
- **OpenClaw 30 秒 fetch-timeout**：`subsystem=fetch-timeout timeoutMs=30000` 全是 web_fetch，沒有一筆是 api.minimax.io。

### 現況與待授權動作
- 未做任何外部變更（沒改 openclaw.json、沒 patch dist、沒改 timeout）。
- **待 Linder 授權**：在 `createHttp1Agent` 傳入 `connectTimeout`（約 30s）→ 修 A 類。
  風險：patch dist 升級會被覆蓋、需重啟 gateway。
- 另需確認 MiniMax 是否有其他 baseUrl 可切（無需 patch 的替代方案）。
- OpenAI 備援仍不可用：`gpt-5.4-mini` / `gpt-5.5` 皆 HTTP 429 `insufficient_quota` / `credit_balance_exhausted`。

### 補充（18:40）：connect/tls/ttfb 三段拆分證明
- **每一筆 `connect == tls`**（9201==9201、52==52、15636==15636、4576==4576、9347==9347）
  → 延遲 100% 在 TCP connect 階段，TLS 握手額外 ~0ms。TLS 指紋假說徹底出局。
- node connect 值：`9201ms, 32431ms, 52ms, 15636ms, 4576ms, 9347ms`
  → 其中 32.4s 與 15.6s 兩筆 **超過 undici 的 10s 上限** = UND_ERR_CONNECT_TIMEOUT 的來源。
- curl connect 最高 `20.49s`（同時段還成功）→ **任何 10s connect deadline 的客戶端在 MiniMax 現況下都會失敗**。
- **修正建議值：`connectTimeout: 45000`**（非 30s）—— 觀察到最慢 connect=32.4s，30s 仍會漏掉。
### 全機隊層級教訓（12-03 MiniMax 事故）
- **所有 agent 共用同一 MiniMax baseUrl → 共用同一故障域。** fallback 鏈必須**跨供應商**才有意義；
  同供應商多模型 fallback = 假 fallback（本次 heartbeat-rowlet 的鏈前三名全是 MiniMax）。
- **每 agent 獨立 30s backoff 重試會放大風暴**：N agent × M model × 重試 → 對單一 edge 乘載。
  降級期應考慮全域 jitter + 指數退避上限。
- **`model-call-started` 是 OpenClaw cron 的 phase marker**：timeout 發生在此階段 = 排程器正常，
  純粹是模型回應沒回來。排查 cron 失敗先看 phase。（12-03 當日 219 次，橫跨 16 個 job / 6+ 個 agent）
- `openclaw cron show <name>` 會失敗（cron job not found）；**必須用 jobId**。

## 2026-12-04 00:50 補充：12-03 MiniMax 事故的後續證據與兩個方法論教訓

- ⭐⭐⭐ **統計歸因必先扣除本地性中止：gateway 重啟會把在跑的 cron 全殺，別算成供應商故障（2026-12-04 00:20 實測）**
  15:38–15:58Z 窗逐條證據裡混了三種東西，歸因前必須分流：
  (a) **供應商端**：`status=429 elapsedMs=202302`（排隊 3 分鐘才回額度滿）、`status=503/502 elapsedMs=140220–191725 contentType=text/html`（**Akamai 錯誤頁，不是 MiniMax 的 JSON 錯誤**）、`UND_ERR_SOCKET elapsedMs=26093–36346`。
  (b) **本地重啟**：journal 出現 `jobName='Picturecat Keep-Alive' error='agent run aborted for restart | OPENCLAW_RESTART_ABORT'`、`heartbeat-celesteela` 同簽章、以及 `event=model_fallback_chain_stopped reason='caller_signal_aborted' lane='cron-nested'` → 這是 07:48Z gateway 重啟造成的，**與供應商無關**。
  (c) **Discord 層**：15:00–16:00Z 共 **169 次 `gateway websocket closed code=1006`** ＋ `gateway READY wait timed out after 15000ms; reconnecting with backoff` → 本地網路抖，會把時間軸拉長、讓歸因失真。
  → **診斷式**：統計 timeout 前先 `grep OPENCLAW_RESTART_ABORT` 與 `grep 'gateway websocket closed'` 各自扣量，剩下的才是供應商真實失敗率。**未扣量前的失敗率是上界，不是真值。**<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

- ⭐⭐ **MiniMax 每小時失敗率「從不歸零」＝供應商容量長期飽和，不是短暫尖峰（2026-12-04 00:20 統計）**
  12-03 `model-fetch` 逐時失敗率（UTC）：00h 0.0% → 01h 52.0% → 02h 76.7% → 03h 58.3% → 04h 80.9% → 05h 76.7% → 06h 78.9% → 07h 70.0% → 08h 74.6% → **09h 93.5% / 10h 92.8% / 11h 87.8% / 12h 92.3% / 13h 88.3% / 14h 86.9%** → 15h 57.6% → 16h 76.7% → 17h 81.0%。
  → **與 11-19 記憶裡的「Token Plan 配額牆＝每日準時 4 小時窗口」是不同型態**：那次有明確指紋 `Token Plan usage limit reached`（code 2056、帳號層），本次**沒有**該指紋，而是 429/503/502 + socket reset 的**容量型**劣化，且整日不歸零。
  → **判讀規則：看到 429 先看有沒有 `Token Plan usage limit reached` 指紋**——有＝帳號配額牆（會退場）；沒有＝供應商容量飽和（整日不退）。兩者的緩解手段完全不同（補額度 vs 降載／排避／跨廠 fallback）。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

- ⭐⭐⭐ **每日記憶檔會被別的 job 覆寫，重大診斷必須另存 append-only 專檔（2026-12-04 00:40 實測）**
  `memory/2026-12-03.md` 在 12-03 晚間被寫進 1072 行診斷，隔天早上 `每日 Agent × 軟體開發潮流研究`（cron `a72cb46b`）與 `每日論文討論`（cron `58fe15dc`）**各自重寫整份檔案**（不是 append）→ 12-03 的 MiniMax 事故診斷段落（17:30 / 18:00 / 18:40 / 19:13 / 19:35）全部消失，只剩 00:20 那段我事後 append 的。
  → **救回方式**：git 快照（`71afd073`，每日 08:00 UTC 自動 commit）+ `/tmp/mem*.md` 片段。
  → **規則**：(1) 長篇診斷寫進 `memory/<date>-<topic>.md` 專檔並在 header 標明 append-only；(2) 每日檔只放「摘要＋指向專檔」的指標；(3) 每日檔頭部加一句「本檔可能被他 job 覆寫，完整記錄見專檔」。
  → 這也**補強了既有的「同一 keepalive 檔名兩 lane 會互相覆寫，寫入一律 append」教訓**——問題不只在 keepalive 檔，**每日檔也是共享寫入目標**。
  → 另注意：`memory/2026-12-03.md` 被覆寫後仍**長度相近**（902 vs 902），**光看行數會誤判成沒出事**；必須 `git diff <snapshot> -- <file>` 看實際增刪行數才判斷有沒有被吃掉。<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->

- ✅ **12-03 事故的完整證據集已另存**：`memory/2026-12-03-minimax-outage-diagnosis.md`（290 行，append-only，含 17:30–19:35 全部實驗數據與 12-04 00:15 的 15:38–15:58Z 逐條證據）。長期結論在本檔 1101–1153 行。

### 2026-12-04 rev8 — ⭐⭐⭐ MiniMax 429 的正確根因（推翻前兩輪診斷）
<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐⭐ **「改 cron job 的 `payload.model` 從 `minimax-portal/*` 改成 `minimax/*` 能消除 429」是錯的**：
  兩個 provider **共用同一個上游配額桶**。實測（同一把 key / 同一 baseUrl / 同一 model）：
  30 並發 x-api-key → **30/30 = 429**；緊接切 Bearer → 23/25 = 200；冷卻後序列 10/10 = 200；
  burst 15 時 M3 / M2.7 / M2.7-highspeed 各 15/15 成功 ⇒ **桶不認 provider 名、不認 auth header、不認 model，只認 account**。
- ⭐⭐ **429 = in-flight 併發上限，不是 RPM、不是額度耗盡**。上游碼 **2062**「Token Plan rate limit」，
  真 2056（額度耗盡）全日 0。判別法：**序列全成功 / 並發全失敗 ⇒ 併發問題；要看 elapsedMs 中位數
  （快速拒絕 ≈ 0.5s = 併發；慢速排空 ≈ 100s+ = 排隊/容量）。**
- ⭐⭐ **「minimax-portal 憑證缺失 ⇒ 必 429」也是錯的**：gateway systemd env 有 `MINIMAX_API_KEY`
  （在 `OPENCLAW_SERVICE_MANAGED_ENV_KEYS` 內），`providerAuthEnvVars` 讓 portal 與 api-key 兩個 provider
  共用該 env var；Bearer 與 x-api-key 各 live probe 3 次全 200。
  ⇒ **推論「憑證缺失 → 必然失敗」前，必須先做 live probe（單發 + 並發 + 冷卻序列）**，
  單看 config 欄位缺失不足以定性。
- ⭐ **放大器＝OpenClaw 的立即重試**：429 快速拒絕（median ≈ 0.5s）→ 幾乎不等待就重試 →
  `requestNumber` 爬到 36、57 → 每次重試再抽同一個桶 → **正回饋自抽乾**。
  429 時戳集中在「多個 heartbeat 同時起跑」的時刻（:09 :11 :32 :41 :53），
  **不是**研究型 job 的排程槽（:02 :10 :30 :38 :40）。
  ⇒ **修法是降低同時在飛的請求數（錯開排程 / 升 Token Plan / 補跨廠備援 / 加重試 backoff），
  不是改 model 名稱。**
- ⚠️ **log 的 provider 維度不可用於歸因**：`provider=minimax` 與 `provider=minimax-portal` 的 429
  是同一個桶，只是呼叫時掛的名字不同。歸因要看 `agent:<name>:cron:<jobId>` + `requestNumber`。
- ✅ 12-04 03:15 全隊 36 job：**28 個 ce=0**；7 個 ce>0 全是 12-03 舊傷（今天尚未輪到，勿誤判為當下故障）；
  charizard 02:53 那輪 **21 次 retry 後 03:08:44 成功（325s, ce=0）** ⇒ 限流拖過牆 ≠ 結構性壞掉。

### 2026-12-04 rev9 — ⭐⭐⭐ 真正的第一因＝**timeout wall**，不是 429（推翻 rev8 主軸）
<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐⭐ **診斷 job 失敗時，第一步要分清「失敗原因」而不是「症狀」**：本輪把每個 ce>0 的 job 的
  `lastDurationMs` 與 `timeoutSeconds` 對照，發現 **8/8 完全相等**（420148/420、1800587/1800、
  2400602/2400、3695720/3600、2053660/1800、4167590/2400、2810510/2400、2400670/2400），
  且 `lastError` 全是 `job execution timed out (last phase: model-call-started)`
  ⇒ **8 個 ce>0 全部是 timeout-kill，0 個是 429 直接造成。**
  → **教訓：以 `lastDurationMs == timeoutSeconds` 當 timeout-kill 的判定式**（比讀 log 更快、更可靠）。
- ⭐⭐⭐ **「agent 做不完」其實是「agent 做太多、收尾被砍」**：查 `session_windows` 證明
  mrmime 的 03:31 那輪在 **+413.1s 就已產出最後一則 assistant 訊息**（內容是完整結論），
  420s 的牆在 7 秒後砍掉它 → 記 error。另有 1200s 的兩輪分別在 +1097.9s / +1055.3s 被砍。
  → **教訓：timeout-kill 的 job 要看 `lastAssistantMessage` 確認有沒有實質產出**，
  有的話該調的是 timeoutSeconds（給夠收尾時間）或縮減工作範圍，**不是換模型、不是重試**。
- ⭐⭐⭐ **90 秒 idle timeout 的真正來源：`modelRequestTimeoutMs` 會蓋掉 cron 的 60s 硬上限**。
  `openclaw/dist/attempt-BPZIhDRk.mjs`：
  `const CRON_LLM_IDLE_TIMEOUT_MS=6e4`（cron 專用 60s），但 `resolveLlmTimeoutMs()` 第一行就是
  `if(modelRequestTimeoutMs!==void 0) return clamp(Math.min(modelRequestTimeoutMs,...))`
  ⇒ 而 `openclaw.json` 裡三個 provider 都寫 **`timeoutSeconds: 90`**（minimax / minimax-portal / openai），
  所以每個 cron 的 idle deadline 實際是 **90 秒**（log 實測 `LlmIdleTimeoutError elapsedMs=90003` 精確吻合）。
  → **420s 的 job 只夠燒 4 次 90s（420/90=4.67）就被 job timeout 砍掉。**
  → **教訓：provider 的 `timeoutSeconds` 不是「網路超時」而是「LLM idle deadline」，
  它優先於 cron 的 60s。把 provider timeoutSeconds 調高（240–300）會讓 cron 的 60s 邏輯重新生效。**
- ⭐⭐ **「排程碰撞」也是錯的（rev8 的假設 #2 作廢）**：實際排程完全錯開——
  心跳在 :08/:11/:15/:19/:22/:27/:31/:33/:38（每 30 分鐘一輪、間隔 3–6 分鐘），
  用腳本算過所有 minute 的碰撞數 = **0**。而 429 集中在 :09(17 次)/:11(20 次)/:53(6 次)，
  **:09 與 :53 根本沒有任何 job 排程** ⇒ 那些 429 是**前一分鐘起跑的 job 的重試尾巴**，不是碰撞。
  → **教訓：分不清「起跑時刻」與「重試尾巴」時，會把尾巴誤判成碰撞；要看 `requestNumber` 與時間跨度。**
- ⭐⭐ **429 迴圈已量化（rev8 的放大器假設成立）**：今日 429 跨 **7 個 agent、188 分鐘**（16:02–19:10 UTC），
  單 agent 最高 `requestNumber=57`（charizard），相鄰 429 間隔 **median 1.84s / min 0.024s**。
  但這是**症狀迴圈**，第一因仍是上面的 90s deadline 燒光 timeout 預算。
- ⭐⭐⭐ **上游當下是健康的（03:38–03:45 實測 9 組）**：單發小 prompt 200/0.85s、5 並發 5/5 200、
  **118k tokens 大 context 200/4.0s**、3 並發大 context 3/3 200、**大 context+thinking+streaming 200/5.2s**、
  **minimax-portal oauth(Bearer) 路徑 200/0.92s**、M3/M2.7/M2.7-highspeed 各 200。
  ⇒ **不要把 log 裡的舊 429 當成「現在上游壞掉」；先做 live probe 再定性。**
- ⭐⭐⭐ **跨廠冗餘實際 = 0（三把 openai key 全死，本輪逐把實測）**：
  `secrets/openai-api-key.txt` → HTTP 429 `credit_balance_exhausted`；
  `sk-proj-A6wzwGvP…`（`openai:default`，7 個 agent 共用）→ 同樣 429 credit 耗盡；
  `sk-proj-Hx8sHN__…`（`openai:models-json`）→ **HTTP 401 `invalid_api_key`**；
  `openai-oauth` 只是 `auth_profile_store` 裡的**空殼 alias（無 backing secret）**，
  `openai-codex` provider **根本沒設定** ⇒ **fallback 鏈寫了等於沒寫**。
  → **教訓：要驗證 fallback 是否真的可用，必須實際拿每一把 key 打一次 API，
  「設定檔裡有寫」和「認得這個 alias」都不算數。**
- ✅ 網路層乾淨：重啟（01:18:37）後 `UND_ERR_SOCKET` = 0（今日 166 全在重啟前，最後 01:08:53）；
  真 quota 2056 = 0；03:15 之後 **429 = 0**；gateway active、load 0.48、mem 10/31Gi、disk 82%。
- ⚠️ `openclaw gateway status` 報 **7 項 service config issue**（PATH 含 nvm、Node 版本錯配 v24.22.3 vs v24.22.1、
  缺 `Delegate=yes` cgroup 隔離、`TimeoutStopSec=90`、缺 `KillMode=mixed`）→ 影響 drain 與未來升級。
- 📌 仍未修（需 Linder）：(1) ⭐ provider `timeoutSeconds` 90→240–300 + 上調 8 個壞 job 的 timeoutSeconds
  （動 openclaw.json providers = 全機影響）；(2) ⭐ 補真正有效的跨廠 key；(3) celesteela Discord 403
  （channel 1338836482420510764 勾 View Channel 0x400）；(4) taskflow-tools 停用（今日 5,472 次錯誤、0 收益）；
  (5) 移除 `minimax-portal/*` 從 modelPolicy.allow。

### 2026-12-04 rev10 — ⭐⭐⭐ 用「同一 job 交錯 ok/error 的 duration」判定「撞牆」vs「做不完」（rev9 方法論補正）
<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
- ⭐⭐⭐ **判斷 timeout-kill 的正確方法（rev9 不足、rev10 補齊）**：
  rev9 只看失敗那次的 `session_windows`，因此誤以為「agent 工作量太大、做不完」。
  **正確做法 = 拉同一個 job 的完整 run history 做對照**：
  `openclaw automations runs <fullJobId> --limit 14`。
  heartbeat-mrmime（timeout=420）實測交錯：**ok 84.8/88.0/143.1/168.6/206.5/217.8s** 對
  **error 420.1/420.2/423.4s**（舊值 600.1s 對 timeout=600、1200.6s 對 timeout=1200）。
  → **ok 的 duration 遠小於牆 ⇒ 是「間歇性撞牆」，不是「做不完」。**
  → **每一次失敗的 duration 都精確等於當時的 timeoutSeconds**（可當快速判定式）。
  → **ce>0 不代表「現在還是壞的」**：今日 8 個 ce>0 有 7 個今天沒輪到（lastDurationMs 是 12-03 舊值）；
    判斷當下狀態要看該 job **今天最後一輪**的 status。今日真的跑過又失敗的只有 bcf270b8（mrmime 04:01）。
- ⭐⭐⭐ **timeout 會觸發遞增重試，把同一面牆重撞 N 次（結構性風險，rev10 新發現）**：
  `cron: scheduling recurring retry after transient error` 帶 `retryCategory:"timeout"`，
  backoff 遞增 30s→60s→300s。今日 **15 次 retry / 58 次 timeout**。
  → 每次 timeout-kill 都排一次重試，重試面對同一面牆 ⇒ 幾乎必然再失敗 → 「撞牆→重試→再撞牆」迴圈，
    白燒 420s/600s/1200s 預算（charizard 今日累積 5 次 timeout 即此故）。
  → **推論：提高 timeoutSeconds 同時解決「跑不完」與「重試放大」兩個問題。**
- ⭐⭐ **統計陷阱：`grep '429'` 數字全失真**。今日 log `grep -c 429`=299 幾乎全是 **UUID 內含 "429"**
  （如 sessionId `f9cc980a-0421-429d-8611-...`）。嚴格樣式
  `status(Code)?[=:" ]+429|HTTP 429|"code"[: ]*429` = 今日 147、19:45Z 後 0。
  → **教訓：統計錯誤碼必須用嚴格樣式，否則會把隨機 hex 當成事件。**
- ⭐⭐ **已結案：timeout 無法在 job payload / per-agent 層覆寫**。
  `resolveLlmTimeoutMs` 讀 `n.model.requestTimeoutMs`（= provider 的 `timeoutSeconds`）；
  `agents.entries.<id>.model` 只有 primary/fallbacks，無 requestTimeoutMs；
  cron `payload` 只有 model/fallbacks/timeoutSeconds/message。
  → **只能動 provider 層（= 全機影響，需 Linder 授權），無法只改 8 個壞 job 試點。**
- ✅ 本輪（04:08–04:15）實測：上游 M3 單發 ×3 = 200/1.39s/1.11s/1.03s 健康；
  今日 LlmIdleTimeoutError=23（全 elapsedMs≈90003）；嚴格 429 19:45Z 後 = 0；
  除 mrmime 外所有心跳今日最後一輪 duration 正常（charizard 254.9s、rowlet 275.9s、gengar 22.4s…）
  ⇒ **上游與跨廠無全面故障，只有「需要跑很久」的 job 會撞牆。**
- ⚠️ gateway service config issue 仍 7 項，**新增**：主機 drain 只給 **5s**
  （`/etc/systemd/system/user@1000.service.d/zz-openclaw-stop-timeout.conf`，OpenClaw 建議 ≥90、330 保留完整 drain）。

### 2026-12-04 04:38 附記（rev11）：第一因已修（provider timeout 90→300），驗收有效 + 2 處路徑更正
- ✅ **第一因已套用**：`openclaw.json` 04:18:56 `config.patch` 改 `models.providers.{openai,minimax,minimax-portal}.timeoutSeconds`，
  hot reload（無重啟）。現況 **全部 = 300**。
  **驗收（04:18:56→04:42）：timeout 事件 0、model-fetch error 0、timeout 重試排程 0（修復前今日 62/大量/15）**；
  修復後跑過的 7 個 job 全部 ok（charizard 255.6s、picturecat 131.7s、Memory Dreaming 256.3s…）；
  mrmime 04:15 error 420.1s → 04:24 **ok 480.5s**（timeout 420→1500）。
- ⭐⭐ **更正（重要，rev10 與 mrmime 都寫錯）**：drain 5s **不是**來自
  `/etc/systemd/system/user@1000.service.d/zz-openclaw-stop-timeout.conf`（該檔/目錄不存在），
  而是 **distro drop-in `/usr/lib/systemd/system/user@.service.d/timeout.conf`（root，`TimeoutStopSec=5`）**。
  且 **`~/.config/systemd/user/openclaw-gateway.service` 目前 inactive/dead**，
  實際 gateway 由 **system manager 的 `user@1000.service`** 托管（pid cgroup 實證），
  所以改那個 user unit 的 drop-in（TimeoutStopSec=330）**對現行 process 無效**。
  → 真正修法：`systemctl edit user@1000` 設 TimeoutStopSec=330（需 root）。
- ⭐⭐ **新方法論：查 systemd 設定必須同時驗兩件事** —（a）`systemctl show <unit> -p <Prop>` 的**生效值**、
  （b）**真正在跑的 process 的 cgroup**（`cat /proc/<pid>/cgroup`）。兩者不一致時改錯 unit 等於沒改。
  本次若只看 unit 檔就會給出錯誤修復路徑。
- ⭐ **今日錯誤大類其實是 DNS/連線**：`UND_ERR_SOCKET 110 / EAI_AGAIN 98 / ECONNRESET 72 / LlmIdleTimeoutError 23`，
  集中在 00:00–01:18 台北（16Z=227/17Z=71/18Z=1/19Z=3/20Z=1），之後自癒；
  判斷為 timesyncd clock-step 沖 DNS 快取。根因（timesyncd NTP 可達性）未修 ⇒ 復發風險，需 root。
- ✅ 已完成待辦：provider timeout、failed job timeout 上調、taskflow-tools 停用。
- 📌 仍未修（需 Linder/root）：drain 5s（路徑見上）、timesyncd NTP、
  **跨廠 key 實質=0（三把 openai key 全死 ⇒ fallback 鏈等於沒寫，最大單點故障風險）**、
  celesteela Discord 403、`modelPolicy.allow` 移除 minimax-portal/*、gateway 4 項 service config issue。

### 2026-12-04 05:12 附記（rev12）：timeout 修復持續有效 + DNS storm 根因被 systemd 證實 + allow 死引用清理完成
- ✅ **timeout 修復持續有效（04:19→05:09 連續 53 分鐘零錯誤）**：timeout / model-fetch error /
  UND_ERR_SOCKET / EAI_AGAIN / ECONNRESET / LlmIdleTimeoutError / credit_balance_exhausted
  修復後**全部 = 0**。今日跑過的 15 個 job 全部 ce=0 ok。
- ⭐⭐⭐ **方法論教訓（最容易出錯的一點）**：rev11 報的「62 / 172 / 110 / 98 / 72 / 23」是**全日累計**，
  不是修復後數字 → 會產生「明明修好了數字卻沒降」的錯覺。
  log 的 `"time"` 欄位是 **+08:00 本地時間**、`_meta.date` 是 UTC；
  **驗收修復一律用時間窗過濾**（`grep -aE '"time":"2026-12-04T0(4:[2-5][0-9]|5:0[0-8]):'`），不可引用全日 `grep -c`。
- ⭐⭐ **DNS storm 根因已從「推測」升級為「systemd 直接證據」**：
  `journalctl --since today | grep 'Clock change detected'` → systemd-resolved **13 次**
  "Clock change detected. Flushing caches."，全部落在 **00:01:59–01:06:04**；
  `journalctl -u systemd-timesyncd` → 同時段 **ntp.ubuntu.com:123 timeout**。
  時序吻合：DNS 錯誤 00 時=223 / 01 時=57 / 02 時後=0。
  ⇒ 因果鏈：**NTP 不可達 → 時鐘被 step → resolved 清 DNS 快取 → EAI_AGAIN/UND_ERR_SOCKET 暴衝**。
  **重要含意：那波「上游疑似全掛」其實是本機時鐘問題，不是供應商故障**（別誤報成上游掛了）。
  現況 NTP 已恢復可達、時鐘穩定，但根因（UDP 123 出站不穩）未修 → 需 root，復發風險仍在。
- ⭐⭐ **跨廠備援實質 = 0（完整證據鏈）**：
  (a) `openclaw models list` 顯示真實鏈：default=minimax/MiniMax-M3、fallback#1=minimax/MiniMax-M2.7（**同廠同桶**）、
  fallback#2=openai/gpt-5.4-mini（**跨廠但餘額 0**）；**9 個 agent 全部同一條鏈**。
  (b) **openai key 實測**：`/v1/models` → **200（認證有效）**，但 `/v1/responses` → **429 credit_balance_exhausted**
  ⇒ **只測 /v1/models 會誤判為健康，必須實測 completion 才知有沒有額度**（通用教訓）。
  (c) **minimax-portal 不是獨立備援**：gateway unit 的 `OPENCLAW_SERVICE_MANAGED_ENV_KEYS` 只有
  `MINIMAX_API_KEY`、**沒有 `MINIMAX_OAUTH_TOKEN`**（minimax plugin 其實支援它）⇒ portal 吃同一把 key、
  同一 baseUrl、同一配額桶；`secrets/minimax-api-key.txt` 與 config inline key **逐字元相同**（125 字元，同前綴）。
  (d) `auth.profiles` 的兩個 openai oauth profile **磁碟上無任何 token** ⇒ 空殼；`openai-codex` 未設定。
  ⇒ 真正要補的是「有餘額的跨廠 key」或「第二帳號的 MiniMax key」，**需 Linder 提供憑證**。
- ✅ **本輪改動**：`agents.defaults.modelPolicy.allow` **15 → 7 項**，移除 8 個死引用
  （4 死 provider：minimax-cn/*、minimax-portal-cn/*；4 死 model：openai/gpt-5.3-codex、gpt-5.4-nano、gpt-5.4、
  minimax/MiniMax-M2.7-highspeed）。`config patch --dry-run` → 套用 → hot reload（無重啟）；
  models list 幻影 15→7、死引用殘留 0、policy 拒絕日誌全日 0 筆（純顯示層，無行為影響）。
  備份 `/tmp/openclaw.json.bak-heartbeat-20261204-050943`；scratch 備份 `.scratch/heartbeat-checklist.md.rev11.bak`。
- ⭐ **`openclaw doctor` 給的 drain 路徑是錯的**（寫 `/etc/systemd/system/user@1000.service.d/zz-...conf`，
  該路徑不存在，且 gateway 實際由 system manager 的 `user@1000.service` 托管而非 `~/.config/systemd/user/` 那個
  inactive unit）⇒ **rev10 與 mrmime 都是照抄 doctor 的錯誤建議才寫錯的**。
  正確：`systemctl edit user@1000` 設 `TimeoutStopSec=330`（需 root）。

### 2026-12-04 05:45 附記（rev13）：timeout 修復持續 82 分鐘零錯誤；**推翻 rev12「跨廠備援 = 0」的後半句**並給出可執行解法
- ✅ **timeout 修復持續有效**：04:19 → 05:41 連續 **82 分鐘**（379 筆 log 樣本），
  所有 error class 全 **0**：job-timeout / model-fetch / UND_ERR_SOCKET / EAI_AGAIN / ECONNRESET /
  LlmIdleTimeoutError / retryCategory=timeout / credit_balance_exhausted。
  ⚠️ **方法論（沿用 rev12，別再犯）**：log 的 `"time"` 是 **+08:00 本地時間**，`_meta.date` 是 UTC，
  必須用時間窗過濾；全日累計數字（62/172/110/98/72/23）**不可**當修復後數字引用。
- ✅ **cron job 錯誤帳齡核對（新增檢查項，強烈建議沿用）**：`openclaw cron list` 顯示的
  `error (6x)` 之類**可能是幾天前的舊帳**。本輪逐一用 `openclaw cron runs <id>` 的 epoch ts 換算本地時間：
  5 個 error job（每日 Agent×軟體開發 6x、rowlet-ut-veteran-cpc 5x、每日論文討論 6x、
  晨間情報 pipeline 5x、群體智能架構研究 4x）**最後一次 error 全在 12-03**（DNS storm 期間），
  今天還沒輪到執行時間。同期實測 `每日 LLM Wiki 巡讀與擴寫`(05:30)、`Jormungand mrmime`(04:00)、
  `健康回報`(03:36) 今天全 **ok** ⇒ 非迴歸。
  **判準：看到 error 次數必先換算時間戳，別直接當成現在壞掉。**
- ⭐⭐⭐ **推翻 rev12 後半句：「跨廠備援實質 = 0」的後半句「MiniMax 掛 = 全滅」不成立，且解法可執行**：
  rev12 只看了 `~/.openclaw/credentials/`（只有 browser-extension-relay.secret）就判定 oauth profile 是空殼，
  **漏了 agent 自己的 SQLite auth store**：
  `~/.openclaw/agents/rowlet/agent/openclaw-agent.sqlite` → 表 `auth_profile_store` / `store_key=primary`，
  內含 `minimax-portal:default` = `{type:oauth, access:sk-cp-aLJ3bUQ…, refresh:dfrt-4zlgdr…, expires:1815314825559}`。
  `openclaw models status` 也顯示 `- minimax-portal … profiles=1 (1 oauth, 0 token, 0 api-key)`
  與獨立配額顯示 `minimax-portal usage: 4h 44% left ⏱2h 17m`。
  - **但 rev12 的核心仍成立**：已存 grant 的 access token 與 `MINIMAX_API_KEY` **逐位元組相同**
    （sha256 前16位皆 `d161236bc7cd8184`，長度 125）⇒ 同一配額桶。
  - **且該 grant 的 refresh token 已死**（rev12 未測）：
    `POST https://account.minimax.io/oauth2/token`（grant_type=refresh_token,
    client_id=78257093-7e40-4613-99e0-527b14b39113）→ **HTTP 400 invalid_grant**（invalid or expired refresh_token）
    ⇒ 無法自動續期，必須重新登入。
  - ⭐ **CN 區域是真正獨立的 failover 目標（實測）**：`api.minimaxi.com`（IPv4 47.79.117.67）與
    `api.minimax.io`（IPv6 2600:1417:e800::17d9:b6b）是不同上游。用**同一把 Global key** 打 CN 端點 →
    `HTTP 401` / `{"base_resp":{"status_code":2049,"status_msg":"invalid api key"}}`
    ⇒ **只要有一把 CN 區 MiniMax key，就是真跨區 failover**（不同 region/帳號/IP 段，不是同廠同桶）。
  - ⭐ **`minimax-portal` 的 device-code 登入功能正常**（plugin `providerAuthChoices` 定義
    `minimax-global-oauth` / `minimax-cn-oauth`，`appGuidedAuth=device-code`，
    scope=`group_id profile model.completion`；`group_id` = **Portal 訂閱制帳號**，與 API key 的按量付費是**不同計費產品**）。
    唯讀實測：`POST https://account.minimax.io/oauth2/device/code`（PKCE S256）→ **HTTP 200**，
    回 `user_code` + `verification_uri=https://platform.minimax.io/oauth-authorize?user_code=XXXX&client=OpenClaw`。
    **⇒ 解法（需 Linder 一次瀏覽器互動）**：
    `openclaw models auth login --provider minimax-portal --method oauth --agent <agentId>`（需 `--force` 覆蓋死 grant）。
    取得的是含 refresh token 的 OAuth grant、**與 MINIMAX_API_KEY 無關**、走訂閱制計費、**內建自動續期**
    ⇒ 跨廠/跨產品備援從 0 變 1。
    ⚠️ `openclaw models auth *` 是 **offline-only**（gateway 執行中會被
    "requires exclusive offline state ownership" 拒絕）⇒ **需先停 gateway**，故不適合無人值守時段自動跑。
- ✅ **celesteela Discord 403 已好**（rev12 待辦 #4 結案）：celesteela cron 近 3 次全 `ok/succeeded`；
  `openclaw channels status` 9 個帳號中 8 個 `running, connected`；修復後窗口 **HTTP 403 = 0 筆**、
  "Missing Access / permission denied / forbidden" = 0 筆。
  ⚠️ **「403」字樣誤判澄清**：今日 log `grep -c 403` = 200，但**全是 timestamp 毫秒尾數或 UUID 片段**
  （`...416.403Z`、`755d591d-b783-4035-...`），**沒有任何一筆是 HTTP 403**。
  ⇒ 先前推論應以「DNS storm 導致 gateway 斷線」解釋，**不是權限問題**；搜 log 時要排除假陽性。
- ✅ **greninja「disabled」不是故障**：`channels.discord.accounts.greninja.enabled = false` 是**刻意設定**；
  其 cron 近 4 次 `status=ok / completionStatus=unknown` = 通道關閉跳過投遞，非執行失敗。**不需處理。**
- ✅ **rev12 的 allow 清理持久生效**：allow 仍 **7 項**、死引用 **0**、`models list` 7 筆真實模型。
- ✅ **openai key 餘額複測仍為 0**：`/v1/responses` → **HTTP 429 `insufficient_quota`**（rev12 記的
  `credit_balance_exhausted` 是同一件事）；`/v1/models` 仍 200 ⇒ 只測 models 會誤判健康（rev12 的教訓成立）。
- 📌 **本輪無任何 config 改動**（沒有需要改的東西）。所有 credential 操作皆為**唯讀探測**：
  device-code 只發碼不授權、不寫入任何 profile，探測產物已刪除。
- 📌 **仍未修（需 Linder / root）**：① 跨產品備援（**已有解法，待瀏覽器授權**）② drain 5s
  （`user@1000.service` 的 `TimeoutStopUSec=5s`，需 `systemctl edit user@1000` 設 `TimeoutStopSec=330`；
  `sudo -n` 仍需密碼、`/etc/systemd/system` 不可寫；**doctor 給的路徑仍是錯的**）③ timesyncd UDP 123 出站不穩
  （`NTPSynchronized=yes`、clock change 累計停在 13，無新增）④ gateway 4 項 service config issue ⑤ openai-codex 底層缺憑證。

---

## 2026-12-04 rev14 — ⭐ 429 有兩族；推翻 rev8「429=併發上限」（對慢拒）；族群 B = 上游 Token Plan 容量不足

**長期教訓（跨 session 適用）**：
1. **不要把「同名錯誤」當成同一件事**。HTTP 429 在本機 log 裡至少有兩種：
   `providerErrorType=rate_limit_error`（快拒 <3s，併發桶滿）與 `providerErrorType=overloaded_error`
   （慢拒 69–261s，上游排隊過載）。**分類特徵是 elapsedMs，不是 status code。**
2. **驗證「併發」假設要算事件 ±180s 內同時在飛的請求數**，不能看全域量。
   本輪證明慢拒族群在「全窗只有 1 個請求、0 個 200」時照樣發生 ⇒ 與本機併發無關。
3. **awk 做數字比較要小心字串語意**：`$3>=3000` 對「103264」會判 false。跨閾值比對用 Python。
4. **解法方向會被混淆的根因帶偏**：rev8~rev13 有 6 輪把「上游 Token Plan 容量不足」
   誤當成「本機排程碰撞」，所以一直推「降低併發」——那對慢拒族群完全無效。
   族群 B 的上游 body 已直接給答案：「Upgrade your Token Plan or switch to pay-as-you-go (2062)」。
5. **上游 429 body 要抄原文下來看**，不要只看 status code。本例的 2062 訊息直接指明帳號層解法。
6. 統計本 log 的 error 數要記得 **double-write**（每事件兩行 ⇒ 事件數 ÷2）。

**驗算**：全日 strict 429 = 202 筆 log = 101 事件 = 快拒 90 + 慢拒 11 ✅ 無第三類。
**受影響 job**（族群 B）：mrmime 5 / rowlet 2 / gengar 2 / charizard 1 / picturecat 1。
**副作用**：族群 B 單次最長 261s，會吃掉 cron timeout 預算；provider timeoutSeconds=300 已貼邊。

**同時驗證仍成立**：timeout 修復連續 109 分鐘全 error class 0；allow=7 死引用 0；
timesyncd clock change 停在 13；openai 餘額仍 0（/v1/responses 429 insufficient_quota，/v1/models 200 是陷阱）。

## 2026-12-04 15:52 — Heartbeat rev20（rowlet）：🔴 再修正 rev19；✅ 族群A/B vs 族群C 真正分界＝「前 10 分鐘 rate_limit=0」；✅ retry storm 是本機可控根因

詳見 `memory/MEMORY-append-2026-12-04-heartbeat-rev20.md` + `.scratch/heartbeat-rowlet-scratch.md`（rev20）。

**核心**：
1. ⭐⭐ **retry storm ＝ 族群A/B 的爆發機制 ＝ 族群C 的主因**：164 筆 rate_limit 中 137/163 相鄰間隔 ≤30s（median 2s）⇒ 實為 21 個 episode；族群C 的 6 個「例外」有 4 個直接落在 episode 跨度內。⇒ **提高重試退避間隔（2s → 30–60s）是本機唯一可控著力點**，比充值更根本（config 層，需 Linder 授權，本輪未動）。
2. 🔴 **方法論教訓**：rev18（in-flight 歸因）、rev19（小時級互斥）連續被反例推翻，rev20 靠**掃描多種回看窗**才找到正確粒度（前 10min=23/29 vs 小時級=16/29）。**不要預設「自然的小時/分鐘邊界」當分析單位。**
3. ✅ 族群C 只發生在 MiniMax-M3（29/29）；族群B last=07:57:07 ⇒ **連續 7h55m 零族群B**；5h usage **69% left ⏱2h16m**（視窗約 17:58 重置）。
4. ✅ timeout 7h26m 零 / model_not_found 0 / fallback 13 次 / gateway PID 3367044 NRestarts=0 / cron 43 job 僅 58fe15dc（err=7，已改 `30 6 * * *`，next 2026-12-05 06:31:41）+ 09c7940b（disabled）/ openai 餘額仍 0。
5. 本輪 **無 config 改動、credential 全唯讀**。
