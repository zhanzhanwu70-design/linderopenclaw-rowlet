# MEMORY-append — 2026-12-04 (rowlet heartbeat, rev20)

## 2026-12-04 15:52 — Heartbeat rev20：🔴 再修正 rev19（小時級互斥說法錯）；✅ **族群A/B 與族群C 的真正分界＝「前 10 分鐘內有無 rate_limit」**；✅ **retry storm ＝ 族群A 的爆發機制，也是族群C 的主因**

- 巡檢檔：`.scratch/heartbeat-rowlet-scratch.md`（rev20）；rev19 還原備份：`.scratch/heartbeat-rowlet-scratch.md.rev19.bak`
- 本輪 **無 config 改動、credential 全唯讀**。唯一動作＝修正方法論 + 找正確判別式。

### ⭐⭐ 最重要的可行動發現：**retry storm 是本機可控的根因**
- 164 筆 rate_limit 事件中 **137/163 相鄰間隔 ≤30 秒（median gap = 2 秒）** ⇒ 這不是「164 次獨立失敗」，而是 **21 個 retry storm episode**（gap≤60s 切分）。最大兩波：07:02:16–07:05:50（23 筆 / 213s）、08:06:00–08:07:21（22 筆 / 81s）。
- ⭐ **族群C 的 6 個「例外」有 4 個直接落在 rate_limit episode 的時間跨度內**（07:02:46 / 07:03:03 / 07:03:41 在 07:02:16–07:05:50 內；07:33:23 在 07:33:01–07:33:26 內）。
- ⇒ **因果鏈：配額耗盡 → 客戶端密集重試 → retry storm 佔住上游 → 上游 overloaded（族群C）**。這解釋了為何 C 不需要 in-flight 重疊就能發生、也解釋了 C 為何集中在 07:00–08:00（A/B 重災區）——**不是巧合，是因果**。
- ⇒ **重試退避不足是本機唯一可控的著力點**：把 rate_limit 的重試間隔從 median 2s 拉長到 30–60s 級距，可同時消滅 retry storm 與其衍生的族群C。**比「充值」更根本**。⚠️ 屬 config 層（provider retry policy）⇒ 需 Linder 授權，本輪未動。

### 🔴 方法論教訓：**時間粒度選錯會得出相反結論**（rev18 → rev19 → rev20 連續兩次被推翻）
- rev18：用「in-flight 重疊」歸因族群C → 被 in-flight=1 的反例推翻（重疊**不是**必要條件）。
- rev19：用「**每小時** rate_limit 數 vs overloaded 數」推論兩族互斥 → **本輪推翻**：小時級統計會把「配額恢復後的尾巴」誤當成「配額充足時段」。
- rev20：**掃描多種回看窗**才找到正確判別式 —— 前 5min=25/29、前 **10min=23/29**、前 30min=17/29、**小時級=16/29**。⇒ **正確判別式是「前 10 分鐘內 rate_limit=0」**（79%），小時級只有 55%。
- ⭐ **教訓**：不要先用「自然的小時/分鐘邊界」當分析單位；應先掃描候選粒度、挑**分離度最高**的那個。rev18、rev19 都是因為預設了一個「看起來合理」的粒度而得到可被反例推翻的結論。

### ✅ 其他本輪確認
- 族群計數 **A=109 / B=55 / C=29**（C +1：15:32:06 `minimax-portal` M3）。
- ⭐ **族群C 只發生在 MiniMax-M3**（29/29）；族群A/B 才涵蓋 M2.7、M2.7-highspeed ⇒ 推測 M2.7 走不同後端容量池。
- 族群B last=07:57:07 ⇒ **連續 7h55m 零族群B**；5h usage 89%→80%→75%→**69% left ⏱2h16m**（持續下降）⇒ 視窗約 **17:58 重置**，下一高風險期 ≈ 17:58→22:58。
- timeout 66 筆、最後 08:26:00 ⇒ **7h26m 零 timeout** ✅；model_not_found 最後 07:52:04 之後 0 ✅；fallback `candidate_succeeded` 13 次 ✅。
- cron 全表 43 job，仍只有 `58fe15dc`（rowlet 自有 err=7，排程已改 `30 6 * * *` stagger 300000，next **2026-12-05 06:31:41** ✅）＋ `09c7940b`（celesteela，disabled，next=None）。
- openai：`/v1/models` 200 但 `/v1/chat/completions` 429 `credit_balance_exhausted` ⇒ 餘額仍 0（不變）。
- gateway user-level active、PID 3367044、NRestarts=0 ✅；磁碟 83%、load 0.60、mem 11/31Gi ✅。

### 📌 仍未修（需 Linder / root）
1. 🔴 **提高 rate_limit 重試退避間隔**（現況 median 2s）⇒ 消滅 retry storm + 族群C ⭐ **本輪新增**
2. 🔴 MiniMax Token Plan 5h 滾動配額（族群A/B / 2056）
3. 🔴 跨產品備援 = 0（openai 餘額 0）
4. 🔴 root 設 `TimeoutStopSec=330`（根因＝vendor drop-in `/usr/lib/systemd/system/user@.service.d/timeout.conf`，非 base unit）
5. 🟡 `bcf270b8` 錯開到 :07,:37（跨 agent，需授權）
6. 🟡 `:00` 分鐘 14 個 job 擁擠（33% 排程擠在 1 分鐘內）
7. 🟡 ChatGPT-OAuth 重新登入；🟠 timesyncd NTP 出站不穩（root）

### 📌 下一輪驗收點
- 族群C 第 30+ 次：用「前 10 分鐘 rate_limit=0」驗證；若出現「前 10 分鐘 rate_limit>0 且不在 episode 內」則推翻。
- 族群B 觀察至 17:58 視窗重置；重置後 05:00–08:00 是否再爆 ⇒ 驗證 5h 視窗假設。
- 明早 06:30–06:35 驗收 `58fe15dc` 新排程。
<!-- project: github.com/zhanzhanwu70-design/linderopenclaw-rowlet -->
