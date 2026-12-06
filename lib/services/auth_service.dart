import 'package:dio/dio.dart';
import '../models/auth_models.dart';
import 'dart:io';

class AuthService {
  static const String baseUrl =
      'https://tolgakartal-byethost-react-api.wasmer.app/api/v1';

  final Dio _dio;
  String? _token;

  AuthService({Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: baseUrl,
                connectTimeout: const Duration(seconds: 10),
                receiveTimeout: const Duration(seconds: 10),
                headers: const {
                  'Accept': 'application/json',
                  'Content-Type': 'application/json',
                },
              ),
            );

  String? get token => _token;

  Options _authOptions({bool requiresAuth = false}) {
    if (!requiresAuth || _token == null || _token!.isEmpty) {
      return Options();
    }
    return Options(headers: {'Authorization': 'Bearer $_token'});
  }

 Future<LoginResponse> login(String email, String password) async {
  try {
    final host = Uri.parse(baseUrl).host;

    final addresses = await InternetAddress.lookup(host);

    print('DNS BAŞARILI:');
    for (final address in addresses) {
      print(address.address);
    }

    final response = await _dio.post(
      '/auth/login',
      data: {
        'email': email,
        'password': password,
      },
    );

    final decoded = _asMap(response.data);
    final loginData = LoginResponse.fromJson(decoded);
    _token = loginData.token;

    return loginData;
  } on DioException catch (e) {
    print('DIO ERROR: ${e.type}');
    print('MESSAGE: ${e.message}');
    print('ERROR: ${e.error}');
    print('URI: ${e.requestOptions.uri}');

    throw Exception(_mapDioError(e));
  } on SocketException catch (e) {
    print('DNS SOCKET ERROR: ${e.message}');
    rethrow;
  }
}

  Future<UserModel> me() async {
    try {
      final response = await _dio.get(
        '/auth/me',
        options: _authOptions(requiresAuth: true),
      );

      final decoded = _asMap(response.data);
      final userMap = _extractUserMap(decoded);
      return UserModel.fromJson(userMap);
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        _token = null;
      }
      throw Exception(_mapDioError(e));
    }
  }

  Future<String> logout() async {
    try {
      final response = await _dio.post(
        '/auth/logout',
        options: _authOptions(requiresAuth: true),
      );
      final decoded = _asMap(response.data);
      return decoded['message']?.toString() ?? 'Çıkış yapıldı.';
    } on DioException catch (e) {
      throw Exception(_mapDioError(e));
    } finally {
      _token = null;
    }
  }

  Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map<String, dynamic>) return data;
    return const {};
  }

  Map<String, dynamic> _extractUserMap(Map<String, dynamic> decoded) {
    if (decoded['data'] is Map<String, dynamic>) {
      return decoded['data'] as Map<String, dynamic>;
    }
    if (decoded['user'] is Map<String, dynamic>) {
      return decoded['user'] as Map<String, dynamic>;
    }
    return decoded;
  }

  String _mapDioError(DioException e) {
    final responseData = _asMap(e.response?.data);
    final statusCode = e.response?.statusCode;

    if (statusCode == 401) {
      return 'E-posta veya şifre hatalı ya da oturum süresi doldu.';
    }

    if (responseData['errors'] is Map<String, dynamic>) {
      final firstError =
          (responseData['errors'] as Map<String, dynamic>).values.first;
      if (firstError is List && firstError.isNotEmpty) {
        return firstError.first.toString();
      }
    }

    if (responseData['message'] != null) {
      return responseData['message'].toString();
    }

    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout) {
      return 'Sunucu yanıt vermedi (zaman aşımı).';
    }

    if (e.type == DioExceptionType.connectionError) {
      return 'Bağlantı hatası: ${e.message ?? e.error ?? ''}';
    }

    return e.message ?? 'İstek başarısız oldu.';
  }
}