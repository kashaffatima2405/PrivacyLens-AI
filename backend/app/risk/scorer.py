"""Deterministic, evidence-based privacy exposure scoring.

Rules (see docs/RISK_SCORING.md):
- Only GRANTED permissions with protection level "dangerous"
  (runtime permissions) add points, weighted by category.
  Normal permissions are granted automatically by Android and add
  0 points. Signature / system permissions are managed by Android
  and add 0 points. Not-granted permissions add 0 points.
- Weights are AGGREGATED BY CATEGORY: several permissions for
  the same capability (e.g. ACCESS_FINE_LOCATION and
  ACCESS_COARSE_LOCATION) count ONCE, at the category's weight.
  Score = min(100, sum over categories of the category weight).
  The maximum possible total is exactly 100.
- Foreground-service permissions (FOREGROUND_SERVICE_*) are a
  CAPABILITY, not data access: they let an app keep running in
  the background for a task. They never add points, and they are
  never shown as microphone / location / camera access.
- Sections, per granted dangerous permission:
    * policy explains its purpose (verified document mentions the
      category) -> "orange" (potential concern, explained).
    * policy was found and read but does NOT mention it -> "red"
      (high-risk access requiring attention).
    * no policy document was available to check -> "grey"
      (unknown / insufficient evidence).
  Not-granted dangerous permissions and granted normal permissions
  are "green" (low-risk access: the app does not currently have it,
  or Android grants it automatically for basic function).

Missing evidence stays unknown (grey), never safe and never
malicious. Nothing here is random and nothing is a probability.
"""

from __future__ import annotations

# Weight per category, for a GRANTED dangerous permission.
# Foreground-service capability weighs 0 by design.
CATEGORY_WEIGHTS: dict[str, int] = {
    "location": 15,
    "sms": 12,
    "camera": 12,
    "microphone": 12,
    "contacts": 10,
    "phone": 10,
    "storage": 8,
    "sensors": 8,
    "calendar": 6,
    "other": 4,
    "notifications": 2,
    "network": 1,
    "foreground_service": 0,
}

# Keywords used to decide whether a policy/terms text explains a
# category's purpose. Lowercase substring matching.
CATEGORY_KEYWORDS: dict[str, list[str]] = {
    "location": ["location", "gps", "geolocation", "precise location"],
    "camera": ["camera", "photo", "video recording"],
    "microphone": ["microphone", "audio recording", "voice recording"],
    "contacts": ["contact", "address book"],
    "storage": ["photo", "file", "storage", "media"],
    "phone": ["phone call", "call log", "telephone"],
    "sms": ["sms", "text message", "mms"],
    "calendar": ["calendar", "event"],
    "sensors": ["sensor", "heart rate", "health data", "body"],
    "notifications": ["notification"],
    "network": ["internet", "network"],
    "foreground_service": [],
    "other": [],
}

# Plain-language sensitivity explanations, per category.
CATEGORY_WHY_SENSITIVE: dict[str, str] = {
    "location": "Location can reveal where you live, work, and go every day.",
    "camera": "The camera can see what is around you and who is with you.",
    "microphone": "The microphone can hear conversations and sounds around you.",
    "contacts": "Contacts reveal who you know and how to reach them.",
    "storage": "Photos and files can contain private images and documents.",
    "phone": "Phone access can reveal who you call and when.",
    "sms": "Messages can contain private conversations and login codes.",
    "calendar": "Calendar events can reveal your plans and appointments.",
    "sensors": "Body sensors can reveal health information.",
    "notifications": "Notifications can show message previews on your screen.",
    "network": "Internet access lets the app send and receive data.",
    "foreground_service": (
        "A foreground service lets the app keep running while you use "
        "other apps. It does not by itself give access to the "
        "microphone, camera, or location."
    ),
    "other": "This permission accesses other phone features.",
}

CATEGORY_CAN_ACCESS: dict[str, str] = {
    "location": "See where this device is, sometimes precisely.",
    "camera": "Take photos and record video.",
    "microphone": "Record sound around the device.",
    "contacts": "See or change the people saved on this device.",
    "storage": "Read or save photos, videos, and other files.",
    "phone": "See phone calls and phone information.",
    "sms": "Read or send text messages.",
    "calendar": "See or add events on your calendar.",
    "sensors": "Read body data from sensors.",
    "notifications": "Show alerts and messages on your screen.",
    "network": "Connect to the internet.",
    "foreground_service": "Keep running in the background for a task.",
    "other": "Use other phone features.",
}


def category_for(permission_name: str) -> str:
    """Maps an Android permission name to a category.

    Same substring rules, in the same order, as the Dart
    categorizePermission(). Unknown names return "other".

    Foreground-service permissions are checked FIRST: a name like
    FOREGROUND_SERVICE_MICROPHONE contains "MICROPHONE", but it
    is a background-running capability, not microphone recording
    access — it must never be categorised as microphone.
    """
    name = permission_name.upper()
    if "FOREGROUND_SERVICE" in name:
        return "foreground_service"
    if "CAMERA" in name:
        return "camera"
    if "RECORD_AUDIO" in name or "MICROPHONE" in name or "CAPTURE_AUDIO" in name:
        return "microphone"
    if "LOCATION" in name or "ACCESS_FINE" in name or "ACCESS_COARSE" in name:
        return "location"
    if "CONTACTS" in name or "GET_ACCOUNTS" in name:
        return "contacts"
    if (
        "READ_MEDIA" in name
        or "EXTERNAL_STORAGE" in name
        or "MANAGE_EXTERNAL_STORAGE" in name
        or "READ_EXTERNAL" in name
        or "WRITE_EXTERNAL" in name
    ):
        return "storage"
    if "POST_NOTIFICATIONS" in name:
        return "notifications"
    if (
        "CALL_LOG" in name
        or "READ_PHONE" in name
        or "CALL_PHONE" in name
        or "ANSWER_PHONE" in name
        or "READ_PRIVILEGED_PHONE" in name
    ):
        return "phone"
    if "SMS" in name or "RECEIVE_MMS" in name or "SEND_SMS" in name or "READ_SMS" in name:
        return "sms"
    if "CALENDAR" in name:
        return "calendar"
    if "BODY_SENSORS" in name or "HIGH_SAMPLING_RATE_SENSORS" in name:
        return "sensors"
    if (
        "INTERNET" in name
        or "ACCESS_NETWORK_STATE" in name
        or "ACCESS_WIFI_STATE" in name
        or "BLUETOOTH" in name
    ):
        return "network"
    return "other"


