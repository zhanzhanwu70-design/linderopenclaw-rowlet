# Heartbeat DB 讀取規範（rev60 起）

## 問題
rev60 發現 `/tmp` 從 265M 漲到 **1.6G**，來源是**歷輪巡檢各自複製的 `state/openclaw.sqlite` 唯讀副本**
（`oc2..oc7.sqlite` / `oc-state-*.sqlite` / `chk.sqlite`，每份 ~188MB × 9 份）。
原因：無 `sqlite3` CLI（環境限制），每輪用 Python `sqlite3` mode=ro 讀 WAL DB，但**必須先複製**（WAL 需要寫入 `-wal`/`-shm` 旁檔）。

## 規範
1. **固定路徑**：只用 `/tmp/rowlet-hb/state.sqlite`（單一檔案覆寫）
   ```bash
   mkdir -p /tmp/rowlet-hb
   cp ~/.openclaw/state/openclaw.sqlite /tmp/rowlet-hb/state.sqlite
   python3 -c "
   import sqlite3
   c=sqlite3.connect('file:/tmp/rowlet-hb/state.sqlite?mode=ro', uri=True)
   ...
   "
   ```
2. **每輪結束前刪除**：`rm -f /tmp/rowlet-hb/state.sqlite`（或保留供下輪覆寫，但**不可累積不同檔名**）
3. **禁止**再產生 `ocN.sqlite` 這種帶序號的副本
4. 檢查：`du -sh /tmp` 應穩定在 < 200M；若 > 500M 代表又在累積副本

## 緣由
`state/openclaw.sqlite` 含 WAL，mode=ro 直讀會失敗（需寫 `-wal`/`-shm`）⇒ 複製是必要之惡，
但**檔名必須可預測且單一**，否則每輪洩一份 188MB。

## rev60 實績
移除 9 份舊副本 ⇒ `/tmp` **1.6G → 96M**。
