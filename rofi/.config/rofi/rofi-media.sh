#!/usr/bin/env bash

# Media Control Script using playerctl and rofi

MEDIA_THEME="$HOME/.config/rofi/themes/media-control.rasi"
NOTIFY_ICON="media-playback-start"

# Get current player status
get_status() {
    playerctl status 2>/dev/null || echo "No player"
}

# Get metadata
get_metadata() {
    local artist=$(playerctl metadata artist 2>/dev/null)
    local title=$(playerctl metadata title 2>/dev/null)
    
    if [ -z "$artist" ] || [ -z "$title" ]; then
        echo "No media playing"
    else
        echo "$artist - $title"
    fi
}

# Get album art URL
get_album_art() {
    playerctl metadata --format "{{ mpris:artUrl }}" 2>/dev/null
}

# Resolve artwork to a local image path for Rofi's dmenu icon protocol.
get_album_art_path() {
    local art_url local_path cache_dir key marker cached tmp mime ext target
    art_url=$(get_album_art)

    case "$art_url" in
        file://*)
            if command -v python3 >/dev/null 2>&1; then
                local_path=$(python3 -c 'from urllib.parse import unquote, urlparse; import sys; u = urlparse(sys.argv[1]); sys.exit(1) if u.scheme != "file" or u.netloc not in ("", "localhost") else print(unquote(u.path))' "$art_url" 2>/dev/null) || return 1
            else
                local_path=${art_url#file://}
            fi
            [[ -r "$local_path" ]] || return 1
            printf '%s\n' "$local_path"
            ;;
        https://*|http://*)
            command -v curl >/dev/null 2>&1 || return 1
            command -v file >/dev/null 2>&1 || return 1
            command -v sha256sum >/dev/null 2>&1 || return 1

            cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}/rofi-media"
            mkdir -p "$cache_dir" || return 1
            key=$(printf '%s' "$art_url" | sha256sum)
            key=${key%% *}
            marker="$cache_dir/current.key"

            if [[ -r "$marker" ]] && IFS= read -r cached < "$marker" && [[ "$cached" == "$key" ]]; then
                for target in "$cache_dir"/current.*; do
                    [[ -s "$target" && "$target" != "$marker" ]] || continue
                    printf '%s\n' "$target"
                    return 0
                done
            fi

            tmp=$(mktemp "$cache_dir/.cover.XXXXXX") || return 1
            if ! curl --fail --location --silent --show-error --max-time 8 --max-filesize 15M \
                --proto '=http,https' --proto-redir '=http,https' --output "$tmp" "$art_url"; then
                rm -f "$tmp"
                return 1
            fi

            mime=$(file --brief --mime-type "$tmp" 2>/dev/null)
            case "$mime" in
                image/jpeg) ext=jpg ;;
                image/png) ext=png ;;
                image/webp) ext=webp ;;
                image/gif) ext=gif ;;
                image/avif) ext=avif ;;
                *) rm -f "$tmp"; return 1 ;;
            esac

            rm -f "$cache_dir"/current.*
            target="$cache_dir/current.$ext"
            mv "$tmp" "$target" || { rm -f "$tmp"; return 1; }
            printf '%s\n' "$key" > "$marker"
            printf '%s\n' "$target"
            ;;
        *)
            return 1
            ;;
    esac
}

# Create a one-run theme with the active cover image at its original dimensions.
create_media_theme() {
    local cover_path=$1 runtime_dir theme_file escaped_path cover_width cover_height cover_frame_height cover_padding squareish_height window_width
    [[ -r "$cover_path" ]] || { printf '%s\n' "$MEDIA_THEME"; return 0; }

    cover_width=250
    cover_height=250
    if command -v identify >/dev/null 2>&1; then
        read -r cover_width cover_height < <(identify -format '%w %h\n' "${cover_path}[0]" 2>/dev/null) || {
            cover_width=250
            cover_height=250
        }
    fi
    [[ "$cover_width" =~ ^[0-9]+$ ]] || cover_width=250
    [[ "$cover_height" =~ ^[0-9]+$ ]] || cover_height=250
    cover_frame_height=$((cover_height + 48))
    squareish_height=$(((cover_width * 10 + 8) / 9))
    (( squareish_height > cover_frame_height )) && cover_frame_height=$squareish_height
    cover_padding=$(((cover_frame_height - cover_height) / 2))
    window_width=$((cover_width + 478))
    (( window_width < 760 )) && window_width=760

    runtime_dir="${XDG_RUNTIME_DIR:-${XDG_CACHE_HOME:-$HOME/.cache}/rofi-media}"
    mkdir -p "$runtime_dir" || { printf '%s\n' "$MEDIA_THEME"; return 0; }
    theme_file=$(mktemp "$runtime_dir/rofi-media-theme.XXXXXX.rasi") || {
        printf '%s\n' "$MEDIA_THEME"
        return 0
    }

    if ! cat "$MEDIA_THEME" > "$theme_file"; then
        rm -f "$theme_file"
        printf '%s\n' "$MEDIA_THEME"
        return 0
    fi

    escaped_path=${cover_path//\\/\\\\}
    escaped_path=${escaped_path//\"/\\\"}
    if ! printf '\nwindow { width: %spx; } coverbox { width: %spx; height: %spx; padding: %spx 0px; } coverimage { width: %spx; height: %spx; background-image: url("%s", none); }\n' "$window_width" "$cover_width" "$cover_height" "$cover_padding" "$cover_width" "$cover_height" "$escaped_path" >> "$theme_file"; then
        rm -f "$theme_file"
        printf '%s\n' "$MEDIA_THEME"
        return 0
    fi

    printf '%s\n' "$theme_file"
}

# Get status icon
get_status_icon() {
    local status=$(get_status)
    case "$status" in
        "Playing") echo "󰐊" ;;
        "Paused") echo "󰏤" ;;
        *) echo "󰎆" ;;
    esac
}

