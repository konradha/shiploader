from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
DATA_DIR = ROOT / "data"
RAW_DIR = DATA_DIR / "raw"
PROCESSED_DIR = DATA_DIR / "processed"

TARGET_SR = 16000
WINDOW_SEC = 2.0

ONC_HYDROPHONE = {
    "location_code": "SCVIP",
    "lat": 49.04,
    "lon": -123.43,
    "depth_m": 298,
    "date_from": "2019-09-01T00:00:00.000Z",
    "date_to": "2020-12-31T23:59:59.999Z",
}

DEEPSHIP_AIS = {
    "lat": 49.04,
    "lon": -123.43,
    "match_radius_km": 2,
    "date_from": "2016-05-01T00:00:00.000Z",
    "date_to": "2018-10-31T23:59:59.999Z",
    "classes": {
        0: "cargo",
        1: "tanker",
        2: "passenger",
        3: "tug",
    },
    "train_cutoff": "2017-11-30",
}

SHIPSEAR_CLASSES = {
    "A": "dredger",
    "B": "fish_boat",
    "C": "motorboat",
    "D": "passenger",
    "E": "background",
}

WATKINS_SPECIES_COUNT = 32
