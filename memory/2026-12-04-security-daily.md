# 每日資安建議 — 2026-12-04 (五)

> 研究來源：CISA KEV、ZeroHour daily brief、CyberSecBrief、Huntress、Ubuntu Security、CloudSEK
> 本機實查：amr-Nitro-AN515-58 (Ubuntu 22.04, kernel 6.8.0-111 running)

## 一、今日趨勢摘要

### 🔴 主線：供應鏈 / CI/CD 憑證外洩（最嚴重）
- **wfx-loot 攻擊行動**：不是漏洞利用，而是**竊取有效的 developer/bot token**，偽造 pull request 探測 61,000+ repos，payload 在 1,806 個 repo 執行。
  - 外洩對象：GitHub Actions secrets、OIDC token、runner memory
  - 持久化：改寫 **AWS role trust policy 成 any-principal**、Azure 加 federated credentials、GCP 啟用 service-account impersonation
  - 偵測指標：**可疑 commit 之後 run number 缺號**（因為它刪了 workflow run 和 log）
  - 影響估算：4,800+ 帳號受害，92% 探測 PR 仍未關閉（24/11 統計）
- **React2Keys**：利用 **CVE-2025-55182 (React2Shell, CVSS 10.0)** 掃 19,000 台 Next.js 主機、400 個組織，竊走 **50,000 組憑證**
  - 修補版本：Next.js `15.0.5 / 15.1.9 / 15.2.6 / 15.3.6 / 15.4.8 / 15.5.7 / 16.0.7`；React `19.0.1 / 19.1.2 / 19.2.1`
  - ⚠️ **打補丁不夠，必須 rotate keys**
- **CVE-2026-125812**（WP Rocket 嚴重 RCE）正在被主動利用 — 任意 PHP 程式碼執行

### 🟠 主線：身分認證 / 裝置註冊竊取
- **Device-code phishing**：Huntress 於 2026 年 11 月觀察到 **468 次 Entra ID 裝置註冊**，橫跨 326 個身分、**305 個組織**
  - 攻擊者用一次性拋棄式帳號 + proxy，自動嘗試破解 Perplexity 等雲端服務
  - 處置：刪除 rogue device → 撤銷 session → 重設憑證 → 檢查 MFA method 與 inbox rule

### 🟡 主線：安裝器供應鏈與狀態監控
- **SoftwareOK / Q-Dir / DesktopOK** 官方下載通道被劫持 → 植入 Python 版 **DeviceSync RAT**（含獨立 C2）
- **Ultimate** 新 Windows 勒索軟體：0.5 BTC、畫面 24h 倒數、贖金信 72h 期限
- **NSA 呼籲立即遷移 post-quantum crypto**（2026/12/02 公告）；但 ONCD/NSA/CISA 同日聲明「現有密碼學無立即全面威脅」，NCSC CTO 亦確認「無立即威脅」
  - GitGuardian 數據：觀察到的 private key 中 **<1% 是 post-quantum**，其餘 RSA 55% / ECC 45%
  - 判讀：**這是「先收割密文、日後解密」的準備工作，不是今天就要被破解**

### 修補優先序（KEV / 已確認利用中）
| CVE | 產品 | 修補動作 | 本機相關性 |
|---|---|---|---|
| CVE-2026-139281 (CVSS 9.1) | Linux Netfilter nf_conntrack | RHEL 8 kernel 4.18.0-553.193.1.el8_10 + reboot | ⚠️ **本機跑在未修補的舊 kernel** |
| CVE-2026-129243 | GeoServer (授權繞過) | gs-ows → 2.27.7 / 2.28.6 / 3.0.2 | 無 GeoServer |
| CVE-2026-87887 | Acronis (cPanel/WHM, Plesk) | cPanel WHM 1.9.3 / Plesk 1.8.12.659，12/17 前 | 無 |
| CVE-2026-136858 | JetBrains TeamCity | → 2026.1.7 / 2026.2.3 / 2026.3 | 無 TeamCity |
| CVE-2026-127148 | CODESYS (critical) | → 3.5.22.50 | 無 |
| CVE-2026-61500 | Rejetto HFS (弱 PRNG) | CISA KEV 11/30 新增 | 無 |
| CVE-2026-120705 | GeoServer XML Injection | CISA KEV 11/27 新增 | 無 |

