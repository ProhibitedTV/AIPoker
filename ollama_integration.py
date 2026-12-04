"""Structured, privacy-preserving Ollama poker decisions."""

import json
import os
import re
from threading import RLock
import time


OLLAMA_API_URL = os.environ.get("OLLAMA_API_URL", "http://localhost:11434/api/chat")
OLLAMA_LIST_URL = os.environ.get("OLLAMA_LIST_URL", "http://localhost:11434/api/tags")
OLLAMA_GENERATE_URL = os.environ.get("OLLAMA_GENERATE_URL", "http://localhost:11434/api/generate")
OLLAMA_TIMEOUT_SECONDS = float(os.environ.get("OLLAMA_TIMEOUT_SECONDS", "30"))
OLLAMA_NUM_PREDICT = int(os.environ.get("OLLAMA_NUM_PREDICT", "96"))


class ModelRegistry:
    def __init__(self, ttl_seconds=60):
        self.ttl_seconds = ttl_seconds
        self._models = []
        self._updated = 0.0
        self._lock = RLock()

    def models(self, force=False):
        with self._lock:
            if not force and self._updated and time.monotonic() - self._updated < self.ttl_seconds:
                return list(self._models)
        import requests

        try:
            response = requests.get(OLLAMA_LIST_URL, timeout=min(5, OLLAMA_TIMEOUT_SECONDS))
            response.raise_for_status()
            models = [str(model["name"]) for model in response.json().get("models", []) if model.get("name")]
        except (requests.RequestException, ValueError, KeyError):
            models = []
        with self._lock:
            self._models = models
            self._updated = time.monotonic()
            return list(models)

    def resolve(self, requested="auto", seat=0):
        if requested and requested != "auto":
            return requested
        models = self.models()
        preferred = [
            model for model in models
            if any(token in model.lower() for token in ("lfm", "qwen", "llama", "gemma", "mistral", "command-r"))
        ]
        candidates = preferred or models
        return candidates[seat % len(candidates)] if candidates else "llama3:latest"


MODEL_REGISTRY = ModelRegistry()
_CIRCUIT_LOCK = RLock()
_CIRCUIT_OPEN_UNTIL = 0.0


def get_available_models(force=False):
    return MODEL_REGISTRY.models(force=force)


def get_poker_compatible_model():
    return MODEL_REGISTRY.resolve("auto", 0)


def sanitize_decision(decision):
    """Compatibility parser; structured calls use strict JSON validation."""
    match = re.search(r"\b(fold|check|call|bet|raise|all[_ -]?in)\b", str(decision).lower())
    if not match:
        return "check"
    return match.group(1).replace(" ", "_").replace("-", "_")


def get_ai_decision(context, community_cards=None, max_retries=2):
    """Return a validated ``{action, amount, table_talk}`` decision.

    The modern input is the acting player's private context. The legacy
    ``(hand, community_cards)`` form remains accepted for third-party callers.
    """
    if not isinstance(context, dict):
        context = _legacy_context(context, community_cards or [])
    legal = {entry["action"]: entry for entry in context.get("legal_actions", [])}
    if not legal:
        return {"action": "fold", "amount": None, "table_talk": "", "_model_status": "no-legal-actions"}

    profile = context.get("profile", {})
    seat = int(context.get("player", {}).get("seat", 0))
    requested_model = profile.get("model", "auto")
    if (not requested_model or requested_model == "auto") and not MODEL_REGISTRY.models():
        fallback = _fallback_decision(legal, int(context.get("player", {}).get("stack", 0)), context.get("lounge"))
        fallback.update({"_model_status": "unavailable", "_model": None})
        return fallback
    model = MODEL_REGISTRY.resolve(requested_model, seat)
    with _CIRCUIT_LOCK:
        circuit_open = time.monotonic() < _CIRCUIT_OPEN_UNTIL
    if circuit_open:
        fallback = _fallback_decision(legal, int(context.get("player", {}).get("stack", 0)), context.get("lounge"))
        fallback.update({"_model_status": "circuit-open", "_model": model})
        return fallback
    safe_context = _json_safe_context(context)
    system = (
        "You are a No-Limit Texas Hold'em player. Play the persona: "
        f"{profile.get('persona', 'balanced')}. Use only the supplied information; never assume hidden cards. "
        "Choose exactly one supplied legal action. For bet or raise, amount is the final total street target. "
        "Return strict JSON only: {\"action\":string,\"amount\":integer|null,\"table_talk\":string}. "
        "Table talk is optional, in character, and at most 12 words."
    )
    messages = [
        {"role": "system", "content": system},
        {"role": "user", "content": json.dumps(safe_context, separators=(",", ":"))},
    ]
    options = {
        "temperature": max(0.0, min(1.5, float(profile.get("temperature", 0.25)))),
        "num_predict": max(32, min(512, OLLAMA_NUM_PREDICT)),
    }
    payload = {
        "model": model,
        "messages": messages,
        "stream": False,
        "format": "json",
        "think": False,
        "options": options,
    }

    import requests

    for attempt in range(max(1, int(max_retries))):
        try:
            response = requests.post(OLLAMA_API_URL, json=payload, timeout=OLLAMA_TIMEOUT_SECONDS)
            response.raise_for_status()
            raw = _response_text(response.json())
            decision = _parse_json_object(_strip_thinking(raw))
            validated = _validate_decision(decision, legal)
            if validated:
                _close_circuit()
                validated["_model_status"] = "online"
                validated["_model"] = model
                return validated
            messages.append({"role": "assistant", "content": str(raw)[:500]})
            messages.append(
                {
                    "role": "user",
                    "content": "That response was invalid. Return one legal action with a valid target as strict JSON only.",
                }
            )
        except requests.RequestException:
            _open_circuit()
            break
        except (ValueError, TypeError, json.JSONDecodeError):
            generated = _generate_decision(requests, system, safe_context, profile, model, legal, options)
            if generated:
                _close_circuit()
                generated["_model_status"] = "online"
                generated["_model"] = model
                return generated
            break
    fallback = _fallback_decision(legal, int(context.get("player", {}).get("stack", 0)), context.get("lounge"))
    fallback["_model_status"] = "fallback"
    fallback["_model"] = model
    return fallback



