#!/usr/bin/env bash

export LC_ALL=C

state_watcher=""
previous_state=""

set_bar_state() {
    local state="$1"

    [[ "$state" == "$previous_state" ]] && return

    if polybar-msg cmd "$state" >/dev/null 2>&1; then
        previous_state="$state"
    fi
}

stop_watcher() {
    if [[ -n "$state_watcher" ]]; then
        kill "$state_watcher" 2>/dev/null
        wait "$state_watcher" 2>/dev/null
        state_watcher=""
    fi
}

cleanup() {
    stop_watcher
    polybar-msg cmd show >/dev/null 2>&1
}

trap cleanup EXIT
trap 'exit 0' INT TERM

watch_window() {
    local window="$1"

    # Watch changes to the window's fullscreen state.
    while IFS= read -r line; do
        if [[ "$line" == *"_NET_WM_STATE_FULLSCREEN"* ]]; then
            set_bar_state hide
        else
            set_bar_state show
        fi
    done < <(
        stdbuf -oL xprop -spy -id "$window" \
            _NET_WM_STATE 2>/dev/null
    )
}

# Watch for changes to the active window.
while IFS= read -r line; do
    stop_watcher

    if [[ "$line" =~ (0x[0-9a-fA-F]+) ]]; then
        window="${BASH_REMATCH[1]}"
    else
        window=""
    fi

    if [[ -z "$window" || "$window" == "0x0" ]]; then
        polybar-msg cmd show >/dev/null 2>&1
        continue
    fi

    watch_window "$window" &
    state_watcher=$!

done < <(
    stdbuf -oL xprop -root -spy _NET_ACTIVE_WINDOW
)
