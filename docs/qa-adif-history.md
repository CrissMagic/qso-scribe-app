# ADIF 导入和本地呼号档案验收

本轮以 `dd5a8f3` 的主线为基准，使用 Flutter 3.44.6 和独立的 Android 16（API 36）x86_64 模拟器 `qso_issue9`。模拟器开启飞行模式，关闭 Wi-Fi 和移动数据，Android 无默认网络。测试文件、设备名称、备注和 SQLite 记录均为合成数据。

## Android 操作和结果

从「日志 → 导入 → 导入 ADIF 日志」通过 Android 系统文件选择器选择 `.adi`。复验可先导入一条 `N0FIX/P` 的合成旧通联，再用下表准备第二个文件。确认前预览显示新增 1 条、疑似重复 3 条、无效 1 条。

| 行 | 合成输入 | 预览结果 |
| --- | --- | --- |
| 1 | `20261217 091500`，`20m`，`14.250` MHz，`SSB/USB`，同原记录 | 库内完全重复，跳过 |
| 2 | 同第 1 行，中文备注有变动 | 疑似重复，可展开比较并选择分别保留 |
| 3 | `20261218 0916`，`40m`，`7.150` MHz，`SSB/USB` | 新增，保留 UTC 分钟精度 |
| 4 | 同第 3 行 | 文件内完全重复，跳过 |
| 5 | `TIME_ON=2560` | UTC 时间无效 |

1. 首次预览时点取消。SQLite 原记录的所有列均保持一致，日志仍为 1 条。 [首次预览](screenshots/adif-history/02-preview.png)
2. 再次预览，展开第 2 行，对照中文备注与设备，勾选「作为另一条通联导入」并确认。日志增加到 3 条，原记录的所有列保持一致，`logbook_uploads` 没有新增行。 [冲突比较](screenshots/adif-history/04-conflict.png)
3. 再选同一文件。预览新增 0 条、疑似重复 4 条、无效 1 条，确认按钮禁用。SQLite 日志及上传表与上一步一致。 [重导预览](screenshots/adif-history/06-reimport.png)
4. 强制停止应用后重新打开。从已有通联打开档案，排除当前正在查看的记录。从手输表单输入 `N0FIX/P` 和频率 `7.222` MHz，档案显示上次通联为 `2026-12-18 09:16 UTC`（分钟精度），历次波段为 40m、20m，并显示本台设备 `FIELD-TX`、对方设备 `FIELD-RX` 和中文备注。返回表单后呼号和频率仍是原输入，日志及上传表保持一致。 [已有呼号的档案](screenshots/adif-history/08-prefilled-history.png) · [手输呼号的档案](screenshots/adif-history/08-history-after-restart.png) · [返回本次表单](screenshots/adif-history/09-back-to-form.png)

双 ABI（arm64-v8a、x86_64）调试 APK 的 SHA-256 为 `aaf5e308ca4f1b38bb7cf4db5ff25b378372cc4ce65902ed0aa7d64d19eeade9`。

## 回归与边界

```sh
flutter gen-l10n
flutter analyze
flutter test --no-pub test/adif_import_test.dart test/export_service_test.dart test/local_backup_service_test.dart test/app_database_migration_test.dart test/qso_repository_test.dart test/logbook_upload_repository_test.dart test/logs_import_ui_test.dart test/qso_review_screen_test.dart
flutter test
flutter build apk --debug --target-platform android-arm64,android-x64
```

静态分析无问题，专项回归 53 项、全量 178 项通过。SQLite 测试注入第二条插入失败，核对整个批次回滚。另测预览过期、编辑后重导、已导出状态与既有 QRZ 成功记录保留、备份恢复后的档案与去重、秒级时间与分钟精度、不同波段和模式、中文字符与字节长度，以及缺少 RST 时保留待确认。

导入范围为 UTF-8 文本 ADI，字段映射沿用本地 QSO 模型。界面验收使用合成文件和少量日志。真实台站导出文件、万条日志的性能、ARM64 真机及外部 QRZ 服务留待后续验证。 [ADIF 3.1.7 的 ADI 格式与波段表](https://www.adif.org/317/ADIF_317.htm)
