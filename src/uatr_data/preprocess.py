import argparse
import json
import os
from pathlib import Path

import numpy as np
import soundfile as sf
from scipy.signal import resample

from .config import TARGET_SR, WINDOW_SEC, RAW_DIR, PROCESSED_DIR


def resample_audio(audio, orig_sr, target_sr):
    if orig_sr == target_sr:
        return audio
    n_samples = int(len(audio) * target_sr / orig_sr)
    return resample(audio, n_samples).astype(np.float32)


def window_audio(audio, sr, window_sec):
    window_samples = int(sr * window_sec)
    n_windows = len(audio) // window_samples
    for i in range(n_windows):
        start = i * window_samples
        yield audio[start : start + window_samples]


def process_file(src, dst_dir, sr_target, window_sec):
    try:
        audio, sr = sf.read(src, dtype="float32")
    except Exception:
        return []

    if audio.ndim > 1:
        audio = audio.mean(axis=1)

    audio = resample_audio(audio, sr, sr_target)

    stem = Path(src).stem
    written = []
    for idx, chunk in enumerate(window_audio(audio, sr_target, window_sec)):
        dst = dst_dir / f"{stem}_{idx:04d}.wav"
        sf.write(str(dst), chunk, sr_target)
        written.append(dst)
    return written


def find_audio_files(directory):
    exts = {".wav", ".flac", ".aif", ".aiff"}
    for root, _, files in os.walk(directory):
        for f in sorted(files):
            if Path(f).suffix.lower() in exts:
                yield Path(root) / f


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--raw-dir", type=Path, default=RAW_DIR)
    parser.add_argument("--out-dir", type=Path, default=PROCESSED_DIR)
    parser.add_argument(
        "--max-mb",
        type=float,
        default=0,
        help="stop after writing ~N MB (0 = unlimited)",
    )
    args = parser.parse_args()

    max_bytes = int(args.max_mb * 1024 * 1024) if args.max_mb > 0 else 0
    total_bytes = 0
    manifest = []

    for dataset_dir in sorted(args.raw_dir.iterdir()):
        if not dataset_dir.is_dir():
            continue

        dataset_name = dataset_dir.name
        dst_dir = args.out_dir / dataset_name
        dst_dir.mkdir(parents=True, exist_ok=True)

        for src in find_audio_files(dataset_dir):
            written = process_file(src, dst_dir, TARGET_SR, WINDOW_SEC)
            for w in written:
                total_bytes += w.stat().st_size
                manifest.append(
                    {
                        "path": str(w.relative_to(args.out_dir)),
                        "dataset": dataset_name,
                        "source": str(src.relative_to(args.raw_dir)),
                    }
                )

                if max_bytes > 0 and total_bytes >= max_bytes:
                    break
            if max_bytes > 0 and total_bytes >= max_bytes:
                break

        if max_bytes > 0 and total_bytes >= max_bytes:
            break

    manifest_path = args.out_dir / "manifest.json"
    with open(manifest_path, "w") as f:
        json.dump(manifest, f, indent=2)

    print(
        f"{len(manifest)} windows, {total_bytes / 1024 / 1024:.1f} MB → {manifest_path}"
    )


if __name__ == "__main__":
    main()
