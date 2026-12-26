// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get qslTracking => 'QSL 收发状态';

  @override
  String get qslOutgoing => '寄出';

  @override
  String get qslIncoming => '收到';

  @override
  String get qslUnmarked => '未标记';

  @override
  String get qslPending => '待确认';

  @override
  String get qslSent => '已寄出';

  @override
  String get qslReceived => '已收到';

  @override
  String get qslSaveTracking => '保存收发状态';

  @override
  String get qslTrackingLoadFailed => '无法读取 QSL 收发状态。';

  @override
  String get qslTrackingSaveFailed => '无法保存 QSL 收发状态。请重试。';

  @override
  String get qslTrackingChanged => 'QSL 收发状态已变化。请关闭对话框并重新打开。';

  @override
  String get qsoMapTitle => '通联地图';

  @override
  String get qsoMapReport => '通联报告 · 预览';

  @override
  String get qsoMapLoadFailed => '无法加载已确认日志。';

  @override
  String get qsoMapWorld => '世界';

  @override
  String get qsoMapRegion => '区域';

  @override
  String get qsoMapGrid => '网格';

  @override
  String get qsoMapEastAsia => '东亚';

  @override
  String get qsoMapLocated => '视野内的站点';

  @override
  String get qsoMapUnknown => '位置未知';

  @override
  String get qsoMapEmpty => '还没有通联足迹';

  @override
  String get qsoMapEmptyHint => '确认并保存 QSO 后，这里会画出通联足迹、距离和网格。';

  @override
  String get qsoMapNoResults => '没有符合筛选的通联';

  @override
  String get qsoMapNoResultsHint => '清除筛选可查看所有已确认通联。';

  @override
  String get qsoMapUnknownHint => '缺少对方位置的日志不参与距离和网格统计。';

  @override
  String get qsoMapUnknownAction => '查看未知位置';

  @override
  String get qsoMapBackToImport => '返回日志导入';

  @override
  String get qsoMapMissingOrigin => '计算距离需要该次 QSO 的架台位置。';

  @override
  String get qsoMapDistanceNote => '连线表示通联关系，距离按大圆计算。指标使用全部筛选结果。';

  @override
  String get qsoMapGridNote => 'Maidenhead 网格间隔为经度 2° × 纬度 1°。指标使用全部筛选结果。';

  @override
  String get qsoMapFarthest => '最远一台';

  @override
  String get qsoMapFirst => '首次联系';

  @override
  String get qsoMapFirstNote => '按已确认历史';

  @override
  String get qsoMapStationUnit => '台';

  @override
  String get qsoMapGridUnit => '个';

  @override
  String get qsoMapProgress => '网格进度';

  @override
  String get qsoMapLogLocation => '日志位置';

  @override
  String get qsoMapGridEstimate => '网格估算';

  @override
  String get qsoMapOutlineRetry => '重试加载离线地图';

  @override
  String get qsoMapFilters => '筛选通联';

  @override
  String get qsoMapFilterHint => '活动、时间、波段、模式和设备会同时更新地图与统计。';

  @override
  String get qsoMapActivity => '活动';

  @override
  String get qsoMapTime => '时间';

  @override
  String get qsoMapThisSession => '本次架台';

  @override
  String get qsoMapAllTime => '全部时间';

  @override
  String get qsoMapDates => '日期范围';

  @override
  String get qsoMapDone => '完成';

  @override
  String get qsoMapNewGrid => '新网格';

  @override
  String get qsoMapLogFields => '通联地图资料';

  @override
  String get qsoMapLocationHint =>
      '可填 4、6 或 8 字符 Maidenhead 网格，或用逗号分隔的十进制纬度、经度。未知可留空。';

  @override
  String get qsoMapStationLocationHint => '地图支持 Maidenhead 网格或十进制纬度、经度。';

  @override
  String get qsoMapInvalidLocation => '请输入有效网格或纬度、经度。';

  @override
  String get qsoMapContactLocation => '对方位置';

  @override
  String get qsoMapOrigin => '架台位置';

  @override
  String get qsoMapOriginMarker => '架台';

  @override
  String get qsoMapDxccCode => 'DXCC 实体编号';

  @override
  String get qsoMapStationReport => '架台报告';

  @override
  String get qsoMapMonthReport => '月度报告';

  @override
  String get qsoMapYearReport => '年度报告';

  @override
  String get qsoMapReportHint => '月度和年度按设备当地时间统计，继续应用活动、波段、模式和设备筛选。';

  @override
  String get qsoMapCurrentFilter => '地图当前筛选';

  @override
  String get qsoMapSaveReport => '保存文件';

  @override
  String get qsoMapShare => '分享';

  @override
  String get qsoMapPrivacy => '分享前隐私预览';

  @override
  String get qsoMapHideCoordinates => '隐藏精确坐标';

  @override
  String get qsoMapFourGrid => '仅显示 4 字符网格';

  @override
  String get qsoMapShowCoordinates => '包含日志中记录的精确坐标';

  @override
  String get qsoMapHideCalls => '隐藏呼号';

  @override
  String get qsoMapConfirmed => '已确认 QSO';

  @override
  String get qsoMapBusiest => '最活跃时段';

  @override
  String get qsoMapReportSaved => '报告已保存。';

  @override
  String get qsoMapReportFailed => '未能完成报告操作。';

  @override
  String qsoMapContacts(int count) {
    return '$count 次通联';
  }

  @override
  String qsoMapUnknownCount(int count) {
    return '$count 个站点位置未知，不计入距离与网格';
  }

  @override
  String qsoMapWorldCount(int count) {
    return '世界 · $count 个站点';
  }

  @override
  String qsoMapVisibleCount(String view, int visible, int total) {
    return '$view · $visible / $total 台';
  }

  @override
  String qsoMapExpandCluster(int count) {
    return '展开区域内 $count 个站点';
  }

  @override
  String qsoMapCoincidentStations(int count) {
    return '查看此位置的 $count 个站点';
  }

  @override
  String qsoMapStationAction(String call, int count) {
    return '$call，查看 $count 条日志';
  }

  @override
  String qsoMapNewGrids(int count) {
    return '本次 +$count';
  }

  @override
  String qsoMapRelatedLogs(int count) {
    return '对应日志 · $count 次';
  }

  @override
  String qsoMapOriginSource(String source, String grid) {
    return '架台位置 · $source · $grid';
  }

  @override
  String qsoMapDistanceLog(String time) {
    return '距离对应 $time 的通联';
  }

  @override
  String qsoMapApproxDistance(String distance) {
    return '约 $distance km';
  }

  @override
  String qsoMapApply(int count) {
    return '查看 $count 次通联';
  }

  @override
  String qsoMapReportTotals(int total, int first, int grids, int newGrids) {
    return '$total 次通联 · $first 台首次联系 · $grids 个网格 · 新增 $newGrids';
  }

  @override
  String qsoMapEntityEvidence(int count, String codes, int missing) {
    return 'DXCC · 已记录 $count 个实体（$codes）· $missing 次通联缺少编号';
  }

  @override
  String qsoMapRemoteGrids(String grids) {
    return '对方网格 · $grids';
  }

  @override
  String qsoMapHoursEvidence(String hours, String zone, int count) {
    return '当地最活跃时段 · $hours（$zone）· $count 次通联';
  }

  @override
  String qsoMapCallList(String calls) {
    return '通联呼号 · $calls';
  }

  @override
  String get vrn76Title => 'VR-N76 蓝牙直收';

  @override
  String get vrn76LoadingDevices => '正在读取已配对设备…';

  @override
  String get vrn76Choose => '已配对设备';

  @override
  String get vrn76Unnamed => '未命名的已配对设备';

  @override
  String get vrn76NoDevices => '没有已配对的经典蓝牙设备。请先在 Android 设置中配对 VR-N76。';

  @override
  String get vrn76Connect => '连接';

  @override
  String get vrn76ConnectOnly => '仅连接';

  @override
  String get vrn76ReconnectOnly => '仅重新连接';

  @override
  String get vrn76ConnectRecord => '连接并记录';

  @override
  String get vrn76Reconnect => '重新连接';

  @override
  String get vrn76Disconnect => '断开';

  @override
  String get vrn76UsePhone => '使用手机麦克风';

  @override
  String get vrn76Monitor => '在手机上监听';

  @override
  String get vrn76AllowLive => '允许本次连接使用云端实时转写';

  @override
  String get vrn76LiveHelp => '选择实时转写并开始记录后，接收音频将发送给已配置的实时转写服务。每次连接都要重新授权。';

  @override
  String get vrn76RealtimeBeforeConnect =>
      '当前开始只会本地录音。要实时转写，请先仅连接、允许本次连接并配置模型。';

  @override
  String get radioChannelReceive => '频道接收';

  @override
  String get radioLocalTransmit => '本台发射';

  @override
  String get radioUncertainSpeaker => '归属待确认';

  @override
  String get radioTransmitNoAudio => '未采到可确认的本台语音';

  @override
  String get vrn76RealtimePermissionNeeded =>
      '本次连接尚未授权实时转写。要实时转写，请在下一次开始记录前打开蓝牙面板授权。';

  @override
  String get vrn76RealtimeModelNeeded => '未配置可用的实时转写模型或凭据。请在 AI 模型设置中完成配置。';

  @override
  String get vrn76RealtimeFailed => '实时转写中断，录音仍在本地保存。请在下一段开始前重试。';

  @override
  String get vrn76SetRealtimeModel => '设置实时转写模型';

  @override
  String get vrn76StationCloudDisabled => '本场已选择本地录音。要实时转写，请在新场次中明确允许云端处理。';

  @override
  String get vrn76LocalModeSelected => '端侧录后模式在录音结束后转写。请在下一段开始前切换处理模式。';

  @override
  String get vrn76DiagAsr => '实时转写';

  @override
  String get vrn76DiagAsrConfigured => '实时转写配置';

  @override
  String get vrn76DiagAsrAuthorized => '本次连接已授权';

  @override
  String get vrn76DiagAsrFrames => '交给实时服务的 PCM 批次';

  @override
  String get vrn76DiagAsrResults => '临时 / 最终字幕事件';

  @override
  String get vrn76CaptureLocal => '本地录音 · 录后转写';

  @override
  String get vrn76CaptureNote => '接收音频可能只包含对方语音。';

  @override
  String get vrn76Source => 'VR-N76 · 蓝牙直收';

  @override
  String get vrn76Connecting => '正在连接手台…';

  @override
  String get vrn76Waiting => '已连接 · 等待接收音频';

  @override
  String get vrn76Receiving => '正在接收蓝牙音频';

  @override
  String get vrn76Disconnected => '手台音频已断开';

  @override
  String get vrn76NotConnected => '请先连接 VR-N76 音频服务，再开始记录。';

  @override
  String get vrn76LinkGap => '手台连接中断。缺口前的音频保留在所属录音段。';

  @override
  String get vrn76DecodedGap => '部分接收音频帧无法解码。';

  @override
  String get vrn76Unsupported => '此 Android 设备不支持经典蓝牙。';

  @override
  String get vrn76Denied => '请在 Android 应用权限中允许访问附近设备。';

  @override
  String get vrn76Off => '请在 Android 设置中开启蓝牙。';

  @override
  String get vrn76Busy => '未能打开手台服务。请确认手台已开机。如果 HT 占用了音频或控制连接，请先断开相应连接再重试。';

  @override
  String get vrn76Unpaired => '请选择仍在 Android 中配对的设备。';

  @override
  String get vrn76TryAgain => '手台连接失败，请重试。';

  @override
  String get vrn76Diagnostic => '复制连接诊断';

  @override
  String get vrn76Copied => '已复制连接诊断';

  @override
  String get vrn76Display => '驾驶舱';

  @override
  String get radioStyle => '手台显示样式';

  @override
  String get radioBoard => '看板';

  @override
  String get radioSim => '模拟手台';

  @override
  String get radioMatch => '按连接的手台型号匹配样式';

  @override
  String get radioHint => '只读通用屏，匹配不到机型时仍用通用屏。不会增加蓝牙支持的机型。';

  @override
  String get radioGeneric => '通用屏';

  @override
  String get radioRecord => '记录频率';

  @override
  String cockpitUnread(Object count) {
    return '回最新，$count 条未读';
  }

  @override
  String get cockpitEarliest => '到最早';

  @override
  String get vrn76DisplayHelp => '选择驾驶舱显示的手台读数和通联字段。';

  @override
  String get vrn76Readings => '手台读数';

  @override
  String get vrn76Counterparty => '对方电台';

  @override
  String get vrn76Frequency => '接收频率';

  @override
  String get vrn76Number => '信道号';

  @override
  String get vrn76Name => '信道名称';

  @override
  String get vrn76Side => 'A/B 与双守候';

  @override
  String get vrn76Battery => '手台电量';

  @override
  String get vrn76Signal => '射频接收信号';

  @override
  String get vrn76Connection => '连接状态与音频电平';

  @override
  String get vrn76Updated => '调谐读数更新时间';

  @override
  String get vrn76NoReading => '—';

  @override
  String get vrn76ControlWaiting => '正在读取手台…';

  @override
  String get vrn76ControlUnavailable => '手台读数未连接。';

  @override
  String get vrn76ControlPartial => '部分读数未收到。可在蓝牙面板重试读取。';

  @override
  String get vrn76ControlFailed => '手台读数连接失败。若 HT 已连接手台，请断开 HT 后重试读取。';

  @override
  String get vrn76ControlUnrecognized => '未识别到兼容的手台。请在蓝牙面板核对已配对设备。';

  @override
  String get vrn76ControlReady => '手台读数已连接';

  @override
  String get vrn76RetryControl => '重试读取';

  @override
  String get vrn76DiagnosticTitle => '蓝牙连接诊断';

  @override
  String get vrn76DiagPreview => '预览脱敏摘要';

  @override
  String get vrn76DiagRecording => '本场录音';

  @override
  String get vrn76DiagStarted => '开始录音';

  @override
  String get vrn76DiagEnded => '结束录音';

  @override
  String get vrn76DiagWritten => '写入本地的音频时长';

  @override
  String get vrn76DiagLastWritten => '最近写入音频';

  @override
  String vrn76DiagAudioSeconds(String seconds) {
    return '$seconds 秒';
  }

  @override
  String get vrn76DiagNoRecording => '本次打开应用后尚无电台录音。';

  @override
  String get vrn76DiagTimeline => '最近事件';

  @override
  String get vrn76DiagNoEvents => '尚无连接或录音事件。';

  @override
  String get vrn76DiagFresh => '有效';

  @override
  String get vrn76DiagStale => '已过期';

  @override
  String get vrn76DiagUnavailable => '当前不可用';

  @override
  String get vrn76DiagReconnectHelp => '音频连接已断开。可去日志查看保留的录音，再返回蓝牙面板手动重连。';

  @override
  String get vrn76DiagControlBusy =>
      '读数通道打开失败。确认手台已开机；如果 HT 正在使用这条连接，可先在 HT 中断开，再重试读取。';

  @override
  String get vrn76DiagAsrRecovery => '实时转写不可用。可从日志复听已保留的录音，或手动转写。';

  @override
  String get vrn76DiagReconnecting => '手动重连';

  @override
  String get vrn76DiagAudioConnected => '音频通道已连接';

  @override
  String get vrn76DiagAudioClosed => '音频通道已关闭';

  @override
  String get vrn76DiagControlConnected => '读数通道已连接';

  @override
  String get vrn76DiagControlClosed => '读数通道已关闭';

  @override
  String get vrn76DiagRouteChanged => '调谐或信道发生变化';

  @override
  String get vrn76DiagLateReply => '丢弃迟到的读数回包';

  @override
  String get vrn76DiagInterrupted => '录音中断';

  @override
  String get vrn76DiagSegmentCut => '切到下一段';

  @override
  String get vrn76DiagPreserved => 'WAV 已保全';

  @override
  String get vrn76DiagBackground => '应用进入后台';

  @override
  String get vrn76DiagForeground => '应用返回前台';

  @override
  String get vrn76DiagRefresh => '刷新检查';

  @override
  String get vrn76DiagSystem => '系统蓝牙';

  @override
  String get vrn76DiagPermission => '附近设备权限';

  @override
  String get vrn76DiagBluetooth => '蓝牙开关';

  @override
  String get vrn76DiagAllowed => '已允许';

  @override
  String get vrn76DiagDenied => '未允许';

  @override
  String get vrn76DiagOn => '已开启';

  @override
  String get vrn76DiagOff => '已关闭';

  @override
  String get vrn76DiagUnknown => '未知';

  @override
  String get vrn76DiagNotConnected => '未连接';

  @override
  String vrn76DiagPaired(int count) {
    return '已配对 $count 台';
  }

  @override
  String get vrn76DiagSelectedPaired => '已选设备仍已配对';

  @override
  String get vrn76DiagOpeningControl => '正在打开读数通道…';

  @override
  String get vrn76DiagIdentifying => '读数通道已打开，正在识别手台…';

  @override
  String get vrn76DiagPartial => '已识别手台，部分读数未收到。';

  @override
  String get vrn76DiagCheckFailed => '无法读取系统蓝牙状态。可刷新检查。';

  @override
  String get vrn76DiagChooseDevice => '返回蓝牙面板，选择已配对的手台并连接。';

  @override
  String get vrn76DiagRetryHelp => '可单独重试读数，当前录音会继续。';

  @override
  String get vrn76DiagControl => '读数通道与握手';

  @override
  String get vrn76DiagFirmware => '手台固件版本（协议值）';

  @override
  String get vrn76DiagIdentity => '设备信息回包';

  @override
  String get vrn76DiagReplyFormat => '设备信息格式';

  @override
  String get vrn76DiagStatus => '手台状态回包';

  @override
  String get vrn76DiagAudio => '蓝牙音频';

  @override
  String get vrn76DiagAudioLink => '音频通道';

  @override
  String get vrn76DiagFrames => '有效帧数 / 无效帧数';

  @override
  String get vrn76DiagLastAudio => '最近有效音频';

  @override
  String get vrn76DiagNoReply => '尚无有效数据';

  @override
  String vrn76DiagAge(int seconds) {
    return '$seconds 秒前收到有效数据';
  }

  @override
  String vrn76DiagTimeouts(int count) {
    return '超时 $count 次';
  }

  @override
  String get vrn76Vfo => '频率模式';

  @override
  String get vrn76Selected => '选中';

  @override
  String get vrn76ActiveRx => '正在接收';

  @override
  String get vrn76Dual => '双守候';

  @override
  String get vrn76RxUnknown => '接收侧未知';

  @override
  String get vrn76Level => '档位';

  @override
  String get vrn76Conflict => '转写证据有冲突';

  @override
  String get vrn76CounterpartyLocal => '本地留存录音，可在复核时用端侧转写。';

  @override
  String get quickRecap => '一句话补记';

  @override
  String get quickRecapFromTranscript => '用转写补记';

  @override
  String get quickRecapHelp => '输入一句通联摘要，由本机提取字段。通联时间默认为当前时间，可在复核时修改。';

  @override
  String get quickRecapTranscriptHelp => '核对转写文字，可编辑为单条通联摘要。本机提取字段。';

  @override
  String get quickRecapRadioTranscriptHelp => '电台转写供查阅。请填写你自己的通联摘要，应用会在本机提取字段。';

  @override
  String get quickRecapInput => '通联摘要';

  @override
  String get quickRecapExample => '例如：刚才和 BG4ABC，14.270 MHz，USB，我给五九，收五七。';

  @override
  String get quickRecapNoContact => '未识别到明确的通联。请补上对方呼号，或写明频率和一项发送或接收报告。';

  @override
  String get quickRecapReview => '复核补记';

  @override
  String get quickRecapVoiceHelp => '要口述补记，请在「记录」页按现有设置录音并转写，再打开草稿，选择「用转写补记」。';

  @override
  String get cockpitTranscript => '转写';

  @override
  String cockpitSegmentNumber(int number) {
    return '第 $number 段';
  }

  @override
  String cockpitNextSegmentNumber(int number) {
    return '下一段 $number';
  }

  @override
  String get cockpitCurrentQso => '当前 QSO';

  @override
  String get cockpitTitle => '全屏通联';

  @override
  String get cockpitExit => '退出全屏';

  @override
  String get cockpitDay => '切换日间';

  @override
  String get cockpitNight => '切换夜间';

  @override
  String get cockpitSession => '整场概况';

  @override
  String get cockpitRecent => '最近记录';

  @override
  String get cockpitFinishSegment => '结束本段';

  @override
  String get cockpitEndQuestion => '结束本场？';

  @override
  String get cockpitEndDetail => '当前录音将停止，本场将结束。已保存的通联仍可复核。';

  @override
  String get cockpitFollow => '跟随中';

  @override
  String get cockpitLatest => '回到最新';

  @override
  String get cockpitPartial => '正在识别…';

  @override
  String get cockpitStable => '已识别';

  @override
  String get cockpitConnecting => '正在连接实时转写…';

  @override
  String get cockpitUnavailable => '实时转写不可用，请检查模型和网络。';

  @override
  String get cockpitStationLive => '本场使用实时转写';

  @override
  String get cockpitStationLiveDetail => '录音时向已配置的实时模型发送音频，可能消耗流量并产生费用。';

  @override
  String get cockpitListening => '正在等待语音…';

  @override
  String get cockpitNoInput => '暂未收到麦克风数据';

  @override
  String get cockpitUnknownSpeaker => '说话方未确认';

  @override
  String get cockpitSelf => '我方';

  @override
  String get cockpitOther => '对方';

  @override
  String get cockpitArchive => '分段转写';

  @override
  String get cockpitSessionTime => '整场用时';

  @override
  String get cockpitTime => '本段计时';

  @override
  String get stationPracticeConfirm => '确认示例';

  @override
  String get stationNextParameters => '下一台使用的参数';

  @override
  String get stationServiceProbeDetail => '将简短测试文本和 API 密钥发送给所选服务，可能产生费用。';

  @override
  String get stationMode => '架台会话';

  @override
  String get stationStart => '开始架台会话';

  @override
  String get stationEnd => '结束会话';

  @override
  String get stationNext => '下一台';

  @override
  String get stationResume => '继续录音';

  @override
  String get stationReview => '集中复核';

  @override
  String get stationParameters => '架台参数';

  @override
  String get stationLocation => '本台位置';

  @override
  String get stationProfiles => '预设与收藏';

  @override
  String get stationPreset => '电台预设';

  @override
  String get stationFavorite => '收藏频率';

  @override
  String get stationRepeater => '收藏中继';

  @override
  String get stationAddProfile => '添加预设或收藏';

  @override
  String get stationPick => '使用预设或收藏';

  @override
  String get stationKeepAwake => '录音时保持屏幕常亮';

  @override
  String get stationCloud => '允许自动云端处理';

  @override
  String get stationCloudDetail => '已完成的录音片段会依次发给已配置的模型服务，可能消耗流量并产生费用。';

  @override
  String get stationQueued => '排队等待处理';

  @override
  String get stationProcessing => '正在处理片段…';

  @override
  String get stationLocal => '仅本地录音';

  @override
  String get stationNoAudio => '无可播放的音频';

  @override
  String get stationCorrect => '纠正分段';

  @override
  String get stationDiscard => '丢弃片段';

  @override
  String get stationDiscardConfirm => '永久删除这一段及其录音？';

  @override
  String get stationJoin => '与上一段合并';

  @override
  String get stationJoinConfirm =>
      '将这两段录音合并并撤销分段？合并后沿用上一段的时间、参数和已复核字段。你可以重新处理合并后的录音。';

  @override
  String get stationNothing => '还没有完成的片段';

  @override
  String get stationUnknown => '呼号待确认';

  @override
  String get microphoneInput => '麦克风输入音量';

  @override
  String get stationCurrent => '当前片段';

  @override
  String get stationCompleted => '已完成片段';

  @override
  String get stationPractice => '用示例练习';

  @override
  String get stationPracticeLabel => '练习示例';

  @override
  String get stationPracticeDetail => '填写示例通联并确认。练习内容只保留在本页。';

  @override
  String get stationPracticeDone => '示例通联已确认';

  @override
  String get stationPracticeHint => '示例电台 W1AW 的信号报告：发送 59，接收 57。';

  @override
  String get stationServiceUnavailable => '无法连接服务。检查网络和服务地址后重试。';

  @override
  String get stationServiceDenied => '服务拒绝访问。检查 API 密钥及模型权限后重试。';

  @override
  String get stationServiceRate => '服务限制请求。检查账号配额，或稍后重试。';

  @override
  String get stationServiceUrl => '请输入供应商的 HTTPS 地址或本地 HTTP 地址。';

  @override
  String get stationServiceModel => '模型不可用。检查模型 ID 和接口地址后重试。';

  @override
  String get appTitle => '通联随记';

  @override
  String get appTitleZh => '通联随记';

  @override
  String get adifImport => '导入 ADIF 日志';

  @override
  String get adifImportDesc => '预览 ADI 文件，将旧通联导入本机。';

  @override
  String get adifPreview => '预览 ADIF 导入';

  @override
  String get adifPreviewDesc => '取消勾选可跳过。展开疑似重复项，对照两条通联并选择是否分别保留。';

  @override
  String adifNewCount(int count) {
    return '新增（$count）';
  }

  @override
  String adifDuplicateCount(int count) {
    return '疑似重复（$count）';
  }

  @override
  String adifInvalidCount(int count) {
    return '无效（$count）';
  }

  @override
  String adifRow(int number, String callsign) {
    return '第 $number 条 · $callsign';
  }

  @override
  String adifConfirm(int count) {
    return '导入 $count 条';
  }

  @override
  String adifImported(int count) {
    return '已将 $count 条通联导入本机日志。';
  }

  @override
  String get adifKeepSeparate => '作为另一条通联导入';

  @override
  String get adifExactMatch => '日志或文件中已有相同记录，将跳过此条。';

  @override
  String get adifPossibleMatch => '呼号、时间及无线电字段相近。默认跳过，可选择分别保留。';

  @override
  String get adifIncoming => '本文件记录';

  @override
  String get adifExisting => '已有本机通联';

  @override
  String get adifReady => '未发现匹配的通联。';

  @override
  String get adifNeedsReview => '缺少发送或接收 RST。导入后将标记为待确认。';

  @override
  String get adifPreviewChanged => '本机日志已变化，请核对更新后的预览再导入。';

  @override
  String get adifSaveFailed => '未能导入，本次没有写入日志。请重试。';

  @override
  String get adifNoRecords => '未找到通联记录。请选择 ADI 文件（.adi 或 .adif）。';

  @override
  String get adifInvalidEncoding => '无法按 UTF-8 读取文件。请另存为 UTF-8 编码的 ADI 文件再试。';

  @override
  String get adifReadFailed => '无法预览 ADIF 文件。请检查文件后重试。';

  @override
  String get adifMalformedField => '字段标签或长度无效。';

  @override
  String get adifRepeatedField => '同一字段重复出现。';

  @override
  String get adifMissingEndOfRecord => '缺少记录结束标记 <EOR>。';

  @override
  String get adifInvalidCallsign => 'CALL 呼号缺失或格式无效。';

  @override
  String get adifInvalidDate => 'QSO_DATE 必须是 YYYYMMDD 格式的有效 UTC 日期。';

  @override
  String get adifInvalidTime => 'TIME_ON 必须是 HHMM 或 HHMMSS 格式的有效 UTC 时间。';

  @override
  String get adifInvalidBand => 'BAND 波段格式无效。';

  @override
  String get adifInvalidFrequency => 'FREQ 必须是以 MHz 为单位的正数。';

  @override
  String get adifBandFrequencyMismatch => 'BAND 和 FREQ 对应的波段不同。';

  @override
  String get adifMissingBandOrFrequency => '缺少 BAND 波段和 FREQ 频率。';

  @override
  String get adifInvalidMode => '缺少 MODE，或 MODE、SUBMODE 格式无效。';

  @override
  String adifMinutePrecision(String time) {
    return '$time（分钟精度）';
  }

  @override
  String adifDetail(String label, String value) {
    return '$label：$value';
  }

  @override
  String get adifMyRig => '本台设备';

  @override
  String get adifContactRig => '对方设备';

  @override
  String get callsignHistory => '本地呼号档案';

  @override
  String get callsignHistoryDesc => '历史资料来自本机已确认的通联。本次实录仍在复核表单中。';

  @override
  String callsignHistoryLast(String time) {
    return '上次通联：$time';
  }

  @override
  String callsignHistoryBands(String bands) {
    return '历次波段：$bands';
  }

  @override
  String get callsignHistoryEmpty => '暂无该呼号的已确认历史通联。';

  @override
  String get callsignHistoryFailed => '无法读取本地呼号档案。';

  @override
  String get callsignReviewTitle => '核对呼号证据';

  @override
  String get callsignReviewHelp => '回听原句后选择呼号，也可以返回手动修改。';

  @override
  String get callsignReviewEmpty => '本次转写没有可归属于对方的呼号片段，可查看原始转写或手动填写。';

  @override
  String get callsignReviewSplit => '转写中有换台迹象，请先复核录音分段，再选择呼号。';

  @override
  String get callsignReviewUntimed => '本次通联 · 无时间标记的原句';

  @override
  String callsignReviewCurrent(int count) {
    return '本次通联 · $count 段独立原句';
  }

  @override
  String callsignReviewLocalHistory(String time) {
    return '本地已确认历史 · 上次通联 $time';
  }

  @override
  String callsignReviewUse(String callsign) {
    return '将 $callsign 填入草稿';
  }

  @override
  String get firstRunTitle => '初始设置';

  @override
  String get firstRunSubtitle => '开始记录前，先配置必要的操作选项。';

  @override
  String get language => '语言';

  @override
  String get followSystem => '跟随系统';

  @override
  String get followSystemDesc => '使用系统语言设置';

  @override
  String get simplifiedChinese => '简体中文';

  @override
  String get simplifiedChineseDesc => '使用简体中文界面';

  @override
  String get english => 'English';

  @override
  String get englishDesc => '使用英文界面';

  @override
  String get transcriptionMode => '转写模式';

  @override
  String get streamingMode => '实时转写';

  @override
  String get streamingModeDesc => '使用支持实时转写的模型，在通联时显示文字。';

  @override
  String get afterQsoMode => '录后转写';

  @override
  String get afterQsoModeDesc => '先录音，结束记录后再转写并整理为 QSO 草稿。';

  @override
  String get failureHandling => '失败处理';

  @override
  String get showErrors => '立即显示错误';

  @override
  String get showErrorsDesc => '转写或整理失败时显示错误。';

  @override
  String get degradeSilently => '保留已有转写';

  @override
  String get degradeSilentlyDesc => '处理失败时保留已转写的内容，尽量让当前通联继续。';

  @override
  String get completeSetup => '完成设置';

  @override
  String get record => '记录';

  @override
  String get logs => '日志';

  @override
  String get import => '导入';

  @override
  String get export => '导出';

  @override
  String get settings => '设置';

  @override
  String get settingsOverviewDesc => '管理电台、AI 模型和应用偏好';

  @override
  String get startQso => '开始通联';

  @override
  String get endQso => '结束通联';

  @override
  String get liveTranscript => '实时转写';

  @override
  String get recordingPlaceholder => '等待音频输入…';

  @override
  String get draftEntry => 'QSO 草稿';

  @override
  String get callsign => '呼号';

  @override
  String get stationCallsign => '本台呼号';

  @override
  String get dateTime => '日期时间';

  @override
  String get band => '波段';

  @override
  String get frequency => '频率';

  @override
  String get mode => '模式';

  @override
  String get sentRst => '发送 RST';

  @override
  String get receivedRst => '接收 RST';

  @override
  String get name => '姓名';

  @override
  String get qth => 'QTH';

  @override
  String get notes => '备注';

  @override
  String get rig => '设备';

  @override
  String get antenna => '天线';

  @override
  String get optionalFields => '选填字段';

  @override
  String get lowConfidence => '低置信度';

  @override
  String get reviewRequired => '需要复核';

  @override
  String get confirmFieldCorrect => '确认无误';

  @override
  String get sourceExcerpt => '来源片段';

  @override
  String get unreviewedFieldsRemain => '仍有未复核字段，不能保存为已确认状态';

  @override
  String get currentStructuredDraft => '当前 QSO 草稿';

  @override
  String get structuringInProgress => '正在整理 QSO 草稿…';

  @override
  String get editField => '编辑字段';

  @override
  String get noSessionQsos => '本次会话尚未保存 QSO';

  @override
  String get aiFilled => 'AI 填写';

  @override
  String get userEdited => '用户修改';

  @override
  String get saveQso => '保存 QSO';

  @override
  String get reviewLater => '稍后复核';

  @override
  String get reviewNow => '现在复核';

  @override
  String get clear => '清空';

  @override
  String get recentSession => '本次会话';

  @override
  String get status => '状态';

  @override
  String get draft => '草稿';

  @override
  String get needsReview => '待确认';

  @override
  String get confirmed => '已确认';

  @override
  String get exported => '已导出';

  @override
  String get failed => '失败';

  @override
  String get searchLogs => '搜索呼号、网格或备注';

  @override
  String get filters => '筛选';

  @override
  String get dateRange => '日期范围';

  @override
  String get all => '全部';

  @override
  String get loadMore => '加载更多';

  @override
  String get importAudio => '导入录音文件';

  @override
  String get importAudioDesc => '选择 WAV、M4A 或 MP3 音频进行转写。';

  @override
  String get importText => '粘贴或导入文本';

  @override
  String get importTextDesc => '粘贴原始转写或随记文本，整理为 QSO 草稿。';

  @override
  String get recentImports => '最近导入';

  @override
  String get exportLogs => '导出日志';

  @override
  String get exportDesc => '生成 ADIF、CSV 或原始转写文本。';

  @override
  String get format => '格式';

  @override
  String get rawTranscript => '原始转写文本';

  @override
  String get selectedForExport => '条 QSO 将被导出';

  @override
  String get exportToFile => '导出到文件';

  @override
  String get providerManagement => '供应商管理';

  @override
  String get providerManagementDesc => '管理 API Key 和服务地址';

  @override
  String get modelAssignment => '模型分配';

  @override
  String get modelAssignmentDesc => '为转写和 QSO 整理分配模型';

  @override
  String get modelSettingsOverviewDesc => '查看工作流分配、模型能力和服务配置';

  @override
  String get workflowModels => '工作流模型';

  @override
  String get configuredModels => '已配置模型';

  @override
  String get manageProviders => '管理供应商';

  @override
  String get noModelAssigned => '尚未分配';

  @override
  String get audioRetention => '音频保留策略';

  @override
  String get audioRetentionDesc => '默认保留原始音频';

  @override
  String get localDataManagement => '本地数据管理';

  @override
  String get localDataManagementDesc => '备份与清理';

  @override
  String get transcriptionModel => '转写模型';

  @override
  String get structuringModel => 'QSO 整理模型';

  @override
  String get speech => '语音';

  @override
  String get streaming => '流式';

  @override
  String get text => '文本';

  @override
  String get structuring => '结构化';

  @override
  String get providerSetup => '供应商设置';

  @override
  String get addProvider => '添加供应商';

  @override
  String get editProvider => '编辑供应商';

  @override
  String get providerType => '供应商类型';

  @override
  String get displayName => '显示名称';

  @override
  String get baseUrl => 'Base URL';

  @override
  String get apiKey => 'API Key';

  @override
  String get testConnection => '测试连接';

  @override
  String get qsoReview => 'QSO 复核';

  @override
  String get audioLog => '音频记录';

  @override
  String get originalTranscript => '原始转写';

  @override
  String get confirmAndSave => '确认并保存';

  @override
  String get required => '必填';

  @override
  String get requiredFieldsMissing => '缺少必填字段：呼号、日期时间、频率或波段、模式、发送 RST、接收 RST';

  @override
  String get importJobCreated => '导入任务已创建';

  @override
  String get noImportJobs => '暂无导入任务';

  @override
  String get importedText => '文本补录';

  @override
  String get fromDate => '开始日期';

  @override
  String get toDate => '结束日期';

  @override
  String get exportedTo => '已导出到';

  @override
  String get keepAudio => '默认保留原始音频';

  @override
  String get deleteAudioAfterRecognition => '转写完成后删除音频';

  @override
  String get deleteAudioAfterConfirmation => '日志确认后删除音频';

  @override
  String get saveProvider => '保存供应商';

  @override
  String get providerRequiredFields => '供应商类型和显示名称不能为空';

  @override
  String get providerSaved => '供应商已保存';

  @override
  String get modelAssignmentRequired => '请选择转写模型和 QSO 整理模型';

  @override
  String get modelAssignmentSaved => '模型分配已保存';

  @override
  String get noCompatibleModels => '没有匹配当前能力要求的模型';

  @override
  String get pending => '待处理';

  @override
  String get processing => '处理中';

  @override
  String get completed => '已完成';

  @override
  String get noStreamingTranscript => '等待语音';

  @override
  String get noAudioFile => '未保留音频文件';

  @override
  String get originalAudioDeleted => '原始音频已在转写后删除';

  @override
  String get playAudio => '播放音频';

  @override
  String get stopAudio => '停止播放';

  @override
  String get audioPlaybackFailed => '音频播放失败';

  @override
  String get reviewPlayOriginal => '播放原音';

  @override
  String get reviewPlayReduced => '播放降噪版';

  @override
  String get reviewStopOriginal => '停止原音';

  @override
  String get reviewStopReduced => '停止降噪版';

  @override
  String get reviewPreparingClip => '正在准备回听…';

  @override
  String get otherStation => '对方';

  @override
  String get myStation => '我方';

  @override
  String get unknownStation => '待确认';

  @override
  String get unrecognizedSpeech => '未转写出文字';

  @override
  String get switchToMyStation => '标记为我方';

  @override
  String get switchToOtherStation => '标记为对方';

  @override
  String get noRawTranscript => '未保留原始转写文本';

  @override
  String get addModel => '添加模型';

  @override
  String get modelName => '模型名称';

  @override
  String get modelRequiredFields => '请选择供应商、填写模型名称并至少选择一种能力';

  @override
  String get modelSaved => '模型已保存';

  @override
  String get streamingAdapterNotConfigured => '尚未配置实时转写服务。结束记录后，可在复核页手动补全字段。';

  @override
  String get streamingConnectionFailed => '实时转写连接失败，录音未开始。可切换到录后转写再试。';

  @override
  String get streamingConnectionClosed => '实时转写连接已中断，本地录音已保留。';

  @override
  String get noStreamingTranscriptProduced => '本次通联未产生实时转写，请回放音频或手动补全字段';

  @override
  String get microphonePermissionDenied => '麦克风权限未授予';

  @override
  String get noTranscriptionModelAssigned => '尚未分配转写模型';

  @override
  String get assignedTranscriptionProviderMissing => '找不到转写模型的供应商';

  @override
  String get transcriptionModelWithoutSpeech => '所选转写模型不支持语音能力';

  @override
  String get providerNotOpenAiCompatibleHttp => '该供应商不支持兼容 OpenAI 的 HTTP 转写接口';

  @override
  String get audioFileMissing => '音频文件不存在';

  @override
  String get transcriptionRequestFailed => '转写请求失败';

  @override
  String get transcriptionResponseMissingText => '转写服务未返回文字';

  @override
  String get assignedStructuringProviderMissing => '已分配的整理供应商不存在';

  @override
  String get structuringModelWithoutCapability => '已分配的整理模型不支持结构化能力';

  @override
  String get structuringRequestFailed => 'QSO 整理请求失败';

  @override
  String get structuringResponseMissingJson => 'QSO 整理服务未返回有效的 JSON';

  @override
  String get bandOrFrequencyRequired => '波段或频率至少填写一项';

  @override
  String get clearFilters => '清除筛选';

  @override
  String get noLogs => '暂无 QSO 日志，可导入录音或文本。';

  @override
  String get noLogsMatchFilters => '没有符合当前筛选条件的日志';

  @override
  String get audioImportManualReview => '录音导入已保留，可进入复核页手动补录';

  @override
  String get exportHistory => '导出历史';

  @override
  String get noExportHistory => '暂无导出历史';

  @override
  String get qsoCountUnit => '条 QSO';

  @override
  String get exportPath => '文件';

  @override
  String get filterSummary => '筛选条件';

  @override
  String get reviewUnsavedTitle => '离开前保存本次编辑？';

  @override
  String get recordingOpenAppPermissions => '打开应用权限';

  @override
  String get cockpitCounterpartyPower => '发射功率';

  @override
  String get reviewKeepEditing => '继续填写';

  @override
  String get reviewDiscardEdits => '放弃编辑';

  @override
  String get reviewChooseDateTime => '选择日期和时间';

  @override
  String get reviewFillField => '请补填这个字段';

  @override
  String get exportConfirmedPending => '已确认、待导出';

  @override
  String get exportHistoryLoadFailed => '无法加载导出历史。';

  @override
  String get exportWriteFailed => '无法保存导出文件，请重试。';

  @override
  String get exportFileNameUnavailable => '早期导出文件';

  @override
  String get exportOpenFile => '打开导出文件';

  @override
  String get exportOpenFailed => '无法打开导出文件。';

  @override
  String get exportPreviewTruncated => '预览仅显示文件开头。';

  @override
  String exportHistoryWriteFailed(String fileName) {
    return '已保存 $fileName，导出历史未能更新。';
  }

  @override
  String get exportBandFromFrequency => '波段由频率推算';

  @override
  String get generatedLog => '关联 QSO';

  @override
  String get errorDetail => '错误';

  @override
  String get audioSource => '录音导入';

  @override
  String get textSource => '文本导入';

  @override
  String get delete => '删除';

  @override
  String get localDataOverview => '本地数据概览';

  @override
  String get retainedAudioFiles => '已保留音频文件';

  @override
  String get rawTranscriptEntries => '原始转写内容';

  @override
  String get deleteAllRetainedAudio => '删除已保留音频';

  @override
  String get clearAllRawTranscripts => '清除原始转写';

  @override
  String get deleteAllRetainedAudioConfirm =>
      '删除 App 保留的音频文件并清空日志中的音频引用？App 存储目录外的音频文件不会被删除。';

  @override
  String get clearAllRawTranscriptsConfirm =>
      '清除 QSO 日志和导入记录中的原始转写？已填写的 QSO 字段会保留。';

  @override
  String get localDataCleanupComplete => '本地数据清理已完成';

  @override
  String get deleteRetainedAudio => '删除已保留音频';

  @override
  String get deleteRawTranscript => '删除原始转写';

  @override
  String get deleteRetainedAudioConfirm =>
      '删除这条 App 保留的音频文件并清空日志引用？App 存储目录外的音频文件不会被删除。';

  @override
  String get deleteRawTranscriptConfirm => '清除这条原始转写？已填写的 QSO 字段会保留。';

  @override
  String get noConfiguredProviders => '尚未添加供应商。请先添加供应商，再分配模型。';

  @override
  String get savedModels => '已保存模型';

  @override
  String get apiKeySaved => '已保存 API Key';

  @override
  String get apiKeyNotSaved => '未保存 API Key';

  @override
  String get fetchModels => '获取模型列表';

  @override
  String get connectionTestSucceeded => '连接测试成功';

  @override
  String get modelsFetched => '个模型已获取';

  @override
  String get noModelsSaved => '所选供应商下暂无已保存模型';

  @override
  String get baseUrlRequired => 'Base URL 不能为空';

  @override
  String get modelListRequestFailed => '模型列表请求失败';

  @override
  String get modelListEmpty => '模型列表响应为空';

  @override
  String get modelListAllCandidatesFailed => '所有模型列表端点均失败';

  @override
  String get undo => '撤销';

  @override
  String get rawTranscriptDeleted => '已清除原始转写';

  @override
  String get retainedAudioDeleted => '已删除音频';

  @override
  String get contactInfo => '通联';

  @override
  String get operatorInfo => '操作员';

  @override
  String get stationInfo => '电台设备';

  @override
  String get notesSection => '备注';

  @override
  String get suggestedBand => '建议波段';

  @override
  String get invalidFrequency => '频率必须在 0.1 至 30000 MHz 之间';

  @override
  String get providerTypeHint => '选择一个受支持的供应商';

  @override
  String get baseUrlHint => '通常以 /v1 结尾,如 https://api.openai.com/v1';

  @override
  String get apiKeyHint => '从供应商控制台复制。API Key 保存在本地；发起 AI 请求时会直接发送给所选第三方供应商。';

  @override
  String get displayNameHint => '随便起一个你认得出的名字';

  @override
  String get modelNameHint => '模型 ID,如 gpt-4o-mini / whisper-1';

  @override
  String get providerTemplate => '一键模板';

  @override
  String get capabilityHint => '勾选这个模型能做什么';

  @override
  String get softwareUpdate => '软件更新';

  @override
  String get softwareUpdateDesc => '检查最新版本与更新说明';

  @override
  String get checkUpdate => '检查';

  @override
  String get currentVersion => '当前版本';

  @override
  String get latestVersion => '最新版本';

  @override
  String get upToDate => '已是最新版本';

  @override
  String get newVersionAvailable => '发现新版本';

  @override
  String get updateNotes => '说明';

  @override
  String get goToDownload => 'GitHub 下载';

  @override
  String get updateCheckFailed => '检查更新失败';

  @override
  String get noReleaseAvailable => '暂无可用的发布版本';

  @override
  String get retry => '重试';

  @override
  String get updatePreferences => '更新设置';

  @override
  String get checkUpdatesOnStartup => '启动时检查更新';

  @override
  String get checkUpdatesOnStartupDesc => '自动检查 GitHub Release';

  @override
  String get viewUpdate => '查看';

  @override
  String get updatePackage => '安装包';

  @override
  String get updateAsset => '文件';

  @override
  String get updateSize => '大小';

  @override
  String get updateDigest => 'SHA-256';

  @override
  String get downloadProgress => '下载进度';

  @override
  String get downloadAndOpenInstaller => '下载并安装';

  @override
  String get backgroundDownload => '后台下载';

  @override
  String get downloadThenOpenInstaller => '下载完成后安装';

  @override
  String get backgroundDownloading => '后台下载中';

  @override
  String get updateDownloaded => '下载完成';

  @override
  String get openInstaller => '安装';

  @override
  String get updateNetworkFailed => '网络连接失败';

  @override
  String get updateTimeout => '请求超时';

  @override
  String get updateBadResponse => '发布信息格式不符合预期';

  @override
  String get updateFileSystemFailed => '写入安装包失败';

  @override
  String get updateChecksumMismatch => '安装包校验失败';

  @override
  String get installPermissionRequired => '需要允许本应用安装未知来源应用';

  @override
  String get installerUnavailable => '系统安装器不可用';

  @override
  String get invalidApkPath => '安装包路径无效';

  @override
  String get providerWithoutAsr => '该供应商不支持语音识别';

  @override
  String get connectionTestFailed => '连接测试失败';

  @override
  String get yourCallsign => '您的呼号';

  @override
  String get yourCallsignHint => '输入您的业余无线电呼号，例如 BV2AAA';

  @override
  String get yourQth => '我的 QTH（电台位置）';

  @override
  String get yourQthHint => '例如：上海，或网格定位 PM95';

  @override
  String get save => '保存';

  @override
  String get contestSetup => '比赛模板';

  @override
  String get contestStart => '开始比赛场次';

  @override
  String get contestClear => '清除比赛模板';

  @override
  String get contestSingle => '单台 · 单操作员';

  @override
  String get contestEdition => '比赛日期（UTC）';

  @override
  String get contestProvisionalRules =>
      '2027 年赛期已公布。本模板按 2026 年规则运行，参赛前请核对 2027 年规则。';

  @override
  String get contestOwnCall => '本台实际发送的呼号';

  @override
  String get contestCallIssue => '请输入实际发送的完整呼号';

  @override
  String get contestLocation => '台站位置代码';

  @override
  String get contestLocationHelp => '美国、加拿大台站请填写官方位置代码，其他台站填写 DX。';

  @override
  String get contestPower => '功率组别';

  @override
  String get contestAssistance => '通联提示辅助';

  @override
  String get contestAssisted => '使用辅助';

  @override
  String get contestUnassisted => '不使用辅助';

  @override
  String get contestCategoryBand => '参赛波段组别';

  @override
  String get contestSelectCategory => '请选择实际参赛组别';

  @override
  String get contestExchange => '比赛交换';

  @override
  String get contestEditExchange => '记录交换';

  @override
  String get contestSent => '本台发送';

  @override
  String get contestReceived => '本台接收';

  @override
  String get contestSentSerial => '本台发送的流水号';

  @override
  String get contestReceivedSerial => '本台收到的流水号';

  @override
  String get contestSerialHelp => '请输入 001 至 999999 的流水号。';

  @override
  String get contestSuggestedSerial => '保存时保留本台流水号。号码已发出时，请保存这条记录，即使交换还未填齐。';

  @override
  String get contestSerialUsed => '该流水号已由本场其他通联使用。请输入实际发送的号码。';

  @override
  String get contestSerialLimit => '本场已达到 Cabrillo 流水号上限。';

  @override
  String get contestSaveAndNext => '保存交换并切台';

  @override
  String get contestPause => '暂停录音';

  @override
  String get contestDiscardConfirm =>
      '丢弃这段未完成的记录及录音？已经分配的本台流水号会保留。实际完成的通联应留在日志里。';

  @override
  String get contestDuplicate => '同场同波段可能重复';

  @override
  String get contestReview => '复核比赛日志';

  @override
  String get contestFixFields => '请先核对比赛必填项，再确认和导出。';

  @override
  String get contestTimeIssue => '赛期内的日期和时间（UTC）';

  @override
  String get contestBandIssue => 'WPX 频率和波段';

  @override
  String get contestModeIssue => 'SSB 模式（SSB、LSB 或 USB）';

  @override
  String get contestReviewRule =>
      '复核比赛期间录下的日志。WPX 规则禁止赛后利用录音、数据库或其他通联确认方式更正呼号和交换信息。';

  @override
  String get contestPreview => '预览 Cabrillo';

  @override
  String get contestSaveLocal => '保存 Cabrillo 到本机';

  @override
  String get contestSaved => 'Cabrillo 已保存。';

  @override
  String get sortDate => '日期';

  @override
  String get sortNewestFirst => '最新优先';

  @override
  String get sortOldestFirst => '最早优先';

  @override
  String get filterDimensionStatus => '状态';

  @override
  String get filterDimensionBand => '频段';

  @override
  String get filterDimensionMode => '通联方式';

  @override
  String get paste => '粘贴';

  @override
  String get transcriptionModelAfter => '录后转写模型';

  @override
  String get transcriptionModelStreaming => '实时转写模型';

  @override
  String get tokenUsage => '云端用量';

  @override
  String get tokenUsageDesc => '查看供应商用量、预算提醒和录音补处理';

  @override
  String get totalTokens => '总消耗';

  @override
  String get requestCount => '请求次数';

  @override
  String get promptTokens => '输入';

  @override
  String get completionTokens => '输出';

  @override
  String get clearRecords => '清除记录';

  @override
  String get noTokenRecords => '暂无消耗记录';

  @override
  String get clearRecordsConfirm => '清空本机云端用量记录？预算进度将从后续记录重新累计。';

  @override
  String get taskTranscription => '录后转写';

  @override
  String get taskStructuring => 'QSO 整理';

  @override
  String get taskStreaming => '实时转写';

  @override
  String get usageUnknown => '—';

  @override
  String get failedReason => '失败原因';

  @override
  String get retrying => '重试中…';

  @override
  String get statusDraft2 => '草稿';

  @override
  String get statusNeedsReview2 => '待确认';

  @override
  String get statusConfirmed2 => '已确认';

  @override
  String get importedAsDraft => '已作为草稿导入';

  @override
  String get callsignSetup => '呼号设置';

  @override
  String get callsignSetupDesc => '输入呼号以便快速记录 QSO';

  @override
  String get stationEquipment => '电台设备';

  @override
  String get stationEquipmentDesc => '管理设备、天线和功率设置';

  @override
  String get equipmentName => '设备名称';

  @override
  String get equipmentNameHint => '例如 IC-7300、FT-991A';

  @override
  String get antennaName => '天线';

  @override
  String get antennaNameHint => '例如 DP-80、Hexbeam';

  @override
  String get powerOptions => '功率选项';

  @override
  String get powerOptionWatts => '功率';

  @override
  String get addPowerOption => '添加功率';

  @override
  String get editPowerOption => '编辑功率';

  @override
  String get savePowerOption => '应用修改';

  @override
  String get cancelPowerEdit => '取消编辑';

  @override
  String get powerOptionInvalid => '请输入大于 0 的功率，例如 0.5。';

  @override
  String get powerOptionDuplicate => '此功率已在列表中。';

  @override
  String editPowerOptionValue(String value) {
    return '编辑功率 $value';
  }

  @override
  String deletePowerOptionValue(String value) {
    return '移除功率 $value';
  }

  @override
  String get editEquipment => '编辑设备';

  @override
  String get equipmentNameRequired => '请输入设备名称。';

  @override
  String get equipmentNameDuplicate => '已有同名设备。';

  @override
  String get equipmentSaveFailed => '未能保存设备，请重试。';

  @override
  String get addEquipment => '添加设备';

  @override
  String get noEquipmentSaved => '尚未配置设备';

  @override
  String get equipmentSaved => '设备已保存';

  @override
  String get power => '功率';

  @override
  String get selectEquipment => '选择设备';

  @override
  String get rawText => '原始文本';

  @override
  String get about => '关于';

  @override
  String get aboutDesc => '应用信息、隐私政策和致谢';

  @override
  String get authorCallsign => '作者呼号';

  @override
  String get appDescription => '本地 QSO 记录工具。';

  @override
  String get privacyPolicy => '隐私政策';

  @override
  String get openSourceCredits => '开源致谢';

  @override
  String get relatedLinks => '相关链接';

  @override
  String get contestMode => '比赛模式';

  @override
  String get contestModeDesc => '比赛中快速记录 QSO';

  @override
  String get filter => '筛选';

  @override
  String get noMoreData => '没有更多数据';

  @override
  String get pullToRefresh => '下拉刷新';

  @override
  String get recording => '录音中';

  @override
  String get afterTranscribe => '录后转写';

  @override
  String get realtimeTranscribe => '实时转写';

  @override
  String get stationSettings => '电台设置';

  @override
  String get stationSettingsDesc => '呼号、设备、天线和功率';

  @override
  String get aiModels => 'AI 模型';

  @override
  String get transcriptionAndStructuring => '转写与整理';

  @override
  String get aiModelsDesc => '供应商和模型配置';

  @override
  String get appSettings => '应用设置';

  @override
  String get appSettingsDesc => '语言、音频和更新偏好';

  @override
  String get aiProcess => 'AI 处理';

  @override
  String get discardAndRestart => '丢弃，重新录音';

  @override
  String get afterQsoRecorderHint => '结束记录后，音频会转写并整理为 QSO 草稿。';

  @override
  String get streamingStoppedHint => '录音已停止';

  @override
  String aboutAppVersion(Object version) {
    return '版本 $version';
  }

  @override
  String get privacyPolicyBody =>
      'QSO 日志、音频、转写文本和设置默认保存在本地设备。使用 AI 或日志网站功能时，请求所需的数据和对应 API Key 会直接发送给您选择的第三方服务；本应用不经自有服务器中转这些内容。';

  @override
  String get openSourceCreditsBody =>
      '本应用基于 Flutter、Riverpod、sqflite、record、file_picker 等众多开源软件构建。完整依赖列表请查看 pubspec.yaml。';

  @override
  String get relatedLinksBody => '项目主页、问题追踪和版本下载托管在 GitHub。可在软件更新页面查看最新发布版本。';

  @override
  String get githubLink => 'GitHub 仓库';

  @override
  String get continueButton => '继续';

  @override
  String get logbookUploads => '日志网站上传';

  @override
  String get logbookUploadsDesc => 'QRZ 与 LoTW 上传设置';

  @override
  String get logbookSettingsSaved => '日志网站设置已保存';

  @override
  String get qrzApiKey => 'QRZ API Key';

  @override
  String get qrzApiKeyHint => '用于 QRZ Logbook API 上传。本地存储。';

  @override
  String get lotwTqslRequired =>
      '当前版本尚未支持 LoTW 上传。需要先实现 TQSL 签名，App 生成签名文件后才能上传。';

  @override
  String get confirmBeforeUpload => '请先确认并保存这条 QSO，再上传';

  @override
  String get upload => '上传';

  @override
  String get notUploaded => '未上传';

  @override
  String get uploadSucceeded => '已上传';

  @override
  String get logbookUploadStale => '本地记录已修改，QRZ 中仍为旧版本';

  @override
  String get qrzUploadPendingUnknown => '上传结果未知。请前往 QRZ 核对这条日志。';

  @override
  String get qrzBatchTitle => '上传到 QRZ';

  @override
  String get qrzBatchSelect => '选择日志';

  @override
  String qrzBatchSelected(int count) {
    return '已选 $count 条';
  }

  @override
  String get qrzBatchSelectEligible => '选择所有可上传日志';

  @override
  String get qrzBatchNoRecords => '当前列表没有日志。';

  @override
  String get qrzBatchUnavailable => '暂不可上传';

  @override
  String get qrzBatchPreview => '预览上传';

  @override
  String qrzBatchConsent(int count) {
    return '将所选的 $count 条日志发送到已配置的 QRZ 日志簿。展开条目可核对将发送的 ADIF 数据。';
  }

  @override
  String get qrzBatchViewAdif => '查看 ADIF 数据';

  @override
  String get qrzBatchConfirm => '确认并上传';

  @override
  String get qrzBatchResults => '上传结果';

  @override
  String qrzBatchProgress(int done, int total) {
    return '已处理 $done / $total 条';
  }

  @override
  String get qrzBatchRetry => '预览并重试失败项';

  @override
  String get qrzBatchStop => '发送完当前条目后停止';

  @override
  String get qrzBatchStopping => '正在等待当前条目结束…';

  @override
  String get qrzBatchSelectMore => '重新选择日志';

  @override
  String get qrzBatchQueued => '等待发送';

  @override
  String get qrzBatchSending => '正在上传…';

  @override
  String get qrzBatchNotSent => '已停止，未发送';

  @override
  String get qrzBatchLocalError => '无法在本地启动上传。请重新打开选择页查看状态。';

  @override
  String get qrzBatchFailed => 'QRZ 拒绝了上传，可以重试。';

  @override
  String get qrzBatchReady => '可上传';

  @override
  String get qrzBatchFmo => 'FMO 日志不适用于 QRZ 上传。';

  @override
  String get qrzBatchUnknown => '上传结果未知';

  @override
  String get qrzBatchChanged => '日志内容或上传状态已变化。请重新选择并核对当前数据。';

  @override
  String get qrzBatchRemoved => '这条日志已被移除。';

  @override
  String qrzBatchLastAttempt(String time) {
    return '上次尝试 · $time';
  }

  @override
  String qrzBatchLastSync(String time) {
    return '上次同步 · $time';
  }

  @override
  String get qrzBatchSaveEdits => '请先确认并保存修改，再上传。';

  @override
  String get qrzBatchKeyMissing => '请在设置的「日志网站上传」中填写 QRZ API Key，再打开预览。';

  @override
  String get qrzBatchLoadError => '无法读取 QRZ 上传数据。';

  @override
  String get qrzUploadSucceeded => '已上传到 QRZ';

  @override
  String get qrzUploadFailed => 'QRZ 上传失败';

  @override
  String get qrzUploadRejected => 'QRZ 拒绝了这条 QSO';

  @override
  String get qrzApiKeyRequired => '请先填写 QRZ API Key';

  @override
  String get audioFormatWarningTitle => '音频格式警告';

  @override
  String audioFormatWarningBody(
    String provider,
    String format,
    String supported,
  ) {
    return '当前 ASR 模型（$provider）可能不支持 .$format 格式。支持格式：$supported。是否继续？';
  }

  @override
  String get fmoRelay => 'FMO 中继';

  @override
  String get startRecording => '开始记录';

  @override
  String get endRecording => '结束记录';

  @override
  String get waitingToRecord => '等待开始';

  @override
  String get startingRecording => '正在启动录音…';

  @override
  String get recordingRecognition => '录音已结束，正在处理…';

  @override
  String get fmoOptionalFields => 'FMO 记录的频率、波段、模式和 RST 为选填。';

  @override
  String get fmoAdifExcluded => 'FMO 记录可导出为 CSV 或原始转写文本。';

  @override
  String get fmoRadioFields => '频率、模式与 RST（选填）';

  @override
  String get saveDraft => '保存草稿';

  @override
  String get keepPendingReview => '保留待确认';

  @override
  String get saveFailedQso => '保存失败记录';

  @override
  String get savingQso => '正在保存…';

  @override
  String get qsoConfirmRequirements => '填齐必填字段，并复核高亮字段后即可确认。';

  @override
  String qsoSavedAs(String status) {
    return '已保存为$status';
  }

  @override
  String get qsoSaveFailed => '无法保存这条 QSO。请重试保存。';

  @override
  String get importDraftPrepared => '草稿已准备，保存后会加入日志。';

  @override
  String get importCancelled => '已取消，未保存 QSO。';

  @override
  String get importSaved => '已保存到日志';

  @override
  String get importNotSaved => '未保存 QSO';

  @override
  String get importHistoryFailed => '处理失败，未保存 QSO。';

  @override
  String get importManualReview => '自动处理失败。你可以手动填写或修正字段。';

  @override
  String get importPreparationFailed => '无法准备导入。请重试导入。';

  @override
  String get importHistoryLoadFailed => '无法加载导入历史。';

  @override
  String get clearLogSearch => '清除搜索';

  @override
  String removeLogFilter(String filter) {
    return '移除筛选：$filter';
  }

  @override
  String logCount(int count) {
    return '$count 条 QSO';
  }

  @override
  String reviewSourceExcerpt(String excerpt) {
    return '来源片段：$excerpt';
  }

  @override
  String get logLoadFailed => '无法加载 QSO 日志。';

  @override
  String get manualQso => '手工录入 QSO';

  @override
  String get manualRequiredFields => '填写必填字段后可确认，也可先保存为待确认。';

  @override
  String get skipSetup => '跳过设置';

  @override
  String get invalidManualCallsign => '请输入字母和数字，便携呼号可用 /。';

  @override
  String get recordLocally => '仅本地录音';

  @override
  String get recordLocallyDetail => '保存音频，稍后复核或手动转写。';

  @override
  String get recordingLocalFallback => '实时转写暂不可用。本次录音将保留在此设备上。';

  @override
  String get recordingStorageError => '无法完成录音保存。请重新打开应用，查看是否有可恢复的音频。';

  @override
  String get recordingNotificationHidden => '录音通知已关闭。请返回此页面结束并保存。';

  @override
  String get recordingStartVisible => '请返回通联随记，再开始录音。';

  @override
  String get recordingServiceUnavailable => 'Android 无法维持本次录音。请返回记录页面重新开始。';

  @override
  String get recordingInputUnavailable => '音源已中断。请打开记录查看已保存的音频。';

  @override
  String get recordingMicrophoneSilenced => 'Android 已将麦克风静音。请检查麦克风权限和开关后重新录音。';

  @override
  String get recordingRadioInterrupted => '电台音频已断开。请重新连接电台，或手动选择手机麦克风。';

  @override
  String get satelliteManualRadio => '卫星频率由手动填写。电台读数显示当前接收频率。';

  @override
  String get interruptedRecording => '录音曾中断。可以播放或处理已找回的音频。';

  @override
  String get interruptedNoAudio => '录音曾中断，未找到可播放的音频。可以在此手工补全通联信息。';

  @override
  String get interruptedRecordingShort => '录音曾中断';

  @override
  String get discardInterruptedRecording => '丢弃中断的录音';

  @override
  String get discardInterruptedRecordingConfirm => '删除本次录音、转写及未确认的 QSO 草稿吗？';

  @override
  String get discardInterruptedRecordingFailed => '无法丢弃该录音。请重新打开记录后重试。';

  @override
  String get recordingsRecovered => '已在日志中找到中断的录音记录，可打开复核。';

  @override
  String get recordingPending => '录音已保存在本机。可以手工复核，也可以交给所配置的 AI 服务处理。';

  @override
  String get recordingPendingShort => '音频待处理';

  @override
  String get recordingProcessingFailed => '处理未完成。请检查网络和 AI 设置，再试一次。';

  @override
  String get recordingProcessingFailedShort => '处理失败';

  @override
  String get processRecording => '处理录音';

  @override
  String get processRecordingConsent =>
      '所配置的 AI 服务可能收到音频、转写文本和电台资料。处理遵循当前的录音保留设置。';

  @override
  String get saveBeforeProcessing => '保存修改并重新打开此日志后，即可处理录音。';

  @override
  String get localBackup => '本地备份与恢复';

  @override
  String get localBackupSubtitle => '备份日志、转写、保留的音频与偏好';

  @override
  String get backupScope =>
      '备份包含日志与草稿、转写、QRZ 上传状态、导入历史、保留的音频，以及电台和应用偏好。单个备份上限为 1 GB。';

  @override
  String get backupPrivacy =>
      '备份未加密，可能包含录音与个人资料，请存放在私密位置。备份不包含 API 密钥、供应商连接和模型配置。';

  @override
  String get backupPreview => '备份预览';

  @override
  String backupContents(int logs, int segments, int audio) {
    return '日志与草稿 $logs 条 · 转写片段 $segments 段 · 音频 $audio 个';
  }

  @override
  String backupDuplicates(int count) {
    return '已有记录将保留。此备份中有 $count 个日志 ID 已存在。';
  }

  @override
  String backupMissingAudio(int count) {
    return '制作备份时有 $count 处音频引用无法读取。';
  }

  @override
  String get backupRestoreSettings => '补全默认偏好';

  @override
  String get backupRestoreSettingsDetail => '当前仍为默认值的偏好可从备份补全。';

  @override
  String get backupCreate => '创建备份';

  @override
  String get backupChoose => '选择备份文件';

  @override
  String get backupConfirmRestore => '确认恢复';

  @override
  String get backupSaved => '备份已保存。';

  @override
  String get backupWriteFailed => '无法保存备份。请检查存储空间后重试。';

  @override
  String get backupInvalid => '无法验证备份。请选择受支持、完整且小于 1 GB 的备份文件。';

  @override
  String backupRestored(int added, int skipped) {
    return '已恢复 $added 条日志，跳过 $skipped 条已有日志。';
  }

  @override
  String get backupRestoreFailed => '恢复未完成。已有日志已保留。';

  @override
  String get usageEstimateNotice => '预估按公开标准价计算。折扣、免费额度、税费及应用外用量以供应商账单为准。';

  @override
  String get usageMonth => '本月';

  @override
  String get usageLastMonth => '上月';

  @override
  String get usageAllTime => '全部时间';

  @override
  String get usagePeriod => '统计周期（本地时间）';

  @override
  String get usageValueUnknown => '未知';

  @override
  String get usageNoData => '此周期没有云端调用记录。';

  @override
  String get usageCalls => '已记录调用';

  @override
  String get usageCallSummary => '每次 HTTP 请求尝试或实时连接计一次。历史记录只包含成功返回的调用。';

  @override
  String get usageDuration => '音频处理时长';

  @override
  String usagePartialDuration(String duration, String count) {
    return '已计 $duration，另有 $count 次时长未知';
  }

  @override
  String usageSeconds(String seconds) {
    return '$seconds 秒';
  }

  @override
  String get usageEstimate => '预估费用';

  @override
  String usagePartialCost(String count) {
    return '$count 次费用未知';
  }

  @override
  String get usageAfterRecording => '录后转写';

  @override
  String get usageRealtime => '实时转写';

  @override
  String get usageBackfill => '录音补处理';

  @override
  String get usageStructure => 'QSO 结构化';

  @override
  String get usageAudioImport => '音频导入';

  @override
  String get usageConnectionCheck => '供应商连接测试';

  @override
  String get usageLegacy => '历史调用';

  @override
  String usageUnconfirmed(String count) {
    return '$count 次失败或结果未确认';
  }

  @override
  String usageRateMinute(String price) {
    return '$price／音频分钟 · OpenAI 标准 API';
  }

  @override
  String usageRateSecond(String price) {
    return '$price／音频秒 · 阿里云百炼北京地域';
  }

  @override
  String usageRateTokens(String input, String output) {
    return '每百万文本 Token 输入 $input、输出 $output · OpenAI 标准 API 未缓存价';
  }

  @override
  String get usageRateUnknown => '此模型或接入端点的计价依据未知。';

  @override
  String get usageRateSource => '查看官方计价';

  @override
  String get usageBudget => '每月预算提醒';

  @override
  String get usageBudgetEdit => '设置预算';

  @override
  String get usageBudgetHint => '可按币种设置限额，留空停用该币种提醒。本地日历月内，已知费用达到限额时，每种币只提醒一次。';

  @override
  String usageBudgetProgress(String spent, String limit) {
    return '已估 $spent ／ 预算 $limit';
  }

  @override
  String usageBudgetReached(String currencies) {
    return '已知云端费用达到 $currencies 月预算。';
  }

  @override
  String get usageBudgetInvalid => '输入大于零的金额，或留空。';

  @override
  String get usageBudgetNone => '尚未设置月预算。';

  @override
  String get usageWifiOnly => '仅在 Wi-Fi 下补处理';

  @override
  String get usageWifiDesc => '应用打开时，已授权的架台队列将在 Wi-Fi 可用后继续。手动补处理需在网络可用时重试。';

  @override
  String get usagePause => '暂停云端补处理';

  @override
  String get usagePauseDesc => '队列和原始音频保留在本机。恢复后继续已授权的补处理。';

  @override
  String get usageDeferred => '录音已保留。请检查网络和云端补处理设置后重试。';

  @override
  String get usageReadFailed => '无法读取云端用量，请重新打开此页。';

  @override
  String get usageSaveFailed => '设置保存失败，请重试。';

  @override
  String get usageNetworkWifi => '当前网络为 Wi-Fi';

  @override
  String get usageNetworkOther => '当前网络为有线、移动网络或 VPN';

  @override
  String get usageNetworkOffline => '当前网络已断开';

  @override
  String get usageNetworkUnknown => '当前网络状态未确认';

  @override
  String get localAsrTab => '本地录后';

  @override
  String get localAsrTitle => '端侧转写';

  @override
  String get localAsrEnable => '使用端侧转写';

  @override
  String get localAsrSettingsHelp => '在本机转写已保存的中英文录音，无需云端密钥。录音和转写文本留在本机。';

  @override
  String get localAsrRecordHelp => '模型已安装时，录音保存后会自动在本机转写。需要重试时可打开已保存的录音。';

  @override
  String localAsrRequirements(String bytes) {
    return '多语言 · $bytes 字节（30.7 MiB）· 64 位 Android（arm64 或 x86-64）。建议内存至少 2 GB。';
  }

  @override
  String localAsrInstalled(String bytes) {
    return '已安装 · $bytes 字节';
  }

  @override
  String get localAsrNotInstalled => '尚未安装模型';

  @override
  String localAsrProgress(String received, String total) {
    return '已传输 $received / $total 字节';
  }

  @override
  String get localAsrProcess => '在本机转写';

  @override
  String get localAsrPending => '录音已保存。可以使用端侧模型转写，也可以手动编辑日志。';

  @override
  String get localAsrDownload => '下载模型';

  @override
  String get localAsrDownloadAgain => '重新下载模型';

  @override
  String get localAsrSources => '来源与许可';

  @override
  String get localAsrModelAttribution =>
      '模型权重 · OpenAI Whisper tiny，由 whisper.cpp 项目转换为 Q5_1，托管于 Hugging Face。采用 MIT 许可。';

  @override
  String get localAsrEngineAttribution =>
      '端侧引擎 · ggml 作者维护的 whisper.cpp v1.9.6，采用 MIT 许可。再分发时需保留对应的版权和许可声明。';

  @override
  String localAsrManualImport(String fileName) {
    return '手动安装时，从模型来源页面将 $fileName 保存到设备，再用「导入模型文件」选择它。应用会先校验文件再安装。';
  }

  @override
  String get localAsrModelSource => '模型来源文件';

  @override
  String get localAsrModelLicense => '模型 MIT 许可';

  @override
  String get localAsrEngineLicense => '引擎源码与 MIT 许可';

  @override
  String get localAsrLinkFailed => '无法打开链接。仍可在本页查看来源和许可说明。';

  @override
  String get localAsrImport => '导入模型文件';

  @override
  String get localAsrVerify => '校验模型';

  @override
  String get localAsrDelete => '删除模型';

  @override
  String get localAsrInstallSuccess => '模型校验通过，已安装。';

  @override
  String get localAsrVerifySuccess => '模型完整性校验通过。';

  @override
  String get localAsrDeleteSuccess => '模型已删除。';

  @override
  String get localAsrUnsupported => '端侧转写需要 64 位 Android。';

  @override
  String get localAsrMissing => '请在「设置 → 端侧转写」安装模型，再重试。';

  @override
  String get localAsrCorrupt => '模型大小或校验值不符，请重新下载或导入支持的文件。';

  @override
  String get localAsrBusy => '模型正在使用，请在当前操作结束后重试。';

  @override
  String get localAsrSpace => '设备空间不足，请清理存储空间后重试。';

  @override
  String get localAsrDownloadFailed => '模型下载失败。请检查网络或导入模型文件。';

  @override
  String get localAsrDownloadTimeout => '连接模型站点或传输超时。可重试，或从电脑保存模型文件后导入。';

  @override
  String get localAsrDownloadDns => '无法解析模型站点。请检查网络，或导入已下载的模型文件。';

  @override
  String get localAsrDownloadTls => '模型站点的安全连接失败。可导入已下载并校验的模型文件。';

  @override
  String get localAsrDownloadSource => '模型站点暂时无法提供文件。可重试，或导入已下载的模型文件。';

  @override
  String get localAsrCopyDiagnostics => '复制模型诊断';

  @override
  String get localAsrImportHelp =>
      '手机无法下载时，可从电脑保存同名文件到手机的「下载」，再选择「导入模型文件」。应用会校验文件。';

  @override
  String get localAsrStorage => '无法打开或保存模型文件。请检查存储后重试。';

  @override
  String get localAsrCancelled => '已取消模型传输。';

  @override
  String get localAsrAudio => '端侧转写需要 16 kHz 单声道 PCM WAV 录音。';

  @override
  String get localAsrTooLong => '这段录音超过端侧处理的两小时上限。';

  @override
  String get localAsrEmpty => '未识别到语音。可以播放录音检查，或手动编辑日志。';

  @override
  String get localAsrFailed => '端侧转写失败。录音已保留，可以重试。';

  @override
  String get segmentReviewTitle => '复核录音分段';

  @override
  String get segmentReviewHelp => '复听转写片段。勾选边界可拆分，取消勾选可合并。调整仅用于这份录音。';

  @override
  String get segmentReviewProtected => '已确认的信息或表单编辑保护了这些边界。你仍可核对转写证据。';

  @override
  String get segmentReviewUntimed => '调整边界需要有效的转写时间。你可以在这里核对文字，并回到草稿复听录音。';

  @override
  String get segmentReviewLoadError => '未能载入这份录音。如果记录已变更，请重新打开当前草稿。';

  @override
  String get segmentReviewSaveError => '未能保存分段边界。请重试，如果草稿已变更，请重新打开录音。';

  @override
  String get segmentUseSuggestions => '选中建议边界';

  @override
  String segmentPartCount(int count) {
    return '这份录音将生成 $count 条草稿';
  }

  @override
  String get segmentUseEvidence => '将证据带回复核草稿';

  @override
  String get segmentFieldEvidence => '这条草稿的字段证据';

  @override
  String get segmentUnassignedCall => '归属待确认';

  @override
  String get segmentUnassignedReport => '方向待确认的 RST';

  @override
  String get segmentSplitHere => '从这里开始下一条通联';

  @override
  String segmentSuggestedCall(String callsign) {
    return '建议下一条通联：$callsign';
  }

  @override
  String get segmentCallTarget => '呼叫目标';

  @override
  String get segmentCallThirdParty => '第三方';

  @override
  String get segmentCallOverheard => '旁听';

  @override
  String get segmentApplyBoundaries => '保存录音分段';

  @override
  String get segmentOtherQth => '对方 QTH';

  @override
  String get segmentOtherRig => '对方电台';

  @override
  String get segmentOtherAntenna => '对方天线';

  @override
  String get segmentOtherPower => '对方功率';

  @override
  String get fieldTemplate => '野外活动模板';

  @override
  String get fieldOrdinary => '普通通联';

  @override
  String get fieldStartSession => '开始活动场次';

  @override
  String get fieldQsoActivity => '野外活动';

  @override
  String get fieldEditActivity => '编辑活动信息';

  @override
  String get fieldActivationNumber => '活动编号';

  @override
  String get fieldActivationNumberHelp => '选填，用于标记本次活动。';

  @override
  String get fieldHunterHelp => '仅联络对方活动台时可留空。';

  @override
  String fieldOwnReference(String program) {
    return '我方 $program 参考编号';
  }

  @override
  String fieldContactReference(String program) {
    return '对方 $program 参考编号';
  }

  @override
  String fieldInvalidReference(String program, String example) {
    return '请输入类似 $example 的 $program 参考编号。';
  }

  @override
  String get fieldSavedCallsign => '此呼号来自该活动场次的记录。';

  @override
  String get fieldContactChanged => '当前通联已切换。请重新打开活动信息进行编辑。';

  @override
  String get fieldExportSession => '导出本场通联';

  @override
  String get fieldExportReviewed => '已确认和已导出';

  @override
  String get recordingSetup => '录音与转写';

  @override
  String get recordingSetupHelp => '选择下次通联的记录方式，可在记录页随时切换。';

  @override
  String get recordOnly => '只录音';

  @override
  String get deviceTranscription => '本机录后转写';

  @override
  String get cloudTranscription => '云端录后转写';

  @override
  String get cloudTranscriptionTab => '云端录后';

  @override
  String get recordSetupLocalTab => '本机录后';

  @override
  String get liveCaptions => '实时字幕';

  @override
  String get optionalLogAi => 'AI 整理日志（可选）';

  @override
  String get optionalLogAiHelp => '将转写文字和电台资料发送给所选服务，可能产生费用。可单独使用转写。';

  @override
  String get setupLocalAudio => '音频留在本机。';

  @override
  String get setupDeviceHelp => '录音保存后在本机转写，可从复核页重试。';

  @override
  String get setupCloudAudio => '录音结束时将手机音频发往所选服务，可能产生费用。';

  @override
  String get setupLiveAudio => '录音时将音频发往通义，可能产生费用。';

  @override
  String get setupRadioAfter => '此模式下 VR-N76 的音频留在本机，可在复核页使用本机转写。';

  @override
  String get setupCurrentMode => '记录页已选';

  @override
  String get setupCanUse => '可用';

  @override
  String get setupNeedsConfig => '待配置';

  @override
  String get setupUnchecked => '已配置 · 未验证';

  @override
  String get setupChecked => '已验证连接';

  @override
  String setupSelectedService(String name) {
    return '当前服务：$name';
  }

  @override
  String get setupAvailableActions => '配置转写';

  @override
  String get setupManageService => '更改服务';

  @override
  String get setupUseMode => '用于记录';

  @override
  String get setupSavedKey => '已保存密钥 ••••••••';

  @override
  String get setupKeyNeeded => '填写此服务和地址对应的 API 密钥。';

  @override
  String setupNewService(String name) {
    return '添加 $name';
  }

  @override
  String get setupChooseService => '选择服务';

  @override
  String get setupAdvanced => '高级设置';

  @override
  String get setupSaveFailed => '配置保存失败。检查输入后可在此重试。';

  @override
  String get setupLoadFailed => '无法读取配置，请重试。';

  @override
  String get setupNoSafeProbe => '实际连通性将在使用此服务时检验。';

  @override
  String get setupDisableAi => '停用 AI 整理';

  @override
  String get setupEnableDevice => '使用本机转写';

  @override
  String get setupDeviceInstalledIdle => '已安装 · 未启用';

  @override
  String get setupDeviceReady => '已安装 · 已启用';

  @override
  String get setupDeviceLoading => '正在读取模型状态…';

  @override
  String get setupDeviceVerify => '正在校验模型文件…';

  @override
  String get setupDeviceImport => '正在导入模型…';

  @override
  String get setupDeviceFailed => '下载失败。可重试或导入模型文件。';

  @override
  String get setupRadioService => '实时服务';

  @override
  String get setupRadioAuthorized => '已授权发送';

  @override
  String get setupRadioNotAuthorized => '待授权发送';

  @override
  String get setupRadioConnect => '连接 VR-N76';

  @override
  String get setupRadioAllow => '授权实时字幕';

  @override
  String get setupRecordCloud => '开始记录并用云端转写';

  @override
  String get setupRecordLive => '开始记录并显示实时字幕';

  @override
  String get setupModelAdvancedHint => '填写此用途兼容的模型标识。';

  @override
  String get setupProviderChanged => '更改服务地址后，请重新填写 API 密钥。';

  @override
  String get setupConfigureAi => '配置 AI 整理';

  @override
  String get setupManageLocal => '管理本机模型';

  @override
  String get setupGoToRecord => '进入记录';

  @override
  String get setupCurrentShort => '当前';

  @override
  String get setupUseShort => '使用';

  @override
  String get setupSetUpShort => '配置';

  @override
  String get setupInstallShort => '安装';

  @override
  String get setupManageShort => '管理';

  @override
  String get setupChangeShort => '更改';

  @override
  String get setupLoading => '正在读取配置…';

  @override
  String get setupAiOff => '未启用';

  @override
  String get setupDeviceAudioShort => '录音在本机转写。';

  @override
  String get setupCloudAudioShort => '录完上传音频，可能计费。';

  @override
  String get setupLiveAudioShort => '录音时上传音频，可能计费。';

  @override
  String get setupAiAudioShort => '发送文字和电台资料，可能计费。';

  @override
  String setupManageTask(String task) {
    return '更改$task的服务';
  }

  @override
  String get setupRadioLinked => '蓝牙已连接';

  @override
  String get setupRadioDisconnected => '蓝牙未连接';

  @override
  String get satelliteQso => '卫星通联';

  @override
  String get satelliteStartSession => '开始卫星场次';

  @override
  String get satelliteCardTx => '上行发射';

  @override
  String get satelliteName => '卫星名称';

  @override
  String get satelliteUplink => '上行（本台发射）';

  @override
  String get satelliteDownlink => '下行（本台接收）';

  @override
  String get satelliteUnknown => '未知';

  @override
  String get satelliteOptional => '未知信息可以留空。';

  @override
  String get satelliteInvalidName => 'ADIF 卫星名称请使用 ASCII 字符。';

  @override
  String get satelliteRequirements => '填写呼号、时间和双方信号报告后即可确认。';

  @override
  String satelliteDirectionValue(String direction, String value) {
    return '$direction · $value';
  }
}
