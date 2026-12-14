# Android 端侧录后转写

在「设置 → 端侧转写」下载或导入 `ggml-tiny-q5_1.bin`，开启「使用端侧转写」。也可以从「记录 → 本地录后」进入模型设置。录音完成后，在单条日志或架台会话的对应段打开复核，点击「在本机转写」。原始转写和时间片段保存在该条日志中。使用「用转写补记」生成可编辑字段，或直接填写日志字段。

「仅录音」仍可只保存 WAV，云端录后及实时转写沿用原来的选择和授权。本地录后不会调用云端转写或整理。识别失败保留该条录音，安装、校验或更换模型后可重试。模型删除只移除权重。明确选择在确认后删除原始音频的用户设置仍会生效。

## 引擎和模型

- CPU 推理使用 [whisper.cpp v1.9.6](https://github.com/ggml-org/whisper.cpp/releases/tag/v1.9.6)，CMake 固定到 `96ec4d9823e9d0211944172da35f9f29134af990`。APK 随引擎包含 [MIT 许可](../android/app/src/main/assets/third_party/whisper.cpp-LICENSE.txt)。首次 Android 构建需要获取该固定上游源码。
- [OpenAI Whisper 多语言 tiny](https://github.com/openai/whisper/blob/main/model-card.md) 覆盖普通话和英语。应用选用 [whisper.cpp 官方转换的 Q5_1](https://huggingface.co/ggerganov/whisper.cpp/blob/c521a4b02f422512d734391fdf08bb08c0862f68/ggml-tiny-q5_1.bin)，以较低存储和内存占用换取准确率。更大的模型通常对弱信号、专业词和呼号更稳，但其下载和计算成本更高。模型及代码采用 MIT 许可，再分发时需保留相应版权和许可声明。应用和 Git 均不附带权重。[模型许可](https://github.com/openai/whisper/blob/main/LICENSE)
- [固定模型文件下载](https://huggingface.co/ggerganov/whisper.cpp/resolve/c521a4b02f422512d734391fdf08bb08c0862f68/ggml-tiny-q5_1.bin)为 32,152,673 字节（30.7 MiB）。SHA-256 为 `818710568da3ca15689e31a743197b520007872ff9576237bda97bd1b469c3d7`，与上游 Git LFS 指针一致。下载和文件导入均先写入临时文件，再校验大小与哈希后原子安装。推理前重新校验，安装文件放在应用私有且不参与自动备份的目录。失败或取消时保留原有可用模型，重试从头传输。

需要 64 位 Android（arm64-v8a 或 x86_64，最低 API 24）和建议 2 GB 以上系统内存。只处理应用的 16 kHz 单声道 PCM WAV。每条录音最长两小时，原生工作线程按最多 25 秒读取和识别，最多使用 4 个 CPU 线程。连续窗口之间可能截断单词，语言由模型逐窗口检测，混读、长静默、串台、呼号和 RST 仍需人工复核。应用退出后可从原录音重新发起。此模式不提供实时字幕。

## Android 离线实测

独立 Pixel 6 设备配置的 AVD，Android 16 / API 36，系统报告 `sdk_gphone64_x86_64`，分配 4 GiB RAM，宿主 CPU 为 i5-13600KF。应用为 `0.3.0-debug`、构建号 12。合成测试原文由 Windows Microsoft Huihui Desktop 和 Zira Desktop 分别合成，再用 `ffmpeg -ac 1 -ar 16000 -c:a pcm_s16le` 统一格式。先用应用录制一条单录音和同一架台会话的两个分段，再通过 `adb push` 和 `adb shell run-as … cp` 将合成 WAV 放入对应的原录音路径。数据库中的录音引用和日志归属由应用创建，转写文字由 Android 内的模型生成。

先导入 4 字节的损坏文件并收到校验失败提示，再导入与上游 SHA-256 一致的 32,152,673 字节模型，使用应用的「校验模型」及设备上的 `sha256sum` 确认。启用飞行模式，关闭 Wi-Fi 和移动数据，系统报告 `Active default network: none`。在该网络状态下录音、转写、复核和重查。使用量表的记录数为 0。[拒绝损坏模型](screenshots/offline-asr/01-invalid-model.png) · [离线模型状态](screenshots/offline-asr/02-verified-offline.png)

| 录音 | 合成语音原文 | 音频时长 | 从点击转写到 SQLite 写回 | 识别偏差与复核 |
| --- | --- | ---: | ---: | --- |
| 中文单条 | 刚才和 B G 四 A B C 通联，频率十四点二七零兆赫，USB，我给五九，收到五七。 | 9.641 秒 | 20.29 秒 | 呼号及 RST 正确。「兆赫」被识别为「照顾」，频率没有自动填入。手工补齐 14.270 MHz，把接收 RST 改为 58 后确认。 |
| 英文第 2 段 | I worked Kilo One Alpha Bravo Charlie. Frequency fourteen point two seven zero megahertz. U S B. I sent five nine and received five seven. | 11.868 秒 | 21.25 秒 | 频率、模式和 RST 正确。呼号语音被识别成 `Kilo 1/L for Bravo Charlie`，补记保留呼号为空，手工填入 K1ABC 后确认。 |

中文转写原文：

```text
刚才和BG4ABC通联
頻率14.270照顾
USB
我给59收到57
```

英文转写原文：

```text
I worked Kilo 1/L for Bravo Charlie.
Frequency 14.270 MHz
USB
I sent 59 and received 57
```

中文样本通过「用转写补记」进入复核，补齐频率、修改接收 RST 并确认。强制停止后重开，搜索 BG4ABC 只返回该条已确认记录，频率为 14.270 MHz，发送和接收 RST 为 59/58。[中文原文](screenshots/offline-asr/03-chinese-raw.png) · [人工复核](screenshots/offline-asr/04-chinese-review.png) · [重启后重查](screenshots/offline-asr/05-chinese-reopened.png)

英语分段首次处理时临时移走已校验模型，应用提示安装模型，录音和条目保留。恢复同一文件后保持断网重试，通过「用转写补记」校正呼号并确认。SQLite 核对三个条目的 ID、时间、音频路径和 SHA-256 全部保持一致，第 1 段整行保持原样，第 2 段的转写时间片段只关联原第 2 段。中文单条、英文第 2 段分别保存了 4 个时间片段，覆盖 0–8.96 秒和 0–11.12 秒。[英文原文](screenshots/offline-asr/07-english-raw.png) · [会话复核结果](screenshots/offline-asr/08-station-review.png)

## 构建和回归

```sh
flutter pub get
flutter gen-l10n
flutter analyze
flutter test
cd android
gradlew.bat --offline "-Ptarget-platform=android-arm64,android-x64" "-Ptarget=lib/main.dart" :app:assembleDebug
adb -s emulator-5556 shell cmd connectivity airplane-mode enable
adb -s emulator-5556 shell svc wifi disable
adb -s emulator-5556 shell svc data disable
adb -s emulator-5556 shell dumpsys connectivity
```

Flutter 3.44.6 静态分析通过，全量 164 项测试通过。Android 构建使用 JDK 21、NDK 28.2.13676358、CMake 3.22.1 和本机已校验的 Flutter 引擎 Maven 缓存。首次 CMake 配置从固定提交获取 whisper.cpp。双 ABI 调试包约 135 MiB，其中 arm64-v8a 和 x86_64 的引擎分别约为 4.96 MiB 和 4.89 MiB，两个 ELF 均通过 `llvm-readelf -lW` 检查到 16 KiB 加载段对齐。模型另占 30.7 MiB。最终调试包 SHA-256 为 `bfd8fbf2238559ed52ab763431def228801265e59295ae2710e90a00c76d527c`。没有调用付费供应商。

已在 x86_64 AVD 实测文件导入、校验、模型缺失、重试及双语推理。arm64 已构建，实机速度、耗电、长录音、存储耗尽和电台噪声的识别效果尚未实测。导入文件经过固定 SHA-256 校验，本次离线验收通过文件导入准备模型，无法据此确认应用内公网下载的可达性。
