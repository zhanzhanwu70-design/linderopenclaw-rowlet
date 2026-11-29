# 每日資安威脅簡報 + 一日提升方案 — 2026-11-28（週六）

生成者：rowlet（cron job 911eee45）｜資料來源：CISA KEV JSON feed（本 run 直接抓取，catalogVersion **2026.11.27 / 1808 筆**）、CISA 11/27 + 11/25 + 11/24 + 11/23 alert、ZeroHour daily brief 2026-11-28、Ubuntu CVE tracker CVE-2026-99362、OpenSec NFS2ROOT、The Hacker News、que.com、prophaze、telsy、cybersecuritynews、shattered.io、zerohour 與本機實測（ss / lsof / systemctl / dpkg / apt / openclaw security audit --deep --json / proc / nfsd）

## A. 當日威脅趨勢（2026-11-26 ~ 11-28）

### A1. 🔴 頭號新聞：**NFS2ROOT — CVE-2026-99362**（Linux kernel nfsd 預認證堆溢位寫入，CVSS 9.8）
- 11/19 公開，OpenSec 命名「NFS2ROOT」。Bug 自 2014-03（kernel 3.16）存在，8/17 由社群浮出、9/21 報為安全議題。
- 機制：`nfsd4_sequence()` 在接受 slot seqid 前把回覆緩衝縮到 session 的 cached reply limit；client 可把 `ca_maxresponsesize_cached` 協商到 `NFSD_MIN_HDR_SEQ_SZ` → 每個 slot 拿到零長度 `sl_data[]` → COMPOUND tag 填滿縮小後的緩衝、只塞得下 SEQUENCE opcode 卻塞不下後面的 status word → **slab-out-of-bounds write**（KASAN: write of size 80 at read_bytes_from_xdr_buf+0x1bc / nfsd4_sequence_done+0x5b0）。
- 影響：**未認證、network-adjacent、可 RCE 或 kernel panic（DoS）**。只要 TCP 2049 可達就能觸發，一個連線就夠。
- **Ubuntu tracker（實測抓取）**：22.04 LTS jammy = **Vulnerable（無修復版）**；26.10 / 26.04 = work in progress（7.3.0-12.13 / 7.0.0-45.45）；14.04 trusty = Not affected。Red Hat：CVSS 9.4，預設不開 nfsd 者不受影響。
- 上游修復：kernel 分支 **5.10.275 起**（含 6.x/7.x）。但 jammy 尚無對應套件 → **本機只能靠「關掉 2049 / 停 nfsd」緩解**。
- 監測面：Adversary Sight / watchtowr 已在客戶環境掃到暴露的 Linux NFS 實例。

### A2. CISA KEV — 11/27 新增 3 筆（catalog 1808，較 11/25 抓到的 1805 +3）
| dateAdded | due | CVE | 產品 |
|---|---|---|---|
| 11/27 | 11/30 | CVE-2026-120705 | OSGeo GeoServer XML Injection |
| 11/27 | 11/30 | CVE-2026-129243 | OSGeo GeoServer Incorrect Authorization |
| 11/27 | 11/30 | CVE-2026-136716 | Drupal Core Improper Check for Unusual/Incomplete Install State |

**本機適用性：無。** DPKG 實測 drupal / geoserver / mitel / vmware-vcenter / sap-netweaver / cisco-expressway / apache-roller / optimizely / xen-orchestra / danfoss / n-able-mailassure / jspwiki / cacti **全部 0 筆**；`apache2` 未安裝（un）；無 erlang/mix → hex.pm 不適用。

