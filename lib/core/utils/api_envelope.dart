import 'dart:convert';

import 'package:flutter/foundation.dart';

/// Structured message block from Rule 28 Option 2 JSON responses.
@immutable
class ApiMessage {
  const ApiMessage({
    required this.code,
    required this.text,
    this.details,
  });

  final String code;
  final String text;
  final Map<String, dynamic>? details;

  /// Parses an Option 2 `message` object or falls back cleanly for legacy
  /// string messages.
  factory ApiMessage.fromDynamic(
    Object? rawMessage, {
    required int statusCode,
    Object? rawDetail,
  }) {
    if (rawMessage is Map<String, dynamic>) {
      final String code = (rawMessage['code'] as String? ?? '').trim();
      final String text = (rawMessage['text'] as String? ?? '').trim();
      final Object? rawDetails = rawMessage['details'];
      final Map<String, dynamic>? details = rawDetails is Map<String, dynamic>
          ? Map<String, dynamic>.unmodifiable(rawDetails)
          : null;
      return ApiMessage(
        code: code.isNotEmpty ? code : _defaultCodeForStatus(statusCode),
        text: text.isNotEmpty ? text : _defaultTextForStatus(statusCode),
        details: details,
      );
    }

    if (rawMessage is String && rawMessage.trim().isNotEmpty) {
      return ApiMessage(
        code: _defaultCodeForStatus(statusCode),
        text: rawMessage.trim(),
      );
    }

    if (rawDetail is String && rawDetail.trim().isNotEmpty) {
      return ApiMessage(
        code: _defaultCodeForStatus(statusCode),
        text: rawDetail.trim(),
      );
    }

    return ApiMessage(
      code: _defaultCodeForStatus(statusCode),
      text: _defaultTextForStatus(statusCode),
    );
  }

  static String _defaultCodeForStatus(int statusCode) {
    if (statusCode >= 200 && statusCode < 300) {
      return 'ok';
    }
    switch (statusCode) {
      case 400:
        return 'bad_request';
      case 401:
        return 'authentication_required';
      case 403:
        return 'forbidden';
      case 404:
        return 'not_found';
      case 405:
        return 'method_not_allowed';
      case 409:
        return 'conflict';
      case 413:
        return 'payload_too_large';
      case 415:
        return 'unsupported_media_type';
      case 422:
        return 'validation_error';
      case 429:
        return 'rate_limited';
      case 502:
        return 'upstream_unavailable';
      case 503:
        return 'service_unavailable';
      default:
        return 'http_error';
    }
  }

  static String _defaultTextForStatus(int statusCode) {
    if (statusCode >= 200 && statusCode < 300) {
      return 'Request succeeded.';
    }
    switch (statusCode) {
      case 400:
        return 'The request is not valid.';
      case 401:
        return 'Authentication is required.';
      case 403:
        return 'Access is denied.';
      case 404:
        return 'The requested resource was not found.';
      case 409:
        return 'The request conflicted with the current state.';
      case 413:
        return 'The uploaded file exceeds the size limit.';
      case 415:
        return 'The file format is not supported.';
      case 422:
        return 'The submitted values are not valid.';
      case 429:
        return 'Too many requests. Try again later.';
      case 502:
      case 503:
        return 'The service is temporarily unavailable.';
      default:
        return 'Request failed with HTTP status $statusCode.';
    }
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'code': code,
      'text': text,
      if (details != null) 'details': details,
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ApiMessage &&
          runtimeType == other.runtimeType &&
          code == other.code &&
          text == other.text &&
          mapEquals(details, other.details);

  @override
  int get hashCode => Object.hash(code, text, details?.length);
}

/// Typed Rule 28 Option 2 envelope containing [message] and parsed [data].
@immutable
class ApiEnvelope<T> {
  const ApiEnvelope({
    required this.statusCode,
    required this.message,
    required this.data,
  });

  final int statusCode;
  final ApiMessage message;
  final T? data;

  bool get isSuccess => statusCode >= 200 && statusCode < 300;

  /// Parses an HTTP response body into an [ApiEnvelope].
  ///
  /// Supports both Rule 28 Option 2 (`{"message":{"code","text","details"?},"data":...}`)
  /// and backward-compatible legacy string messages (`{"message":"...","data":...}`).
  static ApiEnvelope<T> parse<T>({
    required int statusCode,
    required String rawBody,
    T Function(Object? rawData)? decodeData,
  }) {
    final String trimmed = rawBody.trim();
    if (trimmed.isEmpty) {
      return ApiEnvelope<T>(
        statusCode: statusCode,
        message: ApiMessage.fromDynamic(null, statusCode: statusCode),
        data: null,
      );
    }

    Object? decoded;
    try {
      decoded = jsonDecode(trimmed);
    } catch (_) {
      return ApiEnvelope<T>(
        statusCode: statusCode,
        message: ApiMessage(
          code: statusCode >= 200 && statusCode < 300
              ? 'invalid_response_body'
              : ApiMessage.fromDynamic(null, statusCode: statusCode).code,
          text: statusCode >= 200 && statusCode < 300
              ? 'The server returned an invalid JSON payload.'
              : ApiMessage.fromDynamic(null, statusCode: statusCode).text,
        ),
        data: null,
      );
    }

    if (decoded is! Map<String, dynamic>) {
      return ApiEnvelope<T>(
        statusCode: statusCode,
        message: ApiMessage.fromDynamic(null, statusCode: statusCode),
        data: null,
      );
    }

    final ApiMessage message = ApiMessage.fromDynamic(
      decoded['message'],
      statusCode: statusCode,
      rawDetail: decoded['detail'],
    );
    final Object? rawData = decoded['data'];
    final T? parsedData = (rawData != null && decodeData != null)
        ? decodeData(rawData)
        : (rawData is T ? rawData : null);

    return ApiEnvelope<T>(
      statusCode: statusCode,
      message: message,
      data: parsedData,
    );
  }

  /// Returns non-null [data] on success or throws [ApiException].
  T requireData() {
    if (!isSuccess) {
      throw ApiException.fromEnvelope(this);
    }
    final T? value = data;
    if (value == null) {
      throw ApiException(
        statusCode: statusCode,
        code: 'missing_response_data',
        text: 'The server response did not include expected data.',
        details: message.details,
      );
    }
    return value;
  }
}

/// Typed exception raised when an API request fails or returns an error envelope.
@immutable
class ApiException implements Exception {
  const ApiException({
    required this.statusCode,
    required this.code,
    required this.text,
    this.details,
  });

  factory ApiException.fromEnvelope(ApiEnvelope<Object?> envelope) {
    return ApiException(
      statusCode: envelope.statusCode,
      code: envelope.message.code,
      text: envelope.message.text,
      details: envelope.message.details,
    );
  }

  final int statusCode;
  final String code;
  final String text;
  final Map<String, dynamic>? details;

  bool get isUnauthorized => statusCode == 401;
  bool get isForbidden => statusCode == 403;
  bool get isCsrfInvalid => statusCode == 403 && code == 'csrf_invalid';
  bool get isNotFound => statusCode == 404;
  bool get isPayloadTooLarge => statusCode == 413;
  bool get isUnsupportedMediaType => statusCode == 415;
  bool get isValidationError => statusCode == 422;

  @override
  String toString() => 'ApiException($statusCode, $code): $text';
}
