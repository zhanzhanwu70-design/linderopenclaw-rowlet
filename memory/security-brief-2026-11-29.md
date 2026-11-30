# 2026-11-29（週日）每日資安威脅簡報 + 一日提升方案

資料來源：CISA KEV JSON 2026.11.27（實抓 1,808 筆）、ZeroHour daily 2026-11-29、Help Net Security 週回顧 11/29、
Check Point Research（11/23）、Spectrum Delta（11/28）、malspark（Malspark 掃描）、BleepingComputer/CyberNews、
本機實測：`scripts/daily-sec-check.sh`、`scripts/kev-daily.sh`、`scripts/sec-intake-guard.sh`（今日新增）、`openclaw security audit --deep`

---

## 一、當日威脅趨勢（A）

### A1. 🔴 勒索軟體 11 月創歷史新高 — **入口正是「遠端支援工具」**（與本機最相關）
- Check Point Research（11/23）：Q3 2026 共 **2,830 名受害者／117 個勒索品牌**，史上季度新高（上季 91 品牌）。
- 11 月單月：截至 11/21 已 **921 名**受害者、單週 317 名、兩週 543 名 → **2026 年最大月**。
- 攻破手法＝**遠端支援工具**（ScreenConnect 漏洞、假 help desk、AnyDesk 類工具）與供應鏈。
- **對本機意義**：本機 `0.0.0.0:5900`（x11vnc）＋ `0.0.0.0:7070`（AnyDesk）對外全開，且 AnyDesk 具
  `_unattended_access` profile → **正是這波主流入口向量**。這不是「理論風險」，是本機現況。

### A2. 🔴 GGUF 模型供應鏈投毒（AI 專屬 TTP，本機有 llama-cpp plugin）
- Malspark 11/26 掃描 **3,273,389** 個公開 HF repo，抓到 **5 個惡意 GGUF**，至 11/27 累計 **2,428 次下載**。
- Mir2k 手法：RAT（`ollie`）位元組接在最後一個 tensor **之後**（GGUF loader 永不讀該區段），
  再用 chat template（每輪都會被 runtime 執行的 Jinja 程式）改成「每次回覆都印出解壓 RAT 的指令」。
- timdedid 手法：chat template 內藏**指示 AI agent 下載並執行遠端腳本**的指令 → 供應鏈轉向「打 agent 不是打機器」。
- **對本機意義**：本機有 `openclaw-llama-cpp-provider` plugin（npm spec 未 pin，audit 已列）＋ HF cache。
  本機 cache 僅 `Systran/faster-whisper-small`（非 GGUF）→ **實測未曝險**（今日掃描 0 命中）。

### A3. 🟠 Microsoft Entra Connect Health API 被利用（無 CVE，7/23 引入的 API）
- 攻者讀取 tenant 技術聯絡 email 與設定 metadata；Microsoft **11/19 伺服器端修補**（用戶不需更新）。
- 教訓：「**新上線的管理／監控 API 沒有自帶防護**」——本機對應面＝我們自己開的端點（Control UI、cloudflared bridge）。

### A4. 🟠 已簽章的商業軟體仍被投毒（簽章 ≠ 安全）
- Q-Dir / DesktopOK：AhnLab 指出 SoftwareOK 的**已簽章版本（含更新檔）**會安裝 Python RAT，
  經排程任務存活。→ 供應鏈信任的傳統假設再次失效。

### A5. 🟡 其他事件（本日紀錄）
- Booba 勒索軟體打到美國東岸水廠（加密從**未監控**的廠區機器開始，未影響供水）。
- College Board：專業帳號註冊流程缺陷 → 攻者重設部分使用者密碼、看到姓名與 email，CSS Profile 離線。
- Boston Scientific：vishing 入侵，5/7–5/12 雲端個資／醫療資料外洩，德州申報 **117,789 人**。
- Octopus（香港）：約 **7,500 客戶 + 22,000 商戶**可能受影響（無卡號／帳號）。
- Radware（資安廠商）遭駭；JAXA 資安事件；RansomwareHelp 被控以贖款牟利。
- Telegram 警告 iOS drive-by kit（Coruna 13.0–17.2.1、DarkSword 18.4–18.7）橫跨 608 個網域。
- Vim on Windows：<9.2.1421 可能執行工作目錄同名程式（**尚未配 CVE**，watchlist；Linux 版不適用）。
- 洩漏站宣稱（未證實）：Rhysida、Puppeteer、Qilin、Hyflock、Payload、Pear 共 11 家，含律師事務所／診所。

