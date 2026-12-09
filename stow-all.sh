#!/bin/bash
dirs=(
  autostart
  bash
  fish
  hermes
  kitty
  mpv
  picom
  polybar
  quickshell
  rofi
  starship
  sxhkd
  wallpaper
)
for dir in "${dirs[@]}"; do
  stow --target="$HOME" "$dir"
done