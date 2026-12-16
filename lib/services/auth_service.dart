import 'package:flutter/foundation.dart';
import '../config/app_config.dart';
import '../models/user.dart';
import '../utils/time_utils.dart';
import 'api_client.dart';
import 'push_notification_service.dart';

class AuthService extends ChangeNotifier {
  final ApiClient _api = ApiClient();

  User? _user;
  bool _posUnlocked = false;
  int? _shiftId;
  String? _shiftOpenedAt;
  int? _lastClosedShiftId;

  bool _onBreak = false;
  DateTime? _breakStartedAt;

  User? get user => _user;
  bool get isLoggedIn => _user != null;
  bool get posUnlocked => _posUnlocked;
  int? get shiftId => _shiftId;
  String? get shiftOpenedAt => _shiftOpenedAt;
  int? get lastClosedShiftId => _lastClosedShiftId;
  bool get onBreak => _onBreak;
  DateTime? get breakStartedAt => _breakStartedAt;
  DateTime? get breakStartedLocal => _breakStartedAt?.toLocal();

  void setLastClosedShift(int? id) {
    _lastClosedShiftId = id;
    notifyListeners();
  }

  Future<void> _reportFcmToken() async {
    // Firebase/FCM only exist on Android and iOS.
    if (kIsWeb) return;
    if (defaultTargetPlatform != TargetPlatform.android &&
        defaultTargetPlatform != TargetPlatform.iOS) {
      return;
    }
    try {
      final token = await PushNotificationService.getToken();
      if (token == null || token.isEmpty) return;
      await _api.updateFcmToken(token);
    } catch (e) {
      debugPrint('[AUTH-SVC] report FCM token failed: $e');
    }
  }

  Future<void> login(String username, String password) async {
    final res = await _api.login(username, password);
    await AppConfig.setSessionToken(res['token'] as String);
    await AppConfig.setUsername(username);
    _user = User.fromJson(res['user'] as Map<String, dynamic>);
    _posUnlocked = false;
    _shiftId = null;
    _shiftOpenedAt = null;
    _lastClosedShiftId = null;
    _onBreak = false;
    _breakStartedAt = null;
    notifyListeners();

    await _reportFcmToken();
  }

  Future<void> posUnlock(String pin) async {
    final res = await _api.posUnlock(pin);
    await AppConfig.setPosToken(res['pos_token'] as String);
    final expiresAt = res['expires_at'] as String?;
    if (expiresAt != null) {
      await AppConfig.setPosTokenExpires(expiresAt);
    }
    _posUnlocked = true;
    _shiftId = res['shift_id'] as int?;
    _shiftOpenedAt = res['shift_opened_at'] as String?;
    _onBreak = false;
    _breakStartedAt = null;
    notifyListeners();

    // Re-report token in case it rotated.
    await _reportFcmToken();
  }

  Future<void> refreshMe() async {
    try {
      final res = await _api.me();
      _user = User.fromJson(res['user'] as Map<String, dynamic>);
      final avatarUrl = res['avatar_url'] as String?;
      if (avatarUrl != null && _user != null) {
        _user = _user!.copyWith(avatarUrl: avatarUrl);
      }
      final shift = res['shift'];
      if (shift != null) {
        _shiftId = shift['id'] as int?;
        _shiftOpenedAt = shift['opened_at'] as String?;
      }
      _onBreak = (res['currently_on_break'] as bool?) ?? false;
      _breakStartedAt = parseUtc(res['current_break_started_at']);
      notifyListeners();
    } catch (_) {}
  }

  Future<void> refreshShiftState() async {
    try {
      final res = await _api.shiftCurrent();
      final hasOpen = (res['has_open_shift'] as bool?) ?? false;
      if (hasOpen) {
        final shift = res['shift'] as Map<String, dynamic>?;
        _shiftId = shift?['id'] as int?;
        _shiftOpenedAt = shift?['opened_at'] as String?;
        _onBreak = (res['currently_on_break'] as bool?) ?? false;
        _breakStartedAt = parseUtc(res['current_break_started_at']);
      } else {
        _shiftId = null;
        _shiftOpenedAt = null;
        _onBreak = false;
        _breakStartedAt = null;
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<bool> isPosTokenValid() async {
    if (AppConfig.isPosTokenExpired) {
      await AppConfig.clearPosToken();
      _posUnlocked = false;
      notifyListeners();
      return false;
    }
    return true;
  }

  Future<void> restoreSession() async {
    final token = AppConfig.sessionToken;
    if (token == null || token.isEmpty) return;

    try {
      final res = await _api.me();
      _user = User.fromJson(res['user'] as Map<String, dynamic>);
      final avatarUrl = res['avatar_url'] as String?;
      if (avatarUrl != null && _user != null) {
        _user = _user!.copyWith(avatarUrl: avatarUrl);
      }
      final shift = res['shift'];
      if (shift != null) {
        _shiftId = shift['id'] as int?;
        _shiftOpenedAt = shift['opened_at'] as String?;
        _posUnlocked = !AppConfig.isPosTokenExpired;
      } else {
        _shiftId = null;
        _shiftOpenedAt = null;
        _posUnlocked = false;
      }
      _onBreak = (res['currently_on_break'] as bool?) ?? false;
      _breakStartedAt = parseUtc(res['current_break_started_at']);
      notifyListeners();

      await _reportFcmToken();
    } on ApiException catch (e) {
      final code = e.statusCode;
      final msg = e.message.toLowerCase();
      final isAuthFailure = code == 401 ||
          code == 403 ||
          msg.contains('invalid') ||
          msg.contains('expired') ||
          msg.contains('token');
      if (isAuthFailure) {
        await AppConfig.logout();
        _user = null;
        _posUnlocked = false;
        notifyListeners();
      } else {
        rethrow;
      }
    } catch (_) {
      rethrow;
    }
  }

  Future<void> logout() async {
    try {
      await _api.logout();
    } catch (_) {}
    await AppConfig.logout();
    _user = null;
    _posUnlocked = false;
    _shiftId = null;
    _shiftOpenedAt = null;
    _lastClosedShiftId = null;
    _onBreak = false;
    _breakStartedAt = null;
    notifyListeners();
  }

  Future<void> lockPos() async {
    await AppConfig.clearPosToken();
    _posUnlocked = false;
    notifyListeners();
  }

  void setShift(int? id, String? openedAt) {
    _shiftId = id;
    _shiftOpenedAt = openedAt;
    notifyListeners();
  }

  Future<void> startBreak({String? reason}) async {
    final res = await _api.shiftBreakStart(reason: reason);
    final b = res['break'] as Map<String, dynamic>?;
    _onBreak = true;
    _breakStartedAt = parseUtc(b?['started_at']) ?? DateTime.now().toUtc();
    notifyListeners();
  }

  Future<void> endBreak() async {
    await _api.shiftBreakEnd();
    _onBreak = false;
    _breakStartedAt = null;
    notifyListeners();
  }
}