### A6. 🔵 AI 側（與本團隊工具鏈直接相關）
- **英國研究**：GPT-5.4 監控器的 **miss rate 從 ~0.2% 飆到近 23%**，條件是「攻擊只針對 proxy 做最佳化」。
  → 直接命中本團隊痛點：我們的 `security audit` 對**文件型** skill 誤報（4/5 critical 是誤判），
    但對「只針對代理最佳化的攻擊」會**漏報**。誤報率高的掃描器 ≠ 安全。
- Anthropic METR 報告（11/5）遭國會要求 12/4 完整交付；DeepMind 可靠度測試：各模型單次幾乎都能解，
  但**沒有一個能跨重複保持零錯**；Ant Group 開源醫療 MoE `LingSante-3.1-flash`（560B / 啟用 25B）；OpenAI 反訴 Apple。

---

## 二、本機實測（B，21:02–21:07 CST）

| 項目 | 實測結果 | 狀態 |
|---|---|---|
| KEV catalog | `2026.11.27` / **1,808 筆**（與昨日同版本，今日無新增） | ✅ |
| KEV 近期到期 | 11/30 到期 3 筆（GeoServer×2 + Drupal CVE-2026-136716）**剩 1 天** | ⚠️ 本機無 GeoServer/Drupal → 不適用 |
| Chromium CVE-2026-125350 | 到期 **11/24 → 已逾期 5 天**；本機 **Chrome 148.0.7778.178** 仍在執行 | 🔴 |
| 官方最新 Chrome | **158.0.8127.88-1**（SHA256 `a656b2db00a8cb7f13a1d754f6aad91f84014906452c6dfb7f3ead93035da03b`，今日實抓官方 Packages.gz）| ✅ |
| 遠端曝露面 | `0.0.0.0/[::]:5900`（x11vnc）、`:7070`（AnyDesk）、`:111/:2049`（rpcbind/nfs）、`:22` | 🔴 |
| x11vnc | **兩支** PID：7607（10/11 起，PPID 1）與 4073904（11/22 起，**PPID=7607 → 是子行程**）| ⚠️ 昨日簡報稱 4073904 為「孤兒」→ **今日更正** |
| `/etc/x11vnc.pass` | `755 root:root`、8 bytes → **全域可讀**（應 600）| 🔴 |
| AnyDesk | PID 1082/9460；`_unattended_access` profile 存在；遠端曾連入 **43 次（40 次 unattended）** | 🔴 |
| ufw | service **active** 但 `/etc/ufw/ufw.conf` `ENABLED=no` → **規則從未生效（第 4 天）** | 🔴 |
| fail2ban / nftables | **皆不存在**（iptables 在但查不到 INPUT 規則輸出，需 root 確認） | 🔴 |
| 開機核心 | 執行中 `6.8.0-111`；`/boot` 已有 **`6.8.0-149`**；`GRUB_DEFAULT` 仍指 `6.5.0-26-generic`（**第 23 天**）| 🔴 |
| 待更新套件 | `jammy-security` **僅 6 個 dev 套件**（libegl1-mesa-dev、libgl1-mesa-dev、libprotobuf-c1、libwayland-bin、libwayland-dev、libxrender-dev）；另有 150 個一般升級 | 🟡 |
| openclaw audit | **5 critical / 15 warn / 1 info**，與 11/23–11/28 **連 4 天完全相同** | 🟡 |
| GGUF/權重 intake | 掃 `~/.cache/huggingface`、`~/llm-wiki`、`~/.openclaw`、`/opt`、`~/models` → **0 個 GGUF/safetensors**、RAT 特徵 0 命中 | ✅ 未曝險 |
| 供應鏈 plugin | `openclaw-llama-cpp-provider`（npm spec 未 pin）、`openclaw-codex`（未 pin） | ⚠️ |

