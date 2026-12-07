#!/usr/bin/env bash
set -euo pipefail

config="${XDG_CONFIG_HOME:-$HOME/.config}/illogical-impulse/config.json"
source_dir="$HOME/Pictures/walls-random"
pictures_dir="$(xdg-user-dir PICTURES)"
selector_dir="$pictures_dir/Wallpapers"
link="$selector_dir/walls-random"

if [[ ! -f "$config" || ! -d "$source_dir" ]]; then
    printf 'La configuration Quickshell et le dossier source doivent exister :\n  %s\n  %s\n' "$config" "$source_dir" >&2
    exit 1
fi

if [[ -e "$link" || -L "$link" ]]; then
    if [[ ! -L "$link" || ! "$link" -ef "$source_dir" ]]; then
        printf 'Chemin déjà utilisé : %s\n' "$link" >&2
        exit 1
    fi
fi

# Preserve symlinked configurations and the original file permissions.
config="$(realpath -- "$config")"
temp_config="$(mktemp -- "${config}.XXXXXX")"
trap 'rm -f -- "$temp_config"' EXIT
jq '.wallpaperSelector.useSystemFileDialog = false' "$config" > "$temp_config"

mkdir -p -- "$selector_dir"
if [[ ! -L "$link" ]]; then
    ln -sT -- "$source_dir" "$link"
fi

if ! cmp -s -- "$config" "$temp_config"; then
    chmod --reference="$config" -- "$temp_config"
    mv -T -- "$temp_config" "$config"
fi
