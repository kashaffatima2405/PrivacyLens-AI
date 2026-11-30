"""Tests for the deterministic risk scorer (Phase 4).

These cases are pinned in both languages: the same expectations
appear in mobile/test/risk_scorer_test.dart. If a weight or a band
changes, both must change together, with docs/RISK_SCORING.md.
"""

from app.risk.scorer import (
    category_for,
    policy_explains_category,
    risk_level,
    score_permissions,
)


def _perm(name, granted=True, protection="dangerous"):
    return {"name": name, "granted": granted, "protectionLevel": protection}


def test_location_only_is_15_and_low():
    result = score_permissions([_perm("android.permission.ACCESS_FINE_LOCATION")])
    assert result["score"] == 15
    assert result["level"] == "Low"
    # No policy available -> grey (unknown), not safe, not malicious.
    assert result["items"][0]["section"] == "grey"


def test_not_granted_adds_nothing():
    result = score_permissions([_perm("android.permission.ACCESS_FINE_LOCATION", granted=False)])
    assert result["score"] == 0
    assert result["items"][0]["section"] == "green"


def test_normal_permission_adds_nothing():
    result = score_permissions([_perm("android.permission.INTERNET", protection="normal")])
    assert result["score"] == 0
    assert result["items"][0]["section"] == "green"


def test_system_managed_permission_adds_nothing():
    result = score_permissions([_perm("android.permission.BIND_JOB_SERVICE", protection="signature")])
    assert result["score"] == 0


def test_level_bands():
    assert risk_level(0) == "Low"
    assert risk_level(24) == "Low"
    assert risk_level(25) == "Moderate"
    assert risk_level(49) == "Moderate"
    assert risk_level(50) == "High"
    assert risk_level(74) == "High"
    assert risk_level(75) == "Critical"
    assert risk_level(100) == "Critical"


def test_score_is_capped_at_100():
    # Every category at its weight, counted once per category:
    # 15 + 12 + 12 + 12 + 10 + 10 + 8 + 8 + 6 + 4 + 2 + 1 = 100.
    perms = [
        _perm("android.permission.ACCESS_FINE_LOCATION"),
        _perm("android.permission.CAMERA"),
        _perm("android.permission.RECORD_AUDIO"),
        _perm("android.permission.READ_CONTACTS"),
        _perm("android.permission.READ_SMS"),
        _perm("android.permission.READ_CALL_LOG"),
        _perm("android.permission.READ_EXTERNAL_STORAGE"),
        _perm("android.permission.BODY_SENSORS"),
        _perm("android.permission.READ_CALENDAR"),
        _perm("android.permission.UWB_RANGING"),
        _perm("android.permission.POST_NOTIFICATIONS"),
        _perm("android.permission.BLUETOOTH_CONNECT"),
    ]
    result = score_permissions(perms)
    assert result["score"] == 100
    assert result["level"] == "Critical"


def test_duplicate_capability_counted_once():
    # Fine + coarse location are the same capability: 15, not 30.
    perms = [
        _perm("android.permission.ACCESS_FINE_LOCATION"),
        _perm("android.permission.ACCESS_COARSE_LOCATION"),
    ]
    result = score_permissions(perms)
    assert result["score"] == 15
    assert result["items"][0]["weight"] == 15
    assert result["items"][1]["weight"] == 0
    assert "counted once" in result["items"][1]["policyNote"]
    # Three storage permissions are one capability too (8, not 24).
    perms = [
        _perm("android.permission.READ_MEDIA_IMAGES"),
        _perm("android.permission.READ_MEDIA_VIDEO"),
        _perm("android.permission.READ_EXTERNAL_STORAGE"),
    ]
    result = score_permissions(perms)
    assert result["score"] == 8


def test_foreground_service_is_not_data_access():
    perms = [
        _perm("android.permission.FOREGROUND_SERVICE_MICROPHONE", protection="normal"),
        _perm("android.permission.FOREGROUND_SERVICE_LOCATION", protection="normal"),
    ]
    result = score_permissions(perms)
    assert result["score"] == 0
    assert category_for("android.permission.FOREGROUND_SERVICE_MICROPHONE") == "foreground_service"
    assert category_for("android.permission.FOREGROUND_SERVICE_LOCATION") == "foreground_service"
    assert result["items"][0]["section"] == "green"
    assert "does not by itself" in result["items"][0]["policyNote"]


def test_partial_policy_is_unknown_not_red():
    perms = [_perm("android.permission.ACCESS_FINE_LOCATION")]
    result = score_permissions(
        perms,
        policy_text="We collect your name and email address only.",
        policy_available=True,
        policy_complete=False,
    )
    # A partial document that does not mention location is
    # incomplete evidence — grey, never red.
    assert result["items"][0]["section"] == "grey"


def test_policy_explains_makes_it_orange():
    perms = [_perm("android.permission.ACCESS_FINE_LOCATION")]
    result = score_permissions(
        perms,
        policy_text="We collect your location to show nearby places.",
        policy_available=True,
        policy_complete=True,
    )
    assert result["items"][0]["section"] == "orange"
    assert result["items"][0]["policyExplains"] is True


def test_policy_found_but_silent_makes_it_red():
    perms = [_perm("android.permission.ACCESS_FINE_LOCATION")]
    result = score_permissions(
        perms,
        policy_text="We collect your name and email address only.",
        policy_available=True,
        policy_complete=True,
    )
    assert result["items"][0]["section"] == "red"
    assert result["items"][0]["policyExplains"] is False


def test_category_mapping():
    assert category_for("android.permission.CAMERA") == "camera"
    assert category_for("android.permission.RECORD_AUDIO") == "microphone"
    assert category_for("android.permission.READ_CONTACTS") == "contacts"
    assert category_for("android.permission.READ_SMS") == "sms"
    assert category_for("android.permission.SOMETHING_UNKNOWN") == "other"


def test_policy_explains_returns_none_without_text():
    assert policy_explains_category("location", "", "") is None
    assert policy_explains_category("location", "we use gps", "") is True
    assert policy_explains_category("location", "we use email", "") is False