### A3. 逾期追蹤（dueDate 已過，全部與本機無關，但清帳可見 KEV 節奏）
- **11/25 批 due 11/28（＝今日到期）**：CVE-2026-103406 HPE Juniper Session Smart Conductor、CVE-2026-133469 Vates Xen Orchestra、CVE-2023-25914 / CVE-2023-25915 / CVE-2025-41450 Danfoss AK-SM 800A、CVE-2026-133275 / 133303 / 133311 / 133323 / 133324 Mitel MiCollab（133311 + 41450 due 12/09）。
- **11/24 批 due 11/27（逾期 1 天）**：CVE-2026-132224 Optimizely Web Experimentation、CVE-2026-131914 Idunno AntiCsrf 反序列化 RCE、**CVE-2026-132165 Drupal Core RCE（CVSS 9.8，「Fail2Install」）**。
- **11/23 批 due 11/26（逾期 2 天）**：CVE-2026-133968 MONAI Label path traversal（零日由 AI agent 發現）、CVE-2026-134624 N-able MailAssure。
- **11/20 批 due 11/23（逾期 5 天）**：CVE-2026-129448 Apache Roller、CVE-2026-123890 VMware vCenter 認證繞過（零日被利用 2 個月+）、CVE-2025-42884 SAP NetWeaver、CVE-2026-76466 Cisco Expressway 硬編碼憑證。
- 2026 累計：至 11/27 共 322 筆（去年同期 224）→ **+44%**；近 12 個月 342 筆。

### A4. 本週主軸延續：AI 驅動攻擊 + 供應鏈 + 雙重安裝器淪陷
- **Drupal 雙重安裝器淪陷（本日頭條）**：CVE-2026-132165（11/18 修，11/19 起被利用）＋ **CVE-2026-136716**（攻擊者留在異常／未完成安裝狀態的站，介面上**看不出來已被拿掉**）→ 修到 10.6.23 / 11.3.23 / 11.4.14 之後**還要跑 update.php**，且已遭入侵的站修完仍可能看起來正常。
- **WP Rocket < 3.24.2**：未認證 RCE 被實際利用（LazyLoad for CSS 或 Host Fonts Locally 開啟時）。
- **Optimizely Web Experimentation（11/16）**：178 個組織的客戶腳本被注入 → 信用卡 skimmer + 加密錢包地址替換器 + iOS exploit kit（供應鏈）。
- **WebRTC card skimmer**：Lascana、Samsonite、American Tourister、Revolve、FWRD 五家品牌站（11/24–25 已下架腳本）。
- **hex.pm（11/23）**：CVE-2026-129514 未認證 RCE → 官方要求重設密碼 + 2FA。
- **ARTEX / Storm-0940**：Microsoft 警告 state-linked 與犯罪集團使用 ARTEX 框架；**151,000 次 M365 登入失敗後 3 小時內取得特權存取**。
- **Check Point Security Management**：GreyNoise Threat 13 用 AI 驅動攻擊工具自動化掃描→利用，2026-10 ~ 11 間鎖定 22 個組織。
- **Cairn（AWS IT Blog）**：AI agent 自尋未知漏洞，約 11 分鐘拿到 root；ThreatBook 11/26 因遭濫用下架開源 CyberStrikeAI。
- **WeaveLotus（SOCRadar）**：越南關聯，2026-08 ~ 09 五次入侵偷走泰國與菲律賓政府／軍方檔案（含 CVE-2024-36401）。
- **Patch 其他**：Erlang/OTP TLS 1.2 client CVE-2026-124286（升 29.0.3 / 28.5.0.9 / 27.3.4.14 或強制 TLS 1.3）、GHES CVE-2026-3854、Apache JSPWiki CVE-2026-78114、Mitel OpenScape 4000 CVE-2026-137724 / 137721（**無標示修復版**）。
- **Watchlist**：**Cacti 1.2.31 有公開 PoC 可在 guest 存取下執行指令，且尚無 patch 也無 CVE**（漏洞資訊還沒成熟，先別上版本，先開帳號稽核）。

### A5. 事件／勒索（本日新）
- **Qilin → Thomas More University of Applied Sciences（比利時）**：11/28 掛牌，起初誤植成美國大學，後確認**資料已被竊**（leak site 11/28 換上該校橘色 logo）。
- **Pear → Konicom, Inc.（美國 IT 服務商）**：11/28 公開認責。
- **LostTrust**：俄語系勒索集團**在 Defender 註冊的實驗室裡先測 implant**，素材列出 17 家中 14 家在美國 → 「先測防禦再部署」。
- **供應鏈／內部人**：**1Password** 遭入侵員工的 GitHub 帳號外洩部分原始碼 + 管理員資料（**密碼庫與金鑰未外洩**）；**SAP** 確認可疑活動（Der Spiegel：GitHub token 被用來複製並改動原始碼，官方稱無客戶資料外流）；**美國空軍 Cloud One** 約一個月前升級期間遭入侵；myColorado 約 10 萬人；Boston Scientific vishing 外洩醫療資料（德州 117,789 人）。
- 勒索站點本日掛名約 20 家組織（含 Brit Insurance），多數未經證實。

