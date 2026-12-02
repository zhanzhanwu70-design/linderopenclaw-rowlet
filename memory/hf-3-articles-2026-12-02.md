# 三則 HF 條目 — 內文數字補齊（2026-12-02 05:2x）

抓取方式：curl -4，**每則抓兩次、位元組數一致才採用**（193622 / 143896 / 187041）。
鏈路狀態：到路由器 LAN ping avg 4.08 ms、0% loss、0 discard（★ 對比 12-01 的 121ms / 12,669 discarded → **鏈路已恢復**）。

## 1. Taking Trainium3 to the Track: Generating Videos with LTX-2.5
- URL: https://huggingface.co/blog/video-trainium3
- datePublished: `2026-11-27T00:00:00.779Z` ＋ 頁面自印 `Published November 27, 2026`
- 作者: David Corvoysier / Jingya Huang / Sayak Paul
- 硬體: `trn3.48xlarge`（AWS Trainium3，**64 NeuronCores**），取得 **一個月** 試用
- ★ 關鍵數字: **10 秒片段（2048×1024，含聲音）耗時 22–23 秒，只用半台機器**（模型載入完後）
- 對照組: LTX 官方線上 API 自稱 10 秒 1080p 需 23.7 s → **本實測快約 1 秒**
- ★ 對照組缺失: **CUDA 無可對照實測數字**，只有 LTX 自稱「四張 B200、10 秒 720p、6.8 s」且未交代量測方式 → ★ **這是「對方不可能知道」的具體事實：★ 唯一存在的 CUDA 數字是廠商自己宣稱、量測方式未公開**
- 成熟度: 個人實測部落格，非官方 benchmark

## 2. Introducing the llama.cpp benchmark dashboard for AMD Ryzen and Radeon
- URL: https://huggingface.co/blog/ggml-org/llamacpp-amd-bench
- datePublished: `2026-11-26T11:37:17.440Z`（dateModified 相同）＋ 頁面自印 `Published November 26, 2026`
- 作者: angt / ggml-org / Simon Pagezy / Abdennacer Badaoui
- ★ 硬體選項僅兩款: **Radeon 8060S (gfx1151)**、**Radeon AI Pro R9700S (gfx1201)**
- ★ 兩項測試: **PP512**（處理 512 輸入 token，不生成）、**TG128**（生成 128 token，context depth 起始為 0 / `n_depth=0`）
- 指標: `avg_ts`（平均 tokens/sec）；另有 Context scaling 頁籤看 context 增長時 TG 吞吐變化
- ★ Build history 頁籤: 跨所有已記錄 build 追蹤 PP512／TG128
- 成熟度: 公開 dashboard＋公開 benchmark workflow 與結果（可複現）

## 3. Swarms, Flocks, Gangs: How to build, train, and evaluate multi-agent systems
- URL: https://huggingface.co/blog/training-swarms
- datePublished: `2026-11-26T00:00:00.778Z` ＋ 頁面自印 `Published November 26, 2026`
- 作者: ben burtenshaw / Kashif Rasul
- 設定: **四個 agent、共用同一個 language model**、verifiable task、每題 **8 次嘗試**、batch = 256 team attempts
- ★★ 核心數字表（updates 1–5 vs 71–75 的平均）:
  | 指標 | 1–5 | 71–75 |
  |---|---|---|
  | Success | 6.56% | 82.34% |
  | Generated tokens per team | 12,826.9 | 8,026.0 |
  | Messages per team | 3.48 | 6.28 |
  | Broadcasts per team | 2.38 | 5.73 |
  | 每 agent 恰一次 broadcast 的 team | 4.06% | 18.20% |
- ★ checkpoint 75: 四 agent team 解出 32 個 held-out 題中的 **26 個（81.25%）**
- ★ **論文報告 200 次更新後四 agent 成功率 93.2%**（★ 本實驗 75 步只到 81.25% → ★ **兩個數字不可混用**）
- ★ **token 效率: 每次嘗試少用 37.4% token（約 13k → 8k）**；batch 75 本身平均 7,624 tokens/team
- ★★ **誠實限制（原文自述）**: *"These are training measurements; we did not retain held-out token-efficiency measurements for the trained checkpoint."* → ★ **token 效率只有訓練期數字，沒有 held-out 的 token 效率**
- ★ 成本: 範例在 HF Jobs 上跑約 **5 小時 / 2×H200，約 $50**
- ★ 設計限制（原文）: *"Mixing agents' context together through communication is not an inherent performance boost compared to a single agent. The model needs to learn to communicate through training."*

## 排除／注意
- 三則日期均為 11-26／11-27，★ **不是 12-02 新聞**，只能標為「清單補登／再發」。
