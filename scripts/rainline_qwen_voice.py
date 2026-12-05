"""Serve short Rainline character lines using an already downloaded Qwen3-TTS model."""
import argparse
from functools import lru_cache
from http.server import BaseHTTPRequestHandler, HTTPServer
from io import BytesIO
import json
from pathlib import Path

VOICES = ("Ryan", "Serena", "Aiden", "Vivian")
PORT = 8766
MAX_SECONDS = 4
MAX_WAV = 384_128


def qwen_synthesizer(directory, device):
    import torch
    import soundfile
    from qwen_tts import Qwen3TTSModel

    model = Qwen3TTSModel.from_pretrained(
        str(directory), local_files_only=True, device_map=device,
        dtype=torch.float32 if device == "cpu" else torch.bfloat16,
        attn_implementation="sdpa",
    )

    @lru_cache(maxsize=32)
    def synthesize(seat, line):
        samples, rate = model.generate_custom_voice(
            text=line, language="English", speaker=VOICES[seat], max_new_tokens=96,
        )
        pcm = samples[0]
        if pcm.ndim != 1 or not 8000 <= rate <= 48000 or not rate // 8 <= len(pcm) <= MAX_SECONDS * rate:
            raise ValueError("Speech exceeded the live cue budget")
        wav = BytesIO()
        soundfile.write(wav, pcm, rate, format="WAV", subtype="PCM_16")
        return wav.getvalue()

    return synthesize


def make_handler(synthesize):
    class Handler(BaseHTTPRequestHandler):
        def setup(self):
            super().setup()
            self.connection.settimeout(2.0)

        def log_message(self, *_args):
            # Do not log supplied text.
            pass

        def do_POST(self):
            if self.path != "/v1/rainline/line":
                self.send_error(404)
                return
            if self.headers.get("Host") != f"127.0.0.1:{self.server.server_port}":
                self.send_error(400)
                return
            if self.headers.get_content_type() != "application/json" or self.headers.get("Origin"):
                self.send_error(415)
                return
            try:
                length = int(self.headers.get("Content-Length", "0"))
                if not 1 <= length <= 512:
                    raise ValueError
                obj = json.loads(self.rfile.read(length))
                if not isinstance(obj, dict) or set(obj) != {"seat", "line"}:
                    raise ValueError
                seat, line = obj["seat"], obj["line"]
                if (type(seat) is not int or not 0 <= seat < len(VOICES)
                        or not isinstance(line, str) or not 1 <= len(line) <= 100
                        or not line.isprintable() or not line.strip()):
                    raise ValueError
            except (ValueError, OSError):
                self.send_error(400)
                return
            try:
                clip = synthesize(seat, line)
                if not 44 < len(clip) <= MAX_WAV or not clip.startswith(b"RIFF"):
                    raise ValueError
            except Exception:
                self.send_error(503, "Speech unavailable")
                return
            try:
                self.send_response(200)
                self.send_header("Content-Type", "audio/wav")
                self.send_header("Content-Length", str(len(clip)))
                self.end_headers()
                self.wfile.write(clip)
            except OSError:
                pass  # A late cue may already have been abandoned in Godot.

    return Handler


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("model_dir", type=Path, help="Local Qwen3-TTS CustomVoice model directory")
    parser.add_argument("--device", choices=("cpu", "cuda:0"), default="cpu")
    args = parser.parse_args()
    if not args.model_dir.is_dir():
        parser.error("model_dir must be an existing local model directory")
    # Never let the optional voice worker fetch weights/tokenizers at runtime.
    import os
    os.environ["HF_HUB_OFFLINE"] = os.environ["TRANSFORMERS_OFFLINE"] = "1"
    with HTTPServer(("127.0.0.1", PORT), make_handler(qwen_synthesizer(args.model_dir.resolve(), args.device))) as server:
        print(f"Rainline Qwen voice listening on 127.0.0.1:{PORT} ({args.device})", flush=True)
        server.serve_forever()


if __name__ == "__main__":
    main()
