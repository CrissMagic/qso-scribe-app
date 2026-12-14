"""Exercise the debug APK on a fresh, dedicated Android emulator.

The only provider is a host loopback HTTP fixture reached through adb reverse.
The database and PCM fixtures are generated here. No provider account is used.
"""

import argparse
from datetime import datetime, timezone
import hashlib
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import io
import json
from pathlib import Path
import re
import sqlite3
import subprocess
import threading
import time
import wave
import xml.etree.ElementTree as ET


PACKAGE = "com.example.qso_scribe_app.debug"
ACTIVITY = PACKAGE + "/com.example.qso_scribe_app.MainActivity"
DATABASE = "app_flutter/qso_scribe.db"


def wait_for(check, description, timeout=25):
    until = time.monotonic() + timeout
    while time.monotonic() < until:
        if check():
            return
        time.sleep(0.35)
    raise AssertionError(description)


class Emulator:
    def __init__(self, adb, serial, output):
        if not re.fullmatch(r"emulator-\d+", serial):
            raise ValueError("Use a dedicated emulator serial")
        self.command = [adb, "-s", serial]
        self.output = output

    def adb(self, *args, payload=None):
        return subprocess.run(
            [*self.command, *args], input=payload, capture_output=True, check=True,
            timeout=75,
        ).stdout

    def shell(self, *args):
        return self.adb("shell", *args).decode("utf-8", "replace")

    def start(self):
        self.shell("am", "start", "-n", ACTIVITY)

    def stop(self):
        self.shell("am", "force-stop", PACKAGE)

    def read_file(self, path):
        return self.adb("exec-out", "run-as", PACKAGE, "cat", path)

    def write_file(self, path, data):
        self.adb("exec-in", f"run-as {PACKAGE} sh -c 'cat > {path}'", payload=data)

    def tap_label(self, label, scroll=False):
        def find():
            self.shell("uiautomator", "dump", "/sdcard/usage-ui.xml")
            root = ET.fromstring(self.adb("exec-out", "cat", "/sdcard/usage-ui.xml"))
            for node in root.iter("node"):
                rendered = [*node.get("text", "").splitlines(),
                            *node.get("content-desc", "").splitlines()]
                if label in rendered:
                    x1, y1, x2, y2 = map(int, re.findall(r"\d+", node.get("bounds", "")))
                    self.shell("input", "tap", str((x1 + x2) // 2), str((y1 + y2) // 2))
                    return True
            if scroll:
                self.shell("input", "swipe", "380", "1430", "380", "660", "420")
            return False

        wait_for(find, f"UI label missing: {label}")

    def screenshot(self, filename):
        time.sleep(0.75)
        (self.output / filename).write_bytes(self.adb("exec-out", "screencap", "-p"))

    def default_network(self):
        output = self.shell("dumpsys", "connectivity")
        network = re.search(r"Active default network: (\d+)", output)
        if network is None:
            return ""
        prefix = "NetworkAgentInfo{network{" + network[1] + "}"
        return next((line for line in output.splitlines() if prefix in line), "")


def wav_fixture(sample):
    data = io.BytesIO()
    with wave.open(data, "wb") as audio:
        audio.setparams((1, 2, 16000, 0, "NONE", "not compressed"))
        audio.writeframes(sample.to_bytes(2, "little") * 16000)
    return data.getvalue()


def insert(db, table, **fields):
    columns = ",".join(fields)
    slots = ",".join("?" for _ in fields)
    db.execute(f"INSERT INTO {table}({columns}) VALUES ({slots})", tuple(fields.values()))


def seed(emulator, port):
    path = emulator.output / "fixture.db"
    path.write_bytes(emulator.read_file(DATABASE))
    now = datetime.now(timezone.utc).isoformat(timespec="microseconds").replace("+00:00", "Z")
    files = {}
    with sqlite3.connect(path) as db:
        assert db.execute("SELECT COUNT(*) FROM qso_logs").fetchone() == (0,)
        assert db.execute("SELECT COUNT(*) FROM token_usage").fetchone() == (0,)
        db.executemany("INSERT OR REPLACE INTO app_settings(key,value) VALUES (?,?)", {
            "setupCompleted": "true", "localeMode": "zh", "checkUpdatesOnStartup": "false",
            "audioRetentionPolicy": "keep", "cloudBackfillWifiOnly": "true",
            "cloudBackfillPaused": "false", "cloudBudget_usd": "0.006",
        }.items())
        for index, (identifier, allow_cloud, status) in enumerate([
            ("allowed", 1, "queued"), ("local", 0, "pending"),
        ], start=1):
            audio_path = f"/data/user/0/{PACKAGE}/app_flutter/{identifier}.wav"
            files[audio_path] = wav_fixture(index)
            insert(db, "station_sessions", id=f"station-{identifier}", started_at=now,
                   ended_at=now, parameters=json.dumps(dict(name="Fixture", frequency="",
                   mode="", power="", location="", kind="preset")), allow_cloud=allow_cloud)
            insert(db, "qso_logs", id=f"qso-{identifier}", status="needsReview", callsign="",
                   callsign_confidence=0, callsign_user_edited=0, band="", frequency="",
                   mode="", sent_rst="", received_rst="", audio_path=audio_path,
                   recording_status=status, station_session_id=f"station-{identifier}",
                   recorded_at=now, qso_datetime=now, created_at=now, updated_at=now)
        insert(db, "provider_profiles", id="mock", name="Local fixture", type="openai",
               base_url=f"http://127.0.0.1:{port}/v1", user_configured=1,
               created_at=now, updated_at=now)
        insert(db, "ai_model_options", id="mock:whisper-1", provider_id="mock", name="whisper-1",
               capabilities="speech", enabled=1, created_at=now, updated_at=now)
        insert(db, "model_assignments", task="transcription", provider_id="mock",
               model_id="mock:whisper-1", updated_at=now)
        insert(db, "token_usage", id="sample-price", created_at=now, provider="openai",
               model="whisper-1", task_type="afterRecording", audio_ms=60000,
               outcome="completed", price_scope="official")
        insert(db, "token_usage", id="sample-legacy", created_at=now, provider="qwen",
               model="qwen3-asr-flash", task_type="transcription", total_tokens=23)
    emulator.write_file(DATABASE, path.read_bytes())
    for filename, data in files.items():
        emulator.write_file(filename, data)
    return files


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--adb", default="adb")
    parser.add_argument("--serial", required=True)
    parser.add_argument("--apk", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    emulator = Emulator(args.adb, args.serial, args.output)
    requests = []
    audio_verified = []

    class Provider(BaseHTTPRequestHandler):
        def do_POST(self):
            length = int(self.headers["Content-Length"])
            payload = self.rfile.read(length)
            requests.append(self.path)
            audio_verified.append(wav_fixture(1) in payload and wav_fixture(2) not in payload)
            document = b'{"text":"Synthetic fixture K1FIX, 14.250 MHz, USB"}'
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(document)))
            self.end_headers()
            self.wfile.write(document)

        def log_message(self, *args):
            pass

    with ThreadingHTTPServer(("127.0.0.1", 0), Provider) as provider:
        threading.Thread(target=provider.serve_forever, daemon=True).start()
        port = provider.server_port
        emulator.shell("svc", "wifi", "disable")
        emulator.shell("svc", "data", "disable")
        emulator.adb("install", str(args.apk))
        emulator.start()
        time.sleep(4)
        emulator.stop()
        files = seed(emulator, port)
        emulator.adb("reverse", f"tcp:{port}", f"tcp:{port}")
        try:
            emulator.start()
            emulator.tap_label("设置")
            emulator.tap_label("云端用量", scroll=True)
            emulator.screenshot("01-offline-settings.png")
            assert not requests, requests

            emulator.shell("svc", "data", "enable")
            wait_for(lambda: "Transports: CELLULAR" in emulator.default_network(),
                     "Emulator did not switch to a cellular default network")
            assert not requests, requests
            emulator.tap_label("暂停云端补处理")
            emulator.shell("svc", "data", "disable")
            emulator.shell("svc", "wifi", "enable")
            def wifi_ready():
                network = emulator.default_network()
                return "Transports: WIFI" in network and "&VALIDATED" in network

            wait_for(wifi_ready, "Emulator needs validated Wi-Fi; see the QA report", timeout=35)
            emulator.screenshot("02-wifi-paused.png")
            assert not requests, requests

            emulator.shell("svc", "wifi", "disable")
            wait_for(lambda: emulator.default_network() == "", "Emulator is still connected")
            emulator.tap_label("暂停云端补处理")
            assert not requests, requests
            emulator.shell("svc", "wifi", "enable")
            wait_for(wifi_ready, "Emulator did not restore validated Wi-Fi", timeout=35)
            wait_for(lambda: len(requests) == 1, "Authorized Wi-Fi queue did not send")
            time.sleep(2)
            emulator.shell("input", "swipe", "380", "1460", "380", "540", "500")
            emulator.tap_label("OpenAI", scroll=True)
            emulator.shell("input", "swipe", "380", "1450", "380", "820", "500")
            emulator.screenshot("03-provider-estimates.png")
            emulator.stop()

            emulator.shell("settings", "put", "system", "font_scale", "1.3")
            emulator.shell("cmd", "uimode", "night", "yes")
            emulator.start()
            emulator.tap_label("设置")
            emulator.tap_label("云端用量", scroll=True)
            emulator.screenshot("04-large-dark.png")
            emulator.stop()
            assert requests == ["/v1/audio/transcriptions"], requests
            assert audio_verified == [True], audio_verified
            verified = args.output / "verified.db"
            verified.write_bytes(emulator.read_file(DATABASE))
            with sqlite3.connect(verified) as db:
                states = db.execute("SELECT id,recording_status FROM qso_logs ORDER BY id").fetchall()
                assert states == [("qso-allowed", None), ("qso-local", "pending")], states
                backfill = db.execute("SELECT outcome,audio_ms,price_scope FROM token_usage WHERE task_type='backfill'").fetchall()
                assert backfill == [("completed", 1000, None)], backfill
            hashes = {}
            for filename, original in files.items():
                assert emulator.read_file(filename) == original
                hashes[Path(filename).name] = hashlib.sha256(original).hexdigest()
            result = {"requests": requests, "log_states": states, "usage": backfill,
                      "audio_sha256": hashes,
                      "apk_sha256": hashlib.sha256(args.apk.read_bytes()).hexdigest()}
            (args.output / "verified.json").write_text(json.dumps(result, indent=2) + "\n")
            print(json.dumps(result, indent=2))
        finally:
            emulator.adb("reverse", "--remove", f"tcp:{port}")
            emulator.shell("settings", "put", "system", "font_scale", "1.0")
            emulator.shell("cmd", "uimode", "night", "no")
            provider.shutdown()


if __name__ == "__main__":
    main()