---

## 二、本機實查結果

### ✅ 做得好（維持）
- OpenClaw secrets 權限全部 `0600`，ownership 正確
- OpenClaw gateway（4188 / 18789）僅綁 `127.0.0.1` / `[::1]` — **未對外暴露**
- hermes-agent 15 個 workflow 中 **14 個已宣告 `permissions:`** 最小權限
- 無 `pull_request_target` / `workflow_run` / `issue_comment` 等高危 trigger
- secrets 檔案權限正確；無 `~/.aws/config`、無 gcloud service-account impersonation（wfx-loot 持久化指標皆為陰性）
- auth.log 僅 1 次失敗登入嘗試 — SSH 暴力破解非當前問題
- Docker 無運行容器 → 無 privileged / host-network 容器曝險

### 🔴 需立即處理（依風險排序）

**P0-1｜x11vnc 綁 0.0.0.0:5900，且跑了兩個實例**
```
pid 7607   x11vnc -rfbauth /etc/x11vnc.pass -rfbport 5900 -shared
pid 4073904 x11vnc -rfbauth /etc/x11vnc.pass -rfbport 5900 -shared
```
- 密碼檔 `/etc/x11vnc.pass` 權限 `755`（全世界可讀）→ **8 bytes 的 VNC 密碼被同網段任意主機可讀**
- x11vnc 本身是近期被大量利用的 RDP 替代入口；雙實例 = 停掉一個另一個還在
- LAN IP `192.168.1.108` 與 `192.168.50.1` 皆可直連 5900

**P0-2｜Kernel CVE-2026-139281 未修補（CVSS 9.1）**
- running: `6.8.0-111` ｜ 已安裝但未啟用: `linux-image-6.8.0-149-generic`
- `/var/run/reboot-required` 存在 → **重啟旗標已掛著卻沒重開**
- 開機已 54 天
- 影響：構造的 IPv6 fragment 可**繞過 stateful firewall 規則**打到被封鎖的服務 → 一旦這台機器被拿來當跳板，firewall 等於失效

**P1-3｜207 個套件待升級**，其中含 security pocket：
- `openssl / libssl3` → `3.0.2-0ubuntu1.31`（jammy-security）
- unattended-upgrades **active** 但顯然追不上

**P1-4｜GitHub Actions secrets 外洩風險（wfx-loot 模式）**
- `docker-publish.yml` 持有 `DOCKERHUB_TOKEN`、`DOCKERHUB_USERNAME`、`GITHUB_TOKEN`
- `deploy-site.yml` 持有 `VERCEL_DEPLOY_HOOK`
- `typecheck.yml` **缺 `permissions:` 宣告**（唯一一個）
- ⚠️ **注意**：wfx-loot 不依賴漏洞，靠 token 有效性。workflow 裡 token 越多，被順手捲走的戰利品越多

**P2-5｜其他對外服務**
- `2049` NFS + `111` rpcbind 綁 `0.0.0.0` — `/etc/exports` 只有註解、無實際匯出，但 rpcbind 仍在廣播
- `7070` 綁 `0.0.0.0`（程序未識別，可能已無主）

**P2-6｜條件式待命**
- `.openclaw/secrets/openai-api-key.txt.bak-2026-06-04` — 半年前的舊備份金鑰仍留著
- 根目錄 85% 使用率（71G 可用）— 夠用，但升級前先清一下

---

## 三、今日行動方案

### 階段一：立即執行（低風險、5–15 分鐘）

**A1. 收斂 x11vnc 曝險**
```bash
# 1) 兩實例都停（重開時用單一實例）
sudo kill 7607 4073904

# 2) 密碼檔權限修正
sudo chmod 600 /etc/x11vnc.pass

# 3) 若仍需遠端桌面：改綁 loopback，改走 SSH tunnel
#    x11vnc -localhost -rfbport 5900 ...
#    遠端: ssh -L 5900:127.0.0.1:5900 amr@192.168.1.108
```
> 決策點：**VNC 是否真的需要**？若只是偶爾看桌面 → 直接改用 SSH tunnel + 一次性啟動。

