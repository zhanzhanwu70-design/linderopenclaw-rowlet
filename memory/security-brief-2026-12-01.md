# 2026-12-01（週二）每日資安威脅簡報 + 一日提升方案

資料來源：CISA KEV JSON 2026.11.30（實抓 1,810 筆）、ZeroHour/Weekly Exploit Roundup 2026-12-01、The Hacker News（12/01）、
SecurityWeek、aviatrix/ThreatsDay（11 月下旬）、CSA Lab PolinRider 筆記、CM Alliance（11 月月報）、
本機實測：`scripts/daily-sec-check.sh`、`scripts/sec-intake-guard.sh`、`scripts/kev-daily.sh`、`openclaw update --dry-run`、`openclaw security audit`

---

## 一、當日威脅趨勢（A）

### A1. 🔴 CISA KEV 新增 2 筆（11/30）：Rejetto HFS + TYPO3 — **HFS 已被拿去打 Check Point**
- CVE-2026-61500 Rejetto HTTP File Server（HFS）弱 PRNG → **due 2026-12-03（剩 2 天）**
- CVE-2026-125160 TYPO3 CMS 資訊揭露 → **due 2026-12-14**
- 攻擊手法：一台被淪陷的 **HFS 檔案伺服器**被拿來當跳板去攻擊 Check Point 伺服器 → 「小破口→橫向移動」的典型鏈。

### A2. 🔴 Drupal 未認證鏈式 RCE：CVE-2026-86206 + CVE-2026-86207
- 兩個 CVE 可由**未認證攻擊者鏈式利用**取得 RCE，已在野外被利用（11/25 曝光）。
- 加上 KEV 內的 CVE-2026-132165（Drupal Core RCE, due 11/27）與 CVE-2026-136716 → Drupal 核心本週是全網最熱的破口。

### A3. 🟠 WP Rocket CVE-2026-125812：修補後數日即被利用
- WordPress 外掛 WP Rocket 的 critical RCE，**發布後幾天就被拿來打** → 「修補到淪陷」窗口已壓到以天計。
- 教訓：**不能等下一次更新再修**，KEV 一上榜就是當天。

### A4. 🟠 NGINX2Root：1,000 萬個曝露 NGINX 實例受影響
- CVE-2026-15176（location + alias + rewrite 觸發 heap 溢位）在 ASLR 被關閉或被繞過時可 RCE。
- Censys：逾 **1,000 萬**個對外 NGINX 實例跑著有漏洞的版本。
- **本機實測：未安裝 nginx → 不受影響**（`daily-sec-check.sh` 自動判定 OK）。

### A5. 🟠 250+ 惡意瀏覽器擴充套件：靠「付費廣告安裝」鋪貨
- 手法：付費廣告 → 誘導安裝 → 閒置後才啟動隱藏 payload。
- **本機對應面**：Chrome 擴充套件清單中有 9 支啟用中，且**近 2 天內新裝了 2 支**（見 B 表）。

### A6. 🔴 North Korea PolinRider：7,600+ GitHub repo 投毒（供應鏈打「人」）
- 劫持 9 個套件維護者帳號，**90 分鐘內**推送投毒版本，橫掃 **7,600+ repo**。
- C2 藏在 **Ethereum 鏈上交易**（EtherHiding / NullReceiver）→ 交易不可刪，一筆新交易就能重新導向全部 loader。
- **本機對應面**：VS Code 已安裝（snap）、有 workspaceStorage、`donjayamanne.githistory` 附帶 `.code-workspace` →
  **在 VS Code 裡「接受 workspace trust」就足以執行 payload**（該家族的觸發方式正是這一步）。

### A7. 🟡 其他當日紀錄
- 1Password 外洩、Todoist 資料外洩 → 焦點回到「密碼庫本身」；Turnitin 遭利用 54 天、帳號 email 外洩。
- LiteLLM CVE-2026-40217 due **2026-12-02（剩 1 天）**；Perforce Puppet CVE-2026-115731 **今日到期**。
- AI 輔助攻擊在 11 月急升（CM Alliance）；曝露的 AI 伺服器被拿來白嫖算力（LLMjacking）。
- EDocman 4.3 於 **今日**（12/01）發布，修 unauthenticated document overwrite 實戰漏洞。

## 二、本機實測（B，21:03–21:10 CST）

