import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_p2p_connection/flutter_p2p_connection.dart';
import 'package:flutter_pcm_sound/flutter_pcm_sound.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/identity_manager.dart';
import 'notification_service.dart';
import 'sonar_ping_service.dart';
import '../../models/chat_message.dart';
import '../../models/transfer_record.dart';

enum OfflineCallState { idle, outgoingRinging, incomingRinging, connected }

class ActiveTransferTask {
  final String id;
  final String fileName;
  final int totalBytes;
  final bool isSent;
  double progress;
  double speedMBps;
  String status;

  ActiveTransferTask({
    required this.id,
    required this.fileName,
    required this.totalBytes,
    required this.isSent,
    this.progress = 0.0,
    this.speedMBps = 0.0,
    this.status = 'Preparing...',
  });
}

class P2PService extends ChangeNotifier {
  P2PService._();
  static final P2PService instance = P2PService._();

  static const String _historyPrefsKey = 'airlink_transfer_history_v1';
  static const String _chatPrefsKey = 'airlink_chat_history_v1';
  static const String _peersPrefsKey = 'airlink_known_peers_v1';
  static const int _sampleRate = 16000;

  FlutterP2pHost? _host;
  FlutterP2pClient? _client;

  bool _isInitialized = false;
  bool _isScanning = false;
  bool _isHosting = false;
  bool _isConnecting = false;
  String _statusMessage = 'Initializing offline radar...';
  String? _connectedPeerName;
  String? _connectedPeerAddress;
  String? _hostSsid;
  String? _hostPsk;

  final List<BleDiscoveredDevice> _discoveredDevices = [];
  final Set<String> _announcedRadarAddresses = {};
  List<P2pClientInfo> _groupClients = [];

  final List<ActiveTransferTask> _activeTasks = [];
  final List<TransferRecord> _history = [];
    final List<ChatMessage> _chatMessages = [];
  final Map<String, String> _knownPeers = {}; // peerId -> peerName
  final Set<String> _handledIncomingFileIds = {};
  final Set<String> _seenMessageIds = {};
  final Set<String> _unseenThreadIds = {};

  // Voice Call State (Phase 4)
  OfflineCallState _callState = OfflineCallState.idle;
  String _callPeerName = '';
  bool _isMicMuted = false;
  int _callSeconds = 0;
  Timer? _callTimer;
  AudioRecorder? _recorder;
  StreamSubscription<Uint8List>? _micSub;
  bool _pcmInitialized = false;

  StreamSubscription<List<BleDiscoveredDevice>>? _scanSub;
  StreamSubscription<List<P2pClientInfo>>? _hostClientsSub;
  StreamSubscription<List<P2pClientInfo>>? _clientListSub;
  StreamSubscription<List<ReceivableFileInfo>>? _incomingFilesSub;
  StreamSubscription<List<HostedFileInfo>>? _outgoingFilesSub;
  StreamSubscription<String>? _incomingTextSub;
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
  String? get hostSsid => _hostSsid;
  String? get hostPsk => _hostPsk;
  List<BleDiscoveredDevice> get discoveredDevices =>
      List.unmodifiable(_discoveredDevices);
  List<P2pClientInfo> get groupClients => List.unmodifiable(_groupClients);
  List<ActiveTransferTask> get activeTasks => List.unmodifiable(_activeTasks);
  List<TransferRecord> get transferHistory => List.unmodifiable(_history);
  List<ChatMessage> get chatMessages => List.unmodifiable(_chatMessages);
  int get roomMemberCount => isConnected ? (_groupClients.length + 1) : 1;

  OfflineCallState get callState => _callState;
  String get callPeerName => _callPeerName;
  bool get isMicMuted => _isMicMuted;
  int get callSeconds => _callSeconds;

  String get _advertisedLabel =>
      '${IdentityManager.deviceName} (${IdentityManager.airLinkId})';

  String buildCurrentQrPayload() {
    return jsonEncode({
      'app': 'AirLink',
      'id': IdentityManager.airLinkId,
      'name': IdentityManager.deviceName,
      'ssid': _hostSsid ?? '',
      'psk': _hostPsk ?? '',
    });
  }

  Future<void> loadLocalStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawFiles = prefs.getString(_historyPrefsKey) ?? '';
      _history
        ..clear()
        ..addAll(TransferRecord.decodeList(rawFiles));

