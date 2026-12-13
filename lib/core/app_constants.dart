class AppConstants {
  AppConstants._();

  static const String appName = 'AirLink';
  static const String appVersion = '1.0.0';
  static const String idPrefix = 'AIR';

  // Local P2P Socket Ports (Offline Wi-Fi Direct / Hotspot)
  static const int discoveryPort = 8888;
  static const int fileTransferPort = 8889;
  static const int chatMessagePort = 8890;
  static const int callStreamPort = 8891;

  // Group & Connection Limits
  static const int maxGroupPeers = 10;
  static const int pinLength = 4;
  static const Duration reconnectDelay = Duration(seconds: 5);
  static const int transferChunkSize = 65536; // 64 KB chunks

  // Storage Folder Names
  static const String rootFolderName = 'AirLink';
  static const String downloadsFolder = 'Downloads';
  static const String moviesFolder = 'Movies';
  static const String voiceNotesFolder = 'VoiceNotes';
}
