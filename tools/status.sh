#!/usr/bin/env bash
# Claude OS status board. Read-only, low priority, no AI calls.
# Fast checks every 5 min; `claude mcp list` (connection check) every 30 min.
trap "" INT   # ignore Ctrl-C so the board cannot be closed by accident
export PATH="$HOME/.local/node/bin:$HOME/.local/bin:$PATH"
FAST=300
SLOW=1800
cache="$HOME/claude-os/tools/.mcp-cache"
last_slow=0

g=$'\e[32m'; r=$'\e[31m'; y=$'\e[33m'; d=$'\e[2m'; b=$'\e[1m'; n=$'\e[0m'
ok()   { printf "  ${g}●${n} %-22s %s\n" "$1" "$2"; }
bad()  { printf "  ${r}●${n} %-22s %s\n" "$1" "$2"; }
warn() { printf "  ${y}●${n} %-22s %s\n" "$1" "$2"; }

worker_state() {
  local pane; pane=$(tmux capture-pane -p -t "$1" 2>/dev/null | tail -6) || { echo missing; return; }
  if grep -q "esc to interrupt" <<<"$pane"; then echo busy; else echo idle; fi
}

mcp_line() { # $1 = name pattern in `claude mcp list`, $2 = label
  local l; l=$(grep -m1 -E "^$1:" "$cache" 2>/dev/null)
  if [[ -z "$l" ]]; then warn "$2" "not checked yet"
  elif grep -q "Connected" <<<"$l"; then ok "$2" "connected"
  elif grep -q "Needs authentication" <<<"$l"; then warn "$2" "needs login (/mcp)"
  else bad "$2" "problem: ${l##*- }"; fi
}

while true; do
  now=$(date +%s)
  if (( now - last_slow >= SLOW )); then
    # Background, no stdin, hard kill: the board never waits on it.
    # Run from $HOME, NOT ~/claude-os: there the Telegram plugin is enabled and a
    # second copy would steal the manager's Telegram connection (one poller per bot).
    ( cd "$HOME" && timeout -k 5 90 nice -n 19 claude mcp list </dev/null >"$cache.tmp" 2>/dev/null \
        && mv "$cache.tmp" "$cache" ) &
    last_slow=$now
  fi

  out=$(
    printf "${b}Claude OS status${n}   ${d}%s · fast checks every 5 min, connections every 30 min${n}\n\n" "$(date '+%a %d %b %H:%M')"

    printf "${b}Sessions${n}\n"
    for s in manager sonnetworker1 opusworker1 haikuworker1 fableworker1; do
      if tmux has-session -t "$s" 2>/dev/null; then
        [[ $s == manager ]] && ok "$s" "running" || { st=$(worker_state "$s"); [[ $st == busy ]] && warn "$s" "working on a task" || ok "$s" "idle, ready"; }
      else bad "$s" "not running"; fi
    done

    printf "\n${b}Connections${n}\n"
    mcp_line "plugin:cloudflare:cloudflare" "Cloudflare (MCP)"
    mcp_line "supabase" "Supabase (read-only)"
    mcp_line "playwright" "Playwright browser"
    mcp_line "plugin:design:figma" "Figma"
    mcp_line "plugin:design:notion" "Notion"

    printf "\n${b}Command-line tools${n}\n"
    command -v codex >/dev/null && { codex login status >/dev/null 2>&1 && ok "Codex" "logged in" || warn "Codex" "not logged in"; } || bad "Codex" "missing"
    [[ -s $HOME/.config/ask-gemini/key ]] && ok "Gemini worker" "key saved (not called, saves quota)" || bad "Gemini worker" "no key"
    [[ -s $HOME/.wrangler/config/default.toml || -s $HOME/.config/.wrangler/config/default.toml ]] && ok "Wrangler" "logged in" || warn "Wrangler" "login not found"
    [[ -s $HOME/.supabase/access-token ]] && ok "Supabase CLI" "logged in" || warn "Supabase CLI" "not logged in (optional)"

    printf "\n${b}Live services${n}\n"
    code=$(curl -4 -s -o /dev/null -m 10 -w '%{http_code}' https://<YOUR_BOT>.workers.dev/)
    [[ $code == 200 ]] && ok "Helper bot" "online" || bad "Helper bot" "HTTP $code"
    code=$(curl -4 -s -o /dev/null -m 10 -w '%{http_code}' https://<YOUR_TEST_PAGE>.workers.dev/)
    [[ $code == 200 ]] && ok "Test page" "online" || bad "Test page" "HTTP $code"

    printf "\n${b}Notion watch${n}\n"
    st=$HOME/claude-os/notion-watch/state.json
    if [[ -s $st ]]; then
      lc=$(jq -r '[.last_check[]] | max' "$st"); f=$(jq -r '.failures' "$st")
      age=$(( (now - $(date -d "$lc" +%s)) / 3600 ))
      (( age <= 8 )) && ok "Last check" "$(date -d "$lc" '+%a %H:%M') (${age}h ago), failures $f" \
                     || warn "Last check" "$(date -d "$lc" '+%a %H:%M') (${age}h ago) - runs 08:20/14:20/18:20"
    else bad "Notion watch" "state.json missing"; fi

    printf "\n${d}Read-only board. Leave: Ctrl-b then d. Ctrl-C is ignored. Restart: tmux new -d -s tools ~/claude-os/tools/status.sh${n}\n"
  )
  clear; printf "%s\n" "$out"
  sleep "$FAST"
done