# Get notification icon (prefer album art, fallback to icon)
get_notify_icon() {
    local art_url=$(get_album_art)
    
    if [ -n "$art_url" ]; then
        # Handle file:// URLs
        if [[ "$art_url" =~ ^file:// ]]; then
            echo "${art_url#file://}"
        else
            echo "$art_url"
        fi
    else
        echo "$NOTIFY_ICON"
    fi
}

# Escape player metadata before passing it to Rofi's Pango textbox.
escape_pango() {
    local text=$1
    text=${text//&/\&amp;}
    text=${text//</\&lt;}
    text=${text//>/\&gt;}
    printf '%s' "$text"
}

# Main menu
show_menu() {
    local status status_label title artist album byline status_icon
    local title_markup artist_markup album_markup source_art cover_art theme_file play_icon rofi_status
    status=$(get_status)
    status_label="$status"
    [[ "$status" == "No player" ]] && status_label="Stopped"
    title=$(playerctl metadata title 2>/dev/null)
    artist=$(playerctl metadata artist 2>/dev/null)
    album=$(playerctl metadata album 2>/dev/null)
    status_icon=$(get_status_icon)

    [[ -n "$title" ]] || title="No media playing"
    title_markup=$(escape_pango "$title")
    artist_markup=$(escape_pango "$artist")
    album_markup=$(escape_pango "$album")
    byline=""
    [[ -n "$artist_markup" ]] && byline="$artist_markup"
    if [[ -n "$album_markup" ]]; then
        [[ -n "$byline" ]] && byline+="  ·  "
        byline+="$album_markup"
    fi
    message=$(printf '<span foreground="#82aaff" size="small">%s %s</span>\n<span size="xx-large" weight="bold">%s</span>\n<span foreground="#828bb8" size="medium">%s</span>' \
        "$status_icon" "${status_label^^}" "$title_markup" "$byline")

    cover_art=""
    if source_art=$(get_album_art_path); then
        cover_art=$source_art
    fi
    theme_file=$(create_media_theme "$cover_art")

    play_icon="media-playback-start"
    [[ "$status" == "Playing" ]] && play_icon="media-playback-pause"

    {
        printf '%s\0icon\x1f%s\n' "Play/Pause" "$play_icon"
        printf '%s\0icon\x1f%s\n' "Previous Track" "media-skip-backward"
        printf '%s\0icon\x1f%s\n' "Next Track" "media-skip-forward"
        printf '%s\0icon\x1f%s\n' "Show Metadata" "dialog-information"
        printf '%s\0icon\x1f%s\n' "Show Status" "audio-volume-high"
    } | rofi -dmenu -i -no-custom -show-icons \
        -theme "$theme_file" -mesg "$message"
    rofi_status=$?

    [[ "$theme_file" == "$MEDIA_THEME" ]] || rm -f "$theme_file"
    return "$rofi_status"
}


# Wait for player state to change, with timeout fallback
wait_for_change() {
    local before=$(get_status)
    local attempts=0
    while [ $attempts -lt 10 ]; do
        local current=$(get_status)
        [ "$current" != "$before" ] && return 0
        sleep 0.05
        ((attempts++))
    done
}


# Wait for metadata to change, with timeout fallback
wait_for_metadata() {
    local before=$(get_metadata)
    local attempts=0
    while [ $attempts -lt 40 ]; do
        local artist=$(playerctl metadata artist 2>/dev/null)
        local title=$(playerctl metadata title 2>/dev/null)

        # Only return when we have valid, different metadata
        if [ -n "$artist" ] && [ -n "$title" ]; then
            local current="$artist - $title"
            if [ "$current" != "$before" ]; then
                return 0
            fi
        fi

        sleep 0.05
        ((attempts++))
    done
}

# Execute action
execute_action() {
    local choice="$1"
    
    case "$choice" in
        *"Play/Pause"*)
            playerctl play-pause
            wait_for_change
            notify-send -i "$(get_notify_icon)" "$(get_metadata)" "$(get_status)"
            ;;
        *"Next Track"*)
            playerctl next
            wait_for_metadata
            sleep 1  # Small delay to ensure metadata is updated
            notify-send -i "$(get_notify_icon)" "$(get_metadata)" "Next Track"
            ;;
        *"Previous Track"*)
            local was_playing=$(get_status)
            playerctl pause
            playerctl position 0
            playerctl previous
            [ "$was_playing" = "Playing" ] && playerctl play
            wait_for_metadata
            sleep 1  # Small delay to ensure metadata is updated
            notify-send -i "$(get_notify_icon)" "$(get_metadata)" "Previous Track"
            ;;
        *"Show Status"*)
            notify-send -i "$(get_notify_icon)" "$(get_metadata)" "$(get_status)"
            ;;
        *"Show Metadata"*)
            notify-send -i "$(get_notify_icon)" "$(get_metadata)" "Now Playing"
            ;;
    esac
}

# Run
choice=$(show_menu)
if [[ -n "$choice" ]]; then
    execute_action "$choice"
fi