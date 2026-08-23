import 'dart:async';
import 'dart:convert';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../config.dart';
import '../models/models.dart';

enum WsStatus { connecting, connected, disconnected }

/// Connects to the backend's /ws/public channel and emits parsed
/// [ZoneUpdate]s. Auto-reconnects with exponential backoff since a phone
/// on cellular/Wi-Fi will drop the socket far more often than a control
/// room desktop would.
class PublicWsService {
  WebSocketChannel? _channel;
  StreamSubscription? _sub;
  Timer? _reconnectTimer;
  int _retry = 0;
  bool _closedByUser = false;

  final _updatesController = StreamController<ZoneUpdate>.broadcast();
  final _statusController = StreamController<WsStatus>.broadcast();

  Stream<ZoneUpdate> get updates => _updatesController.stream;
  Stream<WsStatus> get status => _statusController.stream;

  void connect() {
    _closedByUser = false;
    _open();
  }

  void _open() {
    _statusController.add(WsStatus.connecting);
    try {
      _channel = WebSocketChannel.connect(Uri.parse(AppConfig.wsPublicUrl));
      _sub = _channel!.stream.listen(
        (raw) {
          _retry = 0;
          _statusController.add(WsStatus.connected);
          try {
            final decoded = jsonDecode(raw as String);
            if (decoded is Map<String, dynamic>) {
              final type = decoded['type'];
              if (type == 'zone_update' ||
                  type == 'risk_update' ||
                  type == 'camera_update' ||
                  (type == null && (decoded.containsKey('camera_id') || decoded.containsKey('risk')))) {
                _updatesController.add(ZoneUpdate.fromJson(decoded));
              }
            } else if (decoded is List) {
              for (final item in decoded) {
                if (item is Map<String, dynamic>) {
                  _updatesController.add(ZoneUpdate.fromJson(item));
                }
              }
            }
          } catch (_) {
            // Ignore malformed frames rather than crashing the listener.
          }
        },
        onError: (_) => _scheduleReconnect(),
        onDone: () => _scheduleReconnect(),
        cancelOnError: true,
      );
    } catch (_) {
      _scheduleReconnect();
    }
  }

  void _scheduleReconnect() {
    if (_closedByUser) return;
    _statusController.add(WsStatus.disconnected);
    _sub?.cancel();
    final delayMs = (AppConfig.reconnectBaseDelayMs * (1 << _retry))
        .clamp(AppConfig.reconnectBaseDelayMs, AppConfig.maxReconnectDelayMs);
    _retry = (_retry + 1).clamp(0, 10);
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(Duration(milliseconds: delayMs), () {
      if (!_closedByUser) _open();
    });
  }

  void dispose() {
    _closedByUser = true;
    _reconnectTimer?.cancel();
    _sub?.cancel();
    _channel?.sink.close();
    _updatesController.close();
    _statusController.close();
  }
}
