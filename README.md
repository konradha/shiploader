## Purpose
Download and preprocess underwater acoustic datasets for classification.

## Datasets

| Dataset | Source | Content |
|---------|--------|---------|
| **ShipSEAR** | Hugging Face | Ship underwater noise (dredger, fish boat, motorboat, passenger, background) |
| **Watkins** | Internet Archive | Marine mammal vocalizations (32 species) |
| **ONC Hydrophone** | Ocean Networks Canada | Unlabeled underwater audio from the Strait of Georgia |
| **DeepShip AIS** | Ocean Networks Canada | Ship noise labeled by AIS vessel type (cargo, tanker, passenger, tug) |

## Setup

```
pip install .
```

Requires `jq` and `curl`. ONC datasets require a free API key — sign up at [data.oceannetworks.ca](https://data.oceannetworks.ca) and export it:

```
export ONC_KEY=<your_token>
```

## Usage

**Fetch all datasets and preprocess:**

```
bash fetch_all.sh
```

**Quick mode** (ShipSEAR only, capped at ~250 MB):

```
bash fetch_all.sh --quick
```

Audio files are resampled to 16 kHz mono and split into 2-second windows. Output goes to `data/processed/` with a `manifest.json` index.
