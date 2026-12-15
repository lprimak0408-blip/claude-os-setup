# Claude OS: a multi-agent Claude Code setup on WSL + tmux

A personal "operating system" built from several Claude Code sessions running side by side in tmux on WSL Ubuntu:

- a **manager** Claude I talk to through Telegram (Claude Code channel plugin), which routes bigger jobs to workers and watches my Notion dashboard;
- four **worker** Claudes, one per model (Sonnet, Opus, Haiku, Fable);
- a read-only **status board** showing connections, CLIs, live services and the last Notion check;
- an **autostart** script so everything comes back on its own after a Windows Update reboot.

## Layout

| tmux session | What runs there |
|---|---|
| `manager` | Claude Code with the Telegram channel plugin. Runs the Notion watch, delegates to workers. |
| `sonnetworker1`, `opusworker1`, `haikuworker1`, `fableworker1` | Worker Claudes, cwd `worker1/`. |
| `tools` | `tools/status.sh`, a refreshing status board. |

## Files

- `setup/autostart.sh`: recreates any missing tmux session. Run by a Windows Task Scheduler task at logon:
  `conhost.exe --headless wsl.exe -d Ubuntu -u <LINUX_USER> -- $HOME/claude-os/setup/autostart.sh`
- `setup/install-node.sh`: installs Node.js LTS into `~/.local/node` without sudo, checksum-verified.
- `tools/status.sh`: the status board.
- `notion-watch/PROMPT.md`: instructions the manager follows 3 times a day (chained one-shot cron jobs). It checks six Notion databases for new rows with one SQL query each (Notion allows about 10 SQL queries an hour), plus an inbox callout, and sends one short Telegram summary only when something is new. Includes a retry after hitting the rate limit.
- `notion-watch/state.example.json`: copy to `state.json`.
- `.claude/agents/haiku-grunt.md`: a cheap read-only subagent for bulk mechanical work.

## Setup

1. Install Claude Code and the Telegram channel plugin, and pair your Telegram account.
2. Clone into `~/claude-os` and copy `notion-watch/state.example.json` to `notion-watch/state.json`.
3. Replace the placeholders: `<TELEGRAM_CHAT_ID>`, the `<..._DATA_SOURCE_ID>` and `<HUB_PAGE_ID>` values in `PROMPT.md`, and the `<YOUR_BOT>` / `<YOUR_TEST_PAGE>` URLs in `tools/status.sh`.
4. Start everything:

```bash
bash ~/claude-os/setup/autostart.sh &
tmux attach -t manager
```

5. Ask the manager to start the Notion watch: "read notion-watch/PROMPT.md and follow it".

## Notes

- Cron jobs made with Claude Code's CronCreate live only in the session, so the manager reschedules the next run itself and the autostart prompt asks it to restore them after a reboot.
- Never commit `state.json`, `.env` files or tokens; see `.gitignore`.
