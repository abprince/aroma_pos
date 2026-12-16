import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../config/app_config.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  ApiException(this.message, {this.statusCode});
  @override
  String toString() => message;
}

class ApiClient {
  static final ApiClient _instance = ApiClient._();
  factory ApiClient() => _instance;
  ApiClient._();

  String get _baseUrl {
    final rawUrl = AppConfig.serverUrl?.trim();
    if (rawUrl == null || rawUrl.isEmpty) {
      throw ApiException('Server URL not configured');
    }
    var url = rawUrl;
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      url = 'https://$url';
    }
    url = url.replaceAll(RegExp(r'/+$'), '');
    return '$url/pos/api.php';
  }

  Map<String, String> _headers({bool requirePos = false}) {
    final headers = <String, String>{'Content-Type': 'application/json'};
    final session = AppConfig.sessionToken;
    if (session != null && session.isNotEmpty) {
      headers['Authorization'] = 'Bearer $session';
    }
    if (requirePos) {
      final pos = AppConfig.posToken;
      if (pos != null && pos.isNotEmpty) {
        headers['X-POS-Token'] = pos;
      }
    }
    return headers;
  }

  Future<Map<String, dynamic>> _request(
      String action, {
        String method = 'GET',
        Map<String, dynamic>? body,
        Map<String, String>? query,
        bool requirePos = false,
      }) async {
    var uri = Uri.parse('$_baseUrl?action=$action');
    if (query != null && query.isNotEmpty) {
      final qp = query.entries
          .map((e) => '${e.key}=${Uri.encodeQueryComponent(e.value)}')
          .join('&');
      uri = Uri.parse('$_baseUrl?action=$action&$qp');
    }

    final headers = _headers(requirePos: requirePos);
    http.Response response;
    try {
      if (method == 'GET') {
        response = await http
            .get(uri, headers: headers)
            .timeout(const Duration(seconds: 15));
      } else {
        response = await http
            .post(uri, headers: headers, body: jsonEncode(body ?? {}))
            .timeout(const Duration(seconds: 15));
      }
    } catch (e) {
      throw ApiException('Network error: $e');
    }

    Map<String, dynamic> data;
    try {
      data = jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      throw ApiException(
        'Invalid server response (${response.statusCode})',
        statusCode: response.statusCode,
      );
    }

    if (data['ok'] != true) {
      throw ApiException(
        data['error']?.toString() ?? 'Unknown error',
        statusCode: response.statusCode,
      );
    }
    return data;
  }

  // ─── Auth ───
  Future<Map<String, dynamic>> login(String username, String password) =>
      _request('auth/login',
          method: 'POST',
          body: {'username': username, 'password': password});
  Future<Map<String, dynamic>> posUnlock(String pin) =>
      _request('auth/pos_unlock', method: 'POST', body: {'pin': pin});
  Future<Map<String, dynamic>> logout() =>
      _request('auth/logout', method: 'POST', requirePos: true);
  Future<Map<String, dynamic>> me() => _request('auth/me');

  // ─── FCM ───
  Future<Map<String, dynamic>> updateFcmToken(String token) =>
      _request('fcm/save_token',
          method: 'POST', body: {'fcm_token': token});

  // ─── Menu / Tables ───
  Future<Map<String, dynamic>> menu() => _request('menu');
  Future<Map<String, dynamic>> tables() => _request('tables');

  // ─── Shift ───
  Future<Map<String, dynamic>> shiftCurrent() => _request('shift/current');
  Future<Map<String, dynamic>> shiftClose() =>
      _request('shift/close', method: 'POST', requirePos: true);
  Future<Map<String, dynamic>> shiftHistory({int limit = 30}) =>
      _request('shift/history', query: {'limit': '$limit'});
  Future<Map<String, dynamic>> shiftPrintSummary(int shiftId) =>
      _request('shift/print_summary',
          method: 'POST', body: {'shift_id': shiftId});
  Future<Map<String, dynamic>> shiftBreakStart({String? reason}) =>
      _request('shift/break_start', method: 'POST', requirePos: true, body: {
        if (reason != null) 'reason': reason,
      });
  Future<Map<String, dynamic>> shiftBreakEnd() =>
      _request('shift/break_end', method: 'POST', requirePos: true);


  // ─── Orders ───
  Future<Map<String, dynamic>> orderCreate({
    required List<Map<String, dynamic>> items,
    required String orderType,
    int? tableId,
    String? tableNo,
    double discount = 0,
  }) =>
      _request('order/create', method: 'POST', requirePos: true, body: {
        'items': items,
        'order_type': orderType,
        'table_id': tableId,
        'table_no': tableNo,
        'discount': discount,
      });
  Future<Map<String, dynamic>> orderPay({
    required int orderId,
    required String method,
    double? tendered,
    double? changeGiven,
    String? referenceNo,
  }) =>
      _request('order/pay', method: 'POST', requirePos: true, body: {
        'order_id': orderId,
        'method': method,
        'tendered': tendered,
        'change_given': changeGiven,
        'reference_no': referenceNo,
      });
  Future<Map<String, dynamic>> orderVoid(int orderId, {String reason = ''}) =>
      _request('order/void', method: 'POST', requirePos: true, body: {
        'order_id': orderId,
        'reason': reason,
      });
  Future<Map<String, dynamic>> ping() async {
    final uri = Uri.parse('$_baseUrl?action=ping');
    try {
      final r = await http
          .get(uri, headers: _headers())
          .timeout(const Duration(seconds: 8));
      return jsonDecode(r.body) as Map<String, dynamic>;
    } catch (e) {
      throw ApiException('Cannot reach server: $e');
    }
  }

  Future<Map<String, dynamic>> orderAddItems({
    required int orderId,
    required List<Map<String, dynamic>> items,
  }) async {
    if (items.isEmpty) {
      throw Exception('Please add at least one item');
    }

    return await _request(
      'order/add_items',
      method: 'POST',
      requirePos: true,
      body: {
        'order_id': orderId,
        'items': items,
      },
    );
  }

  Future<Map<String, dynamic>> orderStatus(int orderId) =>
      _request('order/status', query: {'order_id': '$orderId'});
  Future<Map<String, dynamic>> myOrders({
    int? shiftId,
    String status = 'all',
  }) =>
      _request('orders/my_history', query: {
        if (shiftId != null) 'shift_id': '$shiftId',
        'status': status,
      });
  Future<Map<String, dynamic>> orderDetail(int orderId) =>
      _request('orders/detail', query: {'order_id': '$orderId'});
  Future<Map<String, dynamic>> reprint(int orderId) =>
      _request('orders/reprint',
          method: 'POST', body: {'order_id': orderId});

  // ─── Stats ───
  Future<Map<String, dynamic>> statsToday() => _request('stats/today');
  Future<Map<String, dynamic>> staffList() => _request('staff/list');
  Future<Map<String, dynamic>> staffDetail(int userId) =>
      _request('staff/detail', query: {'user_id': '$userId'});
  Future<Map<String, dynamic>> branchStatsToday() =>
      _request('stats/branch_today');
  Future<Map<String, dynamic>> myTodayStats() => _request('stats/my_today');
}