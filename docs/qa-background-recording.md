# Android 后台记录

1. 在「记录」页或架台场次中选好音源。卫星场次先填写卫星名称及手动设置的上下行频率和模式。电台读数另行显示本台当前接收频率。
2. 在可见页面开始录音。手机麦克风需要麦克风权限，N76 蓝牙直收需要已连接的电台及 Android 蓝牙权限。允许通知后，可从通知栏返回当前界面或选择「结束并保存」。
3. 看到「录音中」或「等待电台接收音频」后，可回桌面、切到追星应用或锁屏。返回后继续使用当前记录。架台场次可切到下一条，或从通知保存当前段后回到场次。
4. N76 静默时等待接收音频。连接断开后可在日志查看已保存部分。需要用手机录音时，手动选择手机麦克风再开始。

Android 按音源使用麦克风或已连接设备前台服务。通知权限关闭时可回应用结束并保存。通知只包含通用记录状态。应用强停、移除任务或系统中止后，重新打开会检查已写入的 WAV，并把可恢复的部分列为中断记录。恢复过程需要用户重新开始录音。通知结束动作不会启动新的云端录后转写。已获授权的实时转写和端侧录后处理沿用现有设置。[前台服务类型](https://developer.android.com/develop/background-work/services/fgs/service-types) · [后台启动限制](https://developer.android.com/develop/background-work/services/fgs/restrictions-bg-start) · [通知权限](https://developer.android.com/develop/ui/views/notifications/notification-permission) · [系统停止前台服务](https://developer.android.com/develop/background-work/services/fgs/handle-user-stopping)

## 验收方法

- 在隔离 Android 模拟器上注入分阶段的合成音，比较应用在前台、其他应用在前台、屏幕关闭以及通知返回时的 WAV 增量。保存后检查文件时长和各阶段可辨识的音频片段。
- 验证通知停止、连续切段和强停后恢复，仅用合成通联。以模拟蓝牙事件和合成 SBC 音频覆盖 N76 静默、断线和已有文件保护。
- 实机验收仍需检查 Look4Sat 或威诺 HT 前台运行时的权限、揽接情况及厂商锁屏策略。电台若只接受一个音频连接，需要在前台应用与通联随记之间选择可用音源。多普勒读数不会更改人工保存的上下行参数。
