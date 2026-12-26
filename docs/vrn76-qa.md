# VR-N76 蓝牙直收验收

## 协议与许可

- 威诺产品页确认 VR-N76 支持 Bluetooth、App 编程和蓝牙 APRS。HTCommander 的蓝牙音频功能页另行明确 Android 支持经蓝牙接收、监听并保存 WAV。产品页没有公布音频线协议或手机固件兼容列表。 [威诺产品页](https://www.verotelecom.com/Products/VR-N76-Dual-Band-Handheld-Radio-p2511333.html) · [HTCommander 蓝牙音频](https://ylianst.github.io/HTCommanderSite/features/bluetooth-audio.html)
- 音频走经典蓝牙 RFCOMM 的 BS AOC 服务 `39144315-32fa-40db-85ed-fbfeba2d86e6`。应用在已配对设备上调用 Android 公共 SDP 连接 API。音频套接字仅取输入流，接收 `0x7e` 定界的帧，`0x7d` 后一个字节异或 `0x20`。仅解码接收类型 `00` 和 `03`，`01` 结束一段接收，`02` 和 `09` 分别是 ACK 和发射回送。RFCOMM 提供有序字节流。应用可以重组碎片、拒绝坏帧并在下一定界符恢复，线格式没有序号可供检测或重排完整数据包。 [Android API](https://developer.android.com/reference/android/bluetooth/BluetoothDevice#createInsecureRfcommSocketToServiceRecord(java.util.UUID)) · [HTCommander Android 实现](https://github.com/Ylianst/HTCommander/blob/d01d238dcc478a9700b6d369ca9bdbc4ebbdb0c2/src/android/app/src/main/kotlin/com/meshcentral/htcommander/BluetoothClassicPlugin.kt) · [接收类型](https://github.com/Ylianst/HTCommander/blob/d01d238dcc478a9700b6d369ca9bdbc4ebbdb0c2/src/lib/radio/audio_engine.dart) · [benlink 帧](https://github.com/khusmann/benlink/blob/c4b9d22112402ea193d376f412bc028d1778fdb4/src/benlink/protocol/audio.py)
- SBC 解码使用 HTCommander `d01d238` 的六个 Apache-2.0 Dart 解码和数据表文件，保留原版权头及 Android 包内的许可证。应用只写 16 kHz 单声道 PCM WAV，32 kHz 单声道 SBC 解码后按相邻样本平均降为 16 kHz。保留音频可独立回放。benlink 为 Apache-2.0，用于交叉核对帧与字段，没有引入 Python 依赖。 [HTCommander 解码器](https://github.com/Ylianst/HTCommander/tree/d01d238dcc478a9700b6d369ca9bdbc4ebbdb0c2/src/lib/sbc) · [HTCommander 许可](https://github.com/Ylianst/HTCommander/blob/d01d238dcc478a9700b6d369ca9bdbc4ebbdb0c2/LICENSE) · [benlink 许可](https://github.com/khusmann/benlink/blob/c4b9d22112402ea193d376f412bc028d1778fdb4/LICENSE)
- 控制走经典蓝牙 SPP 服务 `00001101-0000-1000-8000-00805f9b34fb`。Android 先尝试打开 SPP，套接字成功或失败后均尝试打开 BS AOC。两路各自判断连接，读数无需音频、录音或实时转写。应用通过 GAIA 基础组读取设备信息并验证机型，再分别订阅状态、信道、设置和频率模式通知。通知无需应答，有定时查询兜底。Android 的控制输出限于固定白名单。 [HTCommander Android 实现](https://github.com/Ylianst/HTCommander/blob/d01d238dcc478a9700b6d369ca9bdbc4ebbdb0c2/src/android/app/src/main/kotlin/com/meshcentral/htcommander/BluetoothClassicPlugin.kt) · [benlink 控制传输](https://github.com/khusmann/benlink/blob/c4b9d22112402ea193d376f412bc028d1778fdb4/src/benlink/link.py)
- `READ_RF_CH` 的低 30 位 RX Hz 转为 MHz，编号依据设备信息的记忆信道数量。双守候用状态的选中侧、接收标志和可唯一归属的信道 ID 判定当前接收侧。VFO 可显示无记忆信道号的频率。电量先读取类型 4 的百分比，明确收到不支持时按类型 1 读档位。扩展 HT 状态中的 4 位 RF RSSI 显示为 0–15 的相对值。发射、空闲、过期和短状态显示未知。电量约一分钟查询一次，调谐约两秒查询一次。无事务 ID 的超时请求在该套接字上等待旧回包，避免让迟到回复覆盖新的读数，其余命令继续。 [HTCommander 命令参考](https://ylianst.github.io/HTCommanderSite/blogs/radio-command-protocol.html) · [benlink 手台状态](https://github.com/khusmann/benlink/blob/c4b9d22112402ea193d376f412bc028d1778fdb4/src/benlink/protocol/command/status.py) · [benlink 电量](https://github.com/khusmann/benlink/blob/c4b9d22112402ea193d376f412bc028d1778fdb4/src/benlink/protocol/command/power_status.py)

## 横屏与必要操作

- 在驾驶舱内，首次已配对但尚未连接时，点蓝牙、展开设备列表、选自己的设备、点「连接并记录」，共 4 次，系统首次附近设备授权另计。已连接时点开始 1 次，正常通联中 0 次，普通记录点结束 1 次。电台模式结束整场另有确认。断线需主动重连，切段、监听和查看历史均可选。
- 默认只录音。实时文字需要一个带凭据的可用流式模型。先选择「实时转写」，打开蓝牙面板点「仅连接」，再允许本次连接实时转写并开始记录。重连后需重新授权。选择「录后转写」或「本地录后」时保持手台音频在本地。录音中不切换模式。端侧模型供录后复核使用，手机无法下载时可以从电脑保存同一校验值的模型文件，再从「设置 → 端侧转写」导入。
- 新安装默认开启频率、A/B 与双守候、射频信号、电量、连接及音频电平、对方呼号、收到和发出的报告、QTH、设备、天线，共 11 项。信道号、信道名、更新时间默认隐藏，已明确保存的开关优先。设置中的驾驶舱显示可逐项恢复。
- 在 844×360、844×390 和 Android 横屏下检查顶栏已完成、待确认、失败，已有记录时点历史图标打开最近三段。普通记录只在底部显示一次计时，电台模式另有整场计时。左栏核对实际 RX 与选中频率，长按图标行查看完整内容。中栏跟随最新一句，右栏优先核对呼号、收发方向和报告。核对没有实时识别时不展示虚构的对方资料。
- 依次试默认、全开、只留频率与呼号及报告、全关。检查每少一项都释放空间，整组关闭后原文变宽，全关仍见录音状态和结束操作。重启后检查已选项，切换明暗、中英和 1.3 倍字号。极大字或中断告警占位时确认栏内可滚动。断线告警不受显示开关限制。

## 显示样式与转写回看

- 设置 → 驾驶舱 → 手台显示样式。看板为默认。模拟手台默认通用屏，可选按连接型号匹配。切回看板再重启，回到模拟手台应保留上次勾选。未连接、读数过期或未匹配时仍用通用屏。有记录频率时标注来源，手工值保持不变。显示选项不扩展设备接入范围。
- [VR-N76 说明书 §5.3–5.5](https://www.wimo.com/media/akeneo_connector/media_files/V/R/VR_N76_Manual_EN_c9ac.pdf) 说明分屏、主副切换及 VFO。模板按 A/B 排列，选中与 RX 分标，射频格按相对值 0–15 分五档。只渲染数据，无法判定接收侧时不标 RX。读数握手接受已公开的两个 N76 产品代码 `0x0002` 和 `0x0103`，要求设备信息回复成功、长度足够且信道数量有效。匹配模拟屏时另验厂商字段、硬件版本及 VFO／GMRS 标志。N76 表示兼容布局，同协议贴牌不能据此鉴定零售品牌。未按蓝牙名称推断，不发额外型号探测。双守候时复用只读信道请求取得另一侧记忆信道。 [HTCommander 设备信息格式](https://github.com/Ylianst/HTCommander/blob/d01d238dcc478a9700b6d369ca9bdbc4ebbdb0c2/src/lib/radio/radio_models.dart) · [Navi VR-N76 互操作范围](https://github.com/Supermagnum/Navi#cat-radio-plugin)
- 同段录入多句后滑动中栏或点「到最早」。追加三句，再修订末句，确认置底角标仍为 3，阅读位置保持。读到每句末尾消减，超过 99 显示 99+。点「回最新」或手动滑到底应清零并恢复跟随。标识缺失时按段内顺序识别，切段重置。旧段从历史入口查看。切换显示、日夜、开关不应让录音或识别重启。

## 真机最短路径

1. 安装本地标有「通联随记 · N76 测试版」的 APK。在 Android 系统设置配对自己的 VR-N76，允许测试版访问附近设备。系统麦克风开关关闭，并撤销测试版的麦克风应用权限。
   静默复测时从记录页或驾驶舱打开蓝牙面板，选择自己的已配对手台并点「仅连接」。对照频率、信道和电量，确认音频可显示「已连接 · 等待接收音频」。信道号默认隐藏，可在设置的「驾驶舱」中打开。静默时 RSSI 可以为空。
2. 打开记录页右上角驾驶舱，点蓝牙图标，选 VR-N76 后点「连接并记录」。首次需选择设备并授权。连接已建立后，驾驶舱的开始按钮一步启动。记录期间观察计时、连接、音频电平。让另一台电台发一段经授权的明语；连接等待和收到音频应明确区分。打开监听开关复听蓝牙直收。确认麦克风权限仍关闭。
3. 正常通联期间必需点击数为 **0**。连续收听数轮话音，保留同一段和记录状态。需要实时文字时，在记录前通过蓝牙面板为此次连接打开云端实时转写授权，并使用已有模型配置。可用时核对第三栏的呼号、QTH、设备、天线和报告，第二栏可查看原文。示例「我在深圳南山，用 FT-65，原装短天线，给你五九」应显示 FT-65、原装短天线和收到的 59；再补报、更正或插入第二个呼号，核对证据与存疑标识。仅录音时可在收台后用端侧转写。
4. 对照手台的 A/B、记忆信道或 VFO、异频中继 RX、原始名称、电量和接收相对强度。调台和切 A/B，检查 App 随当前读数更新。双守候在另一侧收到话音时核对选中侧和接收侧。试同信道双守候、未命名信道、台内静噪关闭后的空闲状态。手改日志频率，再调手台，手工和已保存字段应保持。切换驾驶舱明暗、语言和大字，检查每个显示开关、全关和重开。紧急告警应一直可见。
5. 在同一台 Android 上分别试 HT 未连接、HT 仅控制、HT 已开音频，再重复直收。若服务被占用，在 HT 释放对应连接后，在本应用主动重连。记录音频和数据两条通道能否同时工作。不要为验证该应用而发射或改手台设置。
6. 现有电台模式中做一次手动切段，让两段各收到一段语音，再关手台蓝牙或将手台移出范围。验证中断提示、已收录 WAV 本地回放、段归属与历史未变。恢复后由操作员点击重新连接，再开始新记录。新段有独立计数，断线前 WAV 仍可从本场记录复核。普通模式点结束后按需打开复核，确认上传和日志确认仍需明确动作。

| Android／连接 | N76 固件 | 权限与配对 | 调谐、电量、RSSI | 音频、转写 | 断连、分段与后台 |
| --- | --- | --- | --- | --- | --- |
| Android 16 x86_64 隔离模拟器 · v33 | 无手台 | 系统权限与空设备界面 | 待接入界面 | 待接入界面 | 平台前台服务与锁屏另行记实 |
| Flutter 协议夹具 · Dart VM | 合成协议回复 | 模拟通道 | 模拟 A/B、VFO、换台、迟到回包、过期、有效零值及缺值 | 合成 SBC、落盘 WAV、回环服务字幕 | 模拟分路断连、手动重连、前后台标记和同时间切段。两小时为推进夹具时钟 |
| VR-N76 真机蓝牙 · 按 Android 机型及固件逐行填写 | 待测 | 待测 | 待测 | 待测 | 待测 |

### 固件差异与最小反馈

记录页或驾驶舱顶部蓝牙 →「VR-N76 蓝牙直收」→「蓝牙连接诊断」。页面区分控制读数、有效 SBC 音频、录音写盘、交给实时服务的 PCM 批次、临时与最终字幕。本场统计保留到下次开始电台录音。各项读数显示最近有效时间和当前可用性。状态及 RSSI 保鲜 4 秒、选中信道及频率 8 秒、电量 2 分钟，设备信息随控制连接更新。实时服务收到了 PCM 批次只代表应用的发送调用成功。

「最近事件」保留最近 48 条连接、读数切换、迟到回包、录音、后台及恢复事件。诊断数据存在内存，进程重启后从头记录。需要反馈时先点「预览脱敏摘要」，核对内容，再自行复制。摘要使用 UTC 时间，包含版本、蓝牙状态、读数时效、数量和固定事件类型。

读数失败或过期时可点「重试读取」，已打开的音频通道和录音继续。静默时等待来话。音频连接关闭后到日志复听保留的 WAV，返回蓝牙面板手动重连。实时转写需要重新授权。SDP 打开失败时检查手台是否开机及系统权限。若确认 HT 占用了该通道，先从 HT 释放，再主动重试。

应用使用公开 Android API 向已配对且被选择的设备请求对应服务。特殊 254/255 状态的短读数无法区分天气和 VFO。同号双守候、短状态包和未上报名称的固件可能缺少接收侧、RSSI 或名称。

## 可复现验证

`test/fixtures/vrn76_audio.dart` 使用生成的 1 kHz 音频。可以在本地生成对应 SBC，预计 SHA-256 为 `d320c4717b44e69709e0dc3bd3e5aa3edb8b383cb8a1c3d43667a61a33597f9d`。

```sh
ffmpeg -f lavfi -i "sine=frequency=1000:sample_rate=32000:duration=0.064" -c:a sbc -b:a 64k -f sbc tone.sbc
flutter test --no-pub test/vrn76_receiver_test.dart test/vrn76_control_test.dart test/vrn76_counterparty_test.dart test/radio_recording_evidence_test.dart test/recording_foreground_test.dart test/qso_cockpit_test.dart
```

测试把 SBC 包装成真实 BS AOC 外层后送入正式接收解码器，覆盖转义边界、分片顺序、CRC、发射回送过滤、断线、重新连接和实际 PCM 电平。WAV 检验并运行段切换、录后复核入口。控制回放使用 benlink 的 GAIA 与回复模型独立序列化的静默读数夹具，以及切台、迟到回复、缺值和有效零值的补充夹具。窄屏测试覆盖连接前打开诊断和复制脱敏摘要。真机兼容表单独填写实测结果。

`test/fixtures/vrn76_speech.sbc` 使用 Microsoft Zira Desktop 合成的 “Radio test”，由 FFmpeg 以 32 kHz 单声道、32 kbps SBC 编码。回放经过正式蓝牙接收及 PCM 录音链路。回环 WebSocket 验证 16 kHz PCM 输入并回送模拟的临时和最终字幕，测试同时核对未授权、录后模式、断线保全和重连清除授权。蓝牙诊断区分连接、解码 PCM、交给实时服务的 PCM 批次，以及临时和最终字幕次数。

实际长录的环境、时长与取证步骤见 [Android 后台记录](qa-background-recording.md#两小时长录复测)。
