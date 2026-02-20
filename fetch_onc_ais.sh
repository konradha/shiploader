#!/usr/bin/env bash
set -euo pipefail

RAW_DIR="${1:-data/raw/deepship}"
AIS_DIR="${RAW_DIR}/ais"
SAMPLE="${2:-0}"
TOKEN="${ONC_KEY:?Set ONC_KEY env var (free signup at data.oceannetworks.ca)}"
MAX_POLLS="${ONC_MAX_POLLS:-720}"
POLL_SECS="${ONC_POLL_SECS:-10}"

API="https://data.oceannetworks.ca/api"
LOCATION="SCVIP"
DATE_FROM="2016-05-01T00:00:00.000Z"
DATE_TO="2018-10-31T23:59:59.999Z"

mkdir -p "$RAW_DIR" "$AIS_DIR"

case "$SAMPLE" in
    ''|*[!0-9]*)
        echo "SAMPLE must be a non-negative integer" >&2
        exit 1
        ;;
esac

if ! command -v jq >/dev/null 2>&1; then
    echo "jq is required for fetch_onc_ais.sh" >&2
    exit 1
fi

download_file() {
    local url="$1"
    local out="$2"
    local tmp="${out}.tmp"
    rm -f "$tmp"
    curl -fsSL --retry 4 --retry-delay 2 --connect-timeout 30 -o "$tmp" "$url"
    mv "$tmp" "$out"
}

extract_if_archive() {
    local path="$1"
    local lower
    lower="$(printf '%s' "$path" | tr '[:upper:]' '[:lower:]')"
    case "$lower" in
        *.zip)
            local dst="${path%.zip}"
            mkdir -p "$dst"
            unzip -o -q "$path" -d "$dst"
            ;;
    esac
}

REQUEST_JSON=$(
    curl -fsSL --retry 4 --retry-delay 2 --connect-timeout 30 "${API}/dataProductDelivery?method=request&token=${TOKEN}&\
locationCode=${LOCATION}&deviceCategoryCode=AIS&\
dataProductCode=TXTAIS&extension=txt&\
dateFrom=${DATE_FROM}&dateTo=${DATE_TO}"
)
REQUEST_ID=$(printf '%s\n' "$REQUEST_JSON" | jq -r '.dpRequestId // empty')
[ -n "$REQUEST_ID" ] || { echo "AIS request failed (no dpRequestId)." >&2; exit 1; }

DOWNLOADED=0
POLL=0
while true; do
    RESPONSE=$(curl -fsSL --retry 4 --retry-delay 2 --connect-timeout 30 "${API}/dataProductDelivery?method=run&token=${TOKEN}&dpRequestId=${REQUEST_ID}")
    STATUS=$(printf '%s\n' "$RESPONSE" | jq -r '[.[]?.status // empty][0] // empty' 2>/dev/null)

    case "$STATUS" in
        complete)
            ITEMS=$(printf '%s\n' "$RESPONSE" | jq -c '.[]? | select(.index != null and .dpRunId != null and .fileName != null)' 2>/dev/null || true)
            [ -n "$ITEMS" ] || { echo "AIS run completed but no downloadable files were listed." >&2; exit 1; }

            while IFS= read -r item; do
                [ -z "$item" ] && continue
                IDX=$(printf '%s\n' "$item" | jq -r '.index')
                DLURL=$(printf '%s\n' "$item" | jq -r '.dpRunId')
                FNAME=$(printf '%s\n' "$item" | jq -r '.fileName')
                [ -z "$FNAME" ] || [ "$FNAME" = "null" ] && continue

                OUT="${AIS_DIR}/${FNAME}"
                mkdir -p "$(dirname "$OUT")"
                printf "\r[%d] %s" "$((DOWNLOADED + 1))" "$FNAME"
                download_file "${API}/dataProductDelivery?method=download&token=${TOKEN}&dpRunId=${DLURL}&index=${IDX}" "$OUT"
                extract_if_archive "$OUT"
                DOWNLOADED=$((DOWNLOADED + 1))
                [ "$SAMPLE" -gt 0 ] && [ "$DOWNLOADED" -ge "$SAMPLE" ] && break
            done <<< "$ITEMS"
            echo ""
            break
            ;;
        error)
            echo "AIS run failed for request ${REQUEST_ID}" >&2
            exit 1
            ;;
        "")
            echo "Unexpected AIS run response for request ${REQUEST_ID}" >&2
            exit 1
            ;;
        *)
            POLL=$((POLL + 1))
            [ "$POLL" -lt "$MAX_POLLS" ] || {
                echo "AIS run timed out after $((MAX_POLLS * POLL_SECS)) seconds (request ${REQUEST_ID})" >&2
                exit 1
            }
            sleep "$POLL_SECS"
            ;;
    esac
done
[ "$DOWNLOADED" -gt 0 ] || { echo "No AIS files were downloaded." >&2; exit 1; }
