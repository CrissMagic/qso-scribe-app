part of 'screens.dart';

class _CallsignHistoryScreen extends ConsumerStatefulWidget {
  const _CallsignHistoryScreen({required this.callsign, this.excludeId});

  final String callsign;
  final String? excludeId;

  @override
  ConsumerState<_CallsignHistoryScreen> createState() =>
      _CallsignHistoryScreenState();
}

class _CallsignHistoryScreenState
    extends ConsumerState<_CallsignHistoryScreen> {
  late Future<List<QsoDraft>> _history = _load();

  Future<List<QsoDraft>> _load() => ref
      .read(qsoRepositoryProvider)
      .callsignHistory(widget.callsign, excludeId: widget.excludeId);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.callsignHistory)),
      body: SafeArea(
        child: FutureBuilder(
          future: _history,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return Center(
                child: CircularProgressIndicator(
                  semanticsLabel: l10n.processing,
                ),
              );
            }
            final logs = snapshot.data ?? const <QsoDraft>[];
            final bands = {for (final log in logs) effectiveAdifBand(log)}
              ..remove('');
            return ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: logs.length + 1,
              itemBuilder: (context, index) {
                if (index != 0) {
                  final log = logs[index - 1];
                  return Card(
                    child: ListTile(
                      title: Text(_contactSummary(context, log)),
                      subtitle: Text(
                        _contactDetails(context, log, includeSummary: false),
                      ),
                    ),
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(widget.callsign, style: textTheme.appPageTitle),
                    const SizedBox(height: 8),
                    Text(l10n.callsignHistoryDesc),
                    const SizedBox(height: 16),
                    if (snapshot.hasError) ...[
                      Text(l10n.callsignHistoryFailed),
                      OutlinedButton(
                        onPressed: () => setState(() => _history = _load()),
                        child: Text(l10n.retry),
                      ),
                    ] else if (logs.isEmpty)
                      Text(l10n.callsignHistoryEmpty)
                    else ...[
                      Text(
                        l10n.callsignHistoryLast(
                          _contactTime(context, logs.first),
                        ),
                      ),
                      if (bands.isNotEmpty)
                        Text(l10n.callsignHistoryBands(bands.join(' · '))),
                      const SizedBox(height: 16),
                    ],
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}

String _contactTime(BuildContext context, QsoDraft qso) {
  final time = qso.dateTime.value;
  if (time == null) return '—';
  final minutePrecision = qso.adifDetails?.minutePrecision == true;
  final format = DateFormat(
    minutePrecision ? 'yyyy-MM-dd HH:mm' : 'yyyy-MM-dd HH:mm:ss',
  );
  final utc = '${format.format(time.toUtc())} UTC';
  return minutePrecision ? context.l10n.adifMinutePrecision(utc) : utc;
}

String _contactSummary(BuildContext context, QsoDraft qso) => [
  _contactTime(context, qso),
  if (qso.satellite case final satellite?) ...[
    ..._satelliteLabels(context.l10n, satellite),
  ] else ...[
    if (effectiveAdifBand(qso) case final band when band.isNotEmpty)
      qso.band.value.trim().isEmpty
          ? '$band (${context.l10n.exportBandFromFrequency})'
          : band,
    if (qso.frequency.value.isNotEmpty) '${qso.frequency.value} MHz',
    if (qso.mode.value.isNotEmpty) qso.mode.value,
    ?qso.adifDetails?.submode,
  ],
  ?qso.fmoRelayName,
].join(' · ');

String _contactDetails(
  BuildContext context,
  QsoDraft qso, {
  bool includeSummary = true,
}) {
  final l10n = context.l10n;
  final details = [
    if (includeSummary) _contactSummary(context, qso),
    if (qso.sentRst.value.isNotEmpty)
      l10n.adifDetail(l10n.sentRst, qso.sentRst.value),
    if (qso.receivedRst.value.isNotEmpty)
      l10n.adifDetail(l10n.receivedRst, qso.receivedRst.value),
    if (qso.name case final name? when name.value.isNotEmpty)
      l10n.adifDetail(l10n.name, name.value),
    if (qso.qth case final qth? when qth.value.isNotEmpty)
      l10n.adifDetail(l10n.qth, qth.value),
    if (qso.rig case final rig? when rig.value.isNotEmpty)
      l10n.adifDetail(l10n.adifMyRig, rig.value),
    if (qso.adifDetails?.contactRig case final rig?)
      l10n.adifDetail(l10n.adifContactRig, rig),
    if (qso.antenna case final antenna? when antenna.value.isNotEmpty)
      l10n.adifDetail(l10n.antenna, antenna.value),
    if (qso.power case final power? when power.value.isNotEmpty)
      l10n.adifDetail(l10n.power, power.value),
    if (qso.notes case final notes? when notes.value.isNotEmpty)
      l10n.adifDetail(l10n.notes, notes.value),
  ];
  return details.join('\n');
}
