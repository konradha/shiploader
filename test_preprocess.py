import json
import tempfile
from pathlib import Path

import numpy as np
import soundfile as sf

from preprocess import resample_audio, window_audio, process_file, main
from config import TARGET_SR, WINDOW_SEC


def _make_wav(path, sr=32000, duration_sec=5.0):
    n = int(sr * duration_sec)
    audio = np.random.randn(n).astype(np.float32) * 0.1
    sf.write(str(path), audio, sr)
    return path


def test_resample_noop():
    audio = np.random.randn(32000).astype(np.float32)
    out = resample_audio(audio, 16000, 16000)
    assert len(out) == len(audio)


def test_resample_downsample():
    audio = np.random.randn(32000).astype(np.float32)
    out = resample_audio(audio, 32000, 16000)
    assert len(out) == 16000


def test_window_audio():
    sr = 16000
    audio = np.random.randn(sr * 7).astype(np.float32)
    chunks = list(window_audio(audio, sr, 2.0))
    assert len(chunks) == 3
    for chunk in chunks:
        assert len(chunk) == sr * 2


def test_process_file():
    with tempfile.TemporaryDirectory() as tmpdir:
        src = Path(tmpdir) / "test.wav"
        dst_dir = Path(tmpdir) / "out"
        dst_dir.mkdir()

        _make_wav(src, sr=32000, duration_sec=6.0)
        written = process_file(src, dst_dir, TARGET_SR, WINDOW_SEC)

        assert len(written) == 3
        for w in written:
            audio, sr = sf.read(str(w))
            assert sr == TARGET_SR
            assert len(audio) == int(TARGET_SR * WINDOW_SEC)


def test_process_stereo():
    with tempfile.TemporaryDirectory() as tmpdir:
        src = Path(tmpdir) / "stereo.wav"
        dst_dir = Path(tmpdir) / "out"
        dst_dir.mkdir()

        n = int(32000 * 4.5)
        audio = np.random.randn(n, 2).astype(np.float32) * 0.1
        sf.write(str(src), audio, 32000)

        written = process_file(src, dst_dir, TARGET_SR, WINDOW_SEC)
        assert len(written) == 2


def test_max_mb_limit():
    with tempfile.TemporaryDirectory() as tmpdir:
        raw = Path(tmpdir) / "raw" / "testset"
        raw.mkdir(parents=True)
        out = Path(tmpdir) / "processed"

        for i in range(20):
            _make_wav(raw / f"clip_{i:03d}.wav", sr=32000, duration_sec=10.0)

        import sys

        sys.argv = [
            "preprocess",
            "--raw-dir",
            str(raw.parent),
            "--out-dir",
            str(out),
            "--max-mb",
            "0.5",
        ]
        main()

        manifest = json.loads((out / "manifest.json").read_text())
        total = sum((out / e["path"]).stat().st_size for e in manifest)
        assert total < 1.0 * 1024 * 1024