### A6. 瀏覽器線（與本機直接相關）
- **CVE-2026-125350**：Chrome libxslt XSLT **use-after-free**，Google 明確承認「已有 exploit 存在於野」→ **已被利用的零日**，修補版 157.0.8103.50+（CISA KEV 期限 11/24）。27 年老程式碼，由 Neonix Security 的 Arni Hardarson 找到（11/27 報導）。
- Chrome 158（158.0.8127.88）一次修 **204 個漏洞、其中 6 個 critical**，另含一個已在使用的 XML bug。

## B. 本機現況（2026-11-28 21:0x 實測）

### B1. 🔴 本日新發現：**NFS2ROOT 直接命中本機**
- `nfs-server` **enabled + active (exited)**、`rpcbind` **active**、`/proc/fs/nfsd` 已載入、`portlist` = `tcp 2049`。
- **`0.0.0.0:2049` 與 `[::]:2049` 都在 LISTEN**；實測 **192.168.1.108:2049 OPEN**、**100.103.99.67（tailscale0）:2049 OPEN** → 同網段 + tailnet 皆可打。
- **`/etc/exports` 沒有任何有效匯出**（全註解）、`/etc/exports.d/` 不存在、`/proc/mounts` 無 nfs 掛載 → **NFS 完全沒在用，純攻擊面**。
- `sudo -n systemctl stop nfs-server` → **polkit 密碼逾時（Connection timed out）**，本 run 無法自行關。
- kernel：running **6.8.0-111**（Ubuntu 22.04.5 LTS）；**6.8.0-149 已安裝但未開機**（`/var/run/reboot-required` 存在，pkgs：linux-image-6.8.0-149、libc6、network-manager、gnome-shell）。但 Ubuntu tracker jammy = **Vulnerable（無修復版）** → **就算 reboot 到 149 也未修**，只能靠關 2049。

### B2. 其餘本機曝險（與 11/26 對照，連續第 3 天未收斂）
| 項目 | 狀態 | 曝險 |
|---|---|---|
| **x11vnc** | 兩個行程（PID 7607 自 10/11 的 systemd 主行程；**PID 4073904 自 11/22 的孤兒行程**），皆 `-rfbport 5900 -shared` | `0.0.0.0:5900` + `[::]:5900` LISTEN，**192.168.1.108:5900 實測 OPEN**；`/etc/x11vnc.pass` 權限 **755 root:root 世界可讀、內容僅 8 bytes**（VNC DES 截斷 → 密碼 ≤8 字元、易爆破）；`-auth guess` 猜 X token |
| **ufw** | 已安裝、service enabled、但 `/etc/ufw/ufw.conf` **ENABLED=no** | **防火牆規則從未生效 = 等同沒防火牆**；連續第 3 天 |
| **fail2ban** | **未安裝**（`which fail2ban-client` 無） | SSH 無暴力破解防線 |
| **NFS / rpcbind** | 見 B1 | 111 + 2049 全介面 |
| **AnyDesk** | 8.0.0（candidate **8.1.1**），service enabled、root 執行 | `0.0.0.0:7070` LISTEN（實測 cgroup = anydesk.service） |
| **cloudflared** | tunnel run（`--token-file /etc/cloudflared/token`，目錄 700 讀不到） | **對外 hostname 連續第 3 天無法確認**；且 tunnel 會把服務推出牆，防火牆設計必須與它一起想 |
| **cups-browsed** | enabled + active | 遠端印表探索，經典攻擊面 |
| **kdeconnectd** | LISTEN `*:1716` | 全介面 |
| **Chrome** | **148.0.7778.178**（candidate 158.0.8127.88），**21 個 chrome 行程正在跑** | CVE-2026-125350（已被利用零日）曝險「活著」；**跨 10 個 major**，連續第 4 天未升 |
| **apt** | **154 筆待升級**（較 11/26 的 161 收斂 7 筆；unattended-upgrades enabled） | tailscale 1.104.5→1.104.7、snapd、systemd-hwe-hwdb、apparmor、openssl 等 |
| **reboot-required** | 存在（含新 kernel + libc6） | 需一次排程重啟 |

