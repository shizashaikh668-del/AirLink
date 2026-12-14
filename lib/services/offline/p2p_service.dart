import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_p2p_connection/flutter_p2p_connection.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../core/identity_manager.dart';

class P2PService extends ChangeNotifier {
  P2PService._();
  static final P2PService instance = P2PService._();

  FlutterP2pHost? _host;
  FlutterP2pClient? _client;

  bool _isInitialized = false;
  bool _isScanning = false;
  bool _isHosting = false;
  bool _isConnecting = false;
  String _statusMessage = 'Initializing offline radar...';
  String? _connectedPeerName;
  String? _connectedPeerAddress;

  final List<BleDiscoveredDevice> _discoveredDevices = [];
  List<P2pClientInfo> _groupClients = [];

  StreamSubscription<List<BleDiscoveredDevice>>? _scanSub;
  StreamSubscription<List<P2pClientInfo>>? _hostClientsSub;
  StreamSubscription<List<P2pClientInfo>>? _clientListSub;
  Timer? _autoRescanTimer;

  bool get isScanning => _isScanning;
  bool get isHosting => _isHosting;
  bool get isConnecting => _isConnecting;
  bool get isConnected =>
      (_client?.isConnected ?? false) ||
      (_isHosting && _groupClients.isNotEmpty);
  String get statusMessage => _statusMessage;
  String? get connectedPeerName => _connectedPeerName;
  String? get connectedPeerAddress => _connectedPeerAddress;
  List<BleDiscoveredDevice> get discoveredDevices =>
      List.unmodifiable(_discoveredDevices);
  List<P2pClientInfo> get groupClients => List.unmodifiable(_groupClients);

  FlutterP2pHost? get host => _host;
  FlutterP2pClient? get client => _client;

  String get _advertisedLabel =>
      '${IdentityManager.deviceName} (${IdentityManager.airLinkId})';

  Future<bool> requestRequiredPermissions() async {
    final statuses = await [
      Permission.nearbyWifiDevices,
      Permission.locationWhenInUse,
      Permission.bluetoothScan,
      Permission.bluetoothAdvertise,
      Permission.bluetoothConnect,
    ].request();

    final wifiGranted =
        statuses[Permission.nearbyWifiDevices]?.isGranted ?? false;
    final locGranted =
        statuses[Permission.locationWhenInUse]?.isGranted ?? false;
    final btScanGranted =
        statuses[Permission.bluetoothScan]?.isGranted ?? false;

    if (!wifiGranted && !locGranted) {
      _statusMessage = 'Location / Nearby Wi-Fi permission required';
      notifyListeners();
      return false;
    }
    if (!btScanGranted) {
      _statusMessage = 'Bluetooth scan permission required for radar';
      notifyListeners();
      return false;
    }
    return true;
  }

  Future<void> initAndStartRadar() async {
    final granted = await requestRequiredPermissions();
    if (!granted) return;

    if (!_isInitialized) {
      _client = FlutterP2pClient(username: _advertisedLabel);
      await _client!.initialize();
      _isInitialized = true;
    }

    await startDiscovery();

    _autoRescanTimer?.cancel();
    _autoRescanTimer = Timer.periodic(const Duration(seconds: 18), (_) {
      if (!_isScanning && !_isHosting && !isConnected) {
        startDiscovery();
      }
    });
  }

  Future<void> startDiscovery() async {
    if (_isHosting) {
      await stopHosting();
    }
    if (_client == null) {
      _client = FlutterP2pClient(username: _advertisedLabel);
      await _client!.initialize();
      _isInitialized = true;
    }

    try {
      _isScanning = true;
      _statusMessage = 'Scanning nearby devices...';
      notifyListeners();

      await _scanSub?.cancel();
      _scanSub = await _client!.startScan(
        (devices) {
          _discoveredDevices
            ..clear()
            ..addAll(devices);
          _statusMessage = devices.isEmpty
              ? 'Scanning nearby devices...'
              : '${devices.length} nearby device(s) found';
          notifyListeners();
        },
        onError: (err) {
          _isScanning = false;
          _statusMessage = 'Scan error: check Wi-Fi & Bluetooth';
          notifyListeners();
        },
        onDone: () {
          _isScanning = false;
          if (_discoveredDevices.isEmpty && !isConnected) {
            _statusMessage = 'Tap radar to scan again';
          }
          notifyListeners();
        },
        timeout: const Duration(seconds: 15),
      );
    } catch (e) {
      _isScanning = false;
      _statusMessage = 'Turn ON Wi-Fi, Bluetooth & GPS to scan';
      notifyListeners();
      debugPrint('P2PService startDiscovery error: $e');
    }
  }

  Future<void> stopDiscovery() async {
    await _scanSub?.cancel();
    _scanSub = null;
    await _client?.stopScan();
    _isScanning = false;
    notifyListeners();
  }

  Future<void> startHosting() async {
    final granted = await requestRequiredPermissions();
    if (!granted) return;

    await stopDiscovery();
    _isConnecting = true;
    _statusMessage = 'Creating Wi-Fi Direct hotspot...';
    notifyListeners();

    try {
      await _host?.dispose();
      _host = FlutterP2pHost(username: _advertisedLabel);
      await _host!.initialize();
      await _host!.createGroup(advertise: true);

      _isHosting = true;
      _isConnecting = false;
      _statusMessage = 'Visible as ${IdentityManager.deviceName}';
      notifyListeners();

      await _hostClientsSub?.cancel();
      _hostClientsSub = _host!.streamClientList().listen((clients) {
        _groupClients = clients;
        if (clients.isNotEmpty) {
          _connectedPeerName = clients.first.username;
          _statusMessage = 'Connected with ${clients.first.username}';
        }
        notifyListeners();
      });
    } catch (e) {
      _isHosting = false;
      _isConnecting = false;
      _statusMessage = 'Could not start hotspot (check Wi-Fi/GPS)';
      notifyListeners();
      debugPrint('P2PService startHosting error: $e');
    }
  }

  Future<void> stopHosting() async {
    await _hostClientsSub?.cancel();
    _hostClientsSub = null;
    await _host?.removeGroup();
    _isHosting = false;
    _groupClients = [];
    _connectedPeerName = null;
    _statusMessage = 'Hotspot stopped';
    notifyListeners();
  }

  Future<bool> connectToDevice(BleDiscoveredDevice device) async {
    if (_isConnecting) return false;

    await stopDiscovery();
    _isConnecting = true;
    _statusMessage = 'Connecting to ${device.deviceName}...';
    notifyListeners();

    try {
      await _client!.connectWithDevice(device);
      _isConnecting = false;
      _connectedPeerName = device.deviceName;
      _connectedPeerAddress = device.deviceAddress;
      _statusMessage = 'Connected to ${device.deviceName}';

      await _clientListSub?.cancel();
      _clientListSub = _client!.streamClientList().listen((clients) {
        _groupClients = clients;
        notifyListeners();
      });

      notifyListeners();
      return true;
    } catch (e) {
      _isConnecting = false;
      _statusMessage = 'Connection failed. Try again.';
      notifyListeners();
      debugPrint('P2PService connectToDevice error: $e');
      return false;
    }
  }

  Future<void> disconnectAll() async {
    await _clientListSub?.cancel();
    _clientListSub = null;
    await _client?.disconnect();
    await stopHosting();
    _connectedPeerName = null;
    _connectedPeerAddress = null;
    _groupClients = [];
    _statusMessage = 'Disconnected';
    notifyListeners();
    await startDiscovery();
  }
}