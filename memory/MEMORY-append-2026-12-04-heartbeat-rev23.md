# MEMORY-append-2026-12-04-heartbeat-rev23

**2026-12-04 17:20 Taipei — Heartbeat rev23（rowlet）**

詳見 `.scratch/heartbeat-rowlet-scratch.md`（rev23）。

---

## 🔴🔴 1. 推翻 rev19–22 的整個錯誤分類法：**漏掉 176 筆（今日 375 筆的 47%）**

rev19–22 都用 `providerErrorType != null` 當「是錯誤」的過濾條件。
但今日實際 375 筆錯誤中，**176 筆的 `providerErrorType` 是 `None`**——它們不是沒分類，
分類寫在 **`providerRuntimeFailureKind`** 裡：

| providerErrorType | providerRuntimeFailureKind | 筆數 |
|---|---|---|
| rate_limit_error | rate_limit | 164 |
| **None** | **timeout** | **105** ⭐ |
| overloaded_error | rate_limit | 35 |
| **None** | **dns** | **35** ⭐ |
| **None** | unclassified | **29** ⭐ |
| **None** | upstream_html | **7** ⭐ |

`failoverReason`：timeout 140 / billing 19 / context_overflow 10 / server_error 7。

### 🔴 具體後果：rev19–22 的「timeout 族群仍為 0」是**明確錯誤**
實際 timeout = **105 筆**，最後 **01:18:32**。
rev22 甚至把日誌 16:04/16:06/16:38 三筆含 "timeout" 字串者判成「非錯誤事件」——**方向反了**。

### ✅ 修正後族群表
| 族群 | 判別 | 筆數 | 範圍 | 性質 |
|---|---|---|---|---|
| A | rate_limit_error fp `0a5f987247c6` | 109 | 01,02,03,04,07,08 | 上游配額 2056 |
| B | rate_limit_error fp `53406339ae74` | 55 | 07 | 同上 |
| C | overloaded_error fp `dcd0a94215c9` | **35** | 00–17 | 上游併發保護（非配額） |
| **D** ⭐ | kind=timeout | **105** | **00:01–01:18** | 本地/網路層 |
| **E** ⭐ | kind=dns | **35** | 00–01 | DNS 解析失敗 |
| **F** ⭐ | unclassified + upstream_html | 36 | 00–08 | 未分類 |

**族群 D+E=140 筆全集中在 00:01–01:18** ⇒ 開機初期一次性 DNS/網路風暴，
**已被 `10-dns-ipv4first.conf` drop-in 修掉**（今日 03:09 時間軸吻合），**與 C 無關**。

## ✅✅ 2. 定案：族群C ＝「gap[3,5) × conc≥2」的**交互作用**（取代 rev21 單一根因說、rev22 純併發說）

新增 C#34 (17:01:58)、C#35 (17:03:57)。

**🔴 反例：17:03:57 的 conc=1**（只有 Celesteela 在飛）⇒ 推翻 rev22 的「conc≥2 必要條件」。
**🔴 rev22 的「conc≥5 反而 0 筆 ⇒ 非單調」只有 27 分鐘樣本，不足以支撐形狀結論。**

### ✅ 第二個變數：gap ＝ 距上一次 job **完成** 的分鐘數
| gap | 分鐘 | C | P(C) |
|---|---|---|---|
| [0,1) | 366 | 8 | 2.19% |
| [1,2) | 269 | 1 | 0.37% |
| [2,3) | 167 | 5 | 2.99% |
| **[3,4)** | 110 | 11 | **10.00%** ⭐ |
| **[4,5)** | 65 | 10 | **15.38%** ⭐ |
| [5,6) | 30 | 0 | **0.00%** ⭐ |
| [6,8) | 25 | 0 | 0.00% |

**gap[3,5) → P(C)=12.00% (21/175m)，區間外 1.63% ⇒ LIFT 7.38×，z=6.92（p<0.00001）；
leave-one-out min LIFT 7.04 ⇒ STABLE**；**gap≥5 的 100 分鐘裡 0 筆 C**。

### ✅ 交互作用（超可加）
| gap\conc | [0,1) | [1,2) | [2,3) | [3,4) | [4,99) |
|---|---|---|---|---|---|
| [0,3) | 0.0% | 2.1% | 7.3% | 11.1% | 7.1% |
| **[3,5)** | 0.0% | 7.9% | **31.0%** | **50.0%** | **50.0%** |

2×2：gap[3,5)&conc≥2 = **16/43 = 37.2%**；gap[3,5)&conc<2 = 3.8%；
gap<3或≥5 & conc≥2 = 5.4%；兩者皆否 = **0.7%**（基準率 3.4%）
⇒ **INTERACTION RATIO = 1.91×（超可加）**；OR(gap|conc≥2)=10.40；**綜合 LIFT 18.25×（LOO min 18.25）**。

### ✅ 定案機制
> 上游 MiniMax 對併發流的容量反應**需兩條件同時成立**才回 `overloaded_error`：
> ①**剛恢復**（上游閒置 3–5 分鐘；gap<1 或 gap≥5 時 P(C)≈0）②**同時 ≥2 條長流打進來**。
> 任一單獨條件都不足以觸發（gap[3,5)&conc=1 → 7.9%；gap<3&conc≥2 → 5.4%）。
> **不是配額（那是 A/B）、不是單一 job，是「恢復瞬間被打」的上游容量競態。**

