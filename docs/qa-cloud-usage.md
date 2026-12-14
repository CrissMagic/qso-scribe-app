# 云端用量、预算与录音补处理验收

「设置 → 云端用量」提供本月、上月和全部时间，按设备本地时间归档。展开供应商可查看各模型和调用用途、音频时长、调用次数、费用预估及计价链接。每条 HTTP 请求尝试或实时 WebSocket 连接记一条，同一实时会话的帧和返回事件随该连接归集。导入音频和供应商连接测试有独立分类。

用量页按 USD 或 CNY 汇总有依据的费用，并显示费用未知的调用次数。历史成功调用保留原有 Token 字段。由于历史缺少端点及音频计量，历史费用保持未知。失败、上次结果未确认、非标准端点、未覆盖的模型、缺失 Token 及无法测量的音频都可能产生未知费用。录音时长按提交的标准 PCM WAV 或实时发送的 PCM 帧测量，供应商的计费取整、免费额度、缓存折扣、税费和应用外用量以各自账单为准。

| 模型 | 适用范围 | 预估单价与来源 |
| --- | --- | --- |
| `whisper-1` | OpenAI 官方转写端点，有可测 PCM 时长 | USD 0.006／音频分钟。[OpenAI Whisper](https://developers.openai.com/api/docs/models/whisper-1) |
| `gpt-4o-mini`、`gpt-4o-mini-2024-07-18` | OpenAI 标准文本调用，按未缓存输入价，需完整输入和输出 Token | USD 0.15 输入、USD 0.60 输出／百万 Token。[OpenAI GPT-4o mini](https://developers.openai.com/api/docs/models/gpt-4o-mini) |
| `qwen3-asr-flash` | 百炼官方北京端点，有可测 PCM 时长 | CNY 0.00022／音频秒。[阿里云百炼模型价格](https://help.aliyun.com/zh/model-studio/model-pricing) |
| `qwen3-asr-flash-realtime` | 百炼官方北京实时端点，使用完整会话的已发送 PCM 时长 | CNY 0.00033／音频秒。[阿里云百炼模型价格](https://help.aliyun.com/zh/model-studio/model-pricing) |

预算按本地日历月和币种独立保存。已知预估达到限额时，应用有空闲界面时显示一次提示，预算页持续显示达到限额的状态。预算提醒无需操作即可继续使用；录音、实时连接和原有保留策略继续按各自设置运行。

「仅在 Wi-Fi 下补处理」使用 Android 当前默认网络的连通性与传输类型。断网、未验证网络、蜂窝和 VPN 均可保留队列。关闭 Wi-Fi 限制后，已验证的其他默认网络也可补处理。「暂停云端补处理」暂缓授权内容的后续请求。仅本地架台和仅录音产生的待处理录音不会自动上传。手动补处理仍需单独确认，若当下被策略拦截，录音留在原日志等待用户重试。架台队列在应用启动、重回前台、网络恢复和保存策略时检查，转写完成后本地保存检查点，结构化暂缓时只续跑剩余步骤。进程在未知结果的请求中终止时，重启后保留原始录音及检查点，交由用户决定是否重试。

## 可重跑的模拟回归

```sh
flutter analyze
flutter test --no-pub --reporter expanded test/cloud_usage_controls_test.dart test/app_database_migration_test.dart test/offline_recordings_test.dart test/station_session_test.dart test/qso_quick_recap_screen_test.dart test/settings_visual_test.dart test/qwen_realtime_speech_provider_test.dart test/ai_provider_clients_test.dart
flutter test
```

测试使用合成 PCM WAV、临时 SQLite、可计数的 HTTP 模拟供应商及回环 WebSocket。覆盖月界和历史迁移、按币种达到预算、提醒跨重启去重、自定义端点和缺失时长的未知估价、失败重试、连接事件去重、移动网络和未知状态拦截、Wi-Fi 恢复、授权暂停、转写检查点、原日志 ID 和原音频字节。相关回归还覆盖手动录入、本地补记、架台切段归属及实时识别和复核。

功能提交 `043f30c215a24ccd2edb217365d7b9fcadfc52d5` 使用 Flutter 3.44.6 验证，静态分析无问题，相关回归 37 项通过，全量 168 项通过。

## Android 隔离复验

在专用 Android 16 / API 36 x86_64 AVD 上使用调试包。脚本要求应用数据库为空，向调试沙盒写入两个合成音频与对应日志，供应商由 `adb reverse` 接到本机回环 HTTP 服务。供应商只返回合成文本，不保存请求内容。预估和历史展示另外使用两条标明的合成用量；调试包实际发起的补处理请求记为自定义端点，费用显示未知。

```sh
flutter build apk --debug --no-pub --target-platform android-arm64,android-x64
adb -s emulator-5562 shell wm size 780x1680
adb -s emulator-5562 shell wm density 320
adb -s emulator-5562 shell settings put global captive_portal_mode 0
python tool/verify_usage_controls.py --serial emulator-5562 --apk build/app/outputs/flutter-apk/app-debug.apk --output path/to/usage-evidence
```

模拟器的 `captive_portal_mode` 配置仅用于专用 AVD，规避宿主访问公共探测端点的差异。应用自身仍要求 Android 报告验证通过的默认 Wi-Fi。脚本输出 `verified.json`，包含模拟供应商收到的路径、日志状态和 SHA-256。模拟回归覆盖网络未验证及蜂窝回调、请求途中的撤权等无法稳定重现的时序。设备演示使用合成数据和模拟供应商，不用于推断生产计费、真实通联转写准确率或 Android 真机表现。已经开始的请求可能被供应商接收，后续暂停会阻止下一次请求。系统默认路由在请求发起之后仍可能变化。

### 实测结果

- Android 调试包由 JDK 21 和 `gradlew assembleDebug --offline -Ptarget-platform=android-arm64,android-x64` 构建。直接下载 SQLite 原生库超时后，构建使用同版本并通过哈希校验的本地 SQLite 与 Flutter 引擎缓存。调试 APK 的 SHA-256 为 `f04b0d6a2396629381d4a4763aceb8b723dfafd1b6e8e5f02ba11b9886e13f29`。
- 从断网切换至蜂窝默认网络，再切至暂停授权的已验证 Wi-Fi，模拟服务各阶段收到 0 次请求。离开 Wi-Fi 后取消暂停仍为 0 次。恢复 Wi-Fi 后收到恰好 1 次 `/v1/audio/transcriptions`，请求包含授权录音且没有本地录音的样本。[断网与预算](screenshots/cloud-usage/01-offline-settings.png)、[Wi-Fi 下仍暂停](screenshots/cloud-usage/02-wifi-paused.png)。
- 处理后及重启后共保留两条原日志。授权日志仍为 `qso-allowed`，本地日志 `qso-local` 仍待处理。实际补处理记录为 1 次、1 秒，端点费用未知。两份 WAV 前后 SHA-256 一致，分别为 `e9cb13e48621929dace9db11cf1a02c750e846bf739c70d5ab0b74925eaf3ec0` 和 `c609857a643af2f0b7e2e5f48c82535025de760fff03ae023fc29ac6f55259cc`。[供应商用量和计价](screenshots/cloud-usage/03-provider-estimates.png)。
- 在 390 dp 下检查中文亮色 1.0 倍和暗色 1.3 倍字号，开关、预算状态与周期控件可读。TalkBack 与物理设备上的切网表现留待设备回归。[大字号暗色](screenshots/cloud-usage/04-large-dark.png)。

## 与离线转写 PR 的整合

本分支基于 `1a26e3724ec7fbf6d04f9cb2217cabadc7db1a67`。对 [PR #20](https://github.com/CrissMagic/qso-scribe-app/pull/20) 的 `f911a6d` 运行 `git merge-tree`，确认 `app_state.dart`、`screens.dart`、`MainActivity.kt`、两份 ARB、生成的本地化文件和 `offline_recordings_test.dart` 有冲突。整合时需保留本地模型分支及本地补处理入口，将云端请求校验和计量留在云端路径。架台本地转写保持独立于云端队列。整合需保留 `processingCloud` 的重启恢复和两套原生通道，并从两份 ARB 重新生成本地化文件。整合后重跑本报告的回归命令和 #20 的未授权离线验证。