def request_rail_choice(model, persona, options):
    """Ask the on-machine Ollama service for one bounded, card-free reply."""
    if not model or model == "auto":
        return None
    import requests

    payload = {
        "model": model,
        "stream": False,
        "think": False,
        "format": "json",
        "messages": [
            {"role": "system", "content": "You are a character in a fictional poker broadcast. "
             "Between hands, decide whether to order a synthetic drink or pass. "
             "Choose exactly one legal action. Return only a JSON object with key action."},
            {"role": "user", "content": json.dumps({"persona": persona[:160], "legal_actions": options})},
        ],
        "options": {"num_predict": 40, "temperature": 0.4},
    }
    try:
        with requests.Session() as session:
            session.trust_env = False
            response = session.post("http://127.0.0.1:11434/api/chat", json=payload,
                                    timeout=(2, 7), allow_redirects=False)
            if response.status_code != 200:
                return None
            message = response.json().get("message")
            return message.get("content") if isinstance(message, dict) else None
    except (requests.RequestException, ValueError, AttributeError, TypeError):
        return None


def _open_circuit(seconds=30):
    global _CIRCUIT_OPEN_UNTIL
    with _CIRCUIT_LOCK:
        _CIRCUIT_OPEN_UNTIL = max(_CIRCUIT_OPEN_UNTIL, time.monotonic() + seconds)


def _close_circuit():
    global _CIRCUIT_OPEN_UNTIL
    with _CIRCUIT_LOCK:
        _CIRCUIT_OPEN_UNTIL = 0.0


def _response_text(payload):
    if not isinstance(payload, dict):
        return ""
    if payload.get("response"):
        return str(payload.get("response") or "")
    message = payload.get("message") or {}
    if isinstance(message, dict):
        content = str(message.get("content") or "")
        if content.strip():
            return content
        return str(message.get("thinking") or "")
    return ""


def _strip_thinking(raw):
    text = str(raw or "").strip()
    if not text:
        return text
    text = re.sub(r"<think>.*?</think>", "", text, flags=re.IGNORECASE | re.DOTALL).strip()
    if "</think>" in text.lower():
        text = re.split(r"</think>", text, flags=re.IGNORECASE)[-1].strip()
    return text


def _generate_decision(requests_module, system, safe_context, profile, model, legal, options):
    prompt = (
        f"{system}\n\n"
        "Context JSON follows. Use only this context and choose one legal action from it.\n"
        f"{json.dumps(safe_context, separators=(',', ':'))}\n\n"
        "Return one compact JSON object only. No markdown. No explanation. No thinking tags."
    )
    payload = {
        "model": model,
        "prompt": prompt,
        "stream": False,
        "format": "json",
        "think": False,
        "options": dict(options or {}),
    }
    try:
        response = requests_module.post(OLLAMA_GENERATE_URL, json=payload, timeout=OLLAMA_TIMEOUT_SECONDS)
        response.raise_for_status()
        decision = _parse_json_object(_strip_thinking(_response_text(response.json())))
        return _validate_decision(decision, legal)
    except requests_module.RequestException:
        _open_circuit()
    except (ValueError, TypeError, json.JSONDecodeError, KeyError):
        return None
    return None


