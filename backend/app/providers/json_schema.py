"""Turn a Pydantic model into a STRICT JSON Schema both Groq and Gemini accept.

Why strict: with a schema, Groq (json_schema, strict) and Gemini
(responseJsonSchema) can only return JSON with exactly these fields and enum
values, so the engine never has to repair a malformed reply (repairs cost a
second call = latency). Tested in week 2: plain "JSON mode" let the model
invent values ("assessment": "Good practical example...") instead of the enum.

Strict mode rules (OpenAI-style, used by Groq): every property is required
and additionalProperties is false. Titles/defaults are stripped, and nested
models ($defs / $ref, e.g. a list of topics) are inlined so the schema is
self-contained.
"""

from __future__ import annotations

from typing import Any

from pydantic import BaseModel

_DROP = ("title", "default", "maxItems", "minItems", "maxLength", "minLength")


def _clean(node: Any, defs: dict[str, Any]) -> Any:
    if isinstance(node, dict):
        if "$ref" in node:
            name = node["$ref"].split("/")[-1]
            return _clean(defs[name], defs)
        out = {}
        for k, v in node.items():
            if k == "properties":  # field NAMES (e.g. a field called "title") are kept
                out[k] = {name: _clean(prop, defs) for name, prop in v.items()}
            elif k not in _DROP and k != "$defs":
                out[k] = _clean(v, defs)
        if out.get("type") == "object" and "properties" in out:
            out["required"] = list(out["properties"].keys())
            out["additionalProperties"] = False
        return out
    if isinstance(node, list):
        return [_clean(x, defs) for x in node]
    return node


def strict_schema(model: type[BaseModel]) -> dict:
    schema = model.model_json_schema()
    return _clean(schema, schema.get("$defs", {}))
