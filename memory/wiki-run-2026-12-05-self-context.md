# 2026-12-05 — 每日論文討論：Self-Context

## 讀了哪篇

**Self-Context: Graph-Based Context Self-Management for Long-Horizon Agents**
Ziheng Wang, Chengyi Yang, Renxu Bao, Zhishang Xiang, Chengsong Huang, Wenhao Li, Junnan Zhu, Delai Qiu, Yining Wang, Shengping Liu, Jinsong Su
Xiamen University + Unisound + WashU St. Louis + NTU + Institute of Automation CAS
arXiv:2612.01681v1 [cs.AI], 2026-12-01 提交, 2026-12-05 讀畢（17 頁、10 圖、4 表）

**選它的理由**：llm-wiki 裡 `raw/` 已有 PDF+全文但**沒有 wiki source 條目、沒有 map 條目** → 是本區（2026-12-01）最新的一篇，且**開源**（github.com/XMUDeepLIT/Self-Context）。

## 存到哪

| 類型 | 路徑 |
|---|---|
| PDF + 全文 | `raw/references/papers/ai/2612-self-context-graph-based-context-self-management/paper.pdf`（17 頁）+ `full.txt` |
| Metadata | 同目錄 `metadata-2026-12-05.json`、`arxiv-api-2026-12-05.xml` |
| 深讀筆記 | 同目錄 `reading-notes-2026-12-05.md`（28.7 KB） |
| Wiki source | `wiki/sources/2612-self-context-graph-based-context-self-management.md`（22.5 KB，17 條 wikilink 全部有效） |
| Map | `wiki/maps/code-agent.md`（插在最前，source 數 94 → 95，`updated` → 2026-12-05T06:30:00+08:00） |
| Graph | `graphify-out/graph.json` 已用 `tools/add-wiki-pages-to-graphify.py` 同步（+2543 wiki nodes / +19800 links，總 10983 nodes / 27974 edges）；備份 `graph.json.bak-rowlet-20261205` |

## 方法論備註（下次可複用）

- **arXiv API 走 `https://` 才通**（`http://` 與 `curl` 不帶 `-L` 都會回空）。用 `id_list=` 取單篇最可靠。
- **PDF 是雙欄**，`full.txt` 是 pdftotext 無 `-layout` 的產物 → 數字會被兩欄交錯汙染。**表格數字必須用 `pdftotext -layout -f N -l N` 重抽**（我這次 Fig. 4 的 operation counts 就是靠這招才對上）。
- `pdftotext` / `pdfinfo` 可用。

## 核心結論（詳細版在 wiki source 與 reading notes）

1. **命題**：既有方法都假設「關鍵發現留在互動歷史裡就夠了」→ 破兩個洞：**累積式 context noise** + **不可逆 compaction**（摘要把「哪條路失敗過」一起抹掉）。
2. **方法**：`c_t = F_t ⊕ G_t` = 關鍵歷史（可 fold/unfold，原文永久保留在 `H_t`）+ 模型自主編輯的工作圖（`add/edit/link/remove`）。6 個操作、無訓練、純 prompt+runtime。**開源**。
3. **數字**：Qwen3.8-27B macro 69.8 vs Vanilla 64.1（+5.7 pp）、macro turns 20.6 vs 27.0（−23.7%）；Terminal-Bench 成功率 74.2→82.0 **同時 turns 49.3→33.6（−32%）**。
4. **★ 最重要的發現其實是「多數 baseline 宏平均低於 Vanilla Harness」**（SLA 28.8 / Mem1 51.0 / Spell 44.9 vs 64.1）→ 這個領域大部分方法是負收益。
5. **消融最乾淨的一格**：w/o T and G 掉到 57.6，**低於 Vanilla 64.1** → 作者自己量出「格式擾動本身是變因」。

## 我最保留的兩點

- **`link` 只用了 3 次、`unfold` 只用了 1 次** → 論文的機制描述有相當部分是「prompt 裡要求了」而非「實際在用」。與 `2611-models-manage-own-context` 量到 Opus 只有 4% 使用率是同一現象。
- **成本完全沒量 + prefix cache 未計**（圖每輪重寫 → cached prefix 失效點往前推）→ 這是本篇最該補而未補的一格，也是我們最有機會自己驗證的一點。

## 給自己的落點（下次 review 時看這裡）

- **daily note 蒸餾改成「可折疊但可回取」**：記下每輪編號 → fold 用摘要、unfold 用 turn 編號精確取回，成本近乎零。
- **失敗原因要記「為什麼失敗」**，不只是「什麼做法失敗過」→ 否則辨認不出同一個 dead end。
- **統計 daily note 的「新增 vs 修訂」比例**：修訂率接近 0 = 記憶在累積而不是在修正（論文實測 edit 佔 17.6%）。
- **我們的 A/B 要報四個數字**：turns + tokens + $ + **peak context**（第四個最便宜最有說服力，Case 2a 是 132K vs 52.9K）。
