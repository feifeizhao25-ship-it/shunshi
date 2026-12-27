import os
import re
import uuid
from pathlib import Path

import pytest
from fastapi.testclient import TestClient

os.environ.setdefault("APP_ENV", "testing")
# Production compose leaves BUSINESS_LICENSE_GRANTED unset, so paid checkout stays closed.
# Tests that place an order need the flag. The closed-checkout test deletes it.
os.environ.setdefault("BUSINESS_LICENSE_GRANTED", "1")
# Production leaves SHUNSHI_PRICING_OWNER_APPROVED unset, so ¥399/¥888 stay draft.
# Tests that place an order need the flag. Draft-sale tests delete it.
os.environ.setdefault("SHUNSHI_PRICING_OWNER_APPROVED", "1")
os.environ.setdefault("DATABASE_URL", "sqlite:////tmp/shunshi-pytest-product.db")
os.environ.setdefault("REDIS_URL", "redis://localhost")
os.environ.setdefault("SHUNSHI_JWT_SECRET", "s" * 48)
os.environ.setdefault("ADMIN_JWT_SECRET", "pytest-admin-secret-with-at-least-32-characters")
os.environ.setdefault("ADMIN_PASSWORD_HASH", "a" * 64)
# 评测 / 测试语料含 4 份 legacy 文档（用户侧运行时默认不载入，见 app/rag/knowledge_base._LEGACY_EVAL_SOURCES）。
os.environ.setdefault("SHUNSHI_KB_LEGACY_EVAL", "1")

# 每次 pytest 都从空的专用数据库开始，避免打卡/日记数据跨运行累积。
_records_db = Path(__file__).resolve().parent / "test_shunshi_records.db"
_product_db = Path(__file__).resolve().parent / "test_shunshi.db"
for _candidate in (
    _records_db, Path(f"{_records_db}-wal"), Path(f"{_records_db}-shm"),
    _product_db, Path(f"{_product_db}-wal"), Path(f"{_product_db}-shm"),
):
    _candidate.unlink(missing_ok=True)

from tests.signed_in_client import SignedInClient
from app.config import Settings
from app.db.database import init_db as init_product_db
from app.main import create_app
from app.services.alipay_service import ALIPAY_PRODUCTS, AlipayOrderResult

# 兼容未进入 context manager、不会触发 ASGI lifespan 的历史 TestClient。
init_product_db()


@pytest.fixture(autouse=True)
def _reset_login_failure_counters():
    """Login lockouts are per process. Keep one test's failures from blocking the next."""
    from app.services.login_rate_limit import memory_store

    memory_store.clear()
    yield
    memory_store.clear()


@pytest.fixture(autouse=True)
def _drop_legacy_jwt_secret_env(monkeypatch):
    """CI exports the legacy JWT_SECRET next to SHUNSHI_JWT_SECRET.

    create_app() refuses to start when the legacy name differs from the secret in
    the Settings object, and many tests build Settings with their own secret. The
    legacy name is only read at import time by a few tests, so dropping it for the
    duration of each test keeps those tests independent of the CI environment.
    """
    monkeypatch.delenv("JWT_SECRET", raising=False)


@pytest.fixture(autouse=True)
def stub_external_alipay_order_creation(monkeypatch):
    """Keep tests deterministic without weakening production payment checks."""

    def _create_order(product_sku: str, user_id: str, return_url=None):
        product = ALIPAY_PRODUCTS[product_sku]
        return AlipayOrderResult(
            order_no=f"APTEST{uuid.uuid4().hex[:16]}",
            pay_url=f"https://openapi.alipay.test/pay/{uuid.uuid4().hex}",
            total_amount=str(product["price"]),
            product_id=product["product_id"],
            mode="sandbox",
        )

    monkeypatch.setattr(
        "app.services.alipay_service.alipay_service.create_order",
        _create_order,
    )


