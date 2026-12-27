#!/usr/bin/env python3
"""Exercise CADANCE's native Bifrost API with offline upstreams."""

import base64
import json
import os
import pwd
import sqlite3
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.request
from contextlib import contextmanager
from pathlib import Path

from mock_upstream import AUDIO_REPLY, PROMPT, REPLY, Stub, free_port


TOOL = "CADANCE_MOCK_TOOL_8d31b"
AUDIO = "CADANCE_MOCK_AUDIO_004cf"


def request(port, path, payload=None, content_type="application/json", headers=None, method=None):
    headers = dict(headers or {})
    if payload is not None:
        headers["Content-Type"] = content_type
        if not isinstance(payload, bytes):
            payload = json.dumps(payload).encode()
    query = urllib.request.Request(f"http://127.0.0.1:{port}{path}", data=payload, headers=headers, method=method)
    try:
        with urllib.request.urlopen(query, timeout=25) as response:
            return response.status, response.read()
    except urllib.error.HTTPError as error:
        return error.code, error.read()


def check_gateway(port, stub, trial):
    def check_auth_and_catalogue():
        assert request(port, "/api/config")[0] == 403
        status, catalogue = request(port, "/v1/models?provider=openai")
        assert status == 200, (status, catalogue)
        records = {row["id"]: row for row in json.loads(catalogue)["data"]}
        assert "openai/unlisted" not in records, records
        info = records["openai/gpt-6-luna"]
        assert info["max_input_tokens"] == 32768 and info["max_output_tokens"] == 4096, info
        assert float(info["pricing"]["prompt"]) == 0.000001, info
        assert request(port, "/v1/models?provider=openai", headers={"Authorization": "Bearer unnecessary"})[0] == 200

    def check_unlisted_model():
        status, response = request(port, "/v1/chat/completions", {
            "model": "openai/unlisted", "messages": [{"role": "user", "content": "hi"}],
        })
        assert status >= 400 and not stub.take(), (status, response[:250])
        status, response = request(port, "/v1/audio/speech", {
            "model": "kokoro/unlisted", "input": "hi", "voice": "af_heart",
        })
        assert status >= 400 and not stub.take(), (status, response[:250])

    def check_audio_catalogue():
        status, catalogue = request(port, "/v1/models")
        assert status == 200, (status, catalogue)
        ids = {row["id"] for row in json.loads(catalogue)["data"]}
        assert {model for model in ids if model.startswith(("kokoro/", "whisper/"))} == {
            "kokoro/kokoro", "whisper/whisper-1",
        }, ids

    def check_optional_routes():
        for path in (
            "/api/skills/serve/claude-code/.claude-plugin/marketplace.json",
            "/api/skills/serve/codex/.agents/plugins/marketplace.json",
        ):
            status, body = request(port, path)
            assert status == 503 and b"skills_external_client_url" in body, (status, body[:250])

    def check_cors():
        for origin, expected in (("http://localhost:8080", 200), ("https://foreign.example", 403)):
            headers = {"Origin": origin, "Access-Control-Request-Method": "GET"}
            status, body = request(port, "/v1/models", headers=headers, method="OPTIONS")
            assert status == expected, (status, body[:250])

    def check_responses():
        status, body = request(port, "/v1/responses", {
            "model": "openai/gpt-6-luna", "input": "hi", "store": False,
        })
        assert status == 200, (status, body[:250])
        [sent] = stub.take()
        assert sent["path"] == "/v1/responses" and sent["body"]["store"] is False, sent

    def check_anthropic():
        status, response = request(port, "/anthropic/v1/messages", {
            "model": "anthropic/claude-opus-5-5",
            "messages": [{"role": "user", "content": "hi"}],
            "max_tokens": 1024,
            "thinking": {"type": "adaptive"},
            "output_config": {"effort": "high"},
            "cache_control": {"type": "ephemeral"},
        })
        assert status == 200, (status, response[:400])
        [sent] = stub.take()
        assert sent["path"] == "/v1/messages", sent
        assert sent["body"]["thinking"]["type"] == "adaptive", sent
        assert sent["body"]["output_config"]["effort"] == "high", sent
        assert sent["body"]["cache_control"] == {"type": "ephemeral"}, sent

    def check_stream():
        status, body = request(port, "/v1/chat/completions", {
            "model": "openai/gpt-6-luna", "messages": [{"role": "user", "content": "hi"}], "stream": True,
            "tools": [{"type": "function", "function": {"name": "lookup", "parameters": {"type": "object"}}}],
        })
        assert status == 200 and b"data: " in body and b"[DONE]" in body, (status, body[:250])
        assert b"call_fixture" in body and b"lookup" in body, body[:500]
        [sent] = stub.take()
        assert sent["body"]["stream"] is True
        assert sent["body"]["tools"][0]["function"]["name"] == "lookup"

    def check_deepseek_plain():
        status, body = request(port, "/v1/chat/completions", {
            "model": "deepseek/deepseek-flash",
            "messages": [
                {"role": "user", "content": "hi"},
                {"role": "assistant", "content": "ok", "reasoning_content": "mock reasoning"},
                {"role": "user", "content": "go on"},
            ],
        })
        assert status == 200, (status, body[:250])
        [sent] = stub.take()
        assert sent["body"]["model"] == "deepseek-flash"
        assert sent["body"].get("thinking", {}).get("type") != "disabled", sent
        assert "reasoning_content" not in sent["body"]["messages"][1], sent

    def check_deepseek_tools():
        status, body = request(port, "/v1/chat/completions", {
            "model": "deepseek/deepseek-flash",
            "messages": [
                {"role": "user", "content": "look it up"},
                {"role": "assistant", "reasoning_content": "mock tool reasoning", "tool_calls": [
                    {"id": "call_1", "type": "function", "function": {"name": "lookup", "arguments": "{}"}},
                ]},
                {"role": "tool", "tool_call_id": "call_1", "content": "result"},
            ],
            "tools": [{"type": "function", "function": {"name": "lookup", "parameters": {"type": "object"}}}],
        })
        assert status == 200, (status, body[:250])
        [sent] = stub.take()
        assert sent["body"].get("thinking", {}).get("type") != "disabled", sent
        assert sent["body"]["messages"][1].get("reasoning_content") == "mock tool reasoning", sent

    def check_speech():
        status, body = request(port, "/v1/audio/speech", {
            "model": "kokoro/kokoro", "input": AUDIO, "voice": "af_heart",
        })
        assert status == 200 and body == AUDIO_REPLY.encode(), (status, body[:250])
        [sent] = stub.take()
        assert sent["path"] == "/v1/audio/speech"
        assert sent["body"]["model"] == "kokoro"

    def check_provider_model(provider, model):
        status, body = request(port, "/v1/chat/completions", {
            "model": f"{provider}/{model}", "messages": [{"role": "user", "content": "hi"}],
        })
        assert status == 200, (status, body[:250])
        [sent] = stub.take()
        assert sent["body"]["model"] == model, sent

    def check_image():
        status, body = request(port, "/v1/images/generations", {
            "model": "xai/grok-imagine-image", "prompt": "A fixture",
        })
        assert status == 200 and b"sample.png" in body, (status, body[:250])
        [sent] = stub.take()
        assert sent["path"] == "/v1/images/generations"
        assert sent["body"]["model"] == "grok-imagine-image"

    def check_transcription():
        form = (
            b'--mock\r\nContent-Disposition: form-data; name="model"\r\n\r\nwhisper/whisper-1\r\n'
            b'--mock\r\nContent-Disposition: form-data; name="file"; filename="sample.wav"\r\n'
            b'Content-Type: audio/wav\r\n\r\n' + AUDIO.encode() + b'\r\n--mock--\r\n'
        )
        status, body = request(port, "/v1/audio/transcriptions", form, content_type="multipart/form-data; boundary=mock")
        assert status == 200 and json.loads(body)["text"] == "local transcription", (status, body[:250])
        [sent] = stub.take()
        assert sent["path"] == "/v1/audio/transcriptions"
        assert "whisper-1" in sent["body"] and AUDIO in sent["body"]

    def check_private_payload():
        status, data = request(port, "/v1/chat/completions", {
            "model": "openai/gpt-6-luna",
            "messages": [
                {"role": "user", "content": PROMPT},
                {"role": "assistant", "tool_calls": [{"id": "call_1", "type": "function",
                    "function": {"name": "lookup", "arguments": json.dumps({"sample": TOOL})}}]},
                {"role": "tool", "tool_call_id": "call_1", "content": "done"},
            ],
        })
        assert status == 200 and REPLY.encode() in data, (status, data[:250])
        [sent] = stub.take()
        assert PROMPT in json.dumps(sent) and TOOL in json.dumps(sent)

    for name, check in [
        ("unauthenticated inference, locked admin, and catalogue pricing", check_auth_and_catalogue),
        ("marketplace disabled even with Git on PATH", check_optional_routes),
        ("CORS accepts loopback and refuses foreign origins", check_cors),
        ("unlisted model is refused before forwarding", check_unlisted_model),
        ("audio catalogue advertises only allowlisted models", check_audio_catalogue),
        ("native OpenAI Responses API", check_responses),
        ("native Anthropic reasoning and caching", check_anthropic),
        ("SSE and tool definitions", check_stream),
        ("DeepSeek plain history drops replayed reasoning without disabling thinking", check_deepseek_plain),
        ("DeepSeek tool history retains replayed reasoning", check_deepseek_tools),
        ("native xAI model ID", lambda: check_provider_model("xai", "grok-4.20-0309-non-reasoning")),
        ("native Fireworks namespaced model ID", lambda: check_provider_model("fireworks", "accounts/fireworks/models/deepseek-v4p1-flash-1017")),
        ("xAI image generation", check_image),
        ("speech", check_speech),
        ("multipart Whisper path", check_transcription),
        ("synthetic prompt, response and tool payload reached the gateway", check_private_payload),
    ]:
        trial(name, check)


