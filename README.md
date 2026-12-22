<img src="./android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png" width="56" alt="通联随记应用图标">

# 通联随记 / QSO Scribe

通联随记是一款 Android 业余无线电日志助手。为每次通联（QSO）手动录音，应用将转写整理成草稿，你只需核对呼号、频率和信号报告（RST）等字段再保存。

**[下载 Android APK](https://github.com/CrissMagic/qso-scribe-app/releases/latest)** · [快速上手](#快速上手) · [English](./README_EN.md)

当前发行版为 **0.1.9**（构建号 10）。在发行页展开 Assets，下载 `.apk` 文件。

## 从录音到日志

开始录音 → 复核并保存 → 查找或导出日志

*Android 模拟器上的未发布开发构建，使用合成数据。日志图为局部截图。*

<p>
<a href="./docs/screenshots/readme/recording.png"><img src="./docs/screenshots/readme/recording.png" width="280" alt="录音页显示录音中的计时和结束记录按钮"></a>
<a href="./docs/screenshots/readme/review.png"><img src="./docs/screenshots/readme/review.png" width="280" alt="QSO 复核页可补齐发送和接收 RST，并选择确认保存或保留待确认"></a>
<a href="./docs/screenshots/readme/logs.png"><img src="./docs/screenshots/readme/logs.png" width="280" alt="暗色日志页有搜索、筛选和导出入口，并显示一条待确认的通联记录"></a>
</p>

## 快速上手

1. 安装 APK，在「初始设置」中选择转写模式并填入自己的呼号。开始录音时授予麦克风权限。
2. 在「设置 → AI 模型」中添加供应商，填写所需的 API Key，再为所选模式分配转写模型。实时转写目前支持 Qwen 实时语音模型。可以另行分配「QSO 整理」模型，未分配时使用本地规则从转写提取字段。
3. 在「记录」页点「开始记录」，通联结束后点「结束记录」。录后转写在结束后处理音频，实时转写在通联时显示文字。
4. 选择「现在复核」或「稍后复核」。复核时检查呼号、时间、波段、频率、模式和收发 RST。低置信度字段会提示核对，有来源片段时可对照原文。确认后可从「日志」查找或导出这条记录。

已有录音或转写文本时，可以从「日志 → 导入」开始。识别结果不完整时，可在复核页手动补齐字段。

开发版支持「设置 → 端侧转写」。安装可选模型后，可在断网时转写已保存的单条录音或架台分段。复核页可直接编辑，也可从转写生成一句话补记。[模型要求与验证](./docs/qa-offline-asr.md)

## 导出和上传

- **ADIF** 用于与其他日志工具交换，**CSV** 可用于表格整理，**原始转写文本** 保留识别结果供查阅。从「日志 → 导出」选择格式和范围。已有的旧版 FMO 中继记录可导出为 CSV 或原始转写文本。
- **QSL 收发状态（开发版）。** 在日志条目中分别记录寄出、收到或各自待确认，也可清除。制卡、邮寄和交换由用户自行安排。
- **QRZ 上传可选。** 在「设置 → 日志网站上传」填写 QRZ Logbook API Key，打开已确认或已导出的通联记录，从复核页手动上传。FMO 中继记录不支持 QRZ 上传。

## 数据存放与联网

日志和原始转写存放在设备的 SQLite 数据库中。「设置」可选择保留原始音频、转写完成后删除，或日志确认后删除。

启用在线转写时，音频发送到所选供应商。使用在线 QSO 整理模型时，转写文本和用于整理的电台资料也会发送到该模型的供应商。API Key 保存在本机并随对应请求用于认证。手动上传时，所选日志和 QRZ API Key 会发往 QRZ。

## 从源码运行

仓库维护 Android 工程。需要 Flutter **3.44.6**（与发行构建一致）、Android SDK、JDK 21 和 Android 模拟器或真机。主要依赖包括 Flutter、Riverpod、sqflite、record、file_picker 和 HTTP 模型客户端。

```bash
flutter pub get
flutter gen-l10n
flutter analyze
flutter test
flutter run
```

构建可在 ARM64 设备上安装的调试 APK：

```bash
flutter build apk --debug --target-platform android-arm64
```

应用可在「设置 → 软件更新」检查 GitHub 发行版并下载 APK。正式 APK 由 GitHub Actions 签名构建。发布标签形如 `v0.1.9+10`，去掉 `v` 后须与 `pubspec.yaml` 的版本一致。参见 [路线图](./ROADMAP.md)、[发布流程](./.github/workflows/release.yml)、[更新日志](./CHANGELOG.md) 和 [发布说明](./RELEASE_NOTES.md)。

## 开源许可

作者呼号 **BH8HGF**。项目采用 [Apache License 2.0](./LICENSE)。
