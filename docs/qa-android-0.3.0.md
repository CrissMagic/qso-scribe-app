# Android 0.3.0+12 验收记录

开发基线是远端 `main` 的 `0e7708cd06304e67679e58dfda9c967efabfe030`。0.2.0+11 已合入主线，正式发行版仍为 0.1.9+10。开发范围见 [#5](https://github.com/CrissMagic/qso-scribe-app/issues/5) 和 [#6](https://github.com/CrissMagic/qso-scribe-app/issues/6)。

## 自动化与构建

| 场景 | 验证结果 |
| --- | --- |
| 连续 10 条通联 | `station_session_test.dart` 在同一条麦克风流写入 10 段不同的 PCM。第一条处理故意等待，录音仍继续到第 10 条。断网失败模拟集中在第 2 段，其他片段按原始顺序处理。逐条核对 WAV 样本、记录时间、唯一 ID、频率、模式、功率和位置。 |
| 重开、失败重试、保护人工修改 | 处理中的第一条被手工改为 `K1MAN`，AI 返回后保留人工呼号和待处理状态。关闭并重开 SQLite 与 Riverpod 容器，仍有 10 条和失败状态。重复点击失败重试共享同一任务，成功后保留原 ID。 |
| 升级和备份 | SQLite v12 和 v13 文件原地升到 v14，校验旧日志、转写和设置。v1 备份可恢复到新版。v2 备份携带会话和 WAV，恢复后会话为已结束，自动云端处理关闭。其他备份完整性、重复恢复与原单条录音和手输复核测试一并通过。 |
| 模型连接 | 模拟 HTTP 验证只发送固定的一条 `ping` 提示和配置的模型 ID，测试请求禁止重定向，鉴权失败时错误只保留状态码。 |

Windows 使用 Flutter 3.44.6 和 JDK 21。`flutter analyze` 无问题，`flutter test` 全量 150 项通过，`flutter build apk --debug --target-platform android-arm64,android-x64` 成功。隔离 AVD 使用 Android 15 / API 35，调试包为 `0.3.0-debug`、构建号 12。最终调试包 SHA-256 为 `E359A5AB946913D054190532D5582B3AFC4E1DD0DEF99F4C26BDE36855BF1D7D`。

## 隔离模拟器

1. 关闭 Wi-Fi 和移动数据。首次设置打开「用示例练习」，确认示例呼号并输入发出 59、收到 57。返回显示示例已确认，随后打开日志为 0 条。见[示例复核](screenshots/qso-0.3.0/01-practice.png)。
2. 在记录页打开架台会话，保存并使用 HF 预设开始录音。连续切到下一台。第 5 段录音期间切换到 VHF 预设，再切到下一台。收台后 SQLite 包含 10 条、10 个独立 WAV 和 10 个原始开始时间。前 5 条为 14.250 MHz、USB、5 W、Site A，后 5 条为 145.500 MHz、FM、10 W、Site B。10 个 WAV 全部可解析为 16 kHz、16-bit、单声道 PCM。见[亮色架台录音](screenshots/qso-0.3.0/02-recording-light.png)和[暗色集中复核](screenshots/qso-0.3.0/03-review-dark-narrow.png)。
3. 从第 2 段的「纠正分段」菜单与上一段合并。条数从 10 变为 9，合并后的 WAV 有 296,960 个采样，等于原两段 280,576 与 16,384 之和。原第 1 段的时间及参数保留。
4. 新开一场仅本地会话，录约 3 秒后用 `adb shell am force-stop` 停止调试应用。重新启动返回架台记录，可见原场次和 1 条标记为中断的录音，以及「继续录音」。数据库中的中断标记为 1，恢复 WAV 有 47,104 个采样。前一场的 9 条记录仍在。见[中断后恢复](screenshots/qso-0.3.0/04-recovered-session.png)。
5. 320 dp、1.3 倍字、暗色下检查 Android 可访问性树。录音、输入音量、结束会话、下一台以及复核和纠正入口可识别。下一台及继续录音按钮高度 64 dp。打开常亮后，`dumpsys window` 显示录音窗口持有 `KEEP_SCREEN_ON`，结束录音后 `mHoldScreenWindow=null`。见[窄屏暗色录音](screenshots/qso-0.3.0/05-recording-dark-narrow.png)。

## 实测边界

- Android 使用模拟器音频数据。弱网延迟、请求顺序、模型失败和重试用合成 PCM 和模拟模型验证。真机强光、夜间单手操作、TalkBack 实际朗读、物理麦克风音量和真实在线模型服务待实测。
- 合并会重建完整 WAV，保留前段已复核字段。等待自动处理的片段在处理结束后可操作。已确认记录和已删除音频的片段保留原日志，涉及后段人工修改时提供逐条复核。
- 进程被杀后恢复已写入的音频。处理中断的线上请求可能重新发送，最终草稿仍沿用同一条日志 ID。恢复后的本地录音需要新的手动授权才会送给模型。
- 用户确认后的全屏通联页见[全屏验收记录](qa-cockpit-0.3.0.md)。自动分段由 [#7](https://github.com/CrissMagic/qso-scribe-app/issues/7) 跟踪。
