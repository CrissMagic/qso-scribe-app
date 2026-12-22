# 录音与转写配置验收

以 PR #31 的 `b80f685` 和 v24 测试包为基线。对照截图来自独立 Android 16 模拟器，画面统一为 1080 × 2400，亮色、英文和默认字号。深色大字另用 320 dp 复验。所有供应商名称、API 密钥和日志数据均为测试夹具。

## 路径与操作数

同一目标的步骤按页面操作计数。选择下拉项计为一步，滚动、键盘动作和 Android 麦克风权限提示不计入。v24 的配置路径按实际显示的控件与原保存校验计数。

| 用户目标 | v24 | 本次 |
| --- | --- | --- |
| 首次只录音 | 3 步。跳过引导、打开本地录音、开始记录。 | 2 步。跳过引导、开始记录。 |
| 从记录页配好 OpenAI 默认录后转写 | 12 步。设置、AI 模型、管理供应商、添加、填名称、填密钥、保存、返回、工作流模型、选语音模型、选整理模型、保存。 | 5 步。选云端录后、配置转写、选服务、填密钥、保存，回原页签。 |
| 已完成配置后继续录音 | 1 步。保留现有录后选择并开始记录。 | 1 步。覆盖升级后沿用选择、服务与模型，显示已配置且未验证。 |
| 缺少本机模型时从记录页补齐 | 进入本机录后、打开设置、下载或导入、返回。 | 进入本机录后、配置转写、下载或导入、返回。入口直接显示可用状态和下一步，复核页仍可按需转写。 |

## 同视口截图

| 场景 | v24 | 本次 |
| --- | --- | --- |
| 新用户引导 | [引导](screenshots/model-setup/before-onboarding.webp) | [引导](screenshots/model-setup/after-onboarding.webp) |
| 已有服务 | [AI 模型页](screenshots/model-setup/before-configured.webp) | [录音与转写概览](screenshots/model-setup/after-configured.webp) |
| 已配置后进入记录 | [录后页签](screenshots/model-setup/before-configured-record.webp) | [录后页签](screenshots/model-setup/after-configured-record.webp) |
| 首次设置云端录后 | [供应商表单](screenshots/model-setup/before-provider-form.webp) | [按任务配置](screenshots/model-setup/after-provider-form.webp) |
| 本机模型 | [端侧模型设置](screenshots/model-setup/before-local-model.webp) | [本机模型未装](screenshots/model-setup/after-local-model.webp) |

## 状态证据

- [仅录音中](screenshots/model-setup/after-recording-local.webp)，[未配置云端录后](screenshots/model-setup/after-missing-cloud.webp)，[已配置返回记录](screenshots/model-setup/after-cloud-ready-return.webp)。
- [可选 AI 整理](screenshots/model-setup/after-optional-ai.webp)，[实时服务表单](screenshots/model-setup/after-live-setup.webp)，[旧密钥掩码](screenshots/model-setup/after-masked-service.webp)，[填错后原地修正](screenshots/model-setup/after-key-required.webp)。
- [本机模型下载失败](screenshots/model-setup/after-download-failed.webp)，[模型已安装未选择](screenshots/model-setup/after-model-installed.webp)，[模型校验成功](screenshots/model-setup/after-model-verified.webp)，[深色窄屏大字](screenshots/model-setup/after-narrow-dark.webp)。

## 验证与边界

- Flutter 3.44.6 静态分析通过，专项 62 项、全量 256 项。覆盖回到原页签、服务与地址切换清空密钥、配置保存失败后重试、SQLite 事务回滚、端侧模型状态和 VR-N76 已配置但缺授权。VR-N76 回环服务覆盖显式授权才送出音频。
- 两个测试包使用同一包名和调试证书。在模拟器上使用 v24 留下的合成配置做覆盖升级，可继续使用原来的任务绑定和选中的记录方式。新安装路径在断网下完成录音、保存与配置复核。重启后核对到一条本地录音和一个转写绑定，云端用量为零。
- ARM64 AOT 本地包版本码 25，包名 `com.example.qso_scribe_app.vrn76test`，最低 API 24，目标 API 36。原生库仅有 ARM64 且 ELF 加载段满足 16 KiB 对齐。APK 留在本机，大小为 12,291,327 字节。SHA-256 为 `039bc5bd0013b6b93fd5af12493b4e3142b921ed017b1b9ebdfc18d5e38f62ec`。
- 实时转写的连接与本次授权用模拟蓝牙状态和回环服务复验。本次没有使用真实供应商或手台，真实噪声下的识别质量、公网下载可达性、服务商账单及用户手机升级未测。界面截图由本任务执行者复查。
