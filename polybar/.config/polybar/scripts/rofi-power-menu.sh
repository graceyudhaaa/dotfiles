#!/usr/bin/env bash

ROFI_THEME="$HOME/.config/rofi/themes/tokyonight.rasi"

# Match the Quickshell power dialog's compact, centered four-action layout.
DIALOG_THEME='window { width: 620px; border: 1px; border-color: #444a73; border-radius: 16px; padding: 20px; } mainbox { children: [ inputbar, message, listview ]; spacing: 12px; } inputbar { padding: 0px 4px; } prompt { text-color: #c8d3f5; font: "JetBrainsMono Nerd Font 22"; } entry { enabled: false; } message { padding: 0px 4px; text-color: #828bb8; } message-text { horizontal-align: 0.5; } listview { columns: 4; lines: 1; spacing: 12px; padding: 4px; fixed-height: true; } element { padding: 18px 10px; border-radius: 10px; } element-text { horizontal-align: 0.5; vertical-align: 0.5; } element selected.normal { background-color: #343b58; text-color: #c8d3f5; }'
CONFIRM_THEME='window { width: 460px; border: 1px; border-color: #444a73; border-radius: 16px; padding: 20px; } mainbox { children: [ inputbar, message, listview ]; spacing: 12px; } inputbar { padding: 0px 4px; } prompt { text-color: #c8d3f5; font: "JetBrainsMono Nerd Font 22"; } entry { enabled: false; } message { padding: 0px 4px; text-color: #828bb8; } message-text { horizontal-align: 0.5; } listview { columns: 2; lines: 1; spacing: 12px; padding: 4px; fixed-height: true; } element { padding: 12px 16px; border-radius: 10px; } element-text { horizontal-align: 0.5; vertical-align: 0.5; } element selected.normal { background-color: #343b58; text-color: #c8d3f5; }'

# Use the same colors and Nerd Font icons as the Quickshell dialog.
SHUTDOWN='<span foreground="#ff757f"></span>  Shutdown'
RESTART='<span foreground="#e0af68"></span>  Restart'
LOCK='<span foreground="#82aaff"></span>  Lock'
LOGOUT='<span foreground="#c099ff"></span>  Logout'

show_menu() {
    printf '%b\n' "$SHUTDOWN" "$RESTART" "$LOCK" "$LOGOUT" |
        rofi -dmenu -i -no-custom -markup-rows -p 'End session' \
            -mesg 'What would you like to do?' \
            -theme "$ROFI_THEME" -theme-str "$DIALOG_THEME"
}

confirm_action() {
    local action=$1
    local icon=$2
    local accent=$3

    printf '%s\n' '<span foreground="#828bb8">󰅖</span>  Cancel' \
        "<span foreground=\"$accent\">󰄬</span>  $action" |
        rofi -dmenu -i -no-custom -markup-rows -p "$action" \
            -mesg "$icon  Are you sure you want to continue?" \
            -theme "$ROFI_THEME" -theme-str "$CONFIRM_THEME"
}

while true; do
    chosen=$(show_menu) || exit 0

    case "$chosen" in
        *Shutdown*)
            if [[ $(confirm_action Shutdown '' '#ff757f') == *Shutdown* ]]; then
                systemctl poweroff
                exit $?
            fi
            ;;
        *Restart*)
            if [[ $(confirm_action Restart '' '#e0af68') == *Restart* ]]; then
                systemctl reboot
                exit $?
            fi
            ;;
        *Lock*)
            xflock4
            exit $?
            ;;
        *Logout*)
            if [[ $(confirm_action Logout '' '#c099ff') == *Logout* ]]; then
                xfce4-session-logout --logout
                exit $?
            fi
            ;;
        *)
            exit 0
            ;;
    esac

done
