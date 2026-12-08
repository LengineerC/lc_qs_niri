#!/usr/bin/env bash
set -euo pipefail

preview_source="$(dirname -- "$0")/../native/dock-preview/capture.c"
preview_cache="${XDG_CACHE_HOME:-$HOME/.cache}/lc_qs_niri"
preview_binary="$preview_cache/dock-preview"

if [[ ! -x "$preview_binary" || "$preview_source" -nt "$preview_binary" || "$0" -nt "$preview_binary" ]]; then
    preview_protocols="$(pkg-config --variable=pkgdatadir wayland-protocols)/staging"
    mkdir -p -- "$preview_cache"
    preview_build="$(mktemp -d "$preview_cache/dock-preview.XXXXXX")"
    trap 'rm -rf -- "$preview_build"' EXIT

    for protocol in ext-foreign-toplevel-list ext-image-capture-source ext-image-copy-capture; do
        xml="$preview_protocols/$protocol/$protocol-v1.xml"
        wayland-scanner client-header "$xml" "$preview_build/$protocol-v1.h"
        wayland-scanner private-code "$xml" "$preview_build/$protocol-v1.c"
    done
    read -r -a preview_flags <<< "$(pkg-config --cflags --libs wayland-client libpng)"
    cc -O2 -Wall -Wextra -Wno-unused-parameter -I "$preview_build" \
        "$preview_source" "$preview_build"/*.c "${preview_flags[@]}" -o "$preview_build/capture"
    mv -f -- "$preview_build/capture" "$preview_binary"
fi

"$preview_binary" "$@" | base64 -w 0