@pytest.fixture()
def settings(tmp_path):
    return Settings(
        env="test",
        database_url=f"sqlite:///{tmp_path}/test.db",
        redis_url="",
        jwt_secret=os.environ["SHUNSHI_JWT_SECRET"],
        model_router_url="",
        sms_provider_url="",
        sms_provider_token="",
        payment_callback_secret="",
    )


@pytest.fixture()
def anonymous_client(settings):
    """从不带令牌的客户端：测「没登录会被拒」用。"""
    with TestClient(create_app(settings)) as test_client:
        yield test_client


@pytest.fixture()
def admin_client(settings):
    """带管理员令牌的客户端：测仅管理员可用的接口。"""
    with SignedInClient(create_app(settings), admin=True) as test_client:
        yield test_client


@pytest.fixture()
def client(request, settings):
    """默认匿名；模块里写 ``pytestmark = pytest.mark.signed_in`` 则自动带登录态。"""
    if request.node.get_closest_marker("admin_signed_in"):
        test_client = SignedInClient(create_app(settings), admin=True)
    elif request.node.get_closest_marker("signed_in"):
        test_client = SignedInClient(create_app(settings))
    else:
        test_client = TestClient(create_app(settings))
    with test_client:
        yield test_client


@pytest.fixture()
def auth_headers(client):
    response = client.post("/api/v1/auth/guest-login", json={})
    assert response.status_code == 200
    payload = response.json()
    token = payload.get("access_token") or payload.get("data", {}).get("token")
    assert token, payload
    return {"Authorization": f"Bearer {token}"}


@pytest.fixture()
def test_user(client):
    """Create the email/password user expected by the production auth tests."""
    payload = {
        "email": f"fixture_{uuid.uuid4().hex}@test.com",
        "password": "fixture-pass-123",
        "name": "测试用户",
    }
    response = client.post("/api/v1/auth/register", json=payload)
    assert response.status_code == 200, response.text
    return payload


@pytest.fixture()
def test_user_token(client, test_user):
    response = client.post(
        "/api/v1/auth/login",
        json={"email": test_user["email"], "password": test_user["password"]},
    )
    assert response.status_code == 200, response.text
    return response.json()["data"]["token"]