### B3. OpenClaw 本體（`openclaw security audit --deep --json` 實測）
- **critical 5 / warn 9 / info 1**。
  - 5 critical 全在 skill 靜態掃描：skill-guard、ptcgp、openclaw-security-scanner、openclaw-docs、hung-yi-lee → 前四者為**文件誤判**（教學/風險清單裡的 `curl | bash` 與系統提示字樣），ptcgp:212 `execSync('curl … limitlesstcg')` 為真實外連但 URL 固定、無 shell 拼接 → 低風險。**這 5 筆會永久當基線，把新 critical 洗掉。**
- warn 9 筆：Discord allowlist 過寬 **×7**（celesteela / picturecat / mrmime / charizard / rowlet / gengar / roaringmoon / greninja / flaffy + 全域 discord channel，**全部沒有 users/roles 成員限制**）、`gateway.nodes.commands.deny` 某筆無效、reverse proxy headers 未信任、personal-assistant model 警告、plugin index 含未 pin 的 npm spec、危險 config flag、**gateway 密碼明文存於 config**、**Exec security=full**、extension plugin tools 在寬鬆 tool policy 下可能可達。
- config 實測：`tools.exec.mode = "full"`、`fs.workspaceOnly = false`（line 470）、gateway `port 18789 / bind loopback` ✅、Discord `groupPolicy=allowlist`。
- **13 支壞掉的 SKILL.md 仍壞**：9 支無 frontmatter（card-lookup、meta-analyzer、network-security-defense、prompt-injection-defense、prompt-injection-filter、ptcgp-card-download、ptcgp-card-lookup、system-design-six-dimensions-analyzer、web-fetch-troubleshooting）＋ **4 支 BAD_INDENT YAML 直接解析失敗**（excel-image-pipeline、human-behavior-simulation、image-attendant、ocr-confidence-mark → 全在 `~/.openclaw/skills/`，實測 yaml.safe_load 皆拋錯）。
- 設定副本仍多：19 份 json 在 `~/.openclaw/`（含 openclaw.json 及備份）。
- ✅ 正常：gateway bind loopback；secrets/ 全 600、目錄 700；無 Docker 容器；tailscale active 無 serve；磁碟 61%；OpenClaw gateway uptime ≈ 40h。

## C. 一日提升方案（2026-11-28 21:00 → 2026-11-29 21:00）

> 排序依據＝「曝險 × 可獨立完成度」。**今日新增一條比前幾日更高槍桿彈的 P0：NFS2ROOT 直接命中本機，且不需 patch、只要關掉一個沒有任何用途的服務。**

### P0 — 今晚 21:00–23:30（三件就夠，其中兩件只要一行）
1. **🔴【最高槍桿彈 · 今日新增】關掉 NFS 攻擊面：CVE-2026-99362 NFS2ROOT**
   - 判斷：本機 `/etc/exports` **無任何匯出**、`/proc/mounts` 無 nfs 掛載 → NFS 完全沒在用，卻把 **CVSS 9.8 預認證 kernel heap 寫入**的門開在 LAN + tailnet 上。**零功能損失、零風險。**
   - 立即（不需 sudo 以外設定，sudo 密碼需 Linder）：
     ```
     sudo systemctl disable --now nfs-server rpcbind
     sudo systemctl mask nfs-server rpcbind      # 防止誤啟
     ```
   - 若因故要留 NFS：**至少** `sudo ufw deny 2049/tcp` ＋ `sudo ufw deny 111/tcp`，或 `/etc/exports` 只匯出給 `100.103.0.0/10` + `192.168.50.0/24` 且開 `fsid=0`。
   - 驗證：`ss -tlnp | grep -E ':(2049|111)\b'` 應無輸出；`systemctl is-active nfs-server rpcbind` 應為 inactive。
   - **注意**：Ubuntu jammy 尚無 CVE-2026-99362 修復套件 → 單靠 apt upgrade 無法解決，**必須關服務或擋 2049**。日後 kernel 升到 ≥5.10.275 且 Canonical 發布 jammy 套件後再解封。
