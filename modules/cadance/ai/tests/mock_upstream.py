"""Loopback provider fixture for the Bifrost contract."""

import json
import socket
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer


PROMPT = "CADANCE_MOCK_PROMPT_45a64"
REPLY = "CADANCE_MOCK_REPLY_908e7"
AUDIO_REPLY = "CADANCE_MOCK_AUDIO_REPLY_a2ed"


def free_port():
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        return s.getsockname()[1]


class Stub:
    """An upstream that records what it was sent and answers plausibly."""

    def __init__(self, models=()):
        self.requests = []
        self.lock = threading.Lock()
        stub = self

        class Handler(BaseHTTPRequestHandler):
            def log_message(self, *args):
                pass

            def do_GET(self):
                self.reply({
                    "object": "list",
                    "data": [{"id": model, "object": "model", "type": "model"} for model in models],
                })

            def do_POST(self):
                length = int(self.headers.get("content-length") or 0)
                raw = self.rfile.read(length).decode("utf-8", "replace")
                if self.headers.get("content-type", "").startswith("multipart/form-data"):
                    with stub.lock:
                        stub.requests.append({"path": self.path, "body": raw})
                    self.reply({"text": "local transcription"})
                    return
                request = json.loads(raw or "{}")
                with stub.lock:
                    stub.requests.append(
                        {"path": self.path, "body": request}
                    )
                if self.path.endswith("/audio/speech"):
                    self.reply(AUDIO_REPLY.encode(), "audio/mpeg")
                    return
                if self.path.endswith("/images/generations"):
                    self.reply({"created": 1, "data": [{"url": "https://example.invalid/sample.png"}]})
                    return
                if request.get("stream") and self.path.endswith("/chat/completions"):
                    delta = {"content": "ok"}
                    finish_reason = "stop"
                    if any(tool.get("function", {}).get("name") == "lookup" for tool in request.get("tools", [])):
                        delta = {"tool_calls": [{"index": 0, "id": "call_fixture", "type": "function",
                            "function": {"name": "lookup", "arguments": "{}"}}]}
                        finish_reason = "tool_calls"
                    chunk = {
                        "id": "chatcmpl-1", "object": "chat.completion.chunk", "created": 1,
                        "model": request["model"], "choices": [{"index": 0,
                        "delta": delta, "finish_reason": finish_reason}],
                    }
                    self.reply(f"data: {json.dumps(chunk)}\n\ndata: [DONE]\n\n".encode(), "text/event-stream")
                    return
                if "responses" in self.path:
                    payload = {
                        "id": "resp_1",
                        "object": "response",
                        "created_at": 0,
                        "model": "stub",
                        "status": "completed",
                        "output": [
                            {
                                "type": "message",
                                "id": "m1",
                                "role": "assistant",
                                "status": "completed",
                                "content": [
                                    {
                                        "type": "output_text",
                                        "text": "ok",
                                        "annotations": [],
                                    }
                                ],
                            }
                        ],
                        "usage": {
                            "input_tokens": 1,
                            "output_tokens": 1,
                            "total_tokens": 2,
                        },
                    }
                elif "messages" in self.path:
                    payload = {
                        "id": "msg_1",
                        "type": "message",
                        "role": "assistant",
                        "model": "stub",
                        "content": [{"type": "text", "text": "ok"}],
                        "stop_reason": "end_turn",
                        "usage": {"input_tokens": 1, "output_tokens": 1},
                    }
                else:
                    reply = "ok"
                    if PROMPT in raw:
                        reply = REPLY
                    payload = {
                        "id": "chatcmpl-1",
                        "object": "chat.completion",
                        "created": 0,
                        "model": "stub",
                        "choices": [
                            {
                                "index": 0,
                                "message": {"role": "assistant", "content": reply},
                                "finish_reason": "stop",
                            }
                        ],
                        "usage": {
                            "prompt_tokens": 1,
                            "completion_tokens": 1,
                            "total_tokens": 2,
                        },
                    }
                self.reply(payload)

            def reply(self, payload, content_type="application/json"):
                body = payload if isinstance(payload, bytes) else json.dumps(payload).encode()
                self.send_response(200)
                self.send_header("content-type", content_type)
                self.send_header("content-length", str(len(body)))
                self.end_headers()
                self.wfile.write(body)

        self.server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
        self.port = self.server.server_address[1]
        self.thread = threading.Thread(target=self.server.serve_forever, daemon=True)
        self.thread.start()

    @property
    def url(self):
        return f"http://127.0.0.1:{self.port}"

    def take(self):
        with self.lock:
            taken = self.requests[:]
            self.requests.clear()
        return taken

    def close(self):
        self.server.shutdown()