def risk_level(score: int) -> str:
    if score <= 24:
        return "Low"
    if score <= 49:
        return "Moderate"
    if score <= 74:
        return "High"
    return "Critical"


def policy_explains_category(
    category: str, policy_text: str, terms_text: str
) -> bool | None:
    """True if the policy/terms text mentions the category's purpose,
    False if there IS text but it does not mention it, None if there
    is no document text at all to check."""
    combined = f"{policy_text}\n{terms_text}".strip()
    if not combined:
        return None
    low = combined.lower()
    keywords = CATEGORY_KEYWORDS.get(category, [])
    return any(k in low for k in keywords)


def score_permissions(
    permissions: list[dict],
    policy_text: str = "",
    terms_text: str = "",
    policy_available: bool = False,
    policy_complete: bool = False,
) -> dict:
    """Scores one app's permissions.

    permissions: list of {"name", "granted", "protectionLevel"}.
    policy_available: True when a policy/terms document was actually
    retrieved (even if it does not mention a category). False when
    no document could be found — then granted sensitive permissions
    are "grey" (unknown), not red.
    policy_complete: True when at least one retrieved document was
    verified in full (not truncated). A partial document is
    incomplete evidence: a category it does not mention is "grey",
    never "red" — the absence of a mention in a partial document
    is not proof.

    Weights are aggregated by category: the first granted dangerous
    permission in a category carries the category weight; further
    permissions for the same capability carry 0 and are marked as
    counted-once. "category_weights" in the result shows the
    applied weight per category.
    """
    counted_categories: set[str] = set()
    category_weights: dict[str, int] = {}
    total = 0
    items: list[dict] = []
    for perm in permissions:
        name = perm.get("name", "")
        granted = bool(perm.get("granted", False))
        protection = str(perm.get("protectionLevel", "unknown"))
        category = category_for(name)
        is_dangerous = protection == "dangerous"
        if granted and is_dangerous and category not in counted_categories:
            weight = CATEGORY_WEIGHTS.get(category, 4)
            counted_categories.add(category)
            category_weights[category] = weight
            total += weight
            duplicate_of: str | None = None
        elif granted and is_dangerous:
            weight = 0
            duplicate_of = category
        else:
            weight = 0
            duplicate_of = None
        if granted and is_dangerous:
            explains = policy_explains_category(category, policy_text, terms_text)
            if not policy_available:
                section = "grey"
                policy_note = (
                    "No privacy policy could be found to check, so it is "
                    "unknown whether the developer explains this access."
                )
            elif not policy_complete:
                section = "grey"
                policy_note = (
                    "The retrieved policy document was only partly read, "
                    "so it is unknown whether the developer explains this "
                    "access — the absence of a mention in a partial "
                    "document is not proof."
                )
            elif explains:
                section = "orange"
                policy_note = (
                    "The privacy policy or terms mention this kind of access, "
                    "so the purpose is at least partly explained."
                )
            else:
                section = "red"
                policy_note = (
                    "The privacy policy and terms were found and read, but "
                    "they do not explain why the app needs this access."
                )
        elif granted and category == "foreground_service":
            section = "green"
            policy_note = (
                "This is a foreground-service capability: it lets the app "
                "keep running in the background for a task. It does not by "
                "itself give access to the microphone, camera, or location."
            )
        elif granted:
            section = "green"
            policy_note = (
                "This permission is granted automatically by Android for "
                "basic function; it does not by itself give access to "
                "private information."
                if protection == "normal"
                else "This permission is managed by Android itself."
            )
        else:
            section = "green"
            policy_note = "This permission is not granted, so the app cannot use it right now."
        if duplicate_of is not None:
            policy_note += (
                " Same capability as another permission in this category; "
                "counted once in the score."
            )
        items.append(
            {
                "permission": name,
                "category": category,
                "granted": granted,
                "protectionLevel": protection,
                "weight": weight,
                "section": section,
                "canAccess": CATEGORY_CAN_ACCESS.get(category, "Use phone features."),
                "whySensitive": CATEGORY_WHY_SENSITIVE.get(category, ""),
                "policyExplains": policy_explains_category(category, policy_text, terms_text)
                if (granted and is_dangerous and policy_available)
                else None,
                "policyNote": policy_note,
            }
        )
    score = min(100, total)
    return {
        "score": score,
        "level": risk_level(score),
        "items": items,
        "grantedDangerous": sum(
            1 for p in permissions if p.get("granted") and p.get("protectionLevel") == "dangerous"
        ),
        "totalWeight": total,
        "category_weights": category_weights,
    }