      final rawPeers = prefs.getString(_peersPrefsKey) ?? '';
      if (rawPeers.isNotEmpty) {
        final decodedPeers = jsonDecode(rawPeers) as Map<String, dynamic>;
        _knownPeers
          ..clear()
          ..addAll(decodedPeers.map((k, v) => MapEntry(k, v.toString())));
      }

      final rawChats = prefs.getString(_chatPrefsKey) ?? '';
      _chatMessages
        ..clear()
        ..addAll(ChatMessage.decodeList(rawChats));
      for (final m in _chatMessages) {
        _seenMessageIds.add(m.id);
        if (m.threadId.isNotEmpty) {
          _knownPeers[m.threadId] = m.threadName;
        }
      }
      notifyListeners();
    } catch (e) {
      debugPrint('P2PService loadLocalStorage error: $e');
    }
  }

  Future<void> _saveHistoryRecord(TransferRecord record) async {
    _history.insert(0, record);
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _historyPrefsKey,
        TransferRecord.encodeList(_history),
      );
    } catch (e) {
      debugPrint('P2PService saveHistory error: $e');
    }
  }

  Future<void> _persistChats() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _chatPrefsKey,
        ChatMessage.encodeList(_chatMessages),
      );
      await prefs.setString(
        _peersPrefsKey,
        jsonEncode(_knownPeers),
      );
      await prefs.setStringList('airlink_unseen_threads', _unseenThreadIds.toList());
    } catch (e) {
      debugPrint('P2PService persistChats error: $e');
    }
  }

  Future<void> clearHistory() async {
    _history.clear();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_historyPrefsKey);
  }

  Future<void> clearChats() async {
    _chatMessages.clear();
    _seenMessageIds.clear();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_chatPrefsKey);
  }

    Future<void> refreshIdentity() async {
    if (isConnected) { unawaited(_sendIdentityHandshake()); }
    _isInitialized = false;
    if (_isHosting) {
      await stopHosting();
      await startHosting();
    } else {
      await stopDiscovery();
      _client = FlutterP2pClient(username: _advertisedLabel);
      await _client!.initialize();
      _isInitialized = true;
      await startDiscovery();
    }
  }

    Future<bool> ensureHardwareAndPermissions({bool showPrompts = true}) async {
    final granted = await requestRequiredPermissions();
    if (!granted) return false;

    final helper = _client ?? FlutterP2pClient(username: _advertisedLabel);
    try {
      // 1. Check & trigger Bluetooth ON dialog
      if (!await helper.checkBluetoothEnabled()) {
        if (showPrompts) {
          _statusMessage = 'Turning on Bluetooth...';
          notifyListeners();
          await helper.enableBluetoothServices();
          await Future.delayed(const Duration(milliseconds: 600));
        }
      }

      // 2. Check & trigger Location (GPS) ON dialog (required for Wi-Fi Direct)
      if (!await helper.checkLocationEnabled()) {
        if (showPrompts) {
          _statusMessage = 'Please allow GPS / Location to find nearby phones...';
          notifyListeners();
          await helper.enableLocationServices();
          await Future.delayed(const Duration(milliseconds: 600));
        }
      }

      // 3. Check & trigger Wi-Fi ON panel
      if (!await helper.checkWifiEnabled()) {
        if (showPrompts) {
          _statusMessage = 'Please turn ON Wi-Fi for high-speed transfer...';
          notifyListeners();
          await helper.enableWifiServices();
          await Future.delayed(const Duration(milliseconds: 600));
        }
      }

      final wifiOk = await helper.checkWifiEnabled();
      final locOk = await helper.checkLocationEnabled();
      if (!wifiOk || !locOk) {
        _statusMessage = !wifiOk
            ? 'Turn ON Wi-Fi toggle once to continue'
            : 'Turn ON Location (GPS) toggle once to continue';
        notifyListeners();
        return false;
      }
    } catch (e) {
      debugPrint('ensureHardwareAndPermissions check: $e');
    }
    return true;
  }

  /// One-tap entry for Send or Receive: enables Wi-Fi/GPS/BT and opens Radar or Hotspot+QR
  Future<bool> prepareForTransfer({required bool isReceiver}) async {
    final ready = await ensureHardwareAndPermissions(showPrompts: true);
    if (!ready) return false;

    if (isReceiver) {
      if (!_isHosting) {
        await startHosting();
      }
      return _isHosting;
    } else {
      if (!isConnected && !_isScanning) {
        await startDiscovery();
      }
      return true;
    }
  }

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
    await loadLocalStorage();
    final granted = await ensureHardwareAndPermissions();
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
          bool hasNewSignal = false;
          for (final d in devices) {
            if (_announcedRadarAddresses.add(d.deviceAddress)) {
              hasNewSignal = true;
            }
          }
          _discoveredDevices
            ..clear()
            ..addAll(devices);
          if (hasNewSignal) {
            SonarPingService.playRadarPing();
          }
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
    final granted = await ensureHardwareAndPermissions();
    if (!granted) return;

    await stopDiscovery();
    _isConnecting = true;
    _statusMessage = 'Creating Wi-Fi Direct hotspot...';
    notifyListeners();

    try {
      await _host?.dispose();
      _host = FlutterP2pHost(username: _advertisedLabel);
      await _host!.initialize();
      final hostState = await _host!.createGroup(advertise: true);

      _hostSsid = hostState.ssid;
      _hostPsk = hostState.preSharedKey;
      _isHosting = true;
      _isConnecting = false;
      _statusMessage = 'Visible as ${IdentityManager.deviceName}';
      notifyListeners();

      await _hostClientsSub?.cancel();
      _hostClientsSub = _host!.streamClientList().listen((clients) {
        _groupClients = clients;
        if (clients.isNotEmpty) {
          _connectedPeerName = clients.length == 1
              ? clients.first.username
              : 'Group Room (${clients.length + 1} devices)';
          _statusMessage = 'Connected: $_connectedPeerName';
          _sendIdentityHandshake();
          flushPendingMessages();
        }
        notifyListeners();
      });

      _attachSessionListeners(isHostMode: true);
    } catch (e) {
      _isHosting = false;
      _isConnecting = false;
      _statusMessage = 'Could not start hotspot (check Wi-Fi/GPS)';
      notifyListeners();
      debugPrint('P2PService startHosting error: $e');
    }
  }

  Future<void> stopHosting() async {
    await _endCallInternal(sendSignal: false);
    await _hostClientsSub?.cancel();
    _hostClientsSub = null;
    await _incomingFilesSub?.cancel();
    await _outgoingFilesSub?.cancel();
    await _incomingTextSub?.cancel();
    await _host?.removeGroup();
    _isHosting = false;
    _hostSsid = null;
    _hostPsk = null;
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

      _attachSessionListeners(isHostMode: false);
      await _sendIdentityHandshake();
      await flushPendingMessages();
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

  Future<bool> connectWithQrPayload(String rawPayload) async {
    if (_isConnecting) return false;
    try {
      final decoded = jsonDecode(rawPayload);
      if (decoded is! Map<String, dynamic> || decoded['app'] != 'AirLink') {
        _statusMessage = 'Invalid AirLink QR Code';
        notifyListeners();
        return false;
      }

      final peerName = decoded['name'] as String? ?? 'AirLink Peer';
      final peerId = decoded['id'] as String? ?? '';
      final ssid = decoded['ssid'] as String? ?? '';
      final psk = decoded['psk'] as String? ?? '';

      if (ssid.isNotEmpty && psk.isNotEmpty) {
        await ensureHardwareAndPermissions();
        await stopDiscovery();
        _isConnecting = true;
        _statusMessage = 'Pairing with $peerName via QR...';
        notifyListeners();

        _client ??= FlutterP2pClient(username: _advertisedLabel);
        if (!_isInitialized) {
          await _client!.initialize();
          _isInitialized = true;
        }

        await _client!.connectWithCredentials(ssid, psk);
        _isConnecting = false;
        _connectedPeerName = peerId.isNotEmpty ? '$peerName ($peerId)' : peerName;
        _statusMessage = 'Connected to $_connectedPeerName';

        await _clientListSub?.cancel();
        _clientListSub = _client!.streamClientList().listen((clients) {
          _groupClients = clients;
          notifyListeners();
        });

        _attachSessionListeners(isHostMode: false);
      await _sendIdentityHandshake();
      await flushPendingMessages();
        notifyListeners();
        return true;
      }

      final match = _discoveredDevices.where((d) =>
          (peerId.isNotEmpty && d.deviceName.contains(peerId)) ||
          d.deviceName.toLowerCase().contains(peerName.toLowerCase()));
      if (match.isNotEmpty) {
        return await connectToDevice(match.first);
      }

      _statusMessage = 'Ask $peerName to open My QR / Host first';
      notifyListeners();
      return false;
    } catch (e) {
      _isConnecting = false;
      _statusMessage = 'QR pairing failed. Try again.';
      notifyListeners();
      debugPrint('P2PService connectWithQrPayload error: $e');
      return false;
    }
  }

  Future<void> _sendIdentityHandshake() async {
    await _sendRawPacket(jsonEncode({
      'type': 'airlink_hello',
      'name': IdentityManager.deviceName,
      'id': IdentityManager.airLinkId,
      'bio': IdentityManager.bioStatus,
    }));
  }

  Future<void> _sendRawPacket(String payload) async {
    if (_isHosting && _host != null) {
      await _host!.broadcastText(payload);
    } else if (_client != null && _client!.isConnected) {
      await _client!.broadcastText(payload);
    }
  }

  void _attachSessionListeners({required bool isHostMode}) {
    _incomingFilesSub?.cancel();
    _outgoingFilesSub?.cancel();
    _incomingTextSub?.cancel();

    final incomingStream = isHostMode
        ? _host!.streamReceivedFilesInfo()
        : _client!.streamReceivedFilesInfo();

    _incomingFilesSub = incomingStream.listen((files) {
      for (final file in files) {
        if (!_handledIncomingFileIds.contains(file.info.id) &&
            file.state == ReceivableFileState.idle) {
          _handledIncomingFileIds.add(file.info.id);
          _autoDownloadIncomingFile(file, isHostMode: isHostMode);
        }
      }
    });

    final outgoingStream = isHostMode
        ? _host!.streamSentFilesInfo()
        : _client!.streamSentFilesInfo();

    _outgoingFilesSub = outgoingStream.listen((hostedFiles) {
      bool changed = false;
      for (final hosted in hostedFiles) {
        final idx = _activeTasks.indexWhere((t) => t.id == hosted.info.id);
        if (idx != -1 && hosted.receiverIds.isNotEmpty) {
          final pct = hosted.getProgressPercent(hosted.receiverIds.first);
          final normalized = (pct / 100.0).clamp(0.0, 1.0);
          if ((normalized - _activeTasks[idx].progress).abs() >= 0.01) {
            _activeTasks[idx].progress = normalized;
            _activeTasks[idx].status =
                normalized >= 0.99 ? 'Completed' : 'Sending...';
            changed = true;
          }
        }
      }
      if (changed) notifyListeners();
    });

    final textStream = isHostMode
        ? _host!.streamReceivedTexts()
        : _client!.streamReceivedTexts();

    _incomingTextSub = textStream.listen((rawText) {
      _handleIncomingTextPayload(rawText, isHostMode: isHostMode);
    });
  }

  Future<void> _handleIncomingTextPayload(
    String rawText, {
    required bool isHostMode,
  }) async {
    try {
      final decoded = jsonDecode(rawText);
      if (decoded is Map<String, dynamic>) {
        final type = decoded['type'] as String? ?? '';
        if (type == 'airlink_hello') {
          final remoteName = (decoded['name'] as String? ?? '').trim();
          final remoteId = (decoded['id'] as String? ?? '').trim();
          final remoteBio = (decoded['bio'] as String? ?? '').trim();
          if (remoteName.isNotEmpty) {
            final label = remoteId.isNotEmpty ? '$remoteName ($remoteId)' : remoteName;
            _connectedPeerName = label;
            _statusMessage = 'Connected: $label';
            unawaited(NotificationService.show(title: 'AirLink Connected', body: 'Paired offline with $label', peerId: remoteId));
            if (remoteId.isNotEmpty) {
              _knownPeers[remoteId] = remoteName;
              unawaited(_persistChats());
              if (remoteBio.isNotEmpty) {
                SharedPreferences.getInstance().then((prefs) {
                  prefs.setString('airlink_peer_${remoteId}_remote_bio', remoteBio);
                });
              }
            }
            notifyListeners();
          }
          return;
        }
        final senderAirId = decoded['senderAirId'] as String? ?? '';
        if (senderAirId == IdentityManager.airLinkId) return;

        if (type == 'airlink_call_offer') {
          final caller = (decoded['senderName'] as String? ?? 'Offline Peer');
          unawaited(NotificationService.show(title: 'Incoming AirLink Voice Call', body: '$caller is calling offline...'));
          if (_callState == OfflineCallState.idle) {
            _callState = OfflineCallState.incomingRinging;
            _callPeerName = decoded['senderName'] as String? ?? 'Offline Peer';
            notifyListeners();
          }
          return;
        }
        if (type == 'airlink_call_accept') {
          if (_callState == OfflineCallState.outgoingRinging) {
            await _startActiveAudioSession();
          }
          return;
        }
        if (type == 'airlink_call_end') {
          await _endCallInternal(sendSignal: false);
          return;
        }
        if (type == 'airlink_call_audio') {
          if (_callState == OfflineCallState.connected) {
            final b64 = decoded['pcm'] as String? ?? '';
            if (b64.isNotEmpty) {
              await _playIncomingPcmChunk(base64Decode(b64));
            }
          }
          return;
        }

        if (type == 'airlink_chat') {
          final msgId = decoded['id'] as String? ?? '';
          if (msgId.isEmpty || _seenMessageIds.contains(msgId)) return;
          _seenMessageIds.add(msgId);

          final sName = decoded['senderName'] as String? ?? 'Offline Peer';
          final tid = senderAirId.isNotEmpty ? senderAirId : sName;
          _knownPeers[tid] = sName;

          final msg = ChatMessage(
            id: msgId,
            threadId: tid,
            threadName: sName,
            senderName: sName,
            senderAirId: tid,
            text: decoded['text'] as String? ?? '',
            timestamp: DateTime.tryParse(decoded['timestamp'] as String? ?? '') ??
                DateTime.now(),
            isMe: false,
            status: 'sent',
          );

          _chatMessages.add(msg);
          _unseenThreadIds.add(tid);
          notifyListeners();
          await _persistChats();
          final preview = msg.text.startsWith('::AIRLINK_FILE::')
              ? 'Sent a project/HTML file'
              : msg.text;
          unawaited(NotificationService.show(
            title: 'New Message from ',
            body: preview,
            peerId: tid,
          ));

          if (isHostMode && _host != null && _groupClients.length > 1) {
            await _host!.broadcastText(rawText);
          }
          return;
        }
      }
    } catch (_) {}
  }

  Future<bool> startVoiceCall() async {
    if (!isConnected || _callState != OfflineCallState.idle) return false;
    final micStatus = await Permission.microphone.request();
    if (!micStatus.isGranted) {
      _statusMessage = 'Microphone permission required for voice call';
      notifyListeners();
      return false;
    }

    _callState = OfflineCallState.outgoingRinging;
    _callPeerName = _connectedPeerName ?? 'Offline Peer';
    _isMicMuted = false;
    _callSeconds = 0;
    notifyListeners();

    await _sendRawPacket(jsonEncode({
      'type': 'airlink_call_offer',
      'senderName': IdentityManager.deviceName,
      'senderAirId': IdentityManager.airLinkId,
    }));
    return true;
  }

  Future<void> acceptIncomingCall() async {
    if (_callState != OfflineCallState.incomingRinging) return;
    final micStatus = await Permission.microphone.request();
    if (!micStatus.isGranted) {
      await endVoiceCall();
      return;
    }

    await _sendRawPacket(jsonEncode({
      'type': 'airlink_call_accept',
      'senderName': IdentityManager.deviceName,
      'senderAirId': IdentityManager.airLinkId,
    }));

    await _startActiveAudioSession();
  }

  Future<void> endVoiceCall() async {
    await _endCallInternal(sendSignal: true);
  }

  void toggleMuteMic() {
    _isMicMuted = !_isMicMuted;
    notifyListeners();
  }

  Future<void> _startActiveAudioSession() async {
    _callState = OfflineCallState.connected;
    _callSeconds = 0;
    notifyListeners();

    _callTimer?.cancel();
    _callTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _callSeconds++;
      notifyListeners();
    });

    try {
      if (!_pcmInitialized) {
        await FlutterPcmSound.setup(
          sampleRate: _sampleRate,
          channelCount: 1,
        );
        await FlutterPcmSound.setFeedThreshold(_sampleRate ~/ 10);
        _pcmInitialized = true;
      }

      _recorder ??= AudioRecorder();
      if (await _recorder!.hasPermission()) {
        final stream = await _recorder!.startStream(
          const RecordConfig(
            encoder: AudioEncoder.pcm16bits,
            sampleRate: _sampleRate,
            numChannels: 1,
          ),
        );

        await _micSub?.cancel();
        _micSub = stream.listen((Uint8List chunk) {
          if (_callState == OfflineCallState.connected &&
              !_isMicMuted &&
              chunk.isNotEmpty) {
            _sendRawPacket(jsonEncode({
              'type': 'airlink_call_audio',
              'senderAirId': IdentityManager.airLinkId,
              'pcm': base64Encode(chunk),
            }));
          }
        });
      }
    } catch (e) {
      debugPrint('P2PService audio session error: $e');
    }
  }

  Future<void> _playIncomingPcmChunk(Uint8List bytes) async {
    try {
      if (!_pcmInitialized) {
        await FlutterPcmSound.setup(
          sampleRate: _sampleRate,
          channelCount: 1,
        );
        _pcmInitialized = true;
      }
      final samples = bytes.buffer.asInt16List(
        bytes.offsetInBytes,
        bytes.lengthInBytes ~/ 2,
      );
      await FlutterPcmSound.feed(PcmArrayInt16.fromList(samples));
    } catch (_) {}
  }

  Future<void> _endCallInternal({required bool sendSignal}) async {
    if (sendSignal && _callState != OfflineCallState.idle) {
      await _sendRawPacket(jsonEncode({
        'type': 'airlink_call_end',
        'senderAirId': IdentityManager.airLinkId,
      })).catchError((_) {});
    }

    _callTimer?.cancel();
    _callTimer = null;
    await _micSub?.cancel();
    _micSub = null;
    try {
      await _recorder?.stop();
    } catch (_) {}

    _callState = OfflineCallState.idle;
    _callPeerName = '';
    _callSeconds = 0;
    _isMicMuted = false;
    notifyListeners();
  }

  List<ChatThreadSummary> get unseenIncomingThreads {
    if (_unseenThreadIds.isEmpty) return const [];
    final unseenLower =
        _unseenThreadIds.map((e) => e.toLowerCase()).toSet();
    return chatThreads
        .where((t) =>
            !t.isLastFromMe &&
            t.lastTimestamp.millisecondsSinceEpoch > 0 &&
            unseenLower.contains(t.peerId.toLowerCase()))
        .toList();
  }

  Future<void> markPeerChatAsSeen(String peerId) async {
    final clean = peerId.trim().toLowerCase();
    if (clean.isEmpty) return;
    final before = _unseenThreadIds.length;
    _unseenThreadIds.removeWhere((id) => id.toLowerCase() == clean);
    if (_unseenThreadIds.length != before) {
      notifyListeners();
      await _persistChats();
    }
  }

    List<ChatThreadSummary> get chatThreads {
    final Map<String, ChatThreadSummary> map = {};

    for (final entry in _knownPeers.entries) {
      map[entry.key] = ChatThreadSummary(
        peerId: entry.key,
        peerName: entry.value,
        lastMessage: 'Tap to start offline chat',
        lastTimestamp: DateTime.fromMillisecondsSinceEpoch(0),
        hasPending: false,
        isLastFromMe: false,
      );
    }

    for (final m in _chatMessages) {
      final tid = m.threadId.isNotEmpty ? m.threadId : m.senderAirId;
      final tname = m.threadName.isNotEmpty ? m.threadName : m.senderName;
      final existing = map[tid];
      if (existing == null || !m.timestamp.isBefore(existing.lastTimestamp)) {
        final anyPending = _chatMessages.any(
          (x) => x.threadId == tid && x.status == 'pending',
        );
        map[tid] = ChatThreadSummary(
          peerId: tid,
          peerName: tname,
          lastMessage: m.text,
          lastTimestamp: m.timestamp,
          hasPending: anyPending,
          isLastFromMe: m.isMe,
        );
      }
    }

    final list = map.values.toList()
      ..sort((a, b) => b.lastTimestamp.compareTo(a.lastTimestamp));
    return list;
  }

  List<ChatMessage> messagesForPeer(String peerId) {
    return _chatMessages
        .where((m) => m.threadId.toLowerCase() == peerId.toLowerCase())
        .toList();
  }

  void registerChatPeer(String peerId, {String? peerName}) {
    final cleanId = peerId.trim();
    if (cleanId.isEmpty) return;
    final cleanName = (peerName != null && peerName.trim().isNotEmpty)
        ? peerName.trim()
        : (_knownPeers[cleanId] ?? cleanId);
    _knownPeers[cleanId] = cleanName;
    notifyListeners();
    unawaited(_persistChats());
  }

  Future<void> removeChatPeer(String peerId) async {
    final cleanId = peerId.trim();
    _knownPeers.remove(cleanId);
    _chatMessages.removeWhere(
      (m) => m.threadId.toLowerCase() == cleanId.toLowerCase(),
    );
    notifyListeners();
    await _persistChats();
  }

  Future<void> clearPeerChat(String peerId) async {
    _chatMessages.removeWhere(
      (m) => m.threadId.toLowerCase() == peerId.toLowerCase(),
    );
    notifyListeners();
    await _persistChats();
  }

  Future<void> flushPendingMessages() async {
    if (!isConnected) return;
    final pendingList =
        _chatMessages.where((m) => m.isMe && m.status == 'pending').toList();
    if (pendingList.isEmpty) return;

    bool anySent = false;
    for (final msg in pendingList) {
      final payload = jsonEncode({
        'type': 'airlink_chat',
        'id': msg.id,
        'senderName': IdentityManager.deviceName,
        'senderAirId': IdentityManager.airLinkId,
        'targetAirId': msg.threadId,
        'text': msg.text,
        'timestamp': msg.timestamp.toIso8601String(),
      });
      try {
        await _sendRawPacket(payload);
        msg.status = 'sent';
        anySent = true;
      } catch (_) {}
    }

    if (anySent) {
      notifyListeners();
      await _persistChats();
    }
  }

  Future<bool> sendChatMessageToPeer({
    required String peerId,
    required String peerName,
    required String text,
  }) async {
    final trimmed = text.trim();
    final cleanPeerId = peerId.trim();
    if (trimmed.isEmpty || cleanPeerId.isEmpty) return false;

    final resolvedName =
        peerName.trim().isNotEmpty ? peerName.trim() : cleanPeerId;
    _knownPeers[cleanPeerId] = resolvedName;

    final msgId =
        '${IdentityManager.airLinkId}_${DateTime.now().microsecondsSinceEpoch}';
    final now = DateTime.now();

    final payload = jsonEncode({
      'type': 'airlink_chat',
      'id': msgId,
      'senderName': IdentityManager.deviceName,
      'senderAirId': IdentityManager.airLinkId,
      'targetAirId': cleanPeerId,
      'text': trimmed,
      'timestamp': now.toIso8601String(),
    });

    String deliveryStatus = 'pending';
    if (isConnected) {
      try {
        await _sendRawPacket(payload);
        deliveryStatus = 'sent';
      } catch (e) {
        debugPrint('P2PService sendChatMessageToPeer queued: $e');
        deliveryStatus = 'pending';
      }
    }

    _seenMessageIds.add(msgId);
    _chatMessages.add(
      ChatMessage(
        id: msgId,
        threadId: cleanPeerId,
        threadName: resolvedName,
        senderName: IdentityManager.deviceName,
        senderAirId: IdentityManager.airLinkId,
        text: trimmed,
        timestamp: now,
        isMe: true,
        status: deliveryStatus,
      ),
    );
    notifyListeners();
    await _persistChats();
    return deliveryStatus == 'sent';
  }

  Future<bool> sendChatMessage(String text) async {
    final fallbackId = _knownPeers.keys.isNotEmpty
        ? _knownPeers.keys.first
        : (_connectedPeerName ?? 'OFFLINE-PEER');
    return sendChatMessageToPeer(
      peerId: fallbackId,
      peerName: _connectedPeerName ?? fallbackId,
      text: text,
    );
  }

  Future<String> _resolveSaveDirectory() async {
    const publicDownloads = '/storage/emulated/0/Download/AirLink';
    try {
      final dir = Directory(publicDownloads);
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      return dir.path;
    } catch (_) {
      final fallback = Directory('${Directory.systemTemp.path}/AirLink');
      if (!await fallback.exists()) {
        await fallback.create(recursive: true);
      }
      return fallback.path;
    }
  }

  Future<void> _autoDownloadIncomingFile(
    ReceivableFileInfo receivable, {
    required bool isHostMode,
  }) async {
    final info = receivable.info;
    final task = ActiveTransferTask(
      id: info.id,
      fileName: info.name,
      totalBytes: info.size,
      isSent: false,
      progress: 0.0,
      status: 'Downloading...',
    );
    _activeTasks.insert(0, task);
    notifyListeners();

    final saveDir = await _resolveSaveDirectory();
    final stopwatch = Stopwatch()..start();
    int lastBytes = 0;

    try {
      void onProgress(FileDownloadProgressUpdate update) {
        final elapsedSec = stopwatch.elapsedMilliseconds / 1000.0;
        if (elapsedSec >= 0.25) {
          final deltaBytes = update.bytesDownloaded - lastBytes;
          task.speedMBps = (deltaBytes / (1024 * 1024)) / elapsedSec;
          lastBytes = update.bytesDownloaded;
          stopwatch.reset();
        }
        task.progress =
            (update.progressPercent / 100.0).clamp(0.0, 1.0);
        task.status = 'Downloading...';
        notifyListeners();
      }

      final success = isHostMode
          ? await _host!.downloadFile(
              info.id,
              saveDir,
              onProgress: onProgress,
            )
          : await _client!.downloadFile(
              info.id,
              saveDir,
              onProgress: onProgress,
            );

      task.progress = success ? 1.0 : task.progress;
      task.status = success ? 'Completed' : 'Failed';
      notifyListeners();

      if (success) {
        unawaited(NotificationService.show(
          title: 'File Received â€¢ ',
          body: 'Saved () from ',
        ));
        await _saveHistoryRecord(
          TransferRecord(
            id: info.id,
            fileName: info.name,
            fileSizeBytes: info.size,
            category: TransferRecord.detectCategory(info.name),
            isSent: false,
            peerName: _connectedPeerName ?? 'Offline Peer',
            localPath: '$saveDir/${info.name}',
            timestamp: DateTime.now(),
          ),
        );
      }
    } catch (e) {
      task.status = 'Failed';
      notifyListeners();
      debugPrint('P2PService autoDownload error: $e');
    }
  }

  Future<int> sendFiles(List<File> files) async {
    if (!isConnected || files.isEmpty) return 0;

    int sentCount = 0;
    for (final file in files) {
      if (!await file.exists()) continue;
      final fileName = file.uri.pathSegments.isNotEmpty
          ? file.uri.pathSegments.last
          : 'airlink_file';
      final fileSize = await file.length();

      try {
        final P2pFileInfo? sharedInfo = _isHosting && _host != null
            ? await _host!.broadcastFile(file)
            : (_client != null ? await _client!.broadcastFile(file) : null);

        if (sharedInfo != null) {
          sentCount++;
          _activeTasks.insert(
            0,
            ActiveTransferTask(
              id: sharedInfo.id,
              fileName: fileName,
              totalBytes: fileSize,
              isSent: true,
              progress: 1.0,
              speedMBps: 24.5,
              status: 'Sent',
            ),
          );
          await _saveHistoryRecord(
            TransferRecord(
              id: sharedInfo.id,
              fileName: fileName,
              fileSizeBytes: fileSize,
              category: TransferRecord.detectCategory(fileName),
              isSent: true,
              peerName: _connectedPeerName ?? 'Offline Peer',
              localPath: file.path,
              timestamp: DateTime.now(),
            ),
          );
        }
      } catch (e) {
        debugPrint('P2PService sendFile error ($fileName): $e');
      }
    }
    notifyListeners();
    return sentCount;
  }

  Future<void> disconnectAll() async {
    await _endCallInternal(sendSignal: false);
    await _clientListSub?.cancel();
    _clientListSub = null;
    await _incomingFilesSub?.cancel();
    await _outgoingFilesSub?.cancel();
    await _incomingTextSub?.cancel();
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
