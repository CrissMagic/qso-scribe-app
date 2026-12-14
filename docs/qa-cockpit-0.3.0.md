# 0.3.0+12 全屏通联验收

横屏三栏依据已确认的原稿快照和聊天演示版实现。Flutter 沿用应用主题和录音状态。默认夜间，只在全屏通联页记忆用户选择的日间或夜间。

## 自动化

| 场景 | 证据 |
| --- | --- |
| 两个计时与方向切换 | `station_session_test.dart` 用可控时钟录第 1 段 42 秒，切台计时归零，再推进 8 秒。核对原始段时间、整场 50 秒和本段 8 秒。`qso_cockpit_test.dart` 用 844 × 360 dp、1.3 倍字号和长预设名核对两处计时、电平位置、完整计数、结束确认、系统返回和重新进入。 |
| 夜间默认与手动日间 | 正常页使用日间主题时首次打开仍为夜间。日间选择写入本地，退出并重开后保留。系统返回触发显示恢复，录音开始时间与结束调用数保持独立。 |
| 说话方、逐句时间与回看 | `qwen_realtime_speech_provider_test.dart` 通过本地 WebSocket 发送语音起点、临时句和稳定句。稳定句延用同一语音起点，缺少语音边界的句子无显示时间戳。`qso_cockpit_test.dart` 验证临时句切换、回看暂停及手动回到最新。转接事件依据 [Qwen ASR 的服务端事件说明](https://www.alibabacloud.com/help/en/model-studio/qwen-asr-realtime-server-events)。 |
| 连续 10 段和迟到结果 | 同一个录音源写入十个不同的 PCM 标识。模拟连接以倒序关闭，旧段结尾出现在各自原始日志。核对唯一音频、原频率、人工呼号保护、发起请求的顺序及失败重试。仅本地架台请求实时模式时连接数仍保持不变。 |
| 静态检查与构建 | Flutter 3.44.6、JDK 21。静态分析无问题，Flutter 全量 154 项通过，Android ARM64 和 x86-64 调试构建成功。调试 APK SHA-256 为 `3F4D85A6A5A007BA4202761328BE78EECD201203484D7ABCAC23CDA5E021C35B`。 |

## Android 隔离模拟器

- Android 16 / API 36，系统为日间。普通记录页以「仅本地录音」开始并打开驾驶舱，核对默认夜间。通过模拟加速度把横屏从 `ROTATION_90` 换到 `ROTATION_270`，随后用系统返回恢复竖屏和系统栏，普通页仍录音，显示 00:53。另开录音后重入，驾驶舱保留明确选择的日间。见[夜间与本地录音](screenshots/qso-0.3.0-cockpit/01-night-local.png)和[日间与本地录音](screenshots/qso-0.3.0-cockpit/02-daylight-local.png)。
- 实时验收通过独立调试入口把现有 Qwen 客户端接到仅限本机的 WebSocket 夹具。模拟器的麦克风流确实传给夹具，句子、呼号和响应时序由夹具生成。见[实时单条通联](screenshots/qso-0.3.0-cockpit/03-live-single.png)。
- 在 844 × 360 dp、1.3 倍字号及长预设名下开启架台实时转写。第一处切台在 42.038 秒，第二段在 8.121 秒时切到下一台。夹具收到前两段约 41.984 秒和 8.064 秒的 PCM。第一段最后一句在第二段接入后才返回，仍关联第一段 WAV。另一次复拍同时显示整场 00:50、本段 00:08。见[稳定句和正在识别的语句](screenshots/qso-0.3.0-cockpit/04-station-live.png)与[切台后的计时和新转写](screenshots/qso-0.3.0-cockpit/05-after-next.png)。
- 共按 9 次「下一台」，第 10 段录音中执行 `am force-stop`。重开后读取 SQLite，确认 10 条、10 个独立 WAV，前 9 条保留各自的夹具呼号，第 10 条保留已写入的转写并标记中断。退出驾驶舱和取消结束弹窗均保留会话；确认结束才收台。见[恢复的 10 条记录](screenshots/qso-0.3.0-cockpit/06-recovered-session.png)和[结束确认](screenshots/qso-0.3.0-cockpit/07-end-confirm.png)。
- 换回普通调试 APK，断网并清除本地夹具转发。简体中文、844 × 360 dp、1.3 倍字号下打开实时记录。未配置实时模型时界面提示检查模型和网络，同时显示录音、电平和清晰可达的结束按钮。见[短横屏中文异常状态](screenshots/qso-0.3.0-cockpit/08-chinese-unavailable.png)。

## 覆盖边界

- 真机日光、夜间、物理麦克风、实际 TalkBack 朗读和外部付费模型服务待实测。模拟器使用合成通联内容，输入电平来自录音流。
- 模型连接中只暂存有限 PCM。丢帧导致语音时间依据不足时省略该句时间，保留完整本地录音供补处理。遇到失联会显示识别不可用，实时架台在下一段建立独立连接。
- 用户授权「自动云端处理」后仍需单独开启架台实时转写。全屏入口只切换视图。自动 QSO 分段依旧由 [#7](https://github.com/CrissMagic/qso-scribe-app/issues/7) 跟踪。
