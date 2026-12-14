# Android 0.2.0+11 验收记录

本记录覆盖开发中的 Android `0.2.0+11`。开发基线是 `3c669dd`，对应正式版 `v0.1.9+10` 和 SQLite v12。新版 SQLite 为 v13。范围见 [路线图 #4](https://github.com/CrissMagic/qso-scribe-app/issues/4)，实现见 [PR #17](https://github.com/CrissMagic/qso-scribe-app/pull/17)。

## 自动化与构建

| 场景 | 回归证据 |
| --- | --- |
| 0.1.9 升级 | `app_database_migration_test.dart` 用真实 SQLite 文件走 v12 → v13，核对旧日志、分段转写和原有设置。旧版日志及 FMO 复核测试一并通过。 |
| 断网和补处理 | `offline_recordings_test.dart` 用可控的离线失败后转成功服务，验证重启后失败仍可见、连续发起共用同一个处理结果、保留原始时间和人工修改。并发保存后，旧处理结果无法覆盖新状态。`qso_capture_notifier_test.dart` 覆盖实时连接失败时回退到本地、已有实时及录后处理。 |
| 中断和恢复 | `offline_recordings_test.dart` 用独立数据库和 WAV 夹具模拟中断，核对 RIFF 数据长度、PCM 帧对齐、时间及状态。零样本和错误头部均留为无可用音频的待确认记录。 |
| 手工录入和复核 | `qso_review_screen_test.dart` 覆盖从首次设置进入、不合法呼号、320 dp 暗色和 1.3 倍字号、待确认保存、来源片段和 QRZ 门禁。`offline_recordings_test.dart` 验证手工日志可确认、搜索并生成 ADIF。已有导入、导出和复核回归一并运行。 |
| 备份和恢复 | `local_backup_service_test.dart` 验证真实文件与数据库跨安装目录往返、转写及音频关联、重复恢复去重、同 ID 本地内容保留、凭据排除、截断与位翻转、路径穿越预检、恢复中途数据库失败回滚。 |

- Windows 使用 Flutter `3.44.6`、Dart `3.12.2` 与 JDK 21。最终实现执行 `flutter analyze` 无问题，`flutter test --reporter expanded` 全量 145 项通过。
- `flutter build apk --debug --target-platform android-arm64,android-x64` 成功。最终实现以相同目标平台增量构建并安装至 Android 15 / API 35 隔离 AVD。调试包信息为 `0.2.0-debug`、构建号 11。最终调试包 SHA-256 为 `602685FA66E2A00C1DC88DF7394E651D793DD918B4509F149C32B147488794E6`。

## 隔离模拟器复验步骤

1. 安装调试包并关闭 AVD 的 Wi-Fi 与移动数据。启动时可从首次设置进入手工录入，也可跳过设置。录后一段音频，选择「稍后复核」。没有模型时，日志显示处理失败，原录音保存在本机。在日志打开该条记录，点击「处理录音」，核对发送给所配置服务的提示。见[离线录音](screenshots/qso-0.2.0/01-offline-recording.png)与[补处理授权](screenshots/qso-0.2.0/02-retry-consent.png)。
2. 勾选「仅本地录音」，录约 6 秒后执行 `adb -s emulator-5560 shell am force-stop com.example.qso_scribe_app.debug`，再启动应用。打开日志中带「录音曾中断」的记录。核对开始时间、待处理状态、音频播放和丢弃入口。用调试包的 `run-as` 读回应用目录中的文件，实际解析为单声道 16-bit PCM WAV，采样率 16 kHz。完整结束和强制停止找回的两个样本分别约 11.90 秒与 6.78 秒。见[中断录音](screenshots/qso-0.2.0/03-recovered-recording.png)。
3. 在 320 dp、暗色、1.3 倍字号和麦克风权限撤销时打开手工录入。输入合成呼号 `K1AUD`、`14.250 MHz`、`USB`、发送 `59`、接收 `57`。时间沿用表单预填值，可通过日期控件修改。保存后按 `K1AUD` 搜索得到一条已确认日志，打开后可看到 QRZ 操作。见[手工录入](screenshots/qso-0.2.0/04-manual-qso-dark.png)与[确认后上传入口](screenshots/qso-0.2.0/05-confirmed-qrz.png)。
4. 打开「设置 → 本地数据管理 → 本地备份与恢复」，创建 `.qsobak` 并通过 Android 文件选择器存入 Downloads。选择同一个 602,663 字节的备份，预检显示 3 条记录、2 份音频。同安装恢复添加 0 条、跳过 3 条。仅对隔离 AVD 的调试包重置合成应用数据后，再次选择该文件。结果添加 3 条、跳过 0 条，两份 WAV 恢复到新批次目录，SHA-256 与备份清单一致。打开恢复后的中断录音，Android 播放器成功开始播放。见[备份预览](screenshots/qso-0.2.0/06-backup-preview.png)与[恢复结果](screenshots/qso-0.2.0/07-backup-restored.png)。
5. 再次开始仅本地录音，以 `adb -s emulator-5560 shell input keyevent KEYCODE_SLEEP` 锁屏，然后唤醒。新条目显示「录音曾中断」。进入该条目选择「丢弃中断的录音」并确认。应用清除了这次新录音和草稿，之前还原的 3 条日志仍在。
6. 复制备份并修改最后一个字节。通过 Android 文件选择器选取该副本。应用提示无法验证备份，停留在文件选择入口，未进入恢复确认。

## 覆盖边界

- 音频恢复依赖设备已经写入的 PCM 样本。进入系统后台时收尾录音，系统停止麦克风或杀进程后的录音可能不完整。实机各厂商锁屏策略、蓝牙设备切换和物理存储耗尽仍需设备覆盖。
- 使用合成数据和模拟服务跑自动化。真实 AI 请求、QRZ 实际上传、签名发布包以及 TalkBack 实机朗读未执行。0.1.9 升级验收使用 v12 SQLite 文件夹具。
- 备份上限 1 GB，清单上限 16 MiB。文件未加密，适合存放在用户选择的私密位置。恢复期间会暂用应用存储，异常退出产生的无引用恢复批次在下次恢复时清理。