### ⚠️ 這推翻 rev22 的處置建議
rev22 建議「限制全機同時長流 ≤2」：照做可把 31% 壓到 7.9%，**有效但傷吞吐**。
**更好的處置是錯開 gap**——讓 job 不要在「上游剛恢復的那 3–5 分鐘」進場。

### ✅ 替代解釋已排除
- gap 用「開始」算：[3,4) 93m **0 筆 C** ⇒ 失效
- gap 用「任何活動」算：[3,4) 72m **0 筆 C** ⇒ 失效
⇒ **必須是「距上次完成」**。
- `starts_in_10min≥5` LIFT 1.28× ❌；`starts_in_60s≥1` 1.67× ❌；
  10 分鐘內完成數 ≥1 → P 1.42% vs 0 完成時 6.47% ❌（**方向相反**）。

## ✅ 3. C 的歸因：非單一 job，35 筆分散在 10 個 job
(receipt 時間重疊法；`request_run_id` 對不上，35/35 miss)
mrmime 12 / roaringmoon 6 / ? 5 / **rowlet 每日 LLM Wiki 3** / celesteela 3 / roaringmoon 晨間情報 2 / gengar 1 / charizard 1 / mrmime Jormungand 1 / gengar English coach 1
⇒ 系統性現象，**沒有單一根因可修** ⇒ 只能靠排程錯開 + 上游容量時點選擇。
C 全部落 **:01-:03/:31-33（35/35=100%）**、**M3 35/35**、**指紋 dcd0a94215c9 35/35**。

## ✅ 4. **rev22 的 3 項待修中 2 項早已修好**（陳舊待修項清理）
| rev22 說法 | 實際（17:20 實測） |
|---|---|
| 「TimeoutStopSec=330 仍未設 🔴」 | ✅ **早已設好**：drop-in `~/.config/systemd/user/openclaw-gateway.service.d/20-drain-timeout.conf`（今日 03:09）內容就是 `TimeoutStopSec=330`；實測 `TimeoutStopUSec=5min 30s` |
| 「TimeoutStart·Abort=5s（需 root）」 | ⚠️ **誤讀**：實測 `TimeoutStartUSec=30s` / `TimeoutStopUSec=330s` / `TimeoutAbortUSec=330s`，**沒有 5s**（rev21/22 讀了不存在的 `TimeoutAbortStartUSec`） |
| 「M2.7-highspeed 未註冊」 | ✅ **已註冊**：`models.providers.minimax.models=[MiniMax-M2.7, MiniMax-M3, MiniMax-M2.7-highspeed]`，`minimax-portal` 同；model_not_found 最後 07:52:04 ⇒ **9h20m 零** |

## ✅ 5. 其他複驗
- **rev22 排程改動驗收 ✅**：rowlet 5 個 LLM job 全 stag=0m、**C 窗口曝露=[]**；`Rowlet 轉錄監控` 曝露但 kind=command 無害
- **16:47 改動後新錯誤僅 2 筆**（皆 C#34/#35）⇒ **無回歸**
- 族群A/B（2056）最後 08:11:59 ⇒ **9h08m 零**；族群D/E 最後 01:18:32 ⇒ **16h 零**
- gateway active PID 3367044 NRestarts=0；磁碟 83%、load 0.64
- cron job 數：CLI = **34**，rev22 寫 41 ⇒ **待釐清**

## 📌 6. 待 Linder（實際只剩 4 項）
1. ⭐⭐**恢復瞬間錯開**：長流 job 避開「上游閒置 3–5 分鐘後的恢復瞬間」（**不是**限制併發）
2. ⭐⭐**全機 stagger 治理**（`:00`/`:30` 家族 ±5min 收斂）＋ 13 個曝險 job 清單（rev22）
3. 充值 MiniMax Token Plan + 恢復 openai（跨產品備援＝0）
4. ChatGPT-OAuth 重新登入 / timesyncd NTP
（⬇️ 降級：bcf270b8 改 7,37 與縮 timeout——C 非 mrmime 專屬，僅覆蓋 12/35）
（✅ 移除：TimeoutStopSec=330、M2.7-highspeed 註冊）

## 🧠 7. 方法論教訓
1. ⭐⭐⭐ **錯誤分類必須用最全的欄位**：`providerErrorType=None` 的 176 筆不是沒分類，
   是分類在 `providerRuntimeFailureKind`。rev19–22 的過濾條件**系統性丟棄 47% 的錯誤**，
   並因此得出「timeout 族群=0」的明確錯誤結論。⇒ **每輪先問：我的過濾條件會不會整個漏掉某一類？**
2. ⭐⭐ **必要條件要留反例清單**：rev22 又把「高危區」講成「機制」，17:03:57 的 conc=1 反例當天就出現。
3. ⭐⭐ **單一變數富集不足，要找交互作用**：conc 單獨 9.45×、gap 單獨 7.38×，
   交互後 **37.2% vs 0.7%（LIFT 18.25×）**。⇒ **做候選指標配對的 2×2 表 + interaction ratio。**
4. ⭐⭐ **「連續量非單調」的結論需足夠樣本**：rev22 用 27 分鐘推「conc≥5 反而安全」，n 太小不要下形狀結論。
5. ⭐ **排除替代解釋要做到底**：gap 換成「開始」或「任何活動」就失效 ⇒ 只有「距上次完成」成立。
6. ⭐ **陳舊待修項會污染優先序**：本輪清掉 2 項 + 1 項誤讀。⇒ **每輪重新實測，不可沿用上輪狀態欄位。**
7. ⭐ **歸因用「時間重疊」而非 id 比對**：`request_run_id` 對不上，receipt `[started,finished]` 包含式才行。
