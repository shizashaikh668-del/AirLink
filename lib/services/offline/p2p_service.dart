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
  List<P2pClientInfo> _groupClients = [];

  final List<ActiveTransferTask> _activeTasks = [];
  final List<TransferRecord> _history = [];
  final List<ChatMessage> _chatMessages = [];
  final Set<String> _handledIncomingFileIds = {};
  final Set<String> _seenMessageIds = {};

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

  String buildCurrentQrPayload() {
    return jsonEncode({
      'app': 'AirLink',
      'id': IdentityManager.airLinkId,
      'name': IdentityManager.deviceName,
      'ssid': _hostSsid ?? '',
      'psk': _hostPsk ?? '',
    });
  }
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

  Future<void> loadLocalStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawFiles = prefs.getString(_historyPrefsKey) ?? '';
      _history
        ..clear()
        ..addAll(TransferRecord.decodeList(rawFiles));

      final rawChats = prefs.getString(_chatPrefsKey) ?? '';
      _chatMessages
        ..clear()
        ..addAll(ChatMessage.decodeList(rawChats));
      for (final m in _chatMessages) {
        _seenMessageIds.add(m.id);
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
        final senderAirId = decoded['senderAirId'] as String? ?? '';
        if (senderAirId == IdentityManager.airLinkId) return;

        // --- Voice Call Signaling & Audio Frames (Phase 4) ---
        if (type == 'airlink_call_offer') {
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

        // --- Offline Text Chat Messages (Phase 3) ---
        if (type == 'airlink_chat') {
          final msgId = decoded['id'] as String? ?? '';
          if (msgId.isEmpty || _seenMessageIds.contains(msgId)) return;
          _seenMessageIds.add(msgId);

          final msg = ChatMessage(
            id: msgId,
            senderName: decoded['senderName'] as String? ?? 'Offline Peer',
            senderAirId: senderAirId,
            text: decoded['text'] as String? ?? '',
            timestamp: DateTime.tryParse(decoded['timestamp'] as String? ?? '') ??
                DateTime.now(),
            isMe: false,
          );

          _chatMessages.add(msg);
          notifyListeners();
          await _persistChats();

          if (isHostMode && _host != null && _groupClients.length > 1) {
            await _host!.broadcastText(rawText);
          }
          return;
        }
      }
    } catch (_) {}
  }

  // --- Phase 4: Offline Voice Call Methods ---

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

  // --- Phase 3: Chat Send ---

  Future<bool> sendChatMessage(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || !isConnected) return false;

    final msgId =
        '${IdentityManager.airLinkId}_${DateTime.now().microsecondsSinceEpoch}';
    final now = DateTime.now();

    final payload = jsonEncode({
      'type': 'airlink_chat',
      'id': msgId,
      'senderName': IdentityManager.deviceName,
      'senderAirId': IdentityManager.airLinkId,
      'text': trimmed,
      'timestamp': now.toIso8601String(),
    });

    try {
      await _sendRawPacket(payload);
      _seenMessageIds.add(msgId);
      _chatMessages.add(
        ChatMessage(
          id: msgId,
          senderName: IdentityManager.deviceName,
          senderAirId: IdentityManager.airLinkId,
          text: trimmed,
          timestamp: now,
          isMe: true,
        ),
      );
      notifyListeners();
      await _persistChats();
      return true;
    } catch (e) {
      debugPrint('P2PService sendChatMessage error: $e');
      return false;
    }
  }

  // --- Phase 2: File Transfer ---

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
        _statusMessage = 'Connected to import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_p2p_connection/flutter_p2p_connection.dart';