@pytest.fixture(scope="session")
def chat_redis_url(tmp_path_factory):
    """Private real Redis for quota tests, never the developer's configured DB."""
    import shutil
    import socket
    import subprocess
    import time
    import redis

    executable = shutil.which("redis-server")
    if executable is None:
        # Local runs skip. CI=true must still execute these tests and fail closed.
        if os.environ.get("CI") == "true":
            pytest.fail("Quota integration tests require redis-server (installed in CI)")
        pytest.skip(
            "redis-server is not available; redis-backed quota tests are skipped when CI is not set"
        )
    with socket.socket() as sock:
        sock.bind(("127.0.0.1", 0))
        port = sock.getsockname()[1]
    directory = tmp_path_factory.mktemp("chat-redis")
    process = subprocess.Popen([executable, "--bind", "127.0.0.1", "--port", str(port), "--save", "", "--appendonly", "no", "--dir", str(directory)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    url = f"redis://127.0.0.1:{port}/0"
    client = redis.from_url(url, socket_timeout=1)
    try:
        for _ in range(100):
            try:
                if client.ping():
                    break
            except redis.RedisError:
                time.sleep(0.02)
        else:
            if os.environ.get("CI") == "true":
                pytest.fail("Private quota Redis did not start")
            pytest.skip(
                "redis-server is not available; redis-backed quota tests are skipped when CI is not set"
            )
        yield url
    finally:
        client.close()
        process.terminate()
        process.wait(timeout=5)


@pytest.fixture(scope="session")
def postgres_admin_url():
    """Use an explicit CI test server or start a private local PostgreSQL."""
    import shutil
    import socket
    import subprocess
    import tempfile
    from sqlalchemy.engine import make_url

    configured = os.environ.get("TEST_POSTGRES_ADMIN_URL")
    if configured:
        url = make_url(configured)
        if url.get_backend_name() != "postgresql" or url.database != "postgres":
            pytest.fail("TEST_POSTGRES_ADMIN_URL must identify the postgres maintenance database of a disposable test server")
        yield configured
        return

    pg_config = shutil.which("pg_config")
    if not pg_config:
        pytest.fail("PostgreSQL tests require pg_config on PATH or TEST_POSTGRES_ADMIN_URL")
    bindir = Path(subprocess.check_output([pg_config, "--bindir"], text=True).strip())
    initdb, pg_ctl = bindir / "initdb", bindir / "pg_ctl"
    if not initdb.is_file() or not pg_ctl.is_file():
        pytest.fail("PostgreSQL server binaries are required; pg_config alone is insufficient")
    root = Path(tempfile.mkdtemp(prefix="shunshi-test-postgres-"))
    data = root / "data"
    started = False
    try:
        with socket.socket() as listener:
            listener.bind(("127.0.0.1", 0))
            port = listener.getsockname()[1]
        subprocess.run([str(initdb), "-D", str(data), "-U", "shunshi_test", "-A", "trust"],
                       check=True, capture_output=True, text=True, timeout=30)
        subprocess.run([str(pg_ctl), "-D", str(data), "-l", str(root / "server.log"),
                        "-o", f"-h 127.0.0.1 -p {port} -c unix_socket_directories=''", "-w", "start"],
                       check=True, capture_output=True, text=True, timeout=30)
        started = True
        yield f"postgresql+psycopg://shunshi_test@127.0.0.1:{port}/postgres"
    finally:
        if started or (data / "postmaster.pid").exists():
            subprocess.run([str(pg_ctl), "-D", str(data), "-m", "fast", "-w", "stop"],
                           check=True, capture_output=True, text=True, timeout=30)
        shutil.rmtree(root)


@pytest.fixture()
def postgres_database_url(postgres_admin_url):
    """Create/drop only this test's unique database; never clear shared tables."""
    from sqlalchemy import create_engine, text
    from sqlalchemy.engine import make_url

    database = "shunshi_test_" + uuid.uuid4().hex
    admin = create_engine(postgres_admin_url, isolation_level="AUTOCOMMIT")
    created = False
    try:
        with admin.connect() as connection:
            connection.execute(text(f'CREATE DATABASE "{database}"'))
        created = True
        yield make_url(postgres_admin_url).set(database=database).render_as_string(hide_password=False)
    finally:
        if created:
            with admin.connect() as connection:
                connection.execute(text(f'DROP DATABASE "{database}" WITH (FORCE)'))
        admin.dispose()


def pytest_collection_modifyitems(config, items):
    """Skip redis-backed quota tests locally when redis-server is missing.

    CI=true does not skip: the session fixture then fails if Redis is missing.
    """
    if os.environ.get("CI") == "true":
        return
    import shutil

    if shutil.which("redis-server") is not None:
        return
    skip = pytest.mark.skip(
        reason="redis-server is not available; redis-backed quota tests are skipped when CI is not set"
    )
    for item in items:
        if "chat_redis_url" in item.fixturenames:
            item.add_marker(skip)


def pytest_configure(config):
    config.addinivalue_line(
        "markers",
        "signed_in: 用带登录令牌的客户端跑（功能测试用；测门禁/隔离的用例不要标）",
    )
    config.addinivalue_line(
        "markers",
        "admin_signed_in: 用带管理员令牌的客户端跑（测后台接口的功能用例）",
    )


def sell_legacy_sku_for_existing_purchaser(monkeypatch, product_id):
    """模拟「停售前已购」的老用户：0S3 后旧 SKU（如家和）不再售卖，
    但已购用户的权益与家庭席位逻辑仍需覆盖，测试里临时把该 SKU 置回可下单。"""
    from app.router import subscription as sub_mod
    for product in sub_mod.SUBSCRIPTION_PRODUCTS:
        if product["product_id"] == product_id:
            monkeypatch.setitem(product, "status", "active")
