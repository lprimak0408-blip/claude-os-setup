#!/bin/bash
# Claude OS autostart: brings back the manager, workers and tools board after a
# Windows restart (Windows Update reboots the laptop at night, around 03:30).
# Safe to run twice: each tmux session is only created if it is missing.
# Started by the Windows scheduled task "Claude OS autostart" (at log on).
export PATH="$HOME/.local/bin:$PATH"
log="$HOME/claude-os/setup/autostart.log"
echo "$(date '+%F %T') autostart run" >> "$log"

if ! tmux has-session -t manager 2>/dev/null; then
  tmux new -d -s manager -c "$HOME/claude-os" \
    "claude --continue --channels plugin:telegram@claude-plugins-official 'AUTOSTART: the laptop restarted and this session was brought back automatically. Follow the restart steps in memory manager-setup: check state.json and run a Notion watch catch-up if a run was missed, schedule the next run (CronList first), re-arm the outbox watcher, then tell the user on Telegram in one short message what was restored.'"
  echo "$(date '+%F %T') started manager" >> "$log"
fi
sleep 20
for m in sonnet opus haiku fable; do
  tmux has-session -t ${m}worker1 2>/dev/null || tmux new -d -s ${m}worker1 -c "$HOME/claude-os/worker1" "claude --model $m"
done
tmux has-session -t tools 2>/dev/null || tmux new -d -s tools -c "$HOME" "$HOME/claude-os/tools/status.sh"
echo "$(date '+%F %T') done: $(tmux ls 2>/dev/null | cut -d: -f1 | tr '\n' ' ')" >> "$log"
# keep WSL alive while the sessions run (WSL shuts down when no Windows process holds it)
exec sleep infinity
