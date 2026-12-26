# 通联随记路线图

开台时顺利接入电台，通联中准确听清对方，收台后只需核对存疑信息。手台直连与 HAM 语音识别是同等优先的两条主线，进度和讨论见[产品路线图总议题 #4](https://github.com/CrissMagic/qso-scribe-app/issues/4)。

## 手台直连与多机型适配

先补齐威诺 VR-N76 的真机证据，再根据实际需求和可取得的测试设备选择其他厂商与机型。每种 Android 手机及版本、手台机型及固件、蓝牙协议或有线接口的组合各占一行。记录构建号、测试环境和复现步骤，每列独立标记真机通过、部分通过、仅模拟或未测。

| 组合 | 配对与权限 | 控制读数 | 接收音频与录音 | 转写 | 中断与恢复 |
| --- | --- | --- | --- | --- | --- |
| VR-N76 · Android 16 模拟器 · Flutter 协议回放 | 模拟器验证权限及空设备界面 | 夹具覆盖 A/B、VFO、换台、读数过期和迟到回复 | 夹具覆盖合成 SBC、WAV 和分段 | 回环字幕夹具通过，真实来话待测 | 夹具覆盖分路断连、手动重连和 WAV 保全 |
| VR-N76 · 真机蓝牙 · 按固件和 Android 版本逐行记录 | 验证系统配对、授权及重连 | 对照手台核对频道、模式、频率、接收侧、读数时效、电量和 RSSI | 麦克风关闭时验证有效来话、回放和长时录音 | 核对接收音频到字幕，另验录后转写 | 切台、HT 占用、退出范围与重新接入 |
| 其他厂商及机型 · 蓝牙或有线分别记录 | 准入后验证接口、授权及配对 | 依据只读协议或接口能力验收 | 核对音源、格式、电平及数据归属 | 沿用相同的音频和识别评测 | 拔插或断连、重试及录音保全 |

- 分别显示蓝牙已连接、控制读数可用、检测到有效接收音频和已生成字幕。静默或读数过期时显示未知，保留手动修正和既有日志。通用模拟手台界面用于验证显示。
- 真机准入需有设备、明确的协议和许可、可复现的接入方案及测试授权。先验证只读和接收能力，检查初连、断连重试、切换和异常分支均不会发送 PTT、改频或配置写入命令。存在误发射风险或缺少真机证据时保留实验状态。
- 弱网或无网时持续本地保存录音和时间。恢复网络后按授权重试转写，检查故障提示、识别来源和分段归属。分别报告手台断开、在线识别失联和应用重启的结果。
- N76 连接诊断可按需查看本场读数时效、音频与字幕阶段及中断时间。共享脱敏摘要前先预览。按[两小时长录步骤](docs/qa-background-recording.md#两小时长录复测)记录墙钟时长、音频覆盖和资源数据。

[主线 N76 验收](docs/vrn76-qa.md) · [只读接入 #14](https://github.com/CrissMagic/qso-scribe-app/issues/14) · [真机性能与可靠性 #15](https://github.com/CrissMagic/qso-scribe-app/issues/15)

## 面向 HAM 通联的语音识别与模型微调

1. 固定现用通用语音模型的版本、输入和解码选项，分别记录手机麦克风与手台直收的识别基线。现有 Whisper 通用模型的合成样本结果见[端侧转写验收](docs/qa-offline-asr.md)。
2. 在明确授权且许可覆盖训练的前提下，准备脱敏的通联音频和人工标注。训练集、验证集及独立保留测试集按说话人和通联场次隔离，原录音片段及其增广副本不得跨集合。用户录音不默认用于训练，公开仓库仅使用允许公开的样例。
3. 基于许可允许微调的通用 ASR 模型做 HAM 专项声学与语音识别微调。训练集覆盖接收链路噪声、弱信号、语音重叠和常用通联表达，验证集用于选模。使用同一独立保留集比较通用模型和微调模型，两者分别测原始识别及相同的后处理，单独报告降噪、呼号归一、历史候选和字段整理的贡献。
4. 按设备、连接方式及清晰、弱信号、噪声、插话重叠、中英混读等场景分层报告。核对整串呼号、字母解释法、中文数字、收发 RST 及其方向、频率、Q 简语、设备和天线等术语、QTH 与功率。报告漏识和误填、分段漏切与错切、首条及稳定字幕时延、端侧处理时延和耗电，并附样本数和测量方法。
5. 证据不足时保留来源，支持复听和手工更正。验收模型更新、回退、弱网行为及不同 Android 档位的资源成本，再依据结果决定推广范围。清晰样本整串呼号正确率 ≥98% 是 #7 的验收目标，尚无达标实测。专项模型微调属于待验证方案，当前没有启动训练或采集用户录音。

离线回听可对比原音和本机降噪版，操作与合成语料结果见[弱信号回听验收](docs/qa-weak-signal-replay.md)。

[识别与分段 #7](https://github.com/CrissMagic/qso-scribe-app/issues/7) · [端侧转写与用量 #8](https://github.com/CrissMagic/qso-scribe-app/issues/8) · [性能验收 #15](https://github.com/CrissMagic/qso-scribe-app/issues/15)

## 支撑通联体验

按现场减少操作、误填和漏记的实际效果排序。优先稳定连续录音、一键切台、集中复核、驾驶舱、电台预设与户外操作（[#5](https://github.com/CrissMagic/qso-scribe-app/issues/5)、[#6](https://github.com/CrissMagic/qso-scribe-app/issues/6)）。其次是日志导入、查重、呼号档案、手动同步和 QSL 收发状态（[#9](https://github.com/CrissMagic/qso-scribe-app/issues/9)、[#10](https://github.com/CrissMagic/qso-scribe-app/issues/10)、[#12](https://github.com/CrissMagic/qso-scribe-app/issues/12)）。地图、报告、野外活动、卫星和比赛按现场验证和通用日志基础推进（[#11](https://github.com/CrissMagic/qso-scribe-app/issues/11)、[#13](https://github.com/CrissMagic/qso-scribe-app/issues/13)）。制卡、邮寄和交换由用户自行安排。

所有改动共同验收离线手输、可恢复的本地录音、备份恢复、旧库兼容和隐私授权。自动分段须在手动分段稳定后验证。DX 和传播信息按需显示来源和时效，离线日志可正常使用。

## 交付边界

| 阶段 | 范围 |
| --- | --- |
| 正式发布 | [v0.1.9+10](https://github.com/CrissMagic/qso-scribe-app/releases/tag/v0.1.9%2B10)。 |
| 主线开发基线 | `abdeb06` 含连续通联、端侧录后转写、ADIF 导入与查重、QRZ 批量上传、地图报告及 POTA/SOTA。卫星上下行 [#30](https://github.com/CrissMagic/qso-scribe-app/pull/30)、N76 修正 [#31](https://github.com/CrissMagic/qso-scribe-app/pull/31)、模型配置 [#32](https://github.com/CrissMagic/qso-scribe-app/pull/32)、驾驶舱 [#33](https://github.com/CrissMagic/qso-scribe-app/pull/33) 和比赛记录 [#34](https://github.com/CrissMagic/qso-scribe-app/pull/34) 均已合入。 |
| 本次范围调整 | 按 [#12](https://github.com/CrissMagic/qso-scribe-app/issues/12) 将 QSL 收发状态保留在日志内。[PR #35](https://github.com/CrissMagic/qso-scribe-app/pull/35) 记录对 [#28](https://github.com/CrissMagic/qso-scribe-app/pull/28) 原制卡流程的范围调整。 |
| 待验收 | N76 的真实来话、HT 占用、长时录音和完整的音频到字幕链路，多厂商机型适配，以及分层 HAM 识别基线和微调效果。模拟、部分真机结果及正式发布各自记录。 |

主线使用 SQLite v17。升级保留 v15/v16 日志、已有 QSL 收发状态及 v17 比赛流水号。
