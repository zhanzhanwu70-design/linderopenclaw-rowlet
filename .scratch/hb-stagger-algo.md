# Cron stagger 偏移機制（rev61 定案）

## 演算法（唯一真源，已在 running dist 逐行驗證）

`/home/amr/.nvm/versions/node/v24.22.1/lib/node_modules/openclaw/dist/jobs-scheduling-F079z9cR.mjs`：

```js
function resolveStableCronOffsetMs(jobId, staggerMs) {
  if (staggerMs <= 1) return 0;
  const cacheKey = `${staggerMs}:${jobId}`;
  const cached = staggerOffsetCache.get(cacheKey);
  if (cached !== undefined) return cached;
  const offset = crypto.createHash('sha256').update(jobId).digest().readUInt32BE(0) % staggerMs;
  pruneMapToMaxSize(staggerOffsetCache, 4095);
  staggerOffsetCache.set(cacheKey, offset);
  return offset;
}
```

**重點：offset 由 `jobId` 決定，與 cron expr 完全無關。**
⇒ 改 `expr` 只會整體平移觸發時刻，offset 本身不變。
⇒ 改 `staggerMs` 會換一個新的 offset（因為 `% staggerMs` 的模數變了）。

## 觸發時刻算法

```js
function computeStaggeredCronNextRunAtMs(job, fromMs) {
  const staggerMs = resolveCronStaggerMs(job.schedule);
  const offset = resolveStableCronOffsetMs(job.id, staggerMs);
  if (offset <= 0) return computeNextRunAtMs(job.schedule, fromMs);
  let cursor = Math.max(0, fromMs - offset);
  for (let i = 0; i < 4; i += 1) {
    const next = computeNextRunAtMs(job.schedule, cursor);
    if (next === undefined) return;
    const candidate = next + offset;
    if (isFiniteTimestamp(candidate) && candidate > fromMs) return candidate;
    cursor = Math.max(cursor + 1, next + 1000);
  }
}
```

⇒ **實際觸發時刻 = 名目 cron 分鐘 + offset**（offset 固定不變，每輪皆同）。

## 計算工具（Python，可直接複製使用）

```python
import hashlib
offset_ms = int.from_bytes(hashlib.sha256(job_id.encode()).digest()[:4], 'big') % stagger_ms
offset_s = offset_ms / 1000
# 名目分鐘 m 的實際觸發秒 = (m*60 + offset_s) % 3600
```

## 今日 8 個 heartbeat job 的實測（offset 與觀察值完全吻合）

| job | expr | staggerMs | offset | 實際觸發 | 距半小時邊界 |
|---|---|---|---|---|---|
| heartbeat-roaringmoon | 27,57 | 300000 | **222171ms = 3m42s** | **:00:42 / :30:42** | **42s** ⚠️ |
| heartbeat-charizard | 19,49 | 300000 | 223236ms = 3m43s | :22:43 / :52:43 | 1363s / 1603s |
| heartbeat-gengar | 22,52 | 300000 | 163946ms = 2m44s | :24:44 / :54:44 | 1484s |
| heartbeat-celesteela | 15,45 | 300000 | 297688ms = 4m58s | :19:58 / :49:58 | 1198s |
| heartbeat-greninja | 11,41 | 300000 | 46445ms = 46s | :11:46 / :41:46 | 706s |
| heartbeat-mrmime | 34,6 | 300000 | 273807ms = 4m34s | :10:34 / :38:34 | 634s |
| heartbeat-rowlet | 42,18 | 0 | —（exact） | :18:00 / :42:00 | 1080s |
| heartbeat-flaaffy | 22,52 | 0 | —（exact） | :22:00 / :52:00 | 1320s |

**⇒ 只有 roaringmoon 一個 job 撞在半小時容量邊界上（+42s）。**

## roarMoon 的候選 expr 與實際觸發時刻（offset 固定 222.171s）

| expr | 實際觸發 | 距半小時邊界 | 判定 |
|---|---|---|---|
| 27,57（現行） | :00:42 / :30:42 | **42s** | ❌ 撞邊界 |
| **13,43** | **:16:42 / :46:42** | **798s** | ✅ **建議值** |
| 20,50 | :23:42 / :53:42 | 378s | ✅ 可用 |
| 24,54 | :27:42 / :57:42 | 138s | ⚠️ 偏近 |
| 16,46 | :19:42 / :49:42 | 618s | ✅ 可用 |

**⚠️ 注意：`expr=17,47` 會得到 :29:42 / :59:42（距邊界 9s）⇒ 絕對不能用。**
rev60 建議的 `13,43` 經實測驗證為安全（798s）。

## 套用指令（**需 Linder 授權**——cron 排程層）

```bash
openclaw cron edit 3acd15c2-4d21-49dc-a9b8-e5bdc03f2023 --cron "13,43" --tz Asia/Taipei
```

- jobId = `3acd15c2-4d21-49dc-a9b8-e5bdc03f2023`（heartbeat-roaringmoon，agent=roaringmoon）
- jobId **不會變** ⇒ offset 保持 222171ms ⇒ 新觸發時刻 `:16:42` / `:46:42`
- 回退：同一指令把 `--cron` 改回 `27,57` 即可（秒回退）
- 需保留原 `staggerMs=300000`（`--cron` 會帶 `--tz`，**不要加 `--exact`**，否則 offset 變 0 → 觸發 :13/:43 仍在 30 分鐘窗內但離邊界更近 780s，其實也不差，但那是另一種語意）

## 為什麼 rev60 的建議要修正
rev60 只說「expr 改 13,43 或 staggerMs 改非 5 分鐘整數倍」，未驗算 offset。
rev61 已用 running dist 演算法 + 今日 receipts 交叉驗證，確認 `13,43` 的實際觸發是 `:16:42`/`:46:42`（距邊界 798s），安全。