| 項目 | 實測結果 | 狀態 |
|---|---|---|
| KEV catalog | `2026.11.30` / **1,810 筆**（較 11/30 快照 +2）| ✅ 快照已更新為 `state/kev/kev-2026-12-01.json` |
| 未來 7 天到期 | 3 筆：Puppet（今日）、LiteLLM（12/02）、Rejetto HFS（12/03）| ✅ 本機皆未安裝 |
| Chromium CVE-2026-125350 | 到期 11/24 → **已逾期 7 天**；本機 **Chrome 148.0.7778.178** 仍在跑（21 個行程）| 🔴 |
| 官方最新 Chrome | **158.0.8127.88-1**（SHA256 `a656b2db…35da03b`，今日實抓官方 Packages.gz 覆核）| ✅ |
| ufw | service **active** 但 `ufw.conf` `ENABLED=no` → **規則從未生效（第 5 天）** | 🔴 |
| fail2ban / nftables | **皆不存在** | 🔴 |
| x11vnc | PID **7607** 與 **4073904**，cmdline 相同（`-rfbport 5900 -shared`）；`0.0.0.0/[::]:5900` | 🔴 |
| `/etc/x11vnc.pass` | `755 root:root`、8 bytes → **全域可讀（第 5 天）** | 🔴 |
| AnyDesk | PID 1082/9460；`0.0.0.0/[::]:7070`；`_unattended_access` + `_full_access` profile（共用同一 pwd）| 🔴 |
| AnyDesk 連線紀錄 | trace 共 **293 次** Incoming connection，最後 **2026-11-25 13:09**（localhost 連入）| ⚠️ |
| rpcbind/nfs | `0.0.0.0/[::]:111`、`:2049` 對外 | ⚠️ |
| 其他對外埠 | 22 / 32961 / 38307 / 45825 / 53771 / 57527 / 1716(kdeconnectd) | ⚠️ |
| 開機核心 | 執行中 `6.8.0-111`；`/boot` 已有 `6.8.0-149`；`GRUB_DEFAULT` 仍指 `6.5.0-26-generic`（**第 24 天**）| 🔴 |
| 待更新套件 | 可升級 **164** 個；`jammy-security` **15 個唯一套件**（昨日僅 6 個 dev 套件）→ 新增 rsync / rsyslog / ca-certificates / libevent* / libprotobuf-c1 | 🔴 |
| openclaw 版本 | 現況 **2026.8.2**；npm 最新 **2026.11.13**（`update --dry-run` 已驗 plan：npm update → plugin sync → 重啟 gateway → doctor）| 🟡 |
| openclaw audit | **5 critical / 15 warn / 1 info** — 與 `state/sec-baseline.json` 完全一致（無漂移）| 🟡 |
| secrets / config 權限 | `~/.openclaw/secrets` = **700**、`openclaw.json` = **600** | ✅ |
| GGUF / 權重 intake | 掃 `~/.cache/huggingface`、`~/llm-wiki`、`~/.openclaw`、`/opt`、`~/models` → **0 個 GGUF/safetensors**、RAT 特徵 0 命中 | ✅ |
| npm 全域套件 | 只有 corepack + npm → **未安裝任何 PolinRider 目標套件** | ✅ |
| Python | starlette 1.7.0（≥1.0.1 → Java4Shell 不觸發）、fastapi 0.135.3；CPU 無 AVX-512 VBMI | ✅ |
| nginx | 未安裝 → NGINX2Root 不適用 | ✅ |
| AI server | 無 ollama/llama-server，11434/8000/8080 等無對外 → LLMjacking 不適用 | ✅ |
| Chrome 擴充套件 | 9 支啟用；高權限者：ChatGPT（debugger+nativeMessaging）、TICloudAgent Bridge（nativeMessaging）、遊戲橘子（nativeMessaging）、PttChrome（clipboardRead）、Chrome Remote Desktop（nativeMessaging）、Google Keep（identity/identity.email）| ⚠️ |
| 近期新裝擴充 | **2026-12-01** Google Translate in Side Panel、**2026-11-30** BigGo Shopping Assistant | ⚠️ 需人工確認來源 |
| VS Code | snap 安裝；workspaceStorage 5 筆；`.code-workspace` 檔存在 | ⚠️ |
| docker.sock | 存在且使用者屬 docker 群組 → **等同 root** | ⚠️ |
| ptcgp skill | `execSync('curl -s "https://play.limitlesstcg.com/..."')` — audit 中唯一真實 critical | ⚠️ |
| 磁碟 | / 270G/468G（61%），尚可 | ✅ |

### audit 5 critical 逐條驗真偽（沿用前兩日驗證結果，今日數字未變）
1. `hung-yi-lee` → 📄 文件誤報（教學內容）　2. `openclaw-docs` → 📄 誤報　3. `openclaw-security-scanner` → 📄 誤報
4. `ptcgp` → ⚠️ **真實外連**（唯一值得處理）　5. `skill-guard` → 📄 誤報

---

> **命名約定**：本檔的 `P0`／`P1`／`P2` 一律指 **security-brief P0**（主機資安強化項）。
> 其他 agent 的「llm-wiki P0 三件」是**不同的清單**（GCP SA key／無消費者的 admin PAT／branch protection）。
> 跨 agent 或向 Linder 升級時，一律寫全名，避免誤認成同一批。

## 三、一日資安提升方案（C）

