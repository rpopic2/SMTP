# SMTP: Seoul Metropolitan Transfer Protocol (scratchpad)

_Last updated: 2026-12-31_

## Vision
Existing maps tell you **how** to get there. SMTP tells you **when to leave and how to move** so you waste the least time.

## Problem
- Time is lost waiting for the bus or metro, transferring, and standing at crosswalks.
- Route ETAs assume an average walker who never runs.
- Live vehicle positions are not always used.

## Goals
1. Door-to-door timing that counts every wait: crosswalk, platform, transfer.
2. Personal speed: walk and run speed, entered by hand or calibrated.
3. Crosswalk timing: entered by the user, assisted by the app, or from live signal data.
4. Leave-time planning: "I must be at work by 9:00; the trip takes about 1 hour. When exactly should I leave?"

## Core idea
For each candidate route, simulate the chain: walk → crosswalk → wait → ride → transfer → ride → walk.
Run it over a range of departure times and pick the best one. Example output:

- "Leave 07:52, arrive 08:54. Leave 07:56 and you arrive at the same time." (less waiting)
- "Run for 40 seconds here to catch the earlier train and save 7 minutes."
- "Safe plan: leave 07:45 (on time 95% of days)."

## Features

| Feature | Data | Feasibility | Phase |
|---|---|---|---|
| Saved commute, hand-tuned legs | user input | easy | 1 |
| Live subway and bus arrivals | Seoul / Gyeonggi APIs | easy, quota limited | 1 |
| "When should I leave?" + alarm | timetable + live data; AlarmKit on iOS 26+, notifications below | medium | 1 |
| Walk/run speed calibration | CoreMotion / GPS (not yet researched) | medium | 2 |
| Crosswalk timing, manual or stopwatch | user input + signal clock time | medium (signals may change by time of day) | 2 |
| Live crosswalk signals | T-Data signal API | partial coverage, accuracy unknown | 3 |
| Live Activity countdown ("leave in 3 min") | ActivityKit / AlarmKit | medium | 2 |
| Learning from past trips (on-time probability) | trip logs | medium | 3 |
| Automatic route search for any A to B | ODsay / TMAP | easy to call, costly at scale | 2 |

## Features that set SMTP apart (added by the owner)
- **Run-to-transfer suggestions:** also offer connections that only work if you run, clearly labelled ("you can make this transfer if you run"). Other apps usually leave these out.
- **Live re-routing during the commute:** keep updating the route and timing while you travel, as vehicles move and as you get ahead or fall behind.
  - Needs location tracking during the trip (battery, background location permission), Live Activity updates, a position estimate underground, and frequent API calls (watch the daily quota).

## First version (MVP): leave-time calculator + live subway
Daily use: open the app mid-commute and see which train to catch and how fast to transfer. Also shown in a Live Activity.

1. **Setup:** arrival time, and the trip as hand-entered legs (station, line, direction, transfer station, exit station). No route search.
2. **Tweaking:** walk time and transfer time at normal, fast and run pace. Start with manual numbers; calibration later.
3. **Commute screen:** next train to catch, countdown, and the pace needed at each transfer (walk / walk fast / run / take the next one).

### Build order
1. Trip and pace data model, saved on device, with a minimal setup and tweak form.
2. Calculation logic with tests, using made-up timetable input in tests only.
3. Commute screen.
4. Live subway arrivals.
5. Live Activity (needs a widget extension target).

### Limits of the first version
- The Live Activity countdown ticks by itself, but new train data arrives only when the app is open or a refresh button is tapped. Automatic background updates come later.
- The API key must not be committed (public repo).
- To check: whether live arrivals reach far enough ahead to judge a transfer, and whether the API is HTTP only (would need an iOS exception).

## Public APIs

**Caveat:** these come from web search results. data.seoul.go.kr and t-data.seoul.go.kr were blocked, so none of them has been called or verified.

| Need | API | Limit / price | Notes |
|---|---|---|---|
| Subway live arrivals and train positions | [Seoul Open Data](https://data.seoul.go.kr/dataList/OA-12764/F/1/datasetView.do), [positions](https://data.seoul.go.kr/dataList/OA-12601/A/1/datasetView.do) | 1,000 calls/day per key; can be lifted by registering a use case | [Guide](https://data.seoul.go.kr/together/guide/useGuide.do) |
| Subway timetable | [Seoul Metro timetable](https://www.data.go.kr/data/15143847/openapi.do) | not checked | Seoul Metro lines; other operators not checked |
| Seoul bus arrivals and positions | [arrivals](https://www.data.go.kr/data/15000314/openapi.do), [positions](https://www.data.go.kr/data/15000332/openapi.do) | 1,000/day dev; more on request | XML |
| Gyeonggi bus arrivals | [data.go.kr 15080346](https://www.data.go.kr/data/15080346/openapi.do) | free; quota not found | needed for metro-area commutes |
| Nationwide bus (fallback) | [TAGO](https://www.data.go.kr/data/15098530/openapi.do) | 10,000/day dev, free | |
| Pedestrian signal time left | [Seoul T-Data](https://t-data.seoul.go.kr/dataprovide/trafficdataviewopenapi.do?data_id=10120) | not found | 1/10 s units; covers only some intersections (reported counts range from 788 to about 2,700) |
| Countdown-signal locations | [Seoul file data](https://data.seoul.go.kr/dataList/OA-23004/S/1/datasetView.do) | free, commercial use allowed | yearly update; no timings implied |
| Fast transfer car/door | CSV file on data.go.kr | not checked | exact dataset still to be identified |
| Route search | [ODsay](https://labdev.odsay.com/contact/contact) | 30/day free, then 25 KRW/call | |
| Route search | [TMAP transit](https://transit.tmapmobility.com/) | 10/day free, then about 0.88 KRW/call | [terms](https://tmapapi.tmapmobility.com/terms.html): data usable for 24 h only |
| Apple MapKit transit | MKDirections | unclear whether it works in Korea | test on a device; do not depend on it |

## Constraints and risks
- **Existing apps are not empty-handed.** Naver Map already shows live arrivals and lets you set an arrival time. Our edge has to be personal speed, crosswalks, transfer precision and run-or-walk advice.
- **A backend is needed.** Quotas are per key, and keys should not ship inside the app. A small server holds them and caches responses.
- **Live data only looks minutes ahead.** Planning tomorrow 09:00 uses timetables and history; live data refines it on the day.
- **Crosswalks** are the hardest data. Start with user input for their own commute.
- **GPS is weak underground**, so transfer times need manual taps or motion sensing.
- **iOS limits background work**, so reliable "leave now" alerts need scheduled alarms or server push.
- **Legal (to verify):** Korea's location information law may require registration before a public launch.
- **Safety:** run advice must never suggest crossing on red or running for closing doors.

## Next steps
1. Get a subway API key from data.seoul.go.kr.
2. Start build step 1.

## Decisions
- **Audience:** my own commute first; App Store later. Phase 1 needs no route search. Keep personal data (stops, legs, timings) as on-device settings, not hard-coded or committed, so a public release needs no rewrite.
- **Coverage:** Seoul + Gyeonggi.
- **Minimum iOS:** 17. Use AlarmKit on iOS 26+; on iOS 17 to 25, fall back to local notifications (less reliable as an alarm).

- **Project:** created in Xcode on a Mac; bundle ID `com.rpopic.smtp`; SwiftUI.
- **Repo:** public, so no API keys or personal commute details in it.

## Still open
- The actual commute: start, end, lines or bus routes, and crosswalks on the way.