import 'package:flutter_pcm_sound/flutter_pcm_sound.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/identity_manager.dart';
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
  final P2PService instance = P2PService._();

  const String historyPrefsKey = 'airlink_transfer_history_v1';
  const String chatPrefsKey = 'airlink_chat_history_v1';
  const int sampleRate = 16000;

  FlutterP2pHost? host;
  FlutterP2pClient? client;

  bool isInitialized = false;
  bool isScanning = false;
  bool isHosting = false;
  bool isConnecting = false;
  String statusMessage = 'Initializing offline radar...';
  String? connectedPeerName;
  String? connectedPeerAddress;
  String? hostSsid;
  String? hostPsk;

  final List<BleDiscoveredDevice> discoveredDevices = [];
  List<P2pClientInfo> groupClients = [];

  final List<ActiveTransferTask> activeTasks = [];
  final List<TransferRecord> history = [];
  final List<ChatMessage> chatMessages = [];
  final Set<String> handledIncomingFileIds = {};
  final Set<String> seenMessageIds = {};

  // Voice Call State (Phase 4)
  OfflineCallState callState = OfflineCallState.idle;
  String callPeerName = '';
  bool isMicMuted = false;
  int callSeconds = 0;
  Timer? callTimer;
  AudioRecorder? recorder;
  StreamSubscription<Uint8List>? micSub;
  bool pcmInitialized = false;

  StreamSubscription<List<BleDiscoveredDevice>>? scanSub;
  StreamSubscription<List<P2pClientInfo>>? hostClientsSub;
  StreamSubscription<List<P2pClientInfo>>? clientListSub;
  StreamSubscription<List<ReceivableFileInfo>>? incomingFilesSub;
  StreamSubscription<List<HostedFileInfo>>? outgoingFilesSub;
  StreamSubscription<String>? incomingTextSub;
  Timer? autoRescanTimer;

  bool get isScanning => isScanning;
  bool get isHosting => isHosting;
  bool get isConnecting => isConnecting;
  bool get isConnected =>
      (client?.isConnected ?? false) ||
      (isHosting && groupClients.isNotEmpty);
  String get statusMessage => statusMessage;
  String? get connectedPeerName => connectedPeerName;
  String? get connectedPeerAddress => connectedPeerAddress;
  String? get hostSsid => hostSsid;
  String? get hostPsk => hostPsk;

  String buildCurrentQrPayload() {
    return jsonEncode({
      'app': 'AirLink',
      'id': IdentityManager.airLinkId,
      'name': IdentityManager.deviceName,
      'ssid': hostSsid ?? '',
      'psk': hostPsk ?? '',
    });
  }
  List<BleDiscoveredDevice> get discoveredDevices =>
      List.unmodifiable(discoveredDevices);
  List<P2pClientInfo> get groupClients => List.unmodifiable(groupClients);
  List<ActiveTransferTask> get activeTasks => List.unmodifiable(activeTasks);
  List<TransferRecord> get transferHistory => List.unmodifiable(history);
  List<ChatMessage> get chatMessages => List.unmodifiable(chatMessages);
  int get roomMemberCount => isConnected ? (groupClients.length + 1) : 1;

  OfflineCallState get callState => callState;
  String get callPeerName => callPeerName;
  bool get isMicMuted => isMicMuted;
  int get callSeconds => callSeconds;

  String get advertisedLabel =>
      '${IdentityManager.deviceName} (${IdentityManager.airLinkId})';

  Future<void> loadLocalStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawFiles = prefs.getString(historyPrefsKey) ?? '';
      history
        ..clear()
        ..addAll(TransferRecord.decodeList(rawFiles));

      final rawChats = prefs.getString(chatPrefsKey) ?? '';
      chatMessages
        ..clear()
        ..addAll(ChatMessage.decodeList(rawChats));
      for (final m in chatMessages) {
        seenMessageIds.add(m.id);
      }
      notifyListeners();
    } catch (e) {
      debugPrint('P2PService loadLocalStorage error: $e');
    }
  }

  Future<void> saveHistoryRecord(TransferRecord record) async {
    history.insert(0, record);
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        historyPrefsKey,
        TransferRecord.encodeList(history),
      );
    } catch (e) {
      debugPrint('P2PService saveHistory error: $e');
    }
  }

  Future<void> persistChats() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        chatPrefsKey,
        ChatMessage.encodeList(chatMessages),
      );
    } catch (e) {
      debugPrint('P2PService persistChats error: $e');
    }
  }

  Future<void> clearHistory() async {
    history.clear();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(historyPrefsKey);
  }

  Future<void> clearChats() async {
    chatMessages.clear();
    seenMessageIds.clear();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(chatPrefsKey);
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
      statusMessage = 'Location / Nearby Wi-Fi permission required';
      notifyListeners();
      return false;
    }
    if (!btScanGranted) {
      statusMessage = 'Bluetooth scan permission required for radar';
      notifyListeners();
      return false;
    }
    return true;
  }

  Future<void> initAndStartRadar() async {
    await loadLocalStorage();
    final granted = await requestRequiredPermissions();
    if (!granted) return;

    if (!isInitialized) {
      client = FlutterP2pClient(username: advertisedLabel);
      await client!.initialize();
      isInitialized = true;
    }

    await startDiscovery();

    autoRescanTimer?.cancel();
    autoRescanTimer = Timer.periodic(const Duration(seconds: 18), (_) {
      if (!isScanning && !isHosting && !isConnected) {
        startDiscovery();
      }
    });
  }

  Future<void> startDiscovery() async {
    if (isHosting) {
      await stopHosting();
    }
    if (client == null) {
      client = FlutterP2pClient(username: advertisedLabel);
      await client!.initialize();
      isInitialized = true;
    }

    try {
      isScanning = true;
      statusMessage = 'Scanning nearby devices...';
      notifyListeners();

      await scanSub?.cancel();
      scanSub = await client!.startScan(
        (devices) {
          discoveredDevices
            ..clear()
            ..addAll(devices);
          statusMessage = devices.isEmpty
              ? 'Scanning nearby devices...'
              : '${devices.length} nearby device(s) found';
          notifyListeners();
        },
        onError: (err) {
          isScanning = false;
          statusMessage = 'Scan error: check Wi-Fi & Bluetooth';
          notifyListeners();
        },
        onDone: () {
          isScanning = false;
          if (discoveredDevices.isEmpty && !isConnected) {
            statusMessage = 'Tap radar to scan again';
          }
          notifyListeners();
        },
        timeout: const Duration(seconds: 15),
      );
    } catch (e) {
      isScanning = false;
      statusMessage = 'Turn ON Wi-Fi, Bluetooth & GPS to scan';
      notifyListeners();
      debugPrint('P2PService startDiscovery error: $e');
    }
  }

  Future<void> stopDiscovery() async {
    await scanSub?.cancel();
    scanSub = null;
    await client?.stopScan();
    isScanning = false;
    notifyListeners();
  }

  Future<void> startHosting() async {
    final granted = await requestRequiredPermissions();
    if (!granted) return;

    await stopDiscovery();
    isConnecting = true;
    statusMessage = 'Creating Wi-Fi Direct hotspot...';
    notifyListeners();

    try {
      await host?.dispose();
      host = FlutterP2pHost(username: advertisedLabel);
      await host!.initialize();
      final hostState = await host!.createGroup(advertise: true);
      hostSsid = hostState.ssid;
      hostPsk = hostState.preSharedKey;

      isHosting = true;
      isConnecting = false;
      statusMessage = 'Visible as ${IdentityManager.deviceName}';
      notifyListeners();

      await hostClientsSub?.cancel();
      hostClientsSub = host!.streamClientList().listen((clients) {
        groupClients = clients;
        if (clients.isNotEmpty) {
          connectedPeerName = clients.length == 1
              ? clients.first.username
              : 'Group Room (${clients.length + 1} devices)';
          statusMessage = 'Connected: $connectedPeerName';
        }
        notifyListeners();
      });

      attachSessionListeners(isHostMode: true);
    } catch (e) {
      isHosting = false;
      isConnecting = false;
      statusMessage = 'Could not start hotspot (check Wi-Fi/GPS)';
      notifyListeners();
      debugPrint('P2PService startHosting error: $e');
    }
  }

  Future<void> stopHosting() async {
    await endCallInternal(sendSignal: false);
    await hostClientsSub?.cancel();
    hostClientsSub = null;
    await incomingFilesSub?.cancel();
    await outgoingFilesSub?.cancel();
    await incomingTextSub?.cancel();
    await host?.removeGroup();
    isHosting = false;
    hostSsid = null;
    hostPsk = null;
    groupClients = [];
    connectedPeerName = null;
    statusMessage = 'Hotspot stopped';
    notifyListeners();
  }

  Future<bool> connectToDevice(BleDiscoveredDevice device) async {
    if (isConnecting) return false;

    await stopDiscovery();
    isConnecting = true;
    statusMessage = 'Connecting to ${device.deviceName}...';
    notifyListeners();

    try {
      await client!.connectWithDevice(device);
      isConnecting = false;
      connectedPeerName = device.deviceName;
      connectedPeerAddress = device.deviceAddress;
      statusMessage = 'Connected to ${device.deviceName}';

      await clientListSub?.cancel();
      clientListSub = client!.streamClientList().listen((clients) {
        groupClients = clients;
        notifyListeners();
      });

      attachSessionListeners(isHostMode: false);
      notifyListeners();
      return true;
    } catch (e) {
      isConnecting = false;
      statusMessage = 'Connection failed. Try again.';
      notifyListeners();
      debugPrint('P2PService connectToDevice error: $e');
      return false;
    }
  }

  Future<void> sendRawPacket(String payload) async {
    if (isHosting && host != null) {
      await host!.broadcastText(payload);
    } else if (client != null && client!.isConnected) {
      await client!.broadcastText(payload);
    }
  }

  void attachSessionListeners({required bool isHostMode}) {
    incomingFilesSub?.cancel();
    outgoingFilesSub?.cancel();
    incomingTextSub?.cancel();

    final incomingStream = isHostMode
        ? host!.streamReceivedFilesInfo()
        : client!.streamReceivedFilesInfo();

    incomingFilesSub = incomingStream.listen((files) {
      for (final file in files) {
        if (!handledIncomingFileIds.contains(file.info.id) &&
            file.state == ReceivableFileState.idle) {
          handledIncomingFileIds.add(file.info.id);
          autoDownloadIncomingFile(file, isHostMode: isHostMode);
        }
      }
    });

    final outgoingStream = isHostMode
        ? host!.streamSentFilesInfo()
        : client!.streamSentFilesInfo();

    outgoingFilesSub = outgoingStream.listen((hostedFiles) {
      bool changed = false;
      for (final hosted in hostedFiles) {
        final idx = activeTasks.indexWhere((t) => t.id == hosted.info.id);
        if (idx != -1 && hosted.receiverIds.isNotEmpty) {
          final pct = hosted.getProgressPercent(hosted.receiverIds.first);
          final normalized = (pct / 100.0).clamp(0.0, 1.0);
          if ((normalized - activeTasks[idx].progress).abs() >= 0.01) {
            activeTasks[idx].progress = normalized;
            activeTasks[idx].status =
                normalized >= 0.99 ? 'Completed' : 'Sending...';
            changed = true;
          }
        }
      }
      if (changed) notifyListeners();
    });

    final textStream = isHostMode
        ? host!.streamReceivedTexts()
        : client!.streamReceivedTexts();

    incomingTextSub = textStream.listen((rawText) {
      handleIncomingTextPayload(rawText, isHostMode: isHostMode);
    });
  }

  Future<void> handleIncomingTextPayload(
    String rawText, {
    required bool isHostMode,
  }) async {
    try {
      final decoded = jsonDecode(rawText);
      if (decoded is Map<String, dynamic>) {
        final type = decoded['type'] as String? ?? '';
        final senderAirId = decoded['senderAirId'] as String? ?? '';
        if (senderAirId == IdentityManager.airLinkId) return;

        // --- Voice Call Signaling & Audio Frames (Phase 4) ---
        if (type == 'airlink_call_offer') {
          if (callState == OfflineCallState.idle) {
            callState = OfflineCallState.incomingRinging;
            callPeerName = decoded['senderName'] as String? ?? 'Offline Peer';
            notifyListeners();
          }
          return;
        }
        if (type == 'airlink_call_accept') {
          if (callState == OfflineCallState.outgoingRinging) {
            await startActiveAudioSession();
          }
          return;
        }
        if (type == 'airlink_call_end') {
          await endCallInternal(sendSignal: false);
          return;
        }
        if (type == 'airlink_call_audio') {
          if (callState == OfflineCallState.connected) {
            final b64 = decoded['pcm'] as String? ?? '';
            if (b64.isNotEmpty) {
              await playIncomingPcmChunk(base64Decode(b64));
            }
          }
          return;
        }

        // --- Offline Text Chat Messages (Phase 3) ---
        if (type == 'airlink_chat') {
          final msgId = decoded['id'] as String? ?? '';
          if (msgId.isEmpty || seenMessageIds.contains(msgId)) return;
          seenMessageIds.add(msgId);

          final msg = ChatMessage(
            id: msgId,
            senderName: decoded['senderName'] as String? ?? 'Offline Peer',
            senderAirId: senderAirId,
            text: decoded['text'] as String? ?? '',
            timestamp: DateTime.tryParse(decoded['timestamp'] as String? ?? '') ??
                DateTime.now(),
            isMe: false,
          );

          chatMessages.add(msg);
          notifyListeners();
          await persistChats();

          if (isHostMode && host != null && groupClients.length > 1) {
            await host!.broadcastText(rawText);
          }
          return;
        }
      }
    } catch (_) {}
  }

  // --- Phase 4: Offline Voice Call Methods ---

  Future<bool> startVoiceCall() async {
    if (!isConnected || callState != OfflineCallState.idle) return false;
    final micStatus = await Permission.microphone.request();
    if (!micStatus.isGranted) {
      statusMessage = 'Microphone permission required for voice call';
      notifyListeners();
      return false;
    }

    callState = OfflineCallState.outgoingRinging;
    callPeerName = connectedPeerName ?? 'Offline Peer';
    isMicMuted = false;
    callSeconds = 0;
    notifyListeners();

    await sendRawPacket(jsonEncode({
      'type': 'airlink_call_offer',
      'senderName': IdentityManager.deviceName,
      'senderAirId': IdentityManager.airLinkId,
    }));
    return true;
  }

  Future<void> acceptIncomingCall() async {
    if (callState != OfflineCallState.incomingRinging) return;
    final micStatus = await Permission.microphone.request();
    if (!micStatus.isGranted) {
      await endVoiceCall();
      return;
    }

    await sendRawPacket(jsonEncode({
      'type': 'airlink_call_accept',
      'senderName': IdentityManager.deviceName,
      'senderAirId': IdentityManager.airLinkId,
    }));

    await startActiveAudioSession();
  }

  Future<void> endVoiceCall() async {
    await endCallInternal(sendSignal: true);
  }

  void toggleMuteMic() {
    isMicMuted = !isMicMuted;
    notifyListeners();
  }

  Future<void> startActiveAudioSession() async {
    callState = OfflineCallState.connected;
    callSeconds = 0;
    notifyListeners();

    callTimer?.cancel();
    callTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      callSeconds++;
      notifyListeners();
    });

    try {
      if (!pcmInitialized) {
        await FlutterPcmSound.setup(
          sampleRate: sampleRate,
          channelCount: 1,
        );
        await FlutterPcmSound.setFeedThreshold(sampleRate ~/ 10);
        pcmInitialized = true;
      }

      recorder ??= AudioRecorder();
      if (await recorder!.hasPermission()) {
        final stream = await recorder!.startStream(
          const RecordConfig(
            encoder: AudioEncoder.pcm16bits,
            sampleRate: sampleRate,
            numChannels: 1,
          ),
        );

        await micSub?.cancel();
        micSub = stream.listen((Uint8List chunk) {
          if (callState == OfflineCallState.connected &&
              !isMicMuted &&
              chunk.isNotEmpty) {
            sendRawPacket(jsonEncode({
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

  Future<void> playIncomingPcmChunk(Uint8List bytes) async {
    try {
      if (!pcmInitialized) {
        await FlutterPcmSound.setup(
          sampleRate: sampleRate,
          channelCount: 1,
        );
        pcmInitialized = true;
      }
      final samples = bytes.buffer.asInt16List(
        bytes.offsetInBytes,
        bytes.lengthInBytes ~/ 2,
      );
      await FlutterPcmSound.feed(PcmArrayInt16.fromList(samples));
    } catch (_) {}
  }

  Future<void> endCallInternal({required bool sendSignal}) async {
    if (sendSignal && callState != OfflineCallState.idle) {
      await sendRawPacket(jsonEncode({
        'type': 'airlink_call_end',
        'senderAirId': IdentityManager.airLinkId,
      })).catchError((_) {});
    }

    callTimer?.cancel();
    callTimer = null;
    await micSub?.cancel();
    micSub = null;
    try {
      await recorder?.stop();
    } catch (_) {}

    callState = OfflineCallState.idle;
    callPeerName = '';
    callSeconds = 0;
    isMicMuted = false;
    notifyListeners();
  }

  // --- Phase 3: Chat Send ---

  Future<bool> sendChatMessage(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || !isConnected) return false;

    final msgId =
        '${IdentityManager.airLinkId}_${DateTime.now().microsecondsSinceEpoch}';
    final now = DateTime.now();

    final payload = jsonEncode({
      'type': 'airlink_chat',
      'id': msgId,
      'senderName': IdentityManager.deviceName,
      'senderAirId': IdentityManager.airLinkId,
      'text': trimmed,
      'timestamp': now.toIso8601String(),
    });

    try {
      await sendRawPacket(payload);
      seenMessageIds.add(msgId);
      chatMessages.add(
        ChatMessage(
          id: msgId,
          senderName: IdentityManager.deviceName,
          senderAirId: IdentityManager.airLinkId,
          text: trimmed,
          timestamp: now,
          isMe: true,
        ),
      );
      notifyListeners();
      await persistChats();
      return true;
    } catch (e) {
      debugPrint('P2PService sendChatMessage error: $e');
      return false;
    }
  }

  // --- Phase 2: File Transfer ---

  Future<String> resolveSaveDirectory() async {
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

  Future<void> autoDownloadIncomingFile(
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
    activeTasks.insert(0, task);
    notifyListeners();

    final saveDir = await resolveSaveDirectory();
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
          ? await host!.downloadFile(
              info.id,
              saveDir,
              onProgress: onProgress,
            )
          : await client!.downloadFile(
              info.id,
              saveDir,
              onProgress: onProgress,
            );

      task.progress = success ? 1.0 : task.progress;
      task.status = success ? 'Completed' : 'Failed';
      notifyListeners();

      if (success) {
        await saveHistoryRecord(
          TransferRecord(
            id: info.id,
            fileName: info.name,
            fileSizeBytes: info.size,
            category: TransferRecord.detectCategory(info.name),
            isSent: false,
            peerName: connectedPeerName ?? 'Offline Peer',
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
        final P2pFileInfo? sharedInfo = isHosting && host != null
            ? await host!.broadcastFile(file)
            : (client != null ? await client!.broadcastFile(file) : null);

        if (sharedInfo != null) {
          sentCount++;
          activeTasks.insert(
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
          await saveHistoryRecord(
            TransferRecord(
              id: sharedInfo.id,
              fileName: fileName,
              fileSizeBytes: fileSize,
              category: TransferRecord.detectCategory(fileName),
              isSent: true,
              peerName: connectedPeerName ?? 'Offline Peer',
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
    await endCallInternal(sendSignal: false);
    await clientListSub?.cancel();
    clientListSub = null;
    await incomingFilesSub?.cancel();
    await outgoingFilesSub?.cancel();
    await incomingTextSub?.cancel();
    await client?.disconnect();
    await stopHosting();
    connectedPeerName = null;
    connectedPeerAddress = null;
    groupClients = [];
    statusMessage = 'Disconnected';
    notifyListeners();
    await startDiscovery();
  }
}connectedPeerName';

        await _clientListSub?.cancel();
        _clientListSub = _client!.streamClientList().listen((clients) {
          _groupClients = clients;
          notifyListeners();
        });

        _attachSessionListeners(isHostMode: false);
        notifyListeners();
        return true;
      }

      // Fallback: match discovered radar peer by name or AirLink ID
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