@contextmanager
def postgres(pg, root):
    socket = root / "socket"
    socket.mkdir()
    data = root / "pgdata"
    admin = pwd.getpwuid(os.getuid()).pw_name
    args = ["-h", str(socket), "-U", "bifrost", "-d", "bifrost"]

    def psql(sql, user="bifrost", database="bifrost", check=True):
        return subprocess.run(
            [pg / "psql", "-h", socket, "-U", user, "-d", database, "-XAt", "-v", "ON_ERROR_STOP=1", "-c", sql],
            check=check, capture_output=True, text=True,
        )

    subprocess.run([pg / "initdb", "-D", data, "-U", "postgres", "--encoding=UTF8", "--locale=C",
                    "--auth-local=peer", "--auth-host=reject"], check=True, stdout=subprocess.DEVNULL)
    (data / "pg_ident.conf").write_text(f"fixture {admin} postgres\nfixture {admin} bifrost\n")
    (data / "pg_hba.conf").write_text(
        "local all postgres peer map=fixture\nlocal bifrost bifrost peer map=fixture\nlocal all bifrost reject\n"
    )
    subprocess.run([pg / "pg_ctl", "-D", data, "-w", "-l", root / "postgres.log", "-o",
                    f"-c listen_addresses='' -k {socket}", "start"], check=True)
    try:
        psql("CREATE ROLE bifrost LOGIN", user="postgres", database="postgres")
        psql("CREATE DATABASE bifrost OWNER bifrost", user="postgres", database="postgres")
        assert psql("SELECT current_user || ':' || current_setting('server_encoding')").stdout.strip() == "bifrost:UTF8"
        assert psql("SELECT 1", database="postgres", check=False).returncode != 0
        yield socket, psql, [pg / "pg_dump", *args]
    finally:
        subprocess.run([pg / "pg_ctl", "-D", data, "-m", "fast", "-w", "stop"], check=True)


