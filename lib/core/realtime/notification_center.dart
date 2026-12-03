import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:stomp_dart_client/stomp_dart_client.dart';

import '../../features/notifications/data/models/notification_model.dart';
import '../../features/notifications/domain/entities/notification.dart';
import '../api/notification_service.dart';
import '../constants/api_constants.dart';
import '../storage/token_storage.dart';

/// App-wide notification state for the signed-in user: the unread count
/// (`GET /api/v1/notifications/unread-count`) and live notifications pushed
/// over STOMP (SockJS endpoint `/ws`, destination
/// `/user/queue/notifications` — BE `WebSocketConfig`).
///
/// [AuthSession] calls [start] on sign-in and [stop] on sign-out.
///
/// Auth: the backend reads `Authorization: Bearer <access token>` from the
/// STOMP CONNECT frame (`StompAuthChannelInterceptor`). Before every
/// (re)connect the unread count is fetched over REST first: that call goes
/// through Dio's `AuthInterceptor`, so an expired access token gets refreshed
/// there, and the count also catches up on anything pushed while the socket
/// was down. The fresh token is then written into the (mutable) CONNECT
/// header map, which the STOMP client reads when it sends CONNECT.
class NotificationCenter extends ChangeNotifier with WidgetsBindingObserver {
  NotificationCenter._();

  static final NotificationCenter instance = NotificationCenter._();

  static const _destination = '/user/queue/notifications';
  static const _reconnectDelay = Duration(seconds: 10);

  /// Lazy: widgets read [unreadCount] (e.g. the bottom nav) without ever
  /// signing in, and building the service would build `DioClient`, which
  /// needs `.env` loaded.
  late final _service = NotificationService();
  final _tokenStorage = TokenStorage();
  final _incoming = StreamController<AppNotification>.broadcast();

  /// Passed by reference to [StompConfig]; updated in [_beforeConnect].
  final Map<String, String> _connectHeaders = {};

  StompClient? _client;

  /// Bumped by [start]/[stop] so late async work from a previous session
  /// (e.g. a count request in flight at sign-out) is dropped.
  int _session = 0;

  int _unreadCount = 0;

  /// Unread notifications of the signed-in user; 0 when signed out.
  int get unreadCount => _unreadCount;

  /// Notifications pushed live while the app is open, newest event last.
  Stream<AppNotification> get incoming => _incoming.stream;

  void start() {
    if (_client != null) return;
    final session = ++_session;
    WidgetsBinding.instance.addObserver(this);
    final base = ApiConstants.baseUrl.replaceAll(RegExp(r'/+$'), '');
    _client = StompClient(
      config: StompConfig.sockJS(
        url: '$base/ws',
        stompConnectHeaders: _connectHeaders,
        reconnectDelay: _reconnectDelay,
        beforeConnect: () => _beforeConnect(session),
        onConnect: _onConnect,
        // A rejected CONNECT (bad/expired token) closes the socket; the
        // client then reconnects via [_beforeConnect], which refreshes the
        // token. Nothing to surface to the user.
        onStompError: (_) {},
        onWebSocketError: (_) {},
      ),
    )..activate();
  }

  void stop() {
    _session++;
    WidgetsBinding.instance.removeObserver(this);
    _client?.deactivate();
    _client = null;
    _connectHeaders.clear();
    _setCount(0);
  }

  /// Re-reads the unread count from the backend. Failures are ignored: the
  /// badge simply keeps its last value.
  Future<void> refreshUnreadCount() async {
    final session = _session;
    try {
      final count = await _service.getUnreadCount();
      if (session == _session && _client != null) _setCount(count);
    } catch (_) {}
  }

  /// The notifications screen marked one notification read.
  void markedRead() => _setCount(_unreadCount > 0 ? _unreadCount - 1 : 0);

  /// The notifications screen marked everything read.
  void markedAllRead() => _setCount(0);

  Future<void> _beforeConnect(int session) async {
    await refreshUnreadCount();
    if (session != _session) return;
    final token = await _tokenStorage.read();
    if (token == null) {
      _connectHeaders.remove('Authorization');
    } else {
      _connectHeaders['Authorization'] = 'Bearer $token';
    }
  }

  void _onConnect(StompFrame _) {
    // Each (re)connect is a new STOMP session, so subscribe again every time.
    _client?.subscribe(destination: _destination, callback: _onMessage);
  }

  void _onMessage(StompFrame frame) {
    final body = frame.body;
    if (body == null || body.isEmpty) return;
    try {
      final json = jsonDecode(body) as Map<String, dynamic>;
      final notification = NotificationModel.fromJson(json).toEntity();
      if (!notification.isRead) _setCount(_unreadCount + 1);
      _incoming.add(notification);
    } catch (_) {
      // Malformed payload: fall back to the authoritative count.
      refreshUnreadCount();
    }
  }

  /// Back from the background the socket may have been dropped by the OS;
  /// the client reconnects on its own, this just fixes the badge right away.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refreshUnreadCount();
  }

  void _setCount(int value) {
    if (value == _unreadCount) return;
    _unreadCount = value;
    notifyListeners();
  }
}
