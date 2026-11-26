from app.core.redaction import end_request_scope, redact, register_secret, start_request_scope


def test_patterns_redacted_without_scope():
    text = "key gsk_abcdefgh12345 and AIzaSyABCDEFGHIJKLMN and Authorization: Bearer xyz123"
    out = redact(text)
    assert "gsk_abcdefgh12345" not in out
    assert "AIzaSyABCDEFGHIJKLMN" not in out
    assert "xyz123" not in out
    assert "Authorization: ***" in out


def test_header_dict_repr_redacted():
    out = redact("{'x-llm-key': 'whatever-value', 'x-stt-key': 'other'}")
    assert "whatever-value" not in out and "other'" not in out


def test_exact_secret_redacted_inside_scope():
    token = start_request_scope()
    try:
        register_secret("plainsecretvalue987654")
        assert redact("value=plainsecretvalue987654!") == "value=***!"
    finally:
        end_request_scope(token)
    # outside the request scope the plain value is no longer known
    assert "plainsecretvalue987654" in redact("plainsecretvalue987654")