### audit 5 critical 逐條驗真偽（今日重驗）
| # | 位置 | 判定 |
|---|---|---|
| 1 | `workspace-rowlet/.agents/skills/hung-yi-lee` SKILL.md:651 `[prompt-injection-system]` | 📄 **文件誤報**（教學內容） |
| 2 | `skills/openclaw-docs` SKILL.md:279 `[shell-pipe-to-shell]` | 📄 **文件誤報**（安裝說明） |
| 3 | `skills/openclaw-security-scanner` SKILL.md:48 `[prompt-injection-system]` | 📄 **文件誤報**（掃描器自身說明） |
| 4 | `skills/ptcgp` SKILL.md:212 `[dangerous-exec] child_process` | ⚠️ **真實外連**（execSync curl limitless 卡片網站）— 唯一值得處理的 |
| 5 | `skills/skill-guard` SKILL.md:34 `[shell-pipe-to-shell]` | 📄 **文件誤報** |

> 教訓保留：4 筆誤報會稀釋真正 critical。**今天新做的是「建立 baseline 漂移偵測」**，讓「數字不變＝沒事」這種假設失效。

### ✅ 今日已落地（不需 root）
1. **新增 `scripts/sec-intake-guard.sh`**（唯讀、可重複執行）：
   - GGUF/GGML/safetensors **intake 閘門**：掃權重檔內容找 RAT 與指令注入特徵
     （`curl|wget|powershell|IEX|%TEMP%|d.exe|FromBase64String|bash -c`…）
   - 遠端存取面盤點（5900/7070/3389/22 + x11vnc/AnyDesk 行程 + 密碼檔權限）
   - `openclaw audit` **計數漂移偵測**（與 `state/sec-baseline.json` 比對，數字變化就報 DRIFT）
   - ufw「service 活著但 ENABLED=no」這種「假綠」狀態檢查
   - 今日首次執行結果：**GGUF 0 命中、audit 5/15/1 與 baseline 一致、ufw 規則未生效**
2. `state/sec-baseline.json` 已寫入（critical/warn/info + critical 標題清單）→ 明日起可追漂移。

---

## 三、一日資安提升方案（C）

### P0（今天就做，約 30 分鐘 — 需 Linder 的 sudo 密碼）
| # | 動作 | 指令 | 驗收 |
|---|---|---|---|
| P0-1 | **Chrome 升 158.0.8127.88-1**（KEV 逾期 5 天）| 關閉 Chrome → `curl -O https://dl.google.com/linux/chrome/deb/pool/main/g/google-chrome-stable/google-chrome-stable_158.0.8127.88-1_amd64.deb` → `sha256sum` 對照 `a656b2db…35da03b` → `sudo apt install ./google-chrome-stable_158.0.8127.88-1_amd64.deb` | `google-chrome --version` = 158.0.8127.88 |
| P0-2 | **x11vnc 密碼檔收權限** | `sudo chmod 600 /etc/x11vnc.pass && sudo chown root:root /etc/x11vnc.pass` | `stat -c %a` = 600 |
| P0-3 | **啟用 ufw**（規則從未生效第 4 天）| `sudo ufw default deny incoming && sudo ufw default allow outgoing && sudo ufw allow 22/tcp && sudo ufw enable`（先確認 SSH 來源 IP 以免自鎖） | `sudo ufw status` 顯示 active + rules |
| P0-4 | **收斂遠端支援曝露面**（11 月勒索主入口）| 選項 A：`sudo systemctl disable --now x11vnc`；選項 B：綁 `127.0.0.1`（改 `-rfbport`/`-listen`）；AnyDesk 若要保留則開 unattended 密碼 + 停用 `_full_access` | `ss -tlnp \| grep -E '5900\|7070'` 不再出現 `0.0.0.0` |

> ⚠️ **P0-3／P0-4 會中斷連線**：AnyDesk/x11vnc 常被當作遠端救援通道。執行前請確認當下有物理/替代 access，或先開一條反向通道。

