"""Tests for the sperm concentration formula.

Importable without TensorFlow: `estimate_concentration` is plain arithmetic,
and the detector that needs TF imports it lazily.
"""

import pytest

from app.services.sperm_service import estimate_concentration


def test_no_detections_is_zero():
    assert estimate_concentration(0) == 0


@pytest.mark.parametrize(
    ("count", "expected"),
    [
        # count * 20 / 0.02 * 1000 / 1_000_000  ==  count
        (1, 1),
        (16, 16),
        (61, 61),
        (89, 89),
    ],
)
def test_matches_the_original_formula(count, expected):
    # The constants cancel exactly: 20 / 0.02 * 1000 / 1_000_000 == 1. Worth
    # pinning, because it means a change to any single constant silently
    # rescales every result the app has ever shown.
    assert estimate_concentration(count) == expected


def test_is_monotonic_in_the_detection_count():
    values = [estimate_concentration(n) for n in range(0, 50)]
    assert values == sorted(values)


def test_crosses_the_who_threshold_where_expected():
    # WHO 2021 calls >= 16 Million/mL normal (docs/SCORING.md §4), so with
    # this formula the verdict flips between 15 and 16 detections.
    assert estimate_concentration(15) < 16
    assert estimate_concentration(16) >= 16
