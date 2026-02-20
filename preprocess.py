"""Compatibility wrapper for root-level imports."""

from uatr_data.preprocess import *  # noqa: F401,F403
from uatr_data.preprocess import main


if __name__ == "__main__":
    main()
