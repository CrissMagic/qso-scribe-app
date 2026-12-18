# QRZ 批量上传验收

## 平台接入核对

核对日期为 2026-12-18。

| 平台 | 接入、认证和方向 |
| --- | --- |
| QRZ | 已接入发往 QRZ 的单条和批量操作。QRZ 用户接入页要求日志簿拥有者具备 XML 或更高等级订阅，用户从对应日志簿取得专用访问密钥。批量依次通过 HTTPS `INSERT` 发送单条 ADIF。QRZ 也提供 `FETCH` 读取接口，本次界面仅提供上传。请求省略 `REPLACE`，以保留站点的已有记录。[开发指南](https://docs.qrz.com/development/logbook-api/)、[日志簿 API 访问资格](https://www.qrz.com/docs/logbook30/api) |
| LoTW | 上传需用 TQSL 或 TrustedQSL 结合呼号证书和台站位置签名，发送由签名认证的 `.tq8`。下载 QSO/QSL 是独立的 ADIF 查询，使用 LoTW 账号和密码。应用保留已有 TQSL 说明，直接集成待验证。[上传与签名](https://lotw.arrl.org/lotw-help/developer-submit-qsos/)、[查询 ADIF](https://lotw.arrl.org/lotw-help/developer-query-qsos-qsls/) |
| Club Log | `putlogs.php` 接收批量 ADIF 文件，`realtime.php` 处理实时单条提交。接入需要开发者 API Key 及用户账号认证，用户以注册邮箱和可撤销的应用专用密码认证。官方客户端提供 ADIF 下载，第三方下载权限和逐条结果关联仍待验证。[批量与实时限制](https://clublog.freshdesk.com/support/solutions/articles/3000023706-excessive-api-usage)、[应用密码](https://clublog.freshdesk.com/support/solutions/articles/3000057171-what-are-application-passwords-)、[官方客户端](https://play.google.com/store/apps/details?id=org.clublog.mobile) |
| eQSL | `ImportADIF` 接收单条或批量 ADIF，HTTPS 表单使用 `EQSL_USER` 和 `EQSL_PSWD`，多台站账号可用 QTH 昵称路由。下载区分已发送的 OutBox 和收到的 InBox，后者是对方发送的 QSL。账号路由、回执和重复行为待验证。[日志软件接口](https://www.eqsl.cc/qslcard/Programming.cfm)、[上传规范](https://www.eqsl.cc/qslcard/ImportADIF.txt) |

## 可复现步骤

使用 Flutter 3.44.6 和一次性 Android 模拟器。模拟器开启飞行模式，关闭 Wi-Fi 和移动数据。验收启动入口使用独立的 SQLite 文件和进程内 HTTP 模拟响应。

```sh
flutter pub get
flutter analyze
flutter test --no-pub --concurrency=1 test/logbook_upload_repository_test.dart test/qrz_batch_screen_test.dart test/adif_import_test.dart test/qso_review_screen_test.dart test/local_backup_service_test.dart
flutter test --concurrency=1
flutter build apk --debug --target-platform android-arm64,android-x64
flutter run --debug -d <模拟器序列号> -t tool/qrz_batch_qa.dart
```

1. 从「日志 → 上传到 QRZ」打开选择页。验证选择全部时只勾选三条已确认日志，待确认行仍显示原因。日志页的筛选与搜索决定进入批量选择的范围。
2. 进入预览并展开条目，核对 UTC 时间与发送的 ADIF。取消并回到选择页，然后重新预览并确认。确认后依次显示上传成功、明确拒绝和结果未知。
3. 选择「预览并重试失败项」。确认预览只包含被拒绝的条目。重新选择日志时，成功和未知结果仍不可勾选，关闭再打开应用后状态保留。
4. 清空一次性模拟器中的测试应用数据重新开始。确认后在当前条目发送中点击「发送完当前条目后停止」。当前条目保留结果，后续尚未开始的条目显示未发送。将宽度调整为 320 dp、字体调至 1.3 倍并切换明暗与中英文，检查选择、预览和主要按钮。
5. 专项测试覆盖旧版待处理和拒绝记录、备份隐私、ADIF 导入、分段共享录音、本地修改、失效日志、并发与进程重开，以及超时后延迟到达的响应。

确认时会逐条重新读取本地日志和同步记录。已确认的上传在 SQLite 中保存目标平台和时间，本地 ADIF 内容发生变化时保留上次同步时间，并显示「本地记录已修改」。响应不明或进程被中断时，请在 QRZ 网站核对。录音、转写、凭据和站点的原始错误响应不进入上传诊断。

## 验收结果

- Flutter 3.44.6 静态分析无问题，专项 35 项、全量 208 项通过。
- 使用 JDK 21、NDK 28.2.13676358 和 CMake 3.22.1 构建 arm64 正常入口调试包与 x86_64 验收包。Windows 本地构建通过 Gradle 的 `assembleDebug` 使用校验过的 SQLite 原生资源与锁定提交的 whisper.cpp 源码缓存。
- API 36 隔离模拟器在飞行模式下逐条显示成功、明确拒绝和未知。英文亮色为 390 dp、1.0 倍字号，中文暗色为 320 dp、1.3 倍字号。失败重试的预览仅包含模拟拒绝的那条日志。强制停止并重新打开应用后，三条同步状态与原始的三条已确认日志仍保留。

| 界面 | 截图 |
| --- | --- |
| 英文亮色 | [ADIF 预览](screenshots/qrz-batch/01-en-light-preview.png) · [逐条结果](screenshots/qrz-batch/02-en-light-results.png) |
| 中文暗色 | [多选与不可用说明](screenshots/qrz-batch/03-zh-dark-selection.png) · [预览和确认](screenshots/qrz-batch/04-zh-dark-preview.png) · [逐条结果](screenshots/qrz-batch/05-zh-dark-results.png) |
