#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$SCRIPT_DIR"
DATA_DIR="${ROOT_DIR}/data"
MODE="full"
MAX_MB=0
QUICK_SHIPSEAR_ITEMS=1

for arg in "$@"; do
    case $arg in
        --quick) MODE="quick"; MAX_MB=250 ;;
        --full)  MODE="full" ;;
        *) echo "usage: $0 [--quick|--full]" >&2; exit 1 ;;
    esac
done

echo "Data directory: $DATA_DIR"
mkdir -p "$DATA_DIR/raw" "$DATA_DIR/processed"

if [ "$MODE" = "quick" ]; then
    bash "$SCRIPT_DIR/fetch_shipsear.sh" "$DATA_DIR/raw/shipsear" "$QUICK_SHIPSEAR_ITEMS"
else
    bash "$SCRIPT_DIR/fetch_shipsear.sh" "$DATA_DIR/raw/shipsear"
    bash "$SCRIPT_DIR/fetch_watkins.sh" "$DATA_DIR/raw/watkins"
fi

if [ "$MODE" = "full" ]; then
    bash "$SCRIPT_DIR/fetch_onc.sh" "$DATA_DIR/raw/onc_unlabeled"
    bash "$SCRIPT_DIR/fetch_onc_ais.sh" "$DATA_DIR/raw/deepship"
fi

N_AUDIO=$(find "$DATA_DIR/raw" -type f \( -iname '*.wav' -o -iname '*.flac' -o -iname '*.aif' -o -iname '*.aiff' \) | wc -l | tr -d ' ')
if [ "${N_AUDIO:-0}" -eq 0 ]; then
    echo "No audio files downloaded into $DATA_DIR/raw. Aborting preprocessing." >&2
    exit 1
fi

PREPROCESS_ARGS=(--raw-dir "$DATA_DIR/raw" --out-dir "$DATA_DIR/processed")
[ "$MAX_MB" -gt 0 ] && PREPROCESS_ARGS+=(--max-mb "$MAX_MB")
PYTHONPATH="${SCRIPT_DIR}/src${PYTHONPATH:+:$PYTHONPATH}" \
    python -m uatr_data.preprocess "${PREPROCESS_ARGS[@]}"
