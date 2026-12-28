import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';

enum ApiErrorKind {
  network,
  timeout,
  unauthorized,
  forbidden,
  blocked,
  notFound,
  conflict,
  rateLimited,
  quotaExceeded,
  server,
  badResponse,
}

/// One exception type for every failure the app can see: Dio transport errors,
/// our JSON envelope, R2 XML, and Cloudflare's HTML limit pages.
class ApiException implements Exception {
  const ApiException({
    required this.kind,
    required this.message,
    this.code = '',
    this.status,
    this.retryAfter,
    this.requestId = '',
    this.diagnostic = '',
  });

  final ApiErrorKind kind;
  final String message;
  final String code;
  final int? status;
  final Duration? retryAfter;
  final String requestId;

  /// Redacted transport/HTTP detail for debug logs, never shown as the UI message.
  final String diagnostic;

  bool get retryable =>
      kind == ApiErrorKind.network ||
      kind == ApiErrorKind.timeout ||
      kind == ApiErrorKind.server ||
      kind == ApiErrorKind.rateLimited;

  /// What the user reads. Short, calm, never a stack trace.
  String get userMessage => switch (kind) {
    ApiErrorKind.network =>
      'Could not connect to Ghosst. Check your Wi-Fi or mobile data and try again.',
    ApiErrorKind.timeout => 'The response is taking too long. Try again.',
    ApiErrorKind.unauthorized => 'Your session has expired. Sign in again.',
    ApiErrorKind.forbidden => switch (code) {
      'account_banned' =>
        'Your account has been suspended. Contact support if you think this is a mistake.',
      'not_owner' => 'This item does not belong to your account.',
      'reels_post_banned' =>
        'You cannot post reels right now. You can still browse and chat.',
      'reels_admin_only' => 'Only admins can post reels.',
      _ =>
        message.isNotEmpty && message != 'HTTP 403'
            ? message
            : 'You do not have permission to do that.',
    },
    ApiErrorKind.blocked =>
      'Ghosst was blocked by the server or network security service. Try another Wi-Fi or mobile data.',
    ApiErrorKind.notFound => 'This item is no longer available.',
    ApiErrorKind.conflict => message,
    ApiErrorKind.rateLimited => 'Too many requests. Try again in a bit.',
    ApiErrorKind.quotaExceeded =>
      'The server quota is full for today. Come back tomorrow — your coins are safe.',
    ApiErrorKind.server => switch (code) {
      'server_busy' => 'The server is full right now. Try again in a bit.',
      'server_schema' =>
        'The server is missing some setup. Please tell an admin.',
      _ => 'There is a problem with the server. Try again.',
    },
    ApiErrorKind.badResponse => 'The server response could not be understood.',
  };

  int? get retryAfterSeconds => retryAfter?.inSeconds;

  factory ApiException.fromDio(DioException e) {
    final diagnostic = describeDioException(e);
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return ApiException(
          kind: ApiErrorKind.timeout,
          message: e.message ?? 'Timeout',
          retryAfter: const Duration(seconds: 2),
          diagnostic: diagnostic,
        );
      case DioExceptionType.connectionError:
        return ApiException(
          kind: ApiErrorKind.network,
          message: e.message ?? 'Network error',
          diagnostic: diagnostic,
        );
      default:
        break;
    }

    final response = e.response;
    if (response == null) {
      return ApiException(
        kind: ApiErrorKind.network,
        message: e.message ?? 'Network error',
        diagnostic: diagnostic,
      );
    }

    final status = response.statusCode;
    final data = response.data;
    final requestId = _header(response, 'x-request-id') ?? '';
    final retryAfter = _parseRetryAfter(_header(response, 'retry-after'));

    // R2 answers presigned PUT/GET failures with S3 XML.
    if (data is String && data.contains('<Error>')) {
      final code =
          RegExp(r'<Code>([^<]+)</Code>').firstMatch(data)?.group(1) ?? '';
      return ApiException(
        kind: code == 'SignatureDoesNotMatch' || code == 'AccessDenied'
            ? ApiErrorKind.forbidden
            : ApiErrorKind.badResponse,
        message: code.isEmpty ? 'Storage error' : code,
        code: code,
        status: status,
        diagnostic: diagnostic,
      );
    }

    // A 403 without our JSON error envelope is an edge/host block, not a
    // permission failure from PHP (including empty and plain-text responses).
    if (status == 403 && !(data is Map && data['error'] is Map)) {
      return ApiException(
        kind: ApiErrorKind.blocked,
        message: 'Blocked by server security',
        code: 'gateway_blocked',
        status: status,
        requestId: requestId,
        diagnostic: diagnostic,
      );
    }

