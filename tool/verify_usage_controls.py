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
MODEL_NAME = "ggml-tiny-q5_1.bin"
MODEL_SHA256 = "818710568da3ca15689e31a743197b520007872ff9576237bda97bd1b469c3d7"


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

    def ui(self):
        self.shell("uiautomator", "dump", "/sdcard/usage-ui.xml")
        return ET.fromstring(self.adb("exec-out", "cat", "/sdcard/usage-ui.xml"))

    def tap_label(self, label, scroll=False, timeout=25):
        def find():
            for node in self.ui().iter("node"):
                rendered = [*node.get("text", "").splitlines(),
                            *node.get("content-desc", "").splitlines()]
                if label in rendered:
                    x1, y1, x2, y2 = map(int, re.findall(r"\d+", node.get("bounds", "")))
                    self.shell("input", "tap", str((x1 + x2) // 2), str((y1 + y2) // 2))
                    return True
            if scroll:
                self.shell("input", "swipe", "380", "1430", "380", "660", "420")
            return False

        wait_for(find, f"UI label missing: {label}", timeout=timeout)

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

    def enable_wifi(self):
        self.shell("svc", "wifi", "enable")
        wait_for(lambda: "Wifi is enabled" in self.shell("cmd", "wifi", "status"),
                 "Wi-Fi radio did not start")
        self.shell("cmd", "wifi", "connect-network", "AndroidWifi", "open")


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


def seed(emulator, port, speech=None):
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
        segments = [("allowed", "allowed", 1, "queued", ""),
                    ("local", "local", 0, "pending", "N0LOC" if speech else "")]
        if speech:
            db.execute("UPDATE app_settings SET value='localAfterQso' WHERE key='transcriptionMode'")
            segments.append(("untouched", "local", 0, "pending", "N0SIB"))
        for index, (identifier, station, allow_cloud, status, callsign) in enumerate(segments, start=1):
            audio_path = f"/data/user/0/{PACKAGE}/app_flutter/{identifier}.wav"
            files[audio_path] = speech if speech and identifier == "local" else wav_fixture(index)
            if station == identifier:
                insert(db, "station_sessions", id=f"station-{station}", started_at=now,
                       ended_at=now, parameters=json.dumps(dict(name="Fixture", frequency="",
                       mode="", power="", location="", kind="preset")), allow_cloud=allow_cloud)
            insert(db, "qso_logs", id=f"qso-{identifier}", status="needsReview", callsign=callsign,
                   callsign_confidence=0, callsign_user_edited=0, band="", frequency="",
                   mode="", sent_rst="", received_rst="", audio_path=audio_path,
                   recording_status=status, station_session_id=f"station-{station}",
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


def verify_on_device(emulator, model, files, requests):
    local_path = next(path for path in files if path.endswith("/local.wav"))

    def read_local(label):
        path = emulator.output / f"{label}.db"
        path.write_bytes(emulator.read_file(DATABASE))
        with sqlite3.connect(path) as db:
            entries = db.execute("""SELECT id,station_session_id,recording_status,
                raw_transcript,field_metadata,audio_path FROM qso_logs ORDER BY id""").fetchall()
            offsets = db.execute("""SELECT qso_id,start_offset_ms,end_offset_ms
                FROM transcript_segments ORDER BY id""").fetchall()
            usage = db.execute("SELECT id FROM token_usage ORDER BY id").fetchall()
        assert usage == [("sample-legacy",), ("sample-price",)], usage
        assert not requests, requests
        assert emulator.read_file(local_path) == files[local_path]
        return entries, offsets

    def open_local():
        assert emulator.default_network() == ""
        emulator.start()
        emulator.tap_label("日志")
        emulator.tap_label("N0LOC", scroll=True)

    open_local()
    emulator.tap_label("在本机转写", scroll=True)
    wait_for(lambda: any("安装模型，再重试" in str(node.attrib)
                        for node in emulator.ui().iter("node")),
             "Model-missing message did not appear")
    emulator.screenshot("05-local-model-missing.png")
    emulator.stop()
    failed, segments = read_local("after-missing-model")
    assert failed[1][0:4] == ("qso-local", "station-local", "failed", None), failed[1]
    assert json.loads(failed[1][4])["localTranscriptionError"] == "local_asr_missing"
    assert not segments, segments

    emulator.write_file(f"no_backup/{MODEL_NAME}", model)
    open_local()
    emulator.tap_label("在本机转写", scroll=True)
    emulator.tap_label("用转写补记", scroll=True, timeout=85)
    emulator.tap_label("复核补记", scroll=True)
    emulator.screenshot("06-local-transcript-review.png")
    emulator.stop()
    completed, segments = read_local("after-native-inference")
    assert completed[0] == failed[0] and completed[2] == failed[2], completed
    assert completed[1][0:3] == ("qso-local", "station-local", None), completed[1]
    assert completed[1][3].strip() and json.loads(completed[1][4])["locallyTranscribed"]
    assert segments and all(row[0] == "qso-local" and 0 <= row[1] < row[2] for row in segments), segments
    emulator.start()
    emulator.tap_label("设置")
    emulator.tap_label("端侧转写", scroll=True)
    emulator.tap_label("使用端侧转写")

    def cloud_mode_saved():
        with sqlite3.connect(":memory:") as db:
            db.deserialize(emulator.read_file(DATABASE))
            return db.execute("SELECT value FROM app_settings WHERE key='transcriptionMode'").fetchone() == ("afterQso",)

    wait_for(cloud_mode_saved, "Cloud mode was not persisted before restart")
    emulator.stop()
    return {
        "local_log": completed[1][0],
        "local_session": completed[1][1],
        "transcript_segments": len(segments),
        "cloud_attempts_during_local": 0,
        "model_sha256": hashlib.sha256(model).hexdigest(),
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--adb", default="adb")
    parser.add_argument("--serial", required=True)
    parser.add_argument("--apk", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--model", type=Path)
    parser.add_argument("--speech-wav", type=Path, help="Synthetic Chinese PCM WAV for on-device review")
    args = parser.parse_args()
    if bool(args.model) != bool(args.speech_wav):
        parser.error("Supply both --model and --speech-wav for the joint test")
    model = args.model.read_bytes() if args.model else None
    if model and hashlib.sha256(model).hexdigest() != MODEL_SHA256:
        parser.error("Expected the official Q5_1 model with the documented SHA-256")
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
        files = seed(emulator, port, args.speech_wav.read_bytes() if model else None)
        emulator.adb("reverse", f"tcp:{port}", f"tcp:{port}")
        try:
            local = verify_on_device(emulator, model, files, requests) if model else None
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
            emulator.enable_wifi()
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
            emulator.enable_wifi()
            wait_for(wifi_ready, "Emulator did not restore validated Wi-Fi", timeout=35)
            wait_for(lambda: requests, "Authorized Wi-Fi queue did not send")
            assert requests == ["/v1/audio/transcriptions"], requests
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
                expected = [("qso-allowed", None), ("qso-local", None if model else "pending")]
                if model:
                    expected.append(("qso-untouched", "pending"))
                assert states == expected, states
                backfill = db.execute("SELECT outcome,audio_ms,price_scope FROM token_usage WHERE task_type='backfill'").fetchall()
                assert backfill == [("completed", 1000, None)], backfill
            hashes = {}
            for filename, original in files.items():
                assert emulator.read_file(filename) == original
                hashes[Path(filename).name] = hashlib.sha256(original).hexdigest()
            result = {"requests": requests, "log_states": states, "usage": backfill,
                      "audio_sha256": hashes,
                      "apk_sha256": hashlib.sha256(args.apk.read_bytes()).hexdigest()}
            if local:
                result["on_device"] = local
            (args.output / "verified.json").write_text(json.dumps(result, indent=2) + "\n")
            print(json.dumps(result, indent=2))
        finally:
            emulator.adb("reverse", "--remove", f"tcp:{port}")
            emulator.shell("settings", "put", "system", "font_scale", "1.0")
            emulator.shell("cmd", "uimode", "night", "no")
            provider.shutdown()


if __name__ == "__main__":
    main()