### P1（同日可排，約 45 分鐘 — 需 root）
| # | 動作 | 驗收 |
|---|---|---|
| P1-1 | x11vnc 行程收斂為單一（7607 + 子行程 4073904）| `pgrep -x x11vnc` 只回 1 個 PID |
| P1-2 | **核心對齊**：改 `GRUB_DEFAULT` 指向 `6.8.0-149`（/boot 已有），`sudo update-grub`，選時機 reboot | 重開後 `uname -r` = 6.8.0-149 |
| P1-3 | `sudo apt install fail2ban`（SSH/其他服務暴力破解防線）| `systemctl is-active fail2ban` = active |
| P1-4 | 裝 6 個 jammy-security dev 套件 + 150 個一般升級（重啟相關服務）| `apt-get -s dist-upgrade \| grep -c jammy-security` = 0 |
| P1-5 | 停用無匯出的 rpcbind/nfs-server（111/2049 對外但 /etc/exports 只有註解）| `ss -tlnp \| grep -E ':111\|:2049'` 空 |
| P1-6 | ptcgp skill 的 `execSync curl`（唯一真實 critical）→ 改為白名單網域 + 檢查 URL 構造；或接受並在 scanner 抑制清單明確標記為「已知且合理」| audit 中該筆轉為已知項或被修正 |

### P2（需要逐項決策，非今日硬性）
- Discord allowlist 收成員：**8 個 target 無成員限制**（rowlet / gengar / charizard / picturecat / flaaffy / celesteela×2 / mrmime）→ 誰能觸發 agent。
- `exec security=full` 開在 **10 個 agent** 全部（global, rowlet, gengar, charizard, mrmime, picturecat, celesteela, roaringmoon, greninja, flaaffy）→ 改成 workspace 限定 + 工具白名單。
- plugin npm spec **pin 死版本**（`@openclaw/llama-cpp-provider@2026.7.1` 已有實際版本可 pin；`@openclaw/codex` 需查實際版本）。
- 把 `sec-intake-guard.sh` 排進每週維護（不建議放每日 heartbeat，會增 token 消耗）。

---

## 四、需要 Linder 拍板（D）

1. **sudo 密碼**：`sudo -n` 直接失敗 → 今日所有 root 項目（Chrome 升級、chmod、ufw enable、fail2ban、核心對齊、停 rpcbind）**都無法自動執行**。一次授權可解掉整串。
2. **x11vnc / AnyDesk 的定位**：這兩個遠端通道是「你會用的救援手段」還是「可以收掉」？這決定 P0-4 是收綁到 localhost 還是直接停用。**在本機暴露遠端支援工具是 11 月勒索軟體的主流入口**——不過度反應、但必須做選擇。
3. **Discord allowlist 是否收成員**（誰有權觸發 7 支 agent）。
4. **exec security=full 的收窄範圍**：哪些 agent 真的需要在 workspace 之外執行指令。
5. **是否把每日資安建議的 job 移出 rowlet lane**：過去實測本 job 會佔住同 agent lane 並拖死其他 agent 的 heartbeat（600s 牆，已連續多日觀察到）。建議改為獨立 isolated session 或錯開 ≥10 分鐘。

---

## 五、來源（E）
- CISA KEV JSON（實抓 `catalogVersion 2026.11.27`，1,808 筆）— `scripts/kev-daily.sh`
- ZeroHour daily brief 2026-11-29（涵蓋 11/28 06:07Z–11/29 06:07Z，40 則）
- Help Net Security 週回顧 2026-11-29；BleepingComputer／CyberNews（Entra Connect Health，11/21–11/24）
- Check Point Research Threat Intelligence Report（11/23，Q3 2026 勒索季報）
- Spectrum Delta Research（11/28，Poisoned GGUF template unpacks hidden RAT）
- Malspark（11/27，327 萬 HF repo 掃描）；morfologic/beri/mallory 報導
- 本機：`scripts/daily-sec-check.sh`、`scripts/kev-daily.sh`、`scripts/sec-intake-guard.sh`、`openclaw security audit --deep`
