# Picturecat Keep-Alive — 2026-12-03 15:33 (round 37)

## STATUS: DEGRADED → RECOVERING (provider confirmed ALIVE)

## This round's run (02eb0989, started 15:03)
- Job: Picturecat Keep-Alive, every 3h, agent=picturecat, owner=-
- Delivery: "not requested (not requested)" — this job has NO delivery target, so
  a final reply is the deliverable only. Nothing is posted to Discord by this job.
- 6th consecutive RED slot today (08:12, 10:42, 13:42, 14:22, 15:03).
  All failed with: "cron: job execution timed out (last phase: model-call-started)"

## ROOT CAUSE — REFINED (important correction to prior scratch)
Prior scratch blamed "DNS lookup failed" and "resolver timeout". WRONG.

Measured 2026-12-03 15:20-15:30:
- getent ahostsv4 api.minimax.io -> 210.71.227.48 (a32.dscb.akamai.net). Resolves fine.
- curl -4 x8 to /v1/models: 7/8 returned 401 (auth reached = TLS+HTTP OK), 1/8 hung to timeout.
- curl -4 /anthropic/v1/messages  -> HTTP 200, 7.46s  (real model call, worked)
- curl -4 /v1/chat/completions   -> HTTP 200, 12.32s (real model call, worked)
- ping -4 210.71.227.48 -> 0% loss, rtt avg 138ms (was 409ms on 11-30)
- ping -4 1.1.1.1        -> 0% loss, rtt avg 103ms

=> The provider is FULLY FUNCTIONAL. Fault = intermittent single-request hang on
   the Akamai edge path (roughly 1 in 8 TCP/TLS requests never completes).
   It is NOT DNS, NOT quota, NOT a provider outage. It is edge-path flakiness
   that manifests as a socket hang (UND_ERR_SOCKET) -> model-call never returns.

## KEY LOG NUMBERS (openclaw-2026-12-03.log, 45MB)
- UND_ERR_SOCKET: 1170   <- the real symptom
- EAI_AGAIN:       135
- timed-out:        96
- usage limit:      18
- "429":          2008  <- MISLEADING. Almost all are hex timestamps (4296fa8c...),
                            not HTTP 429. Only 69 are real "429" tokens. Prior scratch
                            reporting "429 events=19" undercounted the real rate limit.
- REAL 429 found: openai/gpt-5.4-mini and gpt-5.5 ->
  "credit_balance_exhausted" (no credits remaining). 11 occurrences today.
  => The openai/* fallback lane is DEAD for budget reasons, independent of network.

## Provider error rate by hour (UTC) - peaked overnight
12-02 18:00-23:00 => 33,28,38,33,45,42
12-03 00:00-07:00 => 53,72,77,36,36,53,73,12
=> Peak 01:00-02:00 UTC = 09:00-10:00 Taipei. Morning window = worst.

## FLEET (38 jobs) - 21 ok, 9 error, 3 skipped, 3 running, 2 unknown
All 9 errors are the 05:00-08:00 Taipei morning window:
  ae91b967 每日 LLM Wiki 巡讀與擴寫      error (4x)
  a72cb46b 每日 Agent x 軟體開發        error (6x)
  08b7c00b Rowlet: maintain ut-veteran   error (5x)
  58fe15dc 每日論文討論                  error (6x)
  45ccf4e9 晨間情報 pipeline (Roaringmoon) error (5x)
  b37129c0 群體智能架構研究              error (4x)
  46242a4c Heartbeat (celesteela)        error (9x)
  09c7940b PTCGP Analysis                error
  911eee45 每日資安建議                  error
=> 13 new REDs = one incident, all provider-link victims, NOT independent faults.
=> All these jobs run 05:00-08:00, exactly the worst-rate window. Scheduling them
   away from 00:00-03:00 UTC would cut fleet REDs dramatically.

## CLOSED ITEMS
- enp43s0 DNS scope: NOW SET (1.1.1.1, 1.0.0.1). 16-day-old open item -> CLOSED.
- dreaming job 36b493db (Memory Dreaming Promo): ok 11h ago. Night 8 ran fine.
- selfheal d4cd45bc: ok 15m ago. Still BLIND (no 04xx slot in expr 13,43 0-3,5-23).
- Gateway pid 2504963, NRestarts=0, uptime healthy. channels 8/8 connected.
- taskflow-tools plugin error "Cannot read properties of undefined (reading
  'managedFlows')" is spamming the log continuously - separate, non-blocking bug.

## OPEN / RECOMMENDED FIXES
1. THIS JOB HAS NO timeoutSeconds -> each RED slot burns ~40 min
   (durations 2400281-3672575 ms). Add timeoutSeconds (e.g. 600) so dead slots
   die fast instead of dragging the scheduler.
2. openai/* fallback lane is credit-exhausted. Need real credits or drop it from
   the fallback chain; right now it wastes a fallback slot on every failure.
3. Move 05:00-08:00 Taipei cron jobs to avoid 00:00-03:00 UTC peak.
4. Provider host IPv4-only is NOT needed anymore - v4 works well (138ms).
   v6 was the flaky path (prior: v6 ~50% timeout).

## CORRECTIONS (added 15:40 after deeper inspection)
1. THIS JOB *DOES* HAVE timeoutSeconds = 2400 (40 min). The scratch claim
   "this job has NO timeoutSeconds" was WRONG. The 2.4M ms durations are the
   configured 2400s timeout being hit, not an unbounded hang. => 40 min per
   RED slot is by design, but it is still too long for a 3h keep-alive.
   Recommend lowering to 600s so a dead slot dies in 10 min, not 40.
2. The fallback chain is:
   minimax/MiniMax-M3 -> minimax/MiniMax-M2.7 -> minimax/MiniMax-M2.7-highspeed
   -> openai/gpt-5.4-mini
   Verified working RIGHT NOW (all HTTP 200):
     MiniMax-M3            -> 7.46s
     MiniMax-M2.7          -> 8.52s
     MiniMax-M2.7-highspeed -> 13.80s
     openai/gpt-5.4-mini   -> DEAD, credit_balance_exhausted / insufficient_quota
   => 3 of 4 fallback lanes are healthy. The openai lane fails on BILLING, not
   network, and it is the LAST fallback, so it only burns time on top of an
   already-failing chain. It is also not this job's fallback (this job lists
   gpt-5.4-mini); the gpt-5.5 credit error came from other jobs (roaringmoon
   etc. via the shared agent default fallback chain).
   ACTION: either top up OpenAI credits, or remove openai/* from fallback
   chains so the lane stops failing on quota. This is a LINDER decision
   (billing), not something to change unilaterally.

## WHAT THE KEEP-ALIVE ACTUALLY PROVES
- Picturecat agent is ALIVE: its own Heartbeat (6525d155) is ok, last 35m ago,
  next in 5m, delivering to discord:channel:1481665581189959872.
- picturecat workspace active: DREAMS.md written 12-03 04:48, memory/ 01:58.
- => The keep-alive slot failures do NOT indicate a dead picturecat.
   They indicate the shared provider transport flaking in the 00:00-03:00 UTC
   window. agent layer fine, transport layer sick.

## NEXT 04xx SLOT EXPECTATION
- selfheal d4cd45bc expr "13,43 0-3,5-23" still has NO 04xx slot => BLIND.
  15th day confirmed. Needs expr change to include 4 (e.g. "13,43 0-4,5-23").