    // Cloudflare quota/CPU pages arrive as HTML with 429 or 503.
    if (data is String && _isCloudflarePage(data)) {
      return ApiException(
        kind: ApiErrorKind.quotaExceeded,
        message: 'Cloudflare limit',
        status: status,
        retryAfter: retryAfter,
        requestId: requestId,
        diagnostic: diagnostic,
      );
    }

    // Our envelope: { ok: false, error: { code, message, requestId } }
    if (data is Map && data['error'] is Map) {
      final error = data['error'] as Map;
      return ApiException(
        kind: _kindFor(status),
        message: (error['message'] as String?) ?? 'Request failed',
        code: (error['code'] as String?) ?? '',
        status: status,
        retryAfter: retryAfter,
        requestId: (error['requestId'] as String?) ?? requestId,
        diagnostic: diagnostic,
      );
    }

    if (status == 429) {
      return ApiException(
        kind: ApiErrorKind.rateLimited,
        message: 'Too many requests',
        status: status,
        retryAfter: retryAfter ?? const Duration(seconds: 30),
        requestId: requestId,
        diagnostic: diagnostic,
      );
    }

    return ApiException(
      kind: _kindFor(status),
      message: 'HTTP ${status ?? 'error'}',
      status: status,
      retryAfter: retryAfter,
      requestId: requestId,
      diagnostic: diagnostic,
    );
  }

  static ApiErrorKind _kindFor(int? status) => switch (status) {
    401 => ApiErrorKind.unauthorized,
    403 => ApiErrorKind.forbidden,
    404 => ApiErrorKind.notFound,
    409 || 402 => ApiErrorKind.conflict,
    429 => ApiErrorKind.rateLimited,
    final s? when s >= 500 => ApiErrorKind.server,
    _ => ApiErrorKind.badResponse,
  };

  static bool _isCloudflarePage(String body) {
    final lower = body.toLowerCase();
    if (!lower.contains('<html') && !lower.contains('cloudflare')) return false;
    return body.contains('1027') ||
        body.contains('1015') ||
        body.contains('1102') ||
        lower.contains('error code') ||
        lower.contains('just a moment');
  }

  static String? _header(Response<dynamic> response, String name) {
    for (final entry in response.headers.map.entries) {
      if (entry.key.toLowerCase() == name && entry.value.isNotEmpty) {
        return entry.value.first;
      }
    }
    return null;
  }

  static Duration? _parseRetryAfter(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final seconds = int.tryParse(raw.trim());
    if (seconds != null) return Duration(seconds: seconds.clamp(1, 3600));
    try {
      final delta = DateTime.parse(raw).difference(DateTime.now());
      return delta.isNegative ? const Duration(seconds: 1) : delta;
    } catch (_) {
      return null;
    }
  }

  @override
  String toString() =>
      requestId.isEmpty ? userMessage : '$userMessage (ref $requestId)';
}

/// Safe, structured detail for debug logs. Request/response bodies are never
/// logged wholesale: auth envelopes are allowlisted and other maps are redacted.
String describeDioException(DioException error) {
  final parts = <String>['dio=${error.type.name}'];
  final cause = error.error;
  if (cause is SocketException) {
    parts.add('cause=SocketException message=${cause.message}');
    if (cause.osError != null) {
      parts.add(
        'osError=${cause.osError?.errorCode}:${cause.osError?.message}',
      );
    }
  } else if (cause is HandshakeException) {
    parts.add('cause=HandshakeException message=${cause.message}');
    if (cause.osError != null) {
      parts.add(
        'osError=${cause.osError?.errorCode}:${cause.osError?.message}',
      );
    }
  } else if (cause != null) {
    parts.add('cause=${cause.runtimeType}');
  }

  final response = error.response;
  if (response != null) {
    parts.add('status=${response.statusCode}');
    final requestId = ApiException._header(response, 'x-request-id');
    if (requestId != null) parts.add('requestId=$requestId');
    final cfRay = ApiException._header(response, 'cf-ray');
    if (cfRay != null) parts.add('cfRay=$cfRay');
    final body = _diagnosticBody(response.data);
    if (body.isNotEmpty) parts.add('body=$body');
  }
  return parts.join(' ');
}

String _diagnosticBody(Object? data) {
  if (data is String) {
    final lower = data.toLowerCase();
    final edgeCode = RegExp(r'error\s*code\s*[:#]?\s*(\d{3,4})', caseSensitive: false)
        .firstMatch(data)
        ?.group(1);
    if (edgeCode != null) return 'gatewayError=$edgeCode';
    if (lower.contains('<html') || lower.contains('cloudflare')) {
      return 'htmlResponse';
    }
    return 'textResponse';
  }
  if (data is Map && data['error'] is Map) {
    final error = data['error'] as Map;
    return jsonEncode({
      'code': error['code'],
      'requestId': error['requestId'],
    });
  }
  if (data != null) return '<redacted ${data.runtimeType}>';
  return '';
}
