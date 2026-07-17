import 'package:dio/dio.dart';

import '../constants/app_constants.dart';
import '../errors/failures.dart';

/// Thin wrapper over Dio that normalises every transport error into a
/// [Failure] before it escapes the network layer.
class ApiClient {
  ApiClient({required Dio dio}) : _dio = dio;

  final Dio _dio;

  Dio get raw => _dio;

  /// Builds a Dio configured for the backend, not for Stripe. The app never
  /// holds a secret key, so there is no Stripe authorization header here.
  static Dio createDio({
    required String baseUrl,
    List<Interceptor> interceptors = const <Interceptor>[],
  }) {
    final Dio dio = Dio(
      BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: AppConstants.networkTimeout,
        receiveTimeout: AppConstants.networkTimeout,
        sendTimeout: AppConstants.networkTimeout,
        contentType: Headers.jsonContentType,
        responseType: ResponseType.json,
        // We classify status codes ourselves so 4xx bodies stay readable.
        validateStatus: (int? status) => status != null && status < 500,
      ),
    );
    dio.interceptors.addAll(interceptors);
    return dio;
  }

  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) =>
      _request(() => _dio.get<dynamic>(path, queryParameters: queryParameters));

  Future<Map<String, dynamic>> post(
    String path, {
    Map<String, dynamic>? body,
    Map<String, dynamic>? queryParameters,
  }) =>
      _request(() => _dio.post<dynamic>(
            path,
            data: body,
            queryParameters: queryParameters,
          ));

  Future<Map<String, dynamic>> delete(
    String path, {
    Map<String, dynamic>? body,
  }) =>
      _request(() => _dio.delete<dynamic>(path, data: body));

  Future<List<dynamic>> getList(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    final Map<String, dynamic> json =
        await get(path, queryParameters: queryParameters);
    final Object? data = json['data'];
    if (data is List) return data;
    throw const ParsingFailure(
      message: 'Unexpected response from the server.',
    );
  }

  Future<Map<String, dynamic>> _request(
    Future<Response<dynamic>> Function() send,
  ) async {
    try {
      final Response<dynamic> response = await send();
      final int status = response.statusCode ?? 0;

      if (status >= 200 && status < 300) {
        final Object? data = response.data;
        if (data is Map<String, dynamic>) return data;
        if (data is List) return <String, dynamic>{'data': data};
        if (data == null || (data is String && data.isEmpty)) {
          return <String, dynamic>{};
        }
        throw const ParsingFailure();
      }

      throw _failureFromErrorBody(response.data, status);
    } on DioException catch (e) {
      throw _mapDioException(e);
    }
  }

  Failure _failureFromErrorBody(Object? data, int status) {
    String? message;
    String? code;

    if (data is Map<String, dynamic>) {
      // Accept both `{error: {...}}` and a flat `{message, code}` body.
      final Object? error = data['error'];
      if (error is Map<String, dynamic>) {
        message = error['message'] as String?;
        code = error['code'] as String?;
      } else {
        message = data['message'] as String?;
        code = data['code'] as String?;
      }
    }

    if (status == 401 || status == 403) {
      return ServerFailure(
        message: 'Your session has expired. Please sign in again.',
        code: code ?? 'unauthorized',
        statusCode: status,
        isRetryable: false,
      );
    }

    return ServerFailure(
      message: message?.isNotEmpty ?? false
          ? message!
          : 'Something went wrong. Please try again.',
      code: code,
      statusCode: status,
      isRetryable: status >= 500 || status == 429,
    );
  }

  Failure _mapDioException(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return const NetworkFailure(
          message: 'The request timed out. Please try again.',
          code: 'timeout',
        );
      case DioExceptionType.connectionError:
      case DioExceptionType.unknown:
        return const NetworkFailure();
      case DioExceptionType.cancel:
        return const PaymentCanceledFailure(message: 'Request canceled.');
      case DioExceptionType.badCertificate:
        return const NetworkFailure(
          message: 'A secure connection could not be established.',
          code: 'bad_certificate',
        );
      case DioExceptionType.badResponse:
        return _failureFromErrorBody(
          e.response?.data,
          e.response?.statusCode ?? 500,
        );
    }
  }
}