**A2. 套件升級（openssl / libssl）**
```bash
sudo apt-get update && sudo apt-get install --only-upgrade openssl libssl3
```

**A3. 補上 typecheck.yml 的權限宣告**
```yaml
permissions:
  contents: read
```

### 階段二：排程重啟（今天或明天的低峰時段）

**B1. 套用新 kernel — 這是今天的最高價值單一動作**
```bash
# 確認 6.8.0-149 已安裝
dpkg -l | grep linux-image-6.8.0-149
# 重啟後驗證
sudo reboot
uname -r        # 應為 6.8.0-149-generic
```
- 重啟前先 `docker ps -a`（無容器）、確認 sshd 會自啟、保留 Tailscale 自動連線
- **可順帶解掉 20 個 `rc` 狀態的舊 kernel 殘留**（`sudo apt-get autoremove --purge`）

### 階段三：本週（本機適用）

**C1. 供應鏈最小權限**
- 掃描所有 repo 的 workflow：每個 job 加 `permissions:`，發布類 job 才給 `contents: write` / `packages: write`
- `docker-publish.yml` 的 `DOCKERHUB_TOKEN` → 改用 fine-grained token，只授權單一 repo
- 掃描「可疑 commit 之後 run number 缺號」→ wfx-loot 唯一可靠指標

**C2. 憑證輪替（若曾跑過有風險的 CI）**
- 輪替 GitHub PAT、DockerHub token、Vercel hook
- 檢查 `~/.aws/config` 的 trust policy、Azure federated credential、GCP service account impersonation（本機目前乾淨，但其他機器需查）

**C3. 收斂 rpcbind / NFS / 7070**
```bash
sudo systemctl disable --now nfs-server rpcbind 2>/dev/null
# 確認 7070 是什麼服務，無主就 kill
```
- 有 Tailscale 在跑 → 遠端存取走 Tailscale 即可，不需要 NFS 開 0.0.0.0

**C4. 清理**
```bash
rm /home/amr/.openclaw/secrets/openai-api-key.txt.bak-2026-06-04T01-06-33-280Z
sudo apt-get autoremove --purge   # 清 rc 舊 kernel
```

### 階段四：持續追蹤（非本機但需留意）
- **NSA post-quantum 遷移**：官方口徑已降溫為「先收割、後解密」。不必恐慌，但**盤點長效期憑證**（TLS cert、SSH key、API key、code-signing key），加密資料若 5–10 年後需解密 → 該資料的機密性現實上已失效
- **UK 禁止公共機構付贖金**（含 CNI 營運者）→ 勒索軟體的處置策略從「付錢了事」改成「預備 business continuity」。本機若有備份，**離線且不可變**比多一份線上備份重要
- **Device-code phishing**：若有用 M365/Entra → 限制誰能註冊裝置、每使用者可加裝上限、裝置註冊強制 MFA

---

## 四、30 秒版本

1. **停掉兩個 x11vnc + `chmod 600 /etc/x11vnc.pass`** — 同網段可讀 VNC 密碼，最高優先
2. **重開機進 6.8.0-149** — 修 CVE-2026-139281 (CVSS 9.1)，已掛著 reboot-required 54 天
3. **升 openssl/libssl3** — 207 個待升級包裡的安全更新
4. **給 typecheck.yml 補 `permissions:`** — wfx-loot 不靠漏洞靠 token，workflow 少一把鑰匙少一份戰利品
5. **清理** — 舊金鑰備份檔、rc 狀態舊 kernel、停掉 rpcbind/NFS

**今日威脅沒有直接命中本機的 RCE，但有兩項實質曝險（VNC 明文密碼可讀 + 未修補的 firewall 繞過 kernel CVE），兩者都在 15 分鐘內可解。**
