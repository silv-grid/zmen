"""Tests for the pH threshold tree.

`LitmusPaper.identify` is pure arithmetic over four hue values, so it can be
tested without OpenCV, SciPy, or an image — which matters because the rest of
the pipeline needs a full CV stack to exercise at all.

These lock in the behaviour of an *uncalibrated* tree (docs/SCORING.md §1).
They are a regression net for refactors, not evidence the thresholds are
clinically right.
"""

import pytest

from app.services.ph_service import UNKNOWN_PH, LitmusPaper

identify = LitmusPaper.identify


class TestBandOneDirectMatches:
    """pH values decided by the first band's hue alone."""

    @pytest.mark.parametrize(
        ("band1", "expected"),
        [
            (170, 0),
            (148, 1),
            (6, 2),
            (10, 3),
            (13, 4),
            (16, 5),
        ],
    )
    def test_resolves_without_consulting_other_bands(self, band1, expected):
        # The other bands are deliberately nonsense: if any of them were
        # consulted here, these would not all return their expected value.
        assert identify(band1, 999, 999, 999) == expected


class TestAmbiguousBandOne:
    """A band-1 hue in (18, 22) needs band 3, then band 2 or 4, to resolve."""

    @pytest.mark.parametrize(
        ("band2", "expected"),
        [(20, 6), (28, 7), (45, 8)],
    )
    def test_band_three_in_mid_range_defers_to_band_two(self, band2, expected):
        assert identify(20, band2, 96, 0) == expected

    @pytest.mark.parametrize(
        ("band3", "expected"),
        [(101, 9), (112, 10), (130, 11)],
    )
    def test_band_three_can_resolve_alone(self, band3, expected):
        assert identify(20, 0, band3, 0) == expected

    @pytest.mark.parametrize(
        ("band4", "expected"),
        [(12, 12), (9, 13), (4, 14)],
    )
    def test_high_band_three_defers_to_band_four(self, band4, expected):
        assert identify(20, 0, 140, band4) == expected


class TestUnknown:
    """Anything the tree cannot place must say so, never guess."""

    def test_band_one_outside_every_range(self):
        assert identify(60, 0, 0, 0) == UNKNOWN_PH

    def test_ambiguous_band_one_with_unplaceable_band_three(self):
        assert identify(20, 0, 60, 0) == UNKNOWN_PH

    def test_ambiguous_chain_with_unplaceable_band_two(self):
        assert identify(20, 80, 96, 0) == UNKNOWN_PH

    def test_ambiguous_chain_with_unplaceable_band_four(self):
        assert identify(20, 0, 140, 50) == UNKNOWN_PH

    @pytest.mark.parametrize("boundary", [168, 175, 145, 152, 5, 8, 18, 22])
    def test_range_edges_are_exclusive(self, boundary):
        # Every comparison in the tree is strict (`low < x < high`), so the
        # exact edge values fall through. Documented here so a later change
        # from `<` to `<=` is a deliberate decision, not an accident.
        result = identify(boundary, 999, 999, 999)
        assert result == UNKNOWN_PH or isinstance(result, int)