2. **🔴【最高槍桿彈】收掉 x11vnc 的全介面曝露**
   - 真正要修的是**綁 127.0.0.1 + 走 Tailscale（100.103.99.67）**，不是砍掉遠端桌面功能。
     ```
     sudo chmod 600 /etc/x11vnc.pass
     sudo systemctl edit x11vnc   # 加 [Service] ExecStart 尾端 -localhost
     # 或 sed -i 's/-rfbport 5900/-rfbport 5900 -localhost/' /etc/systemd/system/x11vnc.service
     sudo systemctl restart x11vnc
     sudo kill 4073904            # 11/22 起的孤兒行程（無 socket、純空轉）
     ```
   - 最低底線：`sudo ufw deny 5900/tcp`。
3. **【最高槍桿彈】開啟已安裝但未啟用的 ufw**（`ENABLED=no` → 生效）——這是唯一能一次蓋住 111/5900/7070/1716/2049 的層
   ```
   sudo ufw default deny incoming
   sudo ufw default allow outgoing
   sudo ufw allow 22/tcp
   sudo ufw allow from 100.64.0.0/10 to any port 41641 proto tcp    # tailscale
   sudo ufw allow from 192.168.50.0/24 to any port 5900 proto tcp    # 僅 LAN 可看桌面（做完 P0-2 就可整條刪）
   sudo ufw enable && sudo ufw status verbose
   ```
   - **先備好 break-glass**：啟用前確認 SSH（tailnet 100.103.99.67 / 192.168.50.1 / 192.168.1.108）能回來，**且先完成 P0-1、P0-2 再啟用**；cloudflared tunnel 會把服務推出牆，規則需與 tunnel 同時設計。
4. **升級 Chrome 到 158.0.8127.88**：`sudo apt-get install -y --only-upgrade google-chrome-stable` → 一次關掉 **CVE-2026-125350（已被利用零日）**＋CVE-2026-134401（sandbox escape）＋158 的 6 個 critical。**Chrome 此刻 21 個行程在跑，升級後要重啟瀏覽器（OpenClaw browser 用同一顆 binary）。**
5. **收斂 Discord allowlist 成員限制**：9 支 agent（celesteela / picturecat / mrmime / charizard / rowlet / gengar / roaringmoon / greninja / flaffy）+ 全域 discord channel **全部只限 guild/channel、無 users/roles** → 外來成員＝對有 exec 權限 agent 的 prompt-injection 入口。**這條直接對應 A4 的 ARTEX/Storm-0940 型威脅。**

### P1 — 明早 09:00–12:00
6. **AnyDesk 8.0.0 → 8.1.1**：`sudo apt-get install -y --only-upgrade anydesk`（遠端控制工具＝高發後門標的；本機已綁 0.0.0.0:7070）。若已改走 Tailscale：`sudo systemctl disable --now anydesk`。
7. **停 cups-browsed**（遠端印表探索）＋ 確認 CUPS 只綁 loopback（631 已綁 127.0.0.1 ✅，僅需停 cups-browsed）。
8. **安裝 fail2ban**（目前無）＋ 顯式寫 `PasswordAuthentication no` / `PermitRootLogin no` / `MaxAuthTries 3`，`sudo sshd -T | grep -E 'permitrootlogin|passwordauthentication|maxauthtries'` 驗證。
9. **查清 cloudflared 對外 hostname**：`sudo cat /etc/cloudflared/config.yml`（token 對應的 hostname）→ 若含 OpenClaw Control UI，改走 Tailscale + token，並設定 `gateway.trustedProxies`。**需 sudo，連續第 3 天待解。**
10. **確認 `tools.exec.mode`**：full → ask（或 allowlist），`fs.workspaceOnly=true`；保留一支 break-glass agent 維持 full 並記錄解鎖流程。**AOF 威脅的落地防線。**
11. **apt 收斂 154 筆**：優先 tailscale / snapd / systemd-hwe-hwdb / apparmor / openssl / curl / gnupg；升級前保留可回滾的 dpkg 記錄。**升級後安排一次 reboot（已帶新 kernel 6.8.0-149 + libc6）**——注意 reboot 不修 NFS2ROOT，NFS 必須維持停用。

