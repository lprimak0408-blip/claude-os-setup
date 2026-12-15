# Claude OS Notion watch — run instructions

Set up at the user's request on 2026-11-15. Since 2026-11-17 it runs 3 times a day at exactly 08:20, 14:20 and 18:20 (local time), shortly after Claude OS's own updates at 08:00 (sometimes 08:15), 14:00 and 18:00.

Each run is a one-shot cron job that schedules the next one (one-shot jobs fire on time; recurring jobs get a random delay of up to 30 min, which the user didn't want).

The Notion workspace allows only about 10 SQL queries per rolling hour, so each run uses exactly 6 (one per board) and never retries a failed query in the same run.

Do this quietly:

1. Read $HOME/claude-os/notion-watch/state.json. It holds a per-board last_check map (UTC ISO timestamps), a "failures" counter and an optional "pending_note". Note the current UTC time with `date -u +%Y-%m-%dT%H:%M:%SZ` BEFORE querying.
2. Query ALL six boards, each with mcp__claude_ai_Notion__notion-query-data-sources in sql mode (one data source per call). If the claude.ai Notion connector is not available, use mcp__plugin_design_notion__notion-query-data-sources instead (same workspace, same queries):
   `SELECT * FROM "<url>" WHERE datetime(createdTime) > datetime(?) ORDER BY createdTime` with params [that board's last_check].
   On the 08:20 run (and its retry) ONLY, use this query for Jobs & Internships instead, so job deadlines come in the same single query:
   `SELECT * FROM "collection://<JOBS_DATA_SOURCE_ID>" WHERE datetime(createdTime) > datetime(?) OR (date("date:Deadline:start") BETWEEN date('now') AND date('now','+7 days') AND (Decision IS NULL OR Decision IN ('Apply','Wishlist')) AND (Status IS NULL OR Status = 'New')) ORDER BY createdTime`
   Rows created after last_check are new cards; the other rows are "deadline within 7 days" reminders (role, company, days left).
   Likewise on the 08:20 run (and its retry) use this query for Events & Hackathons:
   `SELECT * FROM "collection://<EVENTS_DATA_SOURCE_ID>" WHERE datetime(createdTime) > datetime(?) OR (date("date:Register by:start") BETWEEN date('now') AND date('now','+7 days') AND (Decision IS NULL OR Decision IN ('Going','Interested')) AND (Status IS NULL OR Status = 'New'))`
   Rows created after last_check are new events (name, date); the others are "register within 7 days" reminders.
   - Jobs & Internships: collection://<JOBS_DATA_SOURCE_ID> (title column Role, also Company)
   - Money Lab: collection://<MONEY_LAB_DATA_SOURCE_ID> (title Name)
   - Travel Deals: collection://<TRAVEL_DATA_SOURCE_ID> (title Name)
   - Money Log: collection://<MONEY_LOG_DATA_SOURCE_ID>
   - Subscriptions: collection://<SUBSCRIPTIONS_DATA_SOURCE_ID>
   - Events & Hackathons: collection://<EVENTS_DATA_SOURCE_ID> (title Name; added 2026-12-11, replacing Watchlist, which the routine no longer uses)
2b. Inbox (added 2026-12-11 at the user's request): fetch the hub page <HUB_PAGE_ID> with notion-fetch (this is not an SQL query, so it does not use the query allowance). In the orange "Inbox" callout take every 🔴 (action) and ⚠️ (suspicious) bullet. Make a short key for each (sender + first 4 words of its text). Any key not in state.json "inbox_sent" is a new inbox item. Add the new keys to "inbox_sent" (keep the newest 40) only after the Telegram message is sent. If the fetch fails, skip this step (it does not count as a query failure).
3. For every board whose query SUCCEEDED, set its last_check to the time noted in step 1. Leave the others unchanged.
4. "Something to send" = new cards, deadline reminders (08:20 only) or new inbox items. If there is nothing to send: send nothing to Telegram. Save the state file and end with a one-line note in the terminal.
5. If there IS something to send: send ONE short plain-text Telegram message with mcp__plugin_telegram_telegram__reply to chat_id <TELEGRAM_CHAT_ID>, grouped by board, listing each new card's title and at most a few words of context. Then "Deadlines within 7 days" (08:20 only: job deadlines and event registration deadlines) and "Inbox" (new 🔴 items as "sender: what to do, by date"; new ⚠️ items as "Looks like a scam: sender, topic, don't click"). No links for suspicious items; no codes, passwords, card or account numbers or other people's details. Keep it to about 12 lines. Only brand-new cards count; ignore edits to old ones. If the state file has a non-empty "pending_note", add it as a last line and then remove it from the state file. If Telegram is disconnected, do NOT advance last_check for boards with new cards (so they are re-detected next run) and note it in the terminal. Save the state file.
6. Failures: if any query failed this run, increment "failures"; if all succeeded, set it to 0. Do not message Telegram about failures unless "failures" reaches 3; then send one message saying the watch is failing and why, and reset the counter to 0.
   Run the six queries ONE AT A TIME (not in parallel): on 2026-11-18 parallel calls hit the limit on some boards while others went through.
6b. Retry: if any query failed (usage limit OR a timeout/other transient error) AND this run is not itself a retry, create ONE extra one-shot CronCreate job about 65 minutes from now with the prompt `Claude OS Notion watch RETRY: read $HOME/claude-os/notion-watch/PROMPT.md, query ONLY the boards whose last_check is older than the last scheduled run time, follow steps 1-6, and skip step 7 (do not schedule the next regular run).` A retry run never schedules another retry.
7. ALWAYS (even if steps above failed, but NOT in a RETRY run): schedule the next run with CronCreate, recurring: false, at the next of 08:20 / 14:20 / 18:20 local time after now, cron "20 <hour> <day-of-month> <month> *", with exactly this prompt:
   `Claude OS Notion watch run: read $HOME/claude-os/notion-watch/PROMPT.md and follow it exactly.`
   Before creating it, run CronList and make sure no other regular watch run is already scheduled (avoid duplicates; a RETRY job does not count). Note the new job ID in the terminal line.
