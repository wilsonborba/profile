import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../../core/logs.dart';
import '../../core/settings.dart';
import '../../core/utils/api_envelope.dart';

/// Raw binary HTTP response returned by media stream endpoints such as
/// `GET /user/avatar/v1/{user_uuid_id}`.
class GatewayBinaryResponse {
  const GatewayBinaryResponse({
    required this.statusCode,
    required this.bytes,
    required this.headers,
  });

  final int statusCode;
  final Uint8List bytes;
  final Map<String, String> headers;

  String? header(String name) {
    final String lower = name.toLowerCase();
    for (final MapEntry<String, String> entry in headers.entries) {
      if (entry.key.toLowerCase() == lower) {
        return entry.value;
      }
    }
    return null;
  }
}

/// Shared credentialed HTTP client talking exclusively to `api_for_apps`.
///
/// Automatically attaches `X-CSRF-Token` on authenticated mutating requests
/// (`POST`, `PATCH`, `DELETE`) and parses Rule 28 Option 2 JSON envelopes.
class GatewayHttpClient {
  GatewayHttpClient({
    required http.Client client,
    this.settings = profileSettings,
    String? Function()? csrfTokenProvider,
  }) : _client = client,
       _csrfTokenProvider = csrfTokenProvider;

  final http.Client _client;
  final ProfileSettings settings;
  final String? Function()? _csrfTokenProvider;

  Map<String, String> _buildHeaders({
    required bool includeJsonContentType,
    required bool attachCsrf,
    Map<String, String>? extraHeaders,
  }) {
    final Map<String, String> headers = <String, String>{
      'Accept': 'application/json',
      if (includeJsonContentType) 'Content-Type': 'application/json',
    };
    if (attachCsrf) {
      final String? csrf = _csrfTokenProvider?.call();
      if (csrf != null && csrf.isNotEmpty) {
        headers[ProfileSettings.csrfHeaderName] = csrf;
      }
    }
    if (extraHeaders != null && extraHeaders.isNotEmpty) {
      headers.addAll(extraHeaders);
    }
    return headers;
  }

  Future<ApiEnvelope<T>> getJson<T>(
    String path, {
    Map<String, String>? queryParameters,
    Map<String, String>? headers,
    T Function(Object? rawData)? decodeData,
  }) async {
    final Uri uri = settings.resolveGatewayUri(
      path,
      queryParameters: queryParameters,
    );
    final http.Response response = await _runRequest(
      'GET',
      uri,
      () => _client.get(
        uri,
        headers: _buildHeaders(
          includeJsonContentType: false,
          attachCsrf: false,
          extraHeaders: headers,
        ),
      ),
    );
    return _parseEnvelope<T>(response, decodeData: decodeData);
  }

  Future<ApiEnvelope<T>> patchJson<T>(
    String path, {
    required Map<String, dynamic> body,
    Map<String, String>? headers,
    bool attachCsrf = true,
    T Function(Object? rawData)? decodeData,
  }) async {
    final Uri uri = settings.resolveGatewayUri(path);
    final http.Response response = await _runRequest(
      'PATCH',
      uri,
      () => _client.patch(
        uri,
        headers: _buildHeaders(
          includeJsonContentType: true,
          attachCsrf: attachCsrf,
          extraHeaders: headers,
        ),
        body: jsonEncode(body),
      ),
    );
    return _parseEnvelope<T>(response, decodeData: decodeData);
  }

