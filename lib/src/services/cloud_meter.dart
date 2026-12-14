import 'dart:async';
import 'dart:math';

import '../data/token_usage_repository.dart';
import '../domain/app_models.dart';

/// Carries the recording-specific policy through the existing intake pipeline.
/// Other requests and concurrent recordings keep their own context.
class RecordingCloudContext {
  const RecordingCloudContext({
    required this.kind,
    required this.beforeRequest,
    required this.saveTranscript,
  });

  final CloudUsageKind kind;
  final Future<void> Function() beforeRequest;
  final Future<void> Function(String) saveTranscript;

  static final _key = Object();

  static RecordingCloudContext? get current =>
      Zone.current[_key] as RecordingCloudContext?;

  Future<T> run<T>(Future<T> Function() operation) =>
      runZoned(operation, zoneValues: {_key: this});
}

class CloudProcessingDeferred implements Exception {
  const CloudProcessingDeferred();
}

class CloudMeter {
  CloudMeter(this._repository, {this.onChanged});

  final TokenUsageRepository _repository;
  final void Function()? onChanged;
  static final _random = Random.secure();

  CloudAttempt start({
    required String provider,
    required String model,
    required CloudUsageKind kind,
    String? priceScope,
    int? audioMs,
  }) {
    final createdAt = DateTime.now().toUtc();
    final id =
        'tu-${createdAt.microsecondsSinceEpoch}-${_random.nextInt(1 << 32)}';
    final inserted = _write(
      () => _repository.insertRecord(
        id: id,
        createdAt: createdAt,
        provider: provider,
        model: model,
        taskType: kind.name,
        usage: null,
        audioMs: audioMs,
        outcome: CloudUsageOutcome.submitted,
        priceScope: priceScope,
      ),
    );
    return CloudAttempt._(this, id, inserted);
  }

  Future<void> _write(Future<void> Function() operation) async {
    try {
      await operation();
      onChanged?.call();
    } catch (_) {
      // Local usage storage must not interrupt recognition or recording.
    }
  }
}

class CloudAttempt {
  CloudAttempt._(this._meter, this._id, this._inserted);

  final CloudMeter _meter;
  final String _id;
  final Future<void> _inserted;
  Future<void>? _completion;

  Future<void> finish({
    required CloudUsageOutcome outcome,
    TokenUsage? usage,
    int? audioMs,
  }) => _completion ??= _inserted.then(
    (_) => _meter._write(
      () => _meter._repository.completeRecord(
        _id,
        outcome: outcome,
        usage: usage,
        audioMs: audioMs,
      ),
    ),
  );
}
