# 通联随记开发入口

## 目录与专题

| 改动方向 | 从这里看起 |
| --- | --- |
| 产品需求与通联流程 | [req.md](req.md) 记录产品范围，以及录音、草稿、复核、保存和导出流程。 |
| 应用启动与界面 | [lib/main.dart](lib/main.dart) 是启动入口，[lib/src/ui/](lib/src/ui/) 放页面与主题。改界面先读 [DESIGN.md](DESIGN.md)，设置和 AI 模型页面的验收步骤见 [design-qa.md](design-qa.md)。 |
| 录音、转写与草稿 | [lib/src/state/app_state.dart](lib/src/state/app_state.dart) 管理 Riverpod 状态，[lib/src/services/](lib/src/services/) 放录音和处理服务，[lib/src/domain/](lib/src/domain/) 放领域模型和服务接口。 |
| 保存、迁移、导入导出与上传 | [lib/src/data/](lib/src/data/) 放 SQLite、Repository 与数据转换逻辑。修改表结构时从 [app_database.dart](lib/src/data/app_database.dart) 和 [迁移测试](test/app_database_migration_test.dart) 对照旧库升级路径。 |
| 本地化 | [lib/l10n/](lib/l10n/) 保存中英文 ARB，[l10n.yaml](l10n.yaml) 定义生成位置。用户可见文案按设计规范同步两份 ARB。 |
| 测试与真实服务诊断 | [test/](test/) 放单元和 Widget 测试。[MiMo 诊断脚本](tool/mimo_asr_smoke.dart) 会调用真实 API，按需单独运行。 |
| Android 与发布 | [android/](android/) 放 Android 工程。按 [README.md](README.md) 配置运行环境和发布版本，版本记录见 [CHANGELOG.md](CHANGELOG.md) 与 [RELEASE_NOTES.md](RELEASE_NOTES.md)。 |

## 协作边界

- 并行任务用独立分支和工作树，保留他人的改动。日常改动通过 PR 检查后合入，推送及发布按当前任务的授权执行。
- 录音、通联日志、API 密钥和 Android 签名材料留在本地或授权的机密存储中。自动化测试使用夹具、临时数据或模拟服务。
- [PR 检查](.github/workflows/pr-checks.yml) 执行静态分析和全量测试。[发布工作流](.github/workflows/release.yml) 由 `v*` 标签触发并生成签名 APK。升级 Flutter 时同步两处 SDK 版本。

## 常用命令

从仓库根目录运行。Flutter 使用发布工作流所锁定的版本，当前为 stable `3.44.6`。

| 命令 | 用途 |
| --- | --- |
| `flutter pub get` | 首次准备依赖，或在 SDK 和依赖变更后重新解析。 |
| `flutter gen-l10n` | 修改 ARB 后重新生成并提交本地化 Dart 文件。 |
| `flutter run` | 在已连接的 Android 真机或模拟器上启动。 |
| `flutter build apk --debug --target-platform android-arm64` | 按需构建本地调试包。 |

改完按影响选一个或多个测试文件。单文件快测的热跑墙钟预算为 30 秒，首次依赖准备和测试编译单独计时。首次测试可能需要下载 SQLite 原生资源。

| 改动方向 | 快测入口 |
| --- | --- |
| 录音与会话状态 | `flutter test --no-pub test/qso_capture_notifier_test.dart` |
| 结构化草稿解析 | `flutter test --no-pub test/qso_structured_draft_parser_test.dart` |
| QSO 保存与回读 | `flutter test --no-pub test/qso_repository_test.dart` |
| SQLite 迁移 | `flutter test --no-pub test/app_database_migration_test.dart` |
| 复核界面 | `flutter test --no-pub test/qso_review_screen_test.dart` |
| 重复呼号及已确认历史 | `flutter test --no-pub test/qso_callsign_review_test.dart` |
| HAM 呼号、收发报告与实时字幕 | `flutter test --no-pub test/ham_transcript_test.dart` |

## 开发约定（oil-dev）

- 快测：依赖就绪后用 `flutter test --no-pub test/{target}.dart`，从上表取对应文件名。
- 重测：`flutter test` 运行全套单元和 Widget 测试。
- 门禁：收尾或合并前集中执行一次 `flutter analyze` 和 `flutter test`，PR 更新由工作流执行同一组检查。
- 高风险：`lib/src/data/`、`lib/src/state/app_state.dart`、`lib/src/services/record_audio_capture_service.dart`、`lib/src/services/ai_provider_clients.dart`、`lib/src/services/app_update_service.dart`、`android/app/src/main/`、`.github/workflows/release.yml`。
- 禁改：`lib/l10n/generated/` 通过 `flutter gen-l10n` 更新。
- 重构建：`android/`、`pubspec.yaml`、`pubspec.lock`、`.github/workflows/release.yml`。涉及原生工程、依赖或发布配置时，收尾按 README 验证对应 Android 构建。
