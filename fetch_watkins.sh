#!/usr/bin/env bash
set -euo pipefail

RAW_DIR="${1:-data/raw/watkins}"
ZIP_FILE="/tmp/watkins_full_cuts.zip"
ITEM_ID="watkins-marine-mammal-sound-database-full-cuts"
LEGACY_ARCHIVE_URL="https://archive.org/download/${ITEM_ID}/${ITEM_ID}.zip"
ARCHIVE_URL="${WATKINS_ARCHIVE_URL:-}"
METADATA_URL="https://archive.org/metadata/${ITEM_ID}"

mkdir -p "$RAW_DIR"

download_archive() {
    local url="$1"
    local tmp_zip="${ZIP_FILE}.tmp"
    rm -f "$tmp_zip"
    curl -fL --retry 4 --retry-delay 2 --connect-timeout 30 -# -o "$tmp_zip" "$url"
    mv "$tmp_zip" "$ZIP_FILE"
}

valid_zip() {
    unzip -tq "$1" >/dev/null 2>&1
}

if [ -z "$ARCHIVE_URL" ]; then
    if command -v jq >/dev/null 2>&1; then
        ZIP_NAME="$(
            curl -fsSL "$METADATA_URL" 2>/dev/null | \
                jq -r '[.files[]?.name | select(test("\\.zip$"; "i"))][0] // empty' 2>/dev/null || true
        )"
    else
        ZIP_NAME=""
    fi

    if [ -n "${ZIP_NAME:-}" ]; then
        ARCHIVE_URL="https://archive.org/download/${ITEM_ID}/${ZIP_NAME}"
    else
        ARCHIVE_URL="$LEGACY_ARCHIVE_URL"
    fi
fi

if [ ! -f "$ZIP_FILE" ] || ! valid_zip "$ZIP_FILE"; then
    rm -f "$ZIP_FILE"
    download_archive "$ARCHIVE_URL"
fi

if ! valid_zip "$ZIP_FILE"; then
    echo "Downloaded file is not a valid zip: $ZIP_FILE" >&2
    echo "Tried URL: $ARCHIVE_URL" >&2
    echo "Tip: set WATKINS_ARCHIVE_URL to a known-good direct .zip URL and rerun." >&2
    exit 1
fi

unzip -o -q "$ZIP_FILE" -d "$RAW_DIR"
N_AUDIO=$(find "$RAW_DIR" -type f \( -iname '*.wav' -o -iname '*.flac' -o -iname '*.aif' -o -iname '*.aiff' \) | wc -l | tr -d ' ')
[ "${N_AUDIO:-0}" -gt 0 ] || { echo "No audio extracted from Watkins archive into $RAW_DIR" >&2; exit 1; }
