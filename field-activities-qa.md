# POTA 与 SOTA 验收

## 操作路径

1. 从「记录」打开「架台通联」，设置频率、模式等架台参数，再打开「野外活动模板」。选择 POTA 或 SOTA，可填写活动编号和本台呼号。填写我方参考编号表示本台架台。仅联络活动台时留空。
2. 开始活动场次后，可连续手动录入，也可开始录音，在当前段填写对方参考编号。用格式错误的编号检查表单提示，再更正或取消。切到下一段或新建手动通联时，检查对方编号为空。
3. 结束场次，在整场列表逐条复核。修改其中一条的我方编号或活动编号，重新打开并核对其他记录。新开另一场，再返回旧场核对记录和确认状态。
4. 在本场复核页导出 ADIF，默认包含本场已确认和已导出的通联。核对字段、重新导入并重复导入。地图和报告应用同一活动条件，比较已确认及已导出的通联数。用备份恢复到独立数据目录后比较场次关联和参考编号。

## ADIF 字段

| 信息 | 本地文件 |
| --- | --- |
| 我方、对方 POTA | 分别写入 `MY_POTA_REF`、`POTA_REF`。同时按 POTA 上传器约定写入 `MY_SIG`/`MY_SIG_INFO` 和 `SIG`/`SIG_INFO`。标准字段保留多公园列表及 ISO 区划，兼容字段写入首个公园的基础编号。美国和加拿大的已填区划同时提供给 `MY_STATE`。 |
| 我方、对方 SOTA | 分别写入 `MY_SOTA_REF`、`SOTA_REF`，按每端实际填写情况输出。 |
| 呼号、时间、模式 | 本台呼号写入 `STATION_CALLSIGN`。时间使用 UTC。USB、LSB、FT4、MFSK16 和 PSK31 按 ADIF 的主模式与子模式分别写入。 |
| 本地场次和活动编号 | ADIF 保存应用定义的活动编号和模板。SQLite 与备份保留完整场次关联。同一通联的不同参考编号可以导入，重复导入同一条会显示为重复。 |

参考编号在设备上验证格式。编号是否存在、当前可用或符合活动规则由所属项目判定。POTA 上传器按兼容字段识别单个公园。多公园活动的标准 ADIF 数据可保留全部参考编号，按 POTA 的多公园规则另备各活动日志。

- POTA 的参考编号、UTC 和兼容字段规则见 [POTA ADIF 技术参考](https://docs.pota.app/docs/activator_reference/ADIF_for_POTA_reference.html) 和 [POTA 规则](https://docs.pota.app/docs/rules.html)。
- SOTA 活动台和联络台的 ADIF 导入见 [SOTA 官方数据库入口](https://www.sota.org.uk/Online-Resources) 和 [SOTAData3 数据库维护说明](https://reflector.sota.org.uk/t/sotadata3-part-1/32089)。
- 参考字段及类型定义见 [ADIF 3.1.8 规范](https://www.adif.org/318/ADIF_318_annotated.htm)。

## 测试范围

使用合成数据和离线模拟器。专项覆盖场次和切台隔离、错误编号、取消、修订、重启、本场导出、重复导入、地图统计、备份恢复，并运行分段、N76、QRZ 和电子 QSL 回归。卫星和比赛仍在 [Issue #13](https://github.com/CrissMagic/qso-scribe-app/issues/13) 中跟踪。