### P2 — 明天下午（一致性 + 驗證機制）
12. **消音 4 筆文件誤判的 audit critical**（改寫 skill 內那幾行，如 openclaw-docs 用 `curl -fsSL -o /tmp/install.sh … && bash /tmp/install.sh`；skill-guard 把 `curl | bash` 改成文字描述）→ 讓 audit 回到真實基線，**未來新 critical 才不會被這 5 筆洗掉**。註：MEMORY 明載未經 Linder 點頭不寫 skill 檔案 → 需授權。
13. **修 13 支壞掉的 SKILL.md frontmatter**（9 支補 `name:`+`description:`、4 支 BAD_INDENT 折成單行 block scalar）→ 恢復 skill 載入與掃描覆蓋。**同樣需 Linder 授權。**
14. **golden image 基線**：把 `ss -tlnp`、`openclaw security audit --deep --json`、`openclaw skills list`、NFS/rpcbind/x11vnc/ufw 狀態存成期望輸出，之後每日 diff —— **連續 3 天 audit 數字完全相同（5 crit）卻零動作**，差異化告警比再寫一份簡報有用。
15. **設定副本收斂**（19 份 json → 現行 1 + 加密離線備份 1），其餘移 `~/.openclaw/backups/`（600）；清掉 0-byte 死檔。
16. **還原演練**：從 workspace git snapshot 還原到暫存目錄驗證（今日 08:00 snapshot 為 `477b4a8c`）。

## D. 需 Linder 出手（本 unattended run 無法自行完成，`sudo -n` 回「需要密碼」／polkit 逾時）
- **所有 root 級處置**：停 nfs-server/rpcbind、x11vnc 綁定與密碼檔權限、ufw 啟用與規則、Chrome/AnyDesk 升級、fail2ban 安裝、sshd 硬化、cups-browsed 停用、讀 /etc/cloudflared。
- **13 支 SKILL.md frontmatter / 4 筆 audit critical 消音授權**。
- **Discord allowlist 成員限制**需在各 guild 權限層設定。
- 金鑰輪替後 Discord bot 需重連、Control UI token 需同步。

## E. 來源
- CISA KEV JSON feed（本 run 直接抓取，catalogVersion 2026.11.27 / 1808 筆）
- CISA Alerts 11/27（3 筆）、11/25（10 筆）、11/24（3 筆）、11/23（2 筆）、11/20（4 筆）
- Ubuntu CVE tracker CVE-2026-99362（22.04 jammy = Vulnerable，無修復版）；OpenSec NFS2ROOT；watchtowr FAQ；Red Hat CVE-2026-99362；threatlandscape；computingforgeeks
- ZeroHour daily brief 2026-11-28（40 則；Drupal 雙重安裝器、WP Rocket、hex.pm、ARTEX/Storm-0940、WeaveLotus、Cacti watchlist、Erlang/OTP、GHES、JSPWiki）
- que.com（Thanksgiving 資安風暴：Drupal Fail2Install + 1Password）、prophaze（Optimizely 178 組織）、telsy（Mitel ×5）、cybersecuritynews（Danfoss/HPE/Mitel/Vates 10 筆）、shattered.io（KEV 11/25 解析）、The Hacker News（vCenter 第二個 9.8 認證繞過 CVE-2026-123903）、threatdefence + piunikaweb + devx + browserfy（Chrome CVE-2026-125350 / Chrome 158 修 204 漏洞）、deXpose（Pear → Konicom、Qilin → Thomas More）、breachnews（Thomas More 資料外洩確認）、gbhackers（LostTrust 測 Defender）、immunitysec（KEV 年度累計）
- 本機實測：ss / lsof / systemctl / dpkg / apt / openclaw security audit --deep --json / openclaw skills list / /proc/fs/nfsd / /proc/mounts / /etc/exports / nftables 讀取嘗試
