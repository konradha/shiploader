#!/usr/bin/env bash
set -euo pipefail

RAW_DIR="${1:-data/raw/shipsear}"
SAMPLE="${2:-0}"
REPO="${SHIPSEAR_REPO:-peng7554/DS3500}"
API_BASE="${SHIPSEAR_API_BASE:-https://huggingface.co/api/datasets/${REPO}/tree/main}"
RESOLVE_BASE="${SHIPSEAR_RESOLVE_BASE:-https://huggingface.co/datasets/${REPO}/resolve/main}"

mkdir -p "$RAW_DIR"

case "$SAMPLE" in
    ''|*[!0-9]*)
        echo "SAMPLE must be a non-negative integer" >&2
        exit 1
        ;;
esac

if ! command -v jq >/dev/null 2>&1; then
    echo "jq is required for fetch_shipsear.sh" >&2
    exit 1
fi

LISTING=$(
    curl -fsSL --retry 4 --retry-delay 2 --connect-timeout 30 "${API_BASE}?recursive=true"
)

ZIP_PATHS=$(printf '%s\n' "$LISTING" | jq -r '.[]? | .path? // empty | select(test("\\.zip$"; "i"))' || true)
WAV_PATHS=$(printf '%s\n' "$LISTING" | jq -r '.[]? | .path? // empty | select(test("\\.(wav|flac|aif|aiff)$"; "i"))' || true)

download_and_extract_zip() {
    local rel_path="$1"
    local name base out_zip extract_dir
    name="$(basename "$rel_path")"
    base="${name%.zip}"
    out_zip="${RAW_DIR}/${name}"
    extract_dir="${RAW_DIR}/${base}"

    if [ ! -f "$out_zip" ] || ! unzip -tq "$out_zip" >/dev/null 2>&1; then
        rm -f "$out_zip"
        curl -fL --retry 4 --retry-delay 2 --connect-timeout 30 -s -o "$out_zip" "${RESOLVE_BASE}/${rel_path}"
    fi

    if ! unzip -tq "$out_zip" >/dev/null 2>&1; then
        echo "Invalid zip downloaded: $out_zip" >&2
        return 1
    fi

    mkdir -p "$extract_dir"
    unzip -o -q "$out_zip" -d "$extract_dir"
}

if [ -n "$ZIP_PATHS" ]; then
    TOTAL=$(printf '%s\n' "$ZIP_PATHS" | awk 'NF { c++ } END { print c + 0 }')
    [ "$SAMPLE" -gt 0 ] && [ "$SAMPLE" -lt "$TOTAL" ] && TOTAL="$SAMPLE"

    I=0
    while IFS= read -r zpath; do
        [ -z "$zpath" ] && continue
        I=$((I + 1))
        printf "\r[%d/%d] %s" "$I" "$TOTAL" "$(basename "$zpath")"
        download_and_extract_zip "$zpath"
        [ "$SAMPLE" -gt 0 ] && [ "$I" -ge "$SAMPLE" ] && break
    done <<< "$ZIP_PATHS"
    echo ""
    N_AUDIO=$(find "$RAW_DIR" -type f \( -iname '*.wav' -o -iname '*.flac' -o -iname '*.aif' -o -iname '*.aiff' \) | wc -l | tr -d ' ')
    [ "${N_AUDIO:-0}" -gt 0 ] || { echo "No audio extracted/downloaded in $RAW_DIR" >&2; exit 1; }
    exit 0
fi

TOTAL=$(printf '%s\n' "$WAV_PATHS" | awk 'NF { c++ } END { print c + 0 }')
if [ "$TOTAL" -eq 0 ]; then
    echo "No audio files (.zip or .wav family) discovered for dataset ${REPO}" >&2
    exit 1
fi

[ "$SAMPLE" -gt 0 ] && [ "$SAMPLE" -lt "$TOTAL" ] && TOTAL="$SAMPLE"

I=0
while IFS= read -r fpath; do
    [ -z "$fpath" ] && continue
    I=$((I + 1))
    OUTFILE="${RAW_DIR}/${fpath}"
    mkdir -p "$(dirname "$OUTFILE")"
    if [ ! -f "$OUTFILE" ]; then
        printf "\r[%d/%d] %s" "$I" "$TOTAL" "$(basename "$fpath")"
        curl -fL --retry 4 --retry-delay 2 --connect-timeout 30 -s -o "$OUTFILE" "${RESOLVE_BASE}/${fpath}"
    fi
    [ "$SAMPLE" -gt 0 ] && [ "$I" -ge "$SAMPLE" ] && break
done <<< "$WAV_PATHS"
echo ""

N_AUDIO=$(find "$RAW_DIR" -type f \( -iname '*.wav' -o -iname '*.flac' -o -iname '*.aif' -o -iname '*.aiff' \) | wc -l | tr -d ' ')
[ "${N_AUDIO:-0}" -gt 0 ] || { echo "No audio extracted/downloaded in $RAW_DIR" >&2; exit 1; }
