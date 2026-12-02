# 2026-12-02 05:30 LLM Wiki 巡讀成果（cron ae91b967）— Hermes self-improvement loop 複核

## ★ 執行結果（★ 12-01 以來第一次 wiki job 跑成）
- status: **ok** / completionStatus: succeeded / delivered: **True**
- duration: 811,024 ms（**13.5 分鐘**）；tokens in=**202,787** / out=**52,684**
- 對照 12-01 05:30 同槽：153 s 死於 overloaded_error，in=39,332 / out=**171**

## ★ 選篇
`wiki/concepts/hermes-self-improving-loop.md`（建立 2026-06-23，閒置 5.5 個月；frontmatter `updated: 2026-06-23`）
- 理由：頁面標 `codeSource: hermes-agent-source` + `upstream` → 有對應 raw 可查
- 覆蓋檢查：全站 grep 兩個新 ID 皆 0 命中

## ★★★ 對方不可能知道的具體事實
1. **★ 版本落差 9 個 minor**：本地 raw 快照 `raw/code/hermes-agent-source.bak-2026-06-23/` 的 `pyproject.toml` 宣告 `version = "0.14.0"`（2026-06-23 擷取）→ upstream 現行 stable **v0.23.5（2026-11-28）**；upstream 現行 canary **v0.23.5+canary（2026-12-01，每日自動發佈）**。★ 本 vault 內 Hermes 條目的最大版本落差。
2. **★ 被複核頁面有 6 項事實錯誤**（全部已修）：
   - tool 名稱：初版寫 `skill_create` → 實際是 **`skill_manage`**（actions: create/edit/patch/delete/write_file/remove_file）。全 repo grep `skill_create` 只命中 achievements 外掛的一個 metric id，**不是 tool 名**。
   - 組件數：初版文字說「5 個組件」，表格列 **6 列**。
   - 整塊遺漏 **curator**（回收機制）。
   - 整塊遺漏 **write-origin provenance**。
   - **Honcho 從內建組件降級為選配 plugin**（v0.22.0 記憶提供者外移；已驗 v0.23.5 `plugins/memory/` 只剩 byterover + retaindb）。
   - OpenClaw 對比欄「Session search：沒有」**已過時**（現存 `sessions_search` / `memory_search` / `memory_get` / `skill_workshop`）。
3. **★ curator 具體參數**：生命週期 `active → stale → archived`（**30d / 90d**）、**never auto-deletes（只 archive，可復原）**；★ **禁用遞迴 nudge** —— `curator.py:1708-1710` 設 `_memory_nudge_interval = 0`（curator 不得再生成自己的 review）。★ `min_idle_hours=2` + `interval_hours=168` → 實際觸發頻率**遠低於 7 天**且文件未給分布。
4. **★ provenance 是回收權限的授權依據，不是 metadata**：`ContextVar` 分 `foreground` vs `background_review`，**只有後者 `mark_agent_created`**。→ 反例：使用者明說「幫我寫個 deploy runbook」→ 若不分流，30 天 stale / 90 天 archive，**使用者的資產被靜默回收**。
5. **★ 使用者否決權**：v0.14 的 `pin` 只擋刪除（原始碼明文允許 patch 通過：「pin only guards against irrecoverable loss」）；v0.23.0 的 **`lock`** 才補到寫入層（含 `terminal` 寫入目標分析），**`--yolo` 仍擋**，且**agent 撤不掉**（連 `skills/.usage.json` 本身都受保護）。★ 但上游自陳 **lock 是 policy check, not a sandbox** → 硬邊界須落在檔案系統權限層。
6. **★ `.usage.json` 是控制面＋狀態面的單一 sidecar** → 壞掉＝全 profile 的 lock/pin/usage count 全失。

## ★ 本輪定調
**「self-improvement loop 必須同時有生成面、回收面、權限面。」**
- T1 回收面不可缺 —— 官方 curator 文件原話：沒有維護就會累積成「dozens of narrow near-duplicates that pollute the catalog and waste tokens」
- T2 provenance 是回收權限的授權依據
- T3 使用者否決權必須強於 agent 的所有寫入路徑
- ★ 與既有 wiki 定位：既有條目問「skill 好不好／可不可信」；★ 新條目問「**該不該被自動動**」→ 答案在**出生來源**裡。兩派（准入派 vs 回收派）可疊加。

## ★ 檔案異動
- 新增 raw（6 檔、332 KB，**未修改任何既有 raw**）：`raw/web/hermes-self-improvement-loop-2026-12-02/`
  - `v0.22.0-release-notes.md`(119 KB)、`v0.23.0-release-notes.md`(81 KB)、`v0.23.5-release-notes.md`(2.2 KB)
  - `upstream-v0.23.5-agent-curator.py`(69 KB)、`upstream-v0.23.5-tools-skill_lock.py`(22 KB)、`upstream-v0.23.5-curator-docs.md`(31 KB)
- 新增頁面（2）：`wiki/sources/2026-12-hermes-self-improvement-loop-curator-lock.md`、`wiki/concepts/self-improvement-loop-needs-write-origin-provenance.md`
- 更新頁面（3）：`wiki/concepts/hermes-self-improving-loop.md`、`wiki/index.md`、`wiki/log.md`（§ 2026-12-02 05:45）
- 圖譜：以既有 `tools/add-wiki-pages-to-graphify.py` 建連結（`npx graphifyy link` 經實測**無 `link` 子指令**）；備份 `graphify-out/graph.json.pre-hermes-curator-20261202`

## ★ 保留／未驗證
- 靜態原始碼閱讀**未實際執行 Hermes v0.23.5** 驗證行為
- 9 個版本**未逐版通讀**（只覆蓋與 self-improvement loop 直接相關者）
- curator LLM review 品質**無公開評測**
- `30d`/`90d` 是**預設值非實測臨界點**（對低頻關鍵 skill 可能錯 → 正是需要 pin/lock 的原因）
- ★ 未 commit（llm-wiki 尚有其他未提交變更，不整批 commit）
