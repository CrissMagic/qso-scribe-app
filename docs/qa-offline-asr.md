# Android 端侧录后转写

在「设置 → 端侧转写」下载或导入 `ggml-tiny-q5_1.bin`，开启「使用端侧转写」。也可以从「记录 → 本地录后」进入模型设置。录音完成后，在单条日志或架台会话的对应段打开复核，点击「在本机转写」。原始转写和时间片段保存在该条日志中。使用「用转写补记」生成可编辑字段，或直接填写日志字段。

「仅录音」仍可只保存 WAV，云端录后及实时转写沿用原来的选择和授权。本地录后不会调用云端转写或整理。识别失败保留该条录音，安装、校验或更换模型后可重试。模型删除只移除权重。明确选择在确认后删除原始音频的用户设置仍会生效。

## 引擎和模型

- CPU 推理使用 [whisper.cpp v1.9.6](https://github.com/ggml-org/whisper.cpp/releases/tag/v1.9.6)，CMake 固定到 `96ec4d9823e9d0211944172da35f9f29134af990`。APK 随引擎包含 [MIT 许可](../android/app/src/main/assets/third_party/whisper.cpp-LICENSE.txt)。首次 Android 构建需要获取该固定上游源码。
- [OpenAI Whisper 多语言 tiny](https://github.com/openai/whisper/blob/main/model-card.md) 覆盖普通话和英语。应用选用 [whisper.cpp 官方转换的 Q5_1](https://huggingface.co/ggerganov/whisper.cpp/blob/c521a4b02f422512d734391fdf08bb08c0862f68/ggml-tiny-q5_1.bin)，以较低存储和内存占用换取准确率。更大的模型通常对弱信号、专业词和呼号更稳，但其下载和计算成本更高。模型及代码采用 MIT 许可，再分发时需保留相应版权和许可声明。应用和 Git 均不附带权重。[模型许可](https://github.com/openai/whisper/blob/main/LICENSE)
- [固定模型文件下载](https://huggingface.co/ggerganov/whisper.cpp/resolve/c521a4b02f422512d734391fdf08bb08c0862f68/ggml-tiny-q5_1.bin)为 32,152,673 字节（30.7 MiB）。SHA-256 为 `818710568da3ca15689e31a743197b520007872ff9576237bda97bd1b469c3d7`，与上游 Git LFS 指针一致。下载和文件导入均先写入临时文件，再校验大小与哈希后原子安装。推理前重新校验，安装文件放在应用私有且不参与自动备份的目录。失败或取消时保留原有可用模型，重试从头传输。

需要 64 位 Android（arm64-v8a 或 x86_64，最低 API 24）和建议 2 GB 以上系统内存。只处理应用的 16 kHz 单声道 PCM WAV。每条录音最长两小时，原生工作线程按最多 25 秒读取和识别，最多使用 4 个 CPU 线程。连续窗口之间可能截断单词，语言由模型逐窗口检测，混读、长静默、串台、呼号和 RST 仍需人工复核。应用退出后可从原录音重新发起。此模式不提供实时字幕。