@contextmanager
def gateway(command, env, port, log_path):
    with log_path.open("ab") as log:
        process = subprocess.Popen(command, stdout=log, stderr=subprocess.STDOUT, env=env)
        try:
            for _ in range(120):
                if process.poll() is not None:
                    raise RuntimeError(f"Bifrost exited with {process.returncode}")
                try:
                    if request(port, "/health")[0] == 200:
                        break
                except OSError:
                    pass
                time.sleep(0.5)
            else:
                raise RuntimeError("Bifrost did not become ready")
            yield
        finally:
            if process.poll() is None:
                process.terminate()
                try:
                    process.wait(timeout=10)
                except subprocess.TimeoutExpired:
                    process.kill()
                    process.wait()


def main():
    binary, fixture_settings, pg_bin = sys.argv[1:]
    config = json.loads(Path(fixture_settings).read_text())
    stub = Stub(["gpt-6-luna", "kokoro", "whisper-1", "unlisted"])
    failures = []
    with tempfile.TemporaryDirectory(prefix="bifrost-contract-") as work, postgres(Path(pg_bin), Path(work)) as db:
        socket, psql, dump_command = db
        app = Path(work) / "gateway"
        app.mkdir()
        config["config_store"]["config"]["host"] = str(socket)
        legacy_db = app / "config.db"
        with sqlite3.connect(legacy_db) as sqlite:
            sqlite.execute("CREATE TABLE old_state (value TEXT)")
            sqlite.execute("INSERT INTO old_state VALUES ('keep existing SQLite state')")
        sqlite_contents = legacy_db.read_bytes()

        fake_git = Path(work) / "git"
        fake_git.write_text("#!/bin/sh\nexit 1\n")
        fake_git.chmod(0o755)
        env = dict(os.environ, HOME=str(app), PATH=f"{work}:{os.environ['PATH']}")
        env.pop("BIFROST_SETUP_TOKEN", None)
        for provider in config["providers"].values():
            provider["network_config"] = {"base_url": stub.url}
            for key in provider["keys"]:
                reference = key["value"]
                if reference.startswith("env."):
                    env[reference.removeprefix("env.")] = "mock-upstream-key"
        pricing = app / "pricing.json"
        pricing.write_text(json.dumps({
            "gpt-6-luna": {
                "provider": "openai", "mode": "chat", "max_input_tokens": 32768,
                "max_output_tokens": 4096, "input_cost_per_token": 0.000001,
                "architecture": {"input_modalities": ["text", "image"], "output_modalities": ["text"]},
            },
        }))
        parameters = app / "parameters.json"
        parameters.write_text("{}")
        config["framework"]["pricing"].update(
            pricing_url=pricing.as_uri(), model_parameters_url=parameters.as_uri()
        )
        (app / "config.json").write_text(json.dumps(config))
        port = free_port()
        log_path = app / "gateway.log"
        command = [binary, "-host", "127.0.0.1", "-port", str(port), "-app-dir", str(app)]

        def trial(name, check):
            stub.take()
            try:
                check()
            except (AssertionError, OSError, ValueError) as error:
                failures.append(f"{name}: {error}")
                print(f"FAIL  {name}: {error}", flush=True)
            else:
                print(f"ok    {name}", flush=True)

        def key_ids():
            return psql("SELECT key_id FROM config_keys ORDER BY key_id").stdout.splitlines()

        try:
            with gateway(command, env, port, log_path):
                check_gateway(port, stub, trial)
                original_keys = key_ids()
                assert original_keys
            with gateway(command, env, port, log_path):
                assert key_ids() == original_keys, "provider key IDs changed on restart"
                assert request(port, "/api/config")[0] == 403
            assert "MCP library sync is disabled" in log_path.read_text()
            assert legacy_db.read_bytes() == sqlite_contents, "the legacy SQLite store changed"
            print("ok    UTF-8 peer-authenticated PostgreSQL preserves provider keys across restart")
        except (AssertionError, RuntimeError, subprocess.CalledProcessError) as error:
            failures.append(str(error))
        finally:
            stub.close()
        markers = [marker.encode() for marker in (PROMPT, REPLY, TOOL, AUDIO, AUDIO_REPLY)]
        # Audio may be encoded as base64 inside JSON.
        markers += [base64.b64encode(marker).rstrip(b"=") for marker in markers]
        for artifact in app.rglob("*"):
            if artifact.is_file():
                contents = artifact.read_bytes()
                if any(marker in contents for marker in markers):
                    failures.append(f"synthetic request content retained in {artifact.relative_to(app)}")
        database_dump = subprocess.run(dump_command, check=True, capture_output=True).stdout
        if any(marker in database_dump for marker in markers):
            failures.append("synthetic request content retained in PostgreSQL")
        if list(app.rglob("logs.db*")):
            failures.append("gateway created a request log database")
        if not failures:
            print("ok    synthetic payloads absent from PostgreSQL, gateway files, and service logs")
        if failures:
            print((app / "gateway.log").read_text()[-6000:])
            print("Failed:", ", ".join(failures))
    return bool(failures)


if __name__ == "__main__":
    sys.exit(main())
