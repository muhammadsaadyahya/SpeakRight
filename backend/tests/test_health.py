from tests.conftest import ok_handler


def test_health_ok(make_client):
    client, seen = make_client(ok_handler)
    r = client.get("/health")
    assert r.status_code == 200
    assert r.json() == {"status": "ok", "version": "0.1.0"}
    assert seen == []  # health never calls a provider


def test_unknown_route_uses_error_format(make_client):
    client, _ = make_client(ok_handler)
    r = client.get("/nope")
    assert r.status_code == 404
    assert r.json()["error"]["code"] == "NOT_FOUND"