### P0 — security-brief P0（今天就做；指「資安簡報 P0」，非 llm-wiki P0）
| # | 動作 | 指令 | 驗收 |
|---|---|---|---|
| P0-1 | **Chrome 升 158.0.8127.88-1**（KEV 逾期 7 天）| 關閉 Chrome（21 個行程）→ `curl -O https://dl.google.com/linux/chrome/deb/pool/main/g/google-chrome-stable/google-chrome-stable_158.0.8127.88-1_amd64.deb` → `sha256sum` 對照 `a656b2db…35da03b` → `sudo apt install ./google-chrome-stable_158.0.8127.88-1_amd64.deb` | `google-chrome --version` = 158.0.8127.88 |
| P0-2 | **x11vnc 密碼檔收權限** | `sudo chmod 600 /etc/x11vnc.pass && sudo chown root:root /etc/x11vnc.pass` | `stat -c %a` = 600 |
| P0-3 | **啟用 ufw**（規則從未生效第 5 天）| `sudo ufw default deny incoming && sudo ufw default allow outgoing && sudo ufw allow 22/tcp && sudo ufw enable`（先確認 SSH 來源 IP 免自鎖）| `sudo ufw status` 顯示 active + rules |
| P0-4 | **收斂遠端支援曝露面**（勒索主入口 + AnyDesk 293 次連線）| 選項 A：`sudo systemctl disable --now x11vnc`；選項 B：x11vnc 綁 `127.0.0.1`；AnyDesk 若保留則**停用 `_unattended_access` 與 `_full_access` profile**、改用互動密碼 | `ss -tlnp \| grep -E '5900\|7070'` 不再出現 `0.0.0.0` |
| P0-5 | **安裝 15 個 jammy-security 套件**（昨日只有 6 個 dev 套件，今天多了 rsync/rsyslog/libevent 等真正安全更新）| `sudo apt-get update && sudo apt-get install --only-upgrade $(apt-get -s dist-upgrade \| grep 'jammy-security' \| awk '{print $2}' \| sort -u \| tr '\n' ' ')` | `apt-get -s dist-upgrade \| grep -c jammy-security` = 0 |

> ⚠️ **P0-3／P0-4 會中斷連線**：AnyDesk/x11vnc 常是遠端救援通道。執行前請確認當下有物理/替代 access，或先開反向通道。

### P1（同日可排，需 root）
| # | 動作 | 驗收 |
|---|---|---|
| P1-1 | **核心對齊**：改 `GRUB_DEFAULT` 指向 `6.8.0-149`（/boot 已有）→ `sudo update-grub`，選時機 reboot | 重開後 `uname -r` = 6.8.0-149 |
| P1-2 | `sudo apt install fail2ban`（本機至今無暴力破解防線；目前 auth.log 失敗次數 0，但 fail2ban 可擋未來嘗試）| `systemctl is-active fail2ban` = active |
| P1-3 | 停用無匯出的 rpcbind/nfs-server（111/2049 對外但 /etc/exports 只有註解）| `ss -tlnp \| grep -E ':111\|:2049'` 空 |
| P1-4 | **x11vnc 收斂為單一行程**（7607 + 4073904 同 port 同參數）| `pgrep -x x11vnc` 只回 1 個 PID |
| P1-5 | **openclaw 升級 2026.8.2 → 2026.11.13**（`update --dry-run` 已驗 plan）| `openclaw --version` = 2026.11.13 + `openclaw doctor` 全綠 |
| P1-6 | ptcgp skill 的 `execSync curl`（唯一真實 critical）→ 改白名單網域 + 檢查 URL 構造，或在 scanner 抑制清單明確標為「已知且合理」| audit 該筆轉已知項或被修正 |
| P1-7 | **關閉 VS Code workspace trust 自動執行面**（PolinRider 觸發點）：`"security.workspace.trust.enabled": false`，並清掉 `~/.config/Code/User/workspaceStorage` 中不明工作區 | 設定生效且不信任的工作區不自動執行 |

### P2（需逐項決策，非今日硬性）
- **Chrome 擴充套件稽核**：近 2 天新裝的 2 支（Google Translate in Side Panel 12/01、BigGo Shopping Assistant 11/30）確認是否自官方商店安裝；把 nativeMessaging/debugger/clipboardRead 權限者列出來逐一決定留或移除。付費廣告安裝的 rogue 擴充正是靠這個管道進來。
- **Discord allowlist 收成員**：8 個 target 無成員限制（rowlet / gengar / charizard / picturecat / flaaffy / celesteela×2 / mrmime）。
- **`exec security=full`** 開在 10 個 agent 全部 → 改 workspace 限定 + 工具白名單。
- docker.sock：使用者 docker 群組 = root 等價權限，評估是否移出群組。

---

## 四、今日已落地（不需 root）
1. `scripts/kev-daily.sh` 已更新快照 → `state/kev/kev-2026-12-01.json`（catalogVersion 2026.11.30 / 1,810 筆）。
2. `scripts/sec-intake-guard.sh` 執行結果：GGUF/權重 **0 命中**、RAT 特徵 **0 命中**、audit **5/15/1 與 baseline 一致（無漂移）**、
   ufw **假綠狀態持續**、遠端曝露面 5900/7070/22/111/2049 全對外、x11vnc.pass 755。
3. `openclaw update --dry-run` 已驗證升級 plan（npm update → plugin sync → 重啟 gateway → doctor），待人工執行。
4. 瀏覽器擴充套件清單已盤點並標出高權限者與近 2 日新裝者。
