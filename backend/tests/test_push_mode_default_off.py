"""B2-S05-02: push providers stay off until an environment variable turns them on."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DEFAULTS = {
    "backend/app/services/notification_gateway.py": 'os.getenv("NOTIFICATION_MODE", "mock")',
    "backend/app/services/fcm_service.py": 'os.getenv("FCM_MODE", "mock")',
    "backend/app/services/apns_service.py": 'os.getenv("APNS_MODE", "mock")',
}


def test_push_modes_default_to_mock():
    for rel, needle in DEFAULTS.items():
        text = (ROOT / rel).read_text(encoding="utf-8")
        assert needle in text
        assert 'getenv("NOTIFICATION_MODE", "production")' not in text
        assert 'getenv("FCM_MODE", "production")' not in text
        assert 'getenv("APNS_MODE", "production")' not in text
