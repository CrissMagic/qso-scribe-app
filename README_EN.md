# <img src="./android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png" width="32" align="middle" alt="QSO Scribe app icon"> QSO Scribe

QSO Scribe turns amateur radio recordings on Android into QSO drafts. Check the callsign, frequency, and sent and received signal reports (RST) before saving.

**[Download the Android APK](https://github.com/CrissMagic/qso-scribe-app/releases/latest)** · [Record your first contact](#record-your-first-contact) · [简体中文](./README.md)

**Stable release 0.1.9 (build 10)** records from the phone microphone. VR-N76 reception, background recording, on-device transcription, and QSL tracking are on the main development branch and await release.

<a href="./docs/screenshots/qso-0.3.0-cockpit/09-chinese-night-before-next.png"><img src="./docs/screenshots/qso-0.3.0-cockpit/09-chinese-night-before-next.png" width="844" alt="Chinese development cockpit recording segment 1 at 14.250 MHz USB, with simulated live transcription and a session review button"></a>

Development cockpit with Android emulator microphone input and simulated subtitles. [Validation (Chinese)](./docs/qa-cockpit-0.3.0.md)

Segment 1 shows **14.250 MHz · USB**. The simulated transcript says **sent 59, received 57** and marks the speaker as unconfirmed. After recording, open the session review to check the callsign and both reports before confirming the log.

## Record your first contact

1. Open **Assets** on the [release page](https://github.com/CrissMagic/qso-scribe-app/releases/latest) and install the `.apk`. In **Initial Setup**, select **Transcribe after recording** and enter your callsign.
2. In **Settings → AI models**, add a provider and its models, then enter its API key if required. Assign a model to each task, post-recording transcription and QSO structuring.
3. In **Record**, start recording and grant microphone access. Stop when the contact ends. The configured service then transcribes the recording.
4. Choose **Review now** or **Review later**. Check the callsign, time, band, frequency, mode, and both RST fields. Use available excerpts or replay the audio to check uncertain fields. Saved logs can be reopened or exported from **Logs**.

To start with existing audio or text, use **Logs → Import**. Check for app updates in **Settings → Software update**.

## Main development branch

<img src="./assets/readme/workflow.svg" width="520" alt="Record and transcribe from the VR-N76 or phone microphone, leave callsign and RST blank if the speaker on the radio is unclear, then review, confirm, and save the log">

- **VR-N76 Bluetooth reception.** Pair the radio and grant Bluetooth access in Android. Select it in the Bluetooth panel in Record or the cockpit, then choose **Connect and record** to listen to the channel. [Device validation (Chinese)](./docs/vrn76-qa.md)
- **Reception and transmission.** Unclear incoming speech is marked **Attribution unconfirmed**. **Local transmission** records only state and time. Direct capture has no confirmed local transmit speech, and the app sends no voice to the radio. [Attribution rules (Chinese)](./docs/qa-radio-speaker-attribution.md)
- **Background recording.** Start with the app visible, then switch apps or lock the screen. Enable notifications to return to the app or stop and save. [Background recording and recovery (Chinese)](./docs/qa-background-recording.md)

<details>
<summary>Device compatibility and interrupted recordings</summary>

Live reception, firmware differences, long recordings, lock-screen behavior, and use alongside the HT app still need testing on physical devices. After a disconnect or system stop, the app can attempt to recover audio already written.

</details>

## Transcription and privacy

- **On-device after recording (development).** Install the optional model on 64-bit Android (ARM64 or x86-64), then choose on-device transcription in the review screen. Audio and transcripts stay on the device. [Model setup and validation (Chinese)](./docs/qa-offline-asr.md)
- **Cloud real-time.** Requires internet access, credentials, and an available Qwen real-time speech model.
- **What providers receive.** Cloud transcription sends audio. Online QSO structuring sends transcripts and relevant station information.

<details>
<summary>Cloud authorization and local storage</summary>

For N76 real-time transcription, choose **Connect only**, then authorize cloud transcription for that connection. Authorize again after reconnecting. Station sessions require both real-time and cloud processing to be enabled for the session.

Logs and raw transcripts are stored on the device. Settings control audio retention. API keys are stored on the device and sent with requests for authentication.

</details>

Check callsigns and RST before saving. Amateur-radio-specific model fine-tuning remains on the [roadmap (Chinese)](./ROADMAP.md). Training and collection of user recordings have yet to start.

## Export and QSL

- **Logs → Export** offers **ADIF, CSV, and raw transcripts**. Older FMO repeater logs can be exported as CSV or raw transcripts.
- **QRZ uploads** are manual. Configure a QRZ Logbook API key, then open a confirmed or exported log. The selected log and key go to QRZ. FMO repeater logs are ineligible.
- **QSL (development)** tracks outgoing and incoming card status, including a separate pending state for each. Each status can be cleared. Operators handle card creation, postage, and exchange.

## Run from source

Use Flutter **3.44.6**, the Android SDK, JDK 21, and an Android emulator or device.

```bash
flutter pub get
flutter gen-l10n
flutter analyze
flutter test
flutter run
```

Build a local ARM64 debug APK with `flutter build apk --debug --target-platform android-arm64`. [GitHub Actions](./.github/workflows/release.yml) builds and signs the release APK. The release tag must match the version in `pubspec.yaml` with a leading `v`.

[Requirements](./req.md) · [Design](./DESIGN.md) · [Roadmap](./ROADMAP.md) · [Changelog](./CHANGELOG.md) · [Release notes](./RELEASE_NOTES.md)

## License

Author callsign **BH8HGF**. Licensed under the [Apache License 2.0](./LICENSE).
