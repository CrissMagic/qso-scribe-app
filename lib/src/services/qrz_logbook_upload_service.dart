import 'dart:async';

import 'package:http/http.dart' as http;

import '../data/adif_codec.dart';
import '../domain/app_models.dart';
import '../domain/qrz_upload.dart';

enum QrzUploadFailureReason {
  missingApiKey,
  requiredFieldsMissing,
  httpError,
  networkError,
  rejected,
  badResponse,
}

class QrzUploadException implements Exception {
  const QrzUploadException(this.reason);

  final QrzUploadFailureReason reason;

  @override
  String toString() => reason.name;
}

class QrzUploadResult {
  const QrzUploadResult({this.remoteId});

  final String? remoteId;
}

class QrzLogbookUploadService {
  QrzLogbookUploadService({
    http.Client? httpClient,
    Uri? endpoint,
    Duration timeout = const Duration(seconds: 30),
  }) : _httpClient = httpClient ?? http.Client(),
       _endpoint = endpoint ?? Uri.parse('https://logbook.qrz.com/api'),
       _timeout = timeout;

  final http.Client _httpClient;
  final Uri _endpoint;
  final Duration _timeout;

  Future<QrzUploadResult> upload({
    required String apiKey,
    required QsoDraft qso,
  }) async {
    if (apiKey.trim().isEmpty) {
      throw const QrzUploadException(QrzUploadFailureReason.missingApiKey);
    }
    if (qrzFieldBlock(qso) != null) {
      throw const QrzUploadException(
        QrzUploadFailureReason.requiredFieldsMissing,
      );
    }

    final request = http.Request('POST', _endpoint)
      ..followRedirects = false
      ..headers['User-Agent'] = 'qso-scribe-app'
      ..bodyFields = {
        'KEY': apiKey.trim(),
        'ACTION': 'INSERT',
        'ADIF': toAdifRecord(qso),
      };
    final http.Response response;
    try {
      response = await _httpClient
          .send(request)
          .then(http.Response.fromStream)
          .timeout(_timeout);
    } catch (_) {
      throw const QrzUploadException(QrzUploadFailureReason.networkError);
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw const QrzUploadException(QrzUploadFailureReason.httpError);
    }

    final fields = parseQrzUploadResponse(response.body);
    final result = fields['RESULT']?.toUpperCase();
    final count = fields['COUNT'];
    final logId = fields['LOGID'] ?? fields['LOGIDS'];
    if (result == 'OK' &&
        count == '1' &&
        logId != null &&
        RegExp(r'^[1-9][0-9]*$').hasMatch(logId)) {
      return QrzUploadResult(remoteId: logId);
    }
    if ((result == 'FAIL' || result == 'AUTH') &&
        (count == null || count == '0') &&
        logId == null &&
        !isQrzDuplicateRejection(fields['REASON'] ?? '')) {
      throw const QrzUploadException(QrzUploadFailureReason.rejected);
    }
    throw const QrzUploadException(QrzUploadFailureReason.badResponse);
  }

  void close() => _httpClient.close();
}

Map<String, String> parseQrzUploadResponse(String body) {
  final result = <String, String>{};
  for (final part in body.split(RegExp(r'[\r\n&]+'))) {
    final index = part.indexOf('=');
    if (index <= 0) {
      continue;
    }
    final key = part.substring(0, index).trim().toUpperCase();
    if (result.containsKey(key)) return const {};
    result[key] = part.substring(index + 1).trim();
  }
  return result;
}