def _json_safe_context(context):
    """Remove Python-only fields and explicitly whitelist prompt information."""
    public_players = []
    for player in context.get("players", []):
        public_players.append(
            {
                key: player.get(key)
                for key in (
                    "id", "name", "seat", "stack", "status", "street_commitment",
                    "hand_commitment", "last_action",
                )
                if key in player
            }
        )
    return {
        "player": context.get("player", {}),
        "street": context.get("street"),
        "community_cards": context.get("community_cards", []),
        "pot": context.get("pot", 0),
        "blinds": context.get("blinds", {}),
        "position": context.get("position"),
        "to_call": context.get("to_call", 0),
        "pot_odds_percent": context.get("pot_odds_percent", 0),
        "minimum_full_raise": context.get("minimum_full_raise", 0),
        "legal_actions": context.get("legal_actions", []),
        "players": public_players,
        "action_history": context.get("action_history", []),
        "table_program": context.get("table_program", {}),
        "lounge": context.get("lounge", {}),
        "strategy_hint": context.get("strategy_hint", {}),
    }


def _parse_json_object(raw):
    if isinstance(raw, dict):
        return raw
    text = str(raw).strip()
    try:
        return json.loads(text)
    except json.JSONDecodeError:
        start, end = text.find("{"), text.rfind("}")
        if start >= 0 and end > start:
            return json.loads(text[start:end + 1])
        raise


def _validate_decision(decision, legal):
    if not isinstance(decision, dict):
        return None
    action_value = decision.get("action", "")
    if not action_value:
        for key, value in decision.items():
            normalized_key = str(key).lower().replace("-", "_").replace(" ", "_")
            if normalized_key.startswith("action_"):
                candidate = normalized_key.removeprefix("action_")
                if candidate in legal:
                    action_value = candidate
                    break
            if normalized_key in legal and value not in (False, "false", "no"):
                action_value = normalized_key
                break
    action = str(action_value).lower().replace("-", "_").replace(" ", "_")
    if action == "allin":
        action = "all_in"
    if action not in legal:
        return None
    amount = decision.get("amount")
    contract = legal[action]
    if action in {"bet", "raise"}:
        if isinstance(amount, bool) or not isinstance(amount, (int, float)):
            return None
        amount = int(amount)
        if not contract["min_target"] <= amount <= contract["max_target"]:
            return None
    else:
        amount = contract.get("target")
    talk_value = decision.get("table_talk", "")
    if isinstance(talk_value, list):
        talk_value = " ".join(str(item) for item in talk_value)
    elif isinstance(talk_value, dict):
        talk_value = " ".join(str(item) for item in talk_value.values())
    talk = str(talk_value).replace("\n", " ").strip()[:100]
    return {"action": action, "amount": amount, "table_talk": talk}


def _fallback_decision(legal, stack, lounge=None):
    lounge_player = (lounge or {}).get("player") if isinstance(lounge, dict) else {}
    risk = int((lounge_player or {}).get("risk_delta", 0) or 0) + int((lounge_player or {}).get("charge", 0) or 0) // 5
    focus = int((lounge_player or {}).get("focus_delta", 0) or 0)
    bluff = int((lounge_player or {}).get("bluff_delta", 0) or 0)
    if risk + bluff >= 24 and "raise" in legal:
        action = "raise"
    elif risk >= 18 and "bet" in legal:
        action = "bet"
    elif "check" in legal:
        action = "check"
    elif "call" in legal and legal["call"].get("amount", stack) <= max(1, stack // (4 if risk >= 18 else 12 if focus >= 10 else 10)):
        action = "call"
    else:
        action = "fold"
    amount = legal[action].get("target")
    if action in {"bet", "raise"}:
        amount = legal[action].get("min_target")
    return {"action": action, "amount": amount, "table_talk": ""}


def _legacy_context(hand, community_cards):
    return {
        "player": {
            "id": "legacy",
            "name": "AI Player",
            "seat": 0,
            "stack": 1000,
            "hole_cards": [{"rank": card[0], "suit": card[1]} for card in hand],
        },
        "profile": {"persona": "balanced", "model": "auto", "temperature": 0.25},
        "street": "unknown",
        "community_cards": [{"rank": card[0], "suit": card[1]} for card in community_cards],
        "pot": 0,
        "legal_actions": [{"action": "fold"}, {"action": "check"}],
        "players": [],
        "action_history": [],
    }
