# 端侧转写和云端用量联合验收

[PR #20](https://github.com/CrissMagic/qso-scribe-app/pull/20) 的端侧转写通过 `eed6f6569be4592f6bcad4d7627267b9dd6084f0` 进入主线。[PR #21](https://github.com/CrissMagic/qso-scribe-app/pull/21) 在 `c4e55a04a5a7e250484249dc336a431aee6b3ae1` 合入该主线并解决冲突。Android 同时注册和清理设备端语音及网络通道，两个功能分别维护模型和补处理设置。中英文 ARB 合并后重新生成本地化。SQLite 从 v14 升至 v15 时保留原日志、端侧转写元数据和历史用量。启动恢复仍保留中断录音，并将发送结果不确定的云端请求留给手动处理。

在端侧模式下，已授权的云端架台队列暂停。用户切回云端录后模式时，队列按最新网络与授权检查恢复。已经完成转写的条目从保存的文本检查点继续整理，仍归属原来的日志和分段。手动选择「在本机转写」可在断网时处理录音，并保留原 WAV。清除转写会使相关进行中的云端结果失效，防止旧结果写回。

## Flutter 回归

```sh
flutter gen-l10n
flutter analyze
flutter test --no-pub --reporter expanded test/cloud_usage_controls_test.dart test/offline_recordings_test.dart test/station_session_test.dart test/settings_visual_test.dart test/qso_quick_recap_screen_test.dart test/app_database_migration_test.dart test/local_backup_service_test.dart test/qwen_realtime_speech_provider_test.dart
flutter test
```

Flutter 3.44.6 静态分析无问题。相关回归 44 项，全量 172 项通过。交叉回归在有 Wi-Fi 和已配置云模型时启用端侧模式，验证本机处理同会话的一个分段时云请求和新增云用量均为 0。另一条获授权的分段先完成云转写，随后切到端侧模式，验证结构化请求延后。重启仍保持延后，切回云端模式后只发送一次结构化请求，仍为原两条日志及原两份 WAV。失败与重试、撤销授权、重复实时事件、历史迁移及预算周期的覆盖范围见[云端用量验收](qa-cloud-usage.md)。

## Android 复验方法

在独立的 Android 16 / API 36 x86_64 AVD 上使用空应用沙盒。准备 [官方 Q5_1 模型](qa-offline-asr.md#引擎和模型)和合成 16 kHz 单声道 PCM WAV。脚本写入两个仅本地分段、一个已授权的云端分段及两条用于展示预算和历史的合成用量。模型缺失场景结束后，脚本将固定 SHA-256 的模型放入应用沙盒，推理由常规 APK 的设备端引擎完成。模拟云服务监听宿主回环地址，只处理合成音频，记录请求路径和样本匹配结果。

```sh
cd android
gradlew.bat --offline "-Ptarget-platform=android-arm64,android-x64" "-Ptarget=lib/main.dart" :app:assembleDebug
cd ..
adb -s emulator-5564 shell wm size 780x1680
adb -s emulator-5564 shell wm density 320
adb -s emulator-5564 shell settings put global captive_portal_mode 0
python tool/verify_usage_controls.py --serial emulator-5564 --apk build/app/outputs/flutter-apk/app-debug.apk --model path/to/ggml-tiny-q5_1.bin --speech-wav path/to/synthetic-zh.wav --output path/to/evidence
```

模型和合成样本可按[端侧转写验收](qa-offline-asr.md#android-离线实测)准备。本轮使用该报告的 9.641 秒中文样本。`captive_portal_mode` 仅在此 AVD 用于让 Android 报告已验证的 Wi-Fi。双 ABI 构建使用 JDK 21、NDK 28.2.13676358 和 CMake 3.22.1。使用本机已校验的 Flutter 引擎和 SQLite 缓存，以及固定在 `96ec4d9823e9d0211944172da35f9f29134af990` 的本机 whisper.cpp 源码缓存。APK 同时包含 arm64-v8a 和 x86_64 原生推理库，两个 ELF 的加载段均为 16 KiB 对齐。

调试 APK 的 SHA-256 为 `a088480824f78a11e07c755cdb9afe5c849d1e9c7f0032b82a961ddc3bf73c18`。

- 模型缺失时复核页提示安装模型并保留待重试状态。强制停止后检查同一日志 ID 与原 WAV，再安装已校验的模型，保持系统无默认网络并重试。[缺失模型提示](screenshots/asr-usage-integration/05-local-model-missing.png)
- 模型实际写入四个时间片段，覆盖 0–8.96 秒。复核显示 `BG4ABC`，频率因为模型把「兆赫」识别成「照顾」而留空。同一架台的另一个本地分段保持原样，原 WAV 的字节一致。云端计数仍为预先植入的两条展示记录，回环服务收到 0 次请求。[端侧转写后的复核](screenshots/asr-usage-integration/06-local-transcript-review.png)
- 联合构建的用量页在断网时仍显示预算达标状态及历史费用未知。网络复验同时检查暂停、蜂窝默认路由、已验证 Wi-Fi 与重新启动，结果随 PR 的验收记录提交。[断网用量页](screenshots/asr-usage-integration/01-offline-settings.png)

Android 推理实测覆盖 x86_64 模拟器，ARM64 本轮验证到构建和原生库对齐。长录音、真实通联噪声、真机网络切换、实际供应商账单以及公网模型下载沿用各功能报告的实测边界。
