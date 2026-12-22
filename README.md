# <img src="./android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png" width="32" align="middle" alt="通联随记应用图标"> 通联随记

QSO Scribe 是 Android 上的业余无线电（HAM）日志助手。录下通联并转写成 QSO 草稿，复核呼号、频率和收发信号报告（RST）后保存。

**[下载 Android APK](https://github.com/CrissMagic/qso-scribe-app/releases/latest)** · [第一次记录](#第一次记录) · [English](./README_EN.md)

**正式版 0.1.9**（构建号 10）使用手机麦克风录音。主线的 VR-N76 直收、后台记录、端侧录后转写和 QSL 状态尚未发布。

<a href="./docs/screenshots/qso-0.3.0-cockpit/09-chinese-night-before-next.png"><img src="./docs/screenshots/qso-0.3.0-cockpit/09-chinese-night-before-next.png" width="844" alt="开发版全屏通联第 1 段，14.250 MHz、USB，录音中，含模拟实时字幕和集中复核按钮"></a>

开发版驾驶舱，使用 Android 模拟器麦克风和模拟字幕。[验收记录](./docs/qa-cockpit-0.3.0.md)

画面中的第 1 段为 **14.250 MHz · USB**。模拟字幕写着发送 **59**、接收 **57**，并标出「说话方未确认」。录完可进入「集中复核」，核对呼号及收发报告再确认入日志。

## 第一次记录

1. 在[发行页](https://github.com/CrissMagic/qso-scribe-app/releases/latest)展开 **Assets**，下载并安装 `.apk`。打开应用，在「初始设置」选择「录后转写」并填写本台呼号。
2. 在「设置 → AI 模型」添加供应商和模型，填写所需的 API Key，再分别为「录后转写」和「QSO 整理」分配模型。
3. 在「记录」页点「开始记录」，授予麦克风权限。通联结束后点「结束记录」，录音交给已配置的服务转写。
4. 选择「现在复核」或「稍后复核」。核对呼号、时间、波段、频率、模式和收发 RST。有疑问时对照来源片段或复听录音。保存后可从「日志」重开或导出。

已有录音或转写文本可从「日志 → 导入」开始。已安装的用户可在「设置 → 软件更新」检查新版。

## 主线开发版

<img src="./assets/readme/workflow.svg" width="520" alt="VR-N76 蓝牙直收或手机麦克风输入，录音并转写，手台来话归属不明时留空呼号与 RST，经人工复核后确认并保存日志">

- **VR-N76 蓝牙直收** · 在 Android 配对并授权蓝牙，在「记录」或全屏通联的蓝牙面板选手台，再点「连接并记录」。开始后可旁听频道来话。[接入范围](./docs/vrn76-qa.md)
- **收发归属** · 证据不足的来话标为「归属待确认」。「本台发射」只记状态和时间。直收音频没有可确认的本台发射语音，应用也不向手台回传语音。[归属规则](./docs/qa-radio-speaker-attribution.md)
- **后台记录** · 在可见页面起录后可切应用或锁屏。开启通知后，可从通知返回或「结束并保存」。[后台记录与恢复](./docs/qa-background-recording.md)

<details>
<summary>真机兼容与中断恢复</summary>

真实来话、固件差异、长时录音、锁屏策略及与威诺 HT 并用仍待真机验证。断连或系统停止后，可尝试恢复已写入的录音。

</details>

## 转写与隐私

- **端侧录后（开发版）** · 在 64 位 Android（ARM64 或 x86-64）安装可选模型后，录完在复核页点「在本机转写」。音频和转写留在设备上。[模型安装与实测](./docs/qa-offline-asr.md)
- **云端实时** · 需要联网、可用的 Qwen 实时语音模型和供应商凭据。
- **发送给供应商的数据** · 云端转写发送录音，在线 QSO 整理发送转写及相关电台资料。

<details>
<summary>连接授权与本地存储</summary>

N76 实时转写前先「仅连接」，再授权本次连接使用云端。重连需重新授权。架台场次需启用实时并允许该场使用云端。

日志和原始转写存放在本机。设置中可选择保留或删除原始音频。API Key 存在本机，随对应请求用于鉴权。

</details>

通用模型识别呼号和 RST 时可能出错，请在保存前复核。面向 HAM 通联的专项微调仍在[路线图](./ROADMAP.md)，尚未启动训练或采集用户录音。

## 日志交换

- 「日志 → 导出」提供 **ADIF、CSV 和原始转写文本**。旧版 FMO 中继记录可导出 CSV 或原始转写文本。
- **QRZ 上传**由用户发起。填写 QRZ Logbook API Key 后，从已确认或已导出的通联记录发起，所选日志和密钥会发往 QRZ。FMO 中继记录不支持 QRZ 上传。
- **QSL 收发状态（开发版）** · 只记录寄出、收到及各自的待确认状态，可清除。制卡、邮寄和交换由操作者安排。

## 从源码运行

准备 Flutter **3.44.6**、Android SDK、JDK 21 和 Android 真机或模拟器。

```bash
flutter pub get
flutter gen-l10n
flutter analyze
flutter test
flutter run
```

本地 ARM64 调试 APK 使用 `flutter build apk --debug --target-platform android-arm64`。正式 APK 由 [GitHub Actions](./.github/workflows/release.yml) 签名构建，发布标签去掉 `v` 后须与 `pubspec.yaml` 版本一致。

[需求与流程](./req.md) · [设计规范](./DESIGN.md) · [路线图](./ROADMAP.md) · [更新日志](./CHANGELOG.md) · [发布说明](./RELEASE_NOTES.md)

## 开源许可

作者呼号 **BH8HGF**。项目采用 [Apache License 2.0](./LICENSE)。
