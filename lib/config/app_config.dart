import 'package:shared_preferences/shared_preferences.dart';

class AppConfig {
  static const _keyServerUrl = 'server_url';
  static const _keySessionToken = 'session_token';
  static const _keyPosToken = 'pos_token';
  static const _keyPosTokenExpires = 'pos_token_expires';
  static const _keyUsername = 'username';

  static SharedPreferences? _prefs;

  static Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
  }

  static SharedPreferences get prefs {
    if (_prefs == null) {
      throw Exception('AppConfig.init() must be called before use');
    }
    return _prefs!;
  }

  // ─── Server URL ───
  static String? get serverUrl => prefs.getString(_keyServerUrl);
  static Future<void> setServerUrl(String url) async =>
      prefs.setString(_keyServerUrl, url);
  static Future<void> clearServerUrl() async => prefs.remove(_keyServerUrl);

  // ─── Session token ───
  static String? get sessionToken => prefs.getString(_keySessionToken);
  static Future<void> setSessionToken(String token) async =>
      prefs.setString(_keySessionToken, token);
  static Future<void> clearSessionToken() async =>
      prefs.remove(_keySessionToken);

  // ─── POS token ───
  static String? get posToken => prefs.getString(_keyPosToken);
  static Future<void> setPosToken(String token) async =>
      prefs.setString(_keyPosToken, token);

  static String? get posTokenExpires => prefs.getString(_keyPosTokenExpires);
  static Future<void> setPosTokenExpires(String expiresAt) async =>
      prefs.setString(_keyPosTokenExpires, expiresAt);

  // ─── Single clear method (no duplicates) ───
  static Future<void> clearPosToken() async {
    await prefs.remove(_keyPosToken);
    await prefs.remove(_keyPosTokenExpires);
  }

  // ─── Remembered username ───
  static String? get username => prefs.getString(_keyUsername);
  static Future<void> setUsername(String u) async =>
      prefs.setString(_keyUsername, u);

  // ─── Full logout ───
  static Future<void> logout() async {
    await clearSessionToken();
    await clearPosToken();
  }

  // ─── Local check: is POS token expired? ───
  static bool get isPosTokenExpired {
    if (posToken == null || posToken!.isEmpty) return true;
    final expiresStr = posTokenExpires;
    if (expiresStr == null) return false;
    try {
      // Server returns UTC timestamps — parse as UTC, compare in UTC
      final expires = DateTime.parse(expiresStr).toUtc();
      final now = DateTime.now().toUtc();
      return now.isAfter(expires);
    } catch (_) {
      return false;
    }
  }
}