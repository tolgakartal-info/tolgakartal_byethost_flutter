class UserModel {
  final int? id;
  final String name;
  final String email;

  const UserModel({
    this.id,
    required this.name,
    required this.email,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    final source = json['user'] is Map<String, dynamic>
        ? json['user'] as Map<String, dynamic>
        : (json['data'] is Map<String, dynamic>
            ? json['data'] as Map<String, dynamic>
            : json);

    return UserModel(
      id: source['id'] is int
          ? source['id'] as int
          : int.tryParse(source['id']?.toString() ?? ''),
      name: source['name']?.toString() ?? 'Kullanıcı',
      email: source['email']?.toString() ?? '-',
    );
  }
}

class LoginResponse {
  final String token;
  final UserModel user;

  const LoginResponse({
    required this.token,
    required this.user,
  });

  factory LoginResponse.fromJson(Map<String, dynamic> json) {
    final dataMap = json['data'] is Map<String, dynamic>
        ? json['data'] as Map<String, dynamic>
        : json;

    final rawToken = dataMap['token'] ??
        dataMap['access_token'] ??
        json['token'] ??
        json['access_token'] ??
        '';

    return LoginResponse(
      token: rawToken.toString(),
      user: UserModel.fromJson(dataMap),
    );
  }
}