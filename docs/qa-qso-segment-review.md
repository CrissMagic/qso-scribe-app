# #7 录后分段与通联证据复核

## 操作

从日志或架台记录打开带转写的待复核草稿，选择「复核录音分段」。转写有可靠时间时，可试听对应原句。勾选边界拆分，取消勾选合并。「选中建议边界」只改变当前选择，返回可取消，保存后各段仍是待复核草稿。

自动建议限于同一份录音。明确换台，或结束语之后出现有来源的不同呼号，才建议切段。时间缺失、交叠跨越切点、音频无法校验或字段已有人工作出确认时，保留文字证据供复核。用户可把呼号、发送和接收 RST、对方 QTH 及设备的证据带回草稿。冲突值留空，原句随字段显示。

应用后的区间共享原始 WAV，时间戳仍以原录音为基准。新段的通联时间由用户核对填写。共享录音按组保留，可从本地数据管理统一清理。

## 验收

- 基线为 `dd5a8f3`。Flutter 3.44.6 下 `flutter analyze` 无问题，全量 `flutter test` 通过 176 项。分段回归覆盖时间缺失和交叠、绑定原音频范围、过期提交、拆分后回读和合并、编辑保护、冲突出处回读及备份恢复共享路径。
- `flutter build apk --debug --no-pub --target-platform android-arm64,android-x64` 通过。构建使用已缓存的官方 Flutter 引擎和 SQLite 原生依赖。
- 在独立 Android 16 x86_64 模拟器 `qso_segment_review` 断网验收。使用由合成语音生成的 23.640 秒 WAV 和已标注的转写。试听原句，选建议后返回保持 4 条日志，保存后变为 5 条。新段分别为 BV2ABC（发 59／收 57）与 W1XYZ（发 56／收 58），14.096 秒切点写入同一音频路径。另一条手动录音保留原记录。
- 结束进程并重开后，撤销已保存的边界，日志回到 4 条。合并保留原记录 ID、录音时间、转写和 WAV SHA-256（`ecd35e3a…830bd5`）。无时间的草稿可读原句，入口省略片段播放器和保存边界动作。切换简体中文后，从记录页开始和结束一次离线录音、选择稍后复核，新增待处理草稿保留原始录音时间及 159,788 字节 WAV。

[分段建议和试听入口](screenshots/qso-segment-review/01-suggestions.png) · [拆分后独立日志](screenshots/qso-segment-review/02-logs.png) · [简体中文无时间证据](screenshots/qso-segment-review/03-untimed-zh.png)

## 独立评测

```sh
flutter test --no-pub --reporter expanded tool/qso_segment_eval_test.dart
flutter test --no-pub --reporter expanded --dart-define=QSO_EVAL_CASES=tool/fixtures/qso_segment_denoise_eval.json tool/qso_segment_eval_test.dart
```

可用 `--dart-define=QSO_EVAL_CASES=…` 指定独立标注集，用 `--dart-define=QSO_EVAL_REPORT=…` 保存 JSON。每个样本标注分层、自台呼号、各通联的起始语句和人工答案，语句可附录音起止毫秒。字段组按人工边界评分，切段提议单独统计。整串正确率使用完整呼号精确匹配。空值计入漏识，错误的非空值或无标注时的填值计入误填。缺失边界与多余边界分别报告。

### 合成对话标注结果

| 分层 | 呼号整串正确 | 呼号漏识／误填 | 发送 RST 正确 | 接收 RST 正确 | QTH 正确 | 电台／天线／功率正确 | 切点漏报／多报 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 清晰 | 3/3 | 0／0 | 3/3 | 3/3 | 1/1 | 1/1、1/1、1/1 | 0／0（1 个切点） |
| 弱信号 | 0/2 | 2／0 | 0/1 | 0/2 | — | — | 0／0（0 个切点） |
| 重叠 | 3/3 | 0／0 | 3/3 | 3/3 | — | — | 1／0（1 个切点） |
| 中英混读 | 3/3 | 0／0 | 3/3 | 2/3 | 2/3 | 1/1、—、— | 0／0（1 个切点） |

其余字段误填均为 0。重叠样本的漏报来自跨切点的语音时间窗。弱信号层用重复证据排序时找回 1 个呼号，历史候选实验补入 1 个错误呼号。两种排序仅用于评测。应用保留人工选择。

### 端侧降噪对照

同一条合成英语口述，加固定种子 7 的均匀白噪声。采样为单声道 16 kHz PCM16，前置 600 ms，逐样本加上 −6100 至 6100 的噪声并限制在 PCM16 范围。一份送入原有端侧 Whisper tiny Q5_1，另一份经过 FFmpeg `asendcmd=0.0 afftdn sn start,asendcmd=0.5 afftdn sn stop,afftdn=nr=16` 后送入同一模型。两份已保存的转写相同，整串呼号均 0/1，两个方向的 RST 和 QTH 均待人工核对。本组未观察到字段识别获益。合成语音为 Microsoft Zira Desktop（速率 −2），口述内容如下。

> I worked Bravo Victor Two Alpha Bravo Charlie. I sent five nine. This is Bravo Victor Two Alpha Bravo Charlie. You are five seven. My Q T H is Taipei.

## 尚待验证

当前证据来自手写的合成对话、合成语音和模拟器。真实通联各分层仍缺经过授权、脱敏和独立人工标注的语料，清晰真实通联整串呼号 ≥98% 尚待验证。需要用真实弱信号、重叠语音及不同电台设备补做采样，再评估降噪、重复呼号和历史候选的适用范围。