  Future<ApiEnvelope<T>> postJson<T>(
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? headers,
    bool attachCsrf = true,
    T Function(Object? rawData)? decodeData,
  }) async {
    final Uri uri = settings.resolveGatewayUri(path);
    final http.Response response = await _runRequest(
      'POST',
      uri,
      () => _client.post(
        uri,
        headers: _buildHeaders(
          includeJsonContentType: body != null,
          attachCsrf: attachCsrf,
          extraHeaders: headers,
        ),
        body: body == null ? null : jsonEncode(body),
      ),
    );
    return _parseEnvelope<T>(response, decodeData: decodeData);
  }

  Future<ApiEnvelope<T>> deleteJson<T>(
    String path, {
    Map<String, String>? headers,
    bool attachCsrf = true,
    T Function(Object? rawData)? decodeData,
  }) async {
    final Uri uri = settings.resolveGatewayUri(path);
    final http.Response response = await _runRequest(
      'DELETE',
      uri,
      () => _client.delete(
        uri,
        headers: _buildHeaders(
          includeJsonContentType: false,
          attachCsrf: attachCsrf,
          extraHeaders: headers,
        ),
      ),
    );
    return _parseEnvelope<T>(response, decodeData: decodeData);
  }

  /// Sends a `multipart/form-data` POST upload with a single binary file part.
  Future<ApiEnvelope<T>> postMultipartFile<T>(
    String path, {
    required String fieldName,
    required Uint8List bytes,
    required String fileName,
    required String contentType,
    bool attachCsrf = true,
    T Function(Object? rawData)? decodeData,
  }) async {
    final Uri uri = settings.resolveGatewayUri(path);
    final http.MultipartRequest request = http.MultipartRequest('POST', uri);
    request.headers.addAll(
      _buildHeaders(
        includeJsonContentType: false,
        attachCsrf: attachCsrf,
      ),
    );
    request.files.add(
      http.MultipartFile.fromBytes(
        fieldName,
        bytes,
        filename: fileName,
        contentType: MediaType.parse(contentType),
      ),
    );

    final http.Response response = await _runRequest('POST', uri, () async {
      final http.StreamedResponse streamed = await _client.send(request);
      return http.Response.fromStream(streamed);
    });
    return _parseEnvelope<T>(response, decodeData: decodeData);
  }

  /// Fetches a binary stream (for example an avatar image) with optional headers.
  Future<GatewayBinaryResponse> getBinary(
    String path, {
    Map<String, String>? headers,
  }) async {
    final Uri uri = settings.resolveGatewayUri(path);
    final http.Response response = await _runRequest(
      'GET',
      uri,
      () => _client.get(
        uri,
        headers: <String, String>{
          'Accept': 'image/webp,image/png,image/jpeg,*/*;q=0.8',
          if (headers != null) ...headers,
        },
      ),
    );
    return GatewayBinaryResponse(
      statusCode: response.statusCode,
      bytes: response.bodyBytes,
      headers: response.headers,
    );
  }

  Future<http.Response> _runRequest(
    String method,
    Uri uri,
    Future<http.Response> Function() execute,
  ) async {
    try {
      final http.Response response = await execute().timeout(
        settings.requestTimeout,
      );
      if (response.statusCode >= 500) {
        logWarning(
          '$method ${uri.path} returned HTTP ${response.statusCode}.',
          module: 'gateway_http',
        );
      }
      return response;
    } on TimeoutException {
      logWarning(
        '$method ${uri.path} timed out after ${settings.requestTimeout.inSeconds}s.',
        module: 'gateway_http',
      );
      throw const ApiException(
        statusCode: 504,
        code: 'request_timeout',
        text: 'The request timed out. Try again.',
      );
    } catch (err) {
      if (err is ApiException || err is ArgumentError) {
        rethrow;
      }
      logError(
        '$method ${uri.path} failed with network error.',
        module: 'gateway_http',
        error: err,
      );
      throw const ApiException(
        statusCode: 0,
        code: 'network_error',
        text: 'Unable to connect right now. Check your connection and try again.',
      );
    }
  }

  ApiEnvelope<T> _parseEnvelope<T>(
    http.Response response, {
    T Function(Object? rawData)? decodeData,
  }) {
    final String bodyText = utf8.decode(
      response.bodyBytes,
      allowMalformed: true,
    );
    return ApiEnvelope.parse<T>(
      statusCode: response.statusCode,
      rawBody: bodyText,
      decodeData: decodeData,
    );
  }
}
