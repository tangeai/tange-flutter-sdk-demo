/// App-only credentials. Serialize exclusively into the native secure vault.
class HostLoginCredentials {
  const HostLoginCredentials({
    required this.username,
    required this.password,
    required this.areaCode,
  });

  final String username;
  final String password;
  final String areaCode;

  Map<String, String> toJson() => {
        'username': username,
        'password': password,
        'areaCode': areaCode,
      };

  static HostLoginCredentials? fromJson(Map<String, dynamic> json) {
    final username = json['username'];
    final password = json['password'];
    final areaCode = json['areaCode'];
    if (username is! String ||
        username.trim().isEmpty ||
        password is! String ||
        password.isEmpty ||
        areaCode is! String ||
        !RegExp(r'^\d{1,4}$').hasMatch(areaCode)) {
      return null;
    }
    return HostLoginCredentials(
        username: username.trim(), password: password, areaCode: areaCode);
  }
}
