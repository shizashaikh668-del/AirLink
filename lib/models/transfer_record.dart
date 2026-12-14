import 'dart:convert';

class TransferRecord {
  final String id;
  final String fileName;
  final int fileSizeBytes;
  final String category; // Videos, Gallery, Music, Apps, Docs
  final bool isSent;
  final String peerName;
  final String localPath;
  final DateTime timestamp;

  const TransferRecord({
    required this.id,
    required this.fileName,
    required this.fileSizeBytes,
    required this.category,
    required this.isSent,
    required this.peerName,
    required this.localPath,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'fileName': fileName,
        'fileSizeBytes': fileSizeBytes,
        'category': category,
        'isSent': isSent,
        'peerName': peerName,
        'localPath': localPath,
        'timestamp': timestamp.toIso8601String(),
      };

  factory TransferRecord.fromJson(Map<String, dynamic> json) => TransferRecord(
        id: json['id'] as String? ?? '',
        fileName: json['fileName'] as String? ?? 'Unknown File',
        fileSizeBytes: json['fileSizeBytes'] as int? ?? 0,
        category: json['category'] as String? ?? 'Docs',
        isSent: json['isSent'] as bool? ?? false,
        peerName: json['peerName'] as String? ?? 'Offline Peer',
        localPath: json['localPath'] as String? ?? '',
        timestamp: DateTime.tryParse(json['timestamp'] as String? ?? '') ??
            DateTime.now(),
      );

  static String encodeList(List<TransferRecord> records) =>
      jsonEncode(records.map((r) => r.toJson()).toList());

  static List<TransferRecord> decodeList(String raw) {
    if (raw.isEmpty) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => TransferRecord.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  static String detectCategory(String fileName) {
    final ext = fileName.split('.').last.toLowerCase();
    if (['mp4', 'mkv', 'avi', 'mov', 'webm', '3gp'].contains(ext)) {
      return 'Videos';
    }
    if (['jpg', 'jpeg', 'png', 'gif', 'webp', 'heic'].contains(ext)) {
      return 'Gallery';
    }
    if (['mp3', 'wav', 'aac', 'm4a', 'flac', 'ogg'].contains(ext)) {
      return 'Music';
    }
    if (['apk', 'xapk', 'aab'].contains(ext)) {
      return 'Apps';
    }
    return 'Docs';
  }

  static String formatBytes(int bytes) {
    if (bytes <= 0) return '0 B';
    const units = ['B', 'KB', 'MB', 'GB'];
    int idx = 0;
    double size = bytes.toDouble();
    while (size >= 1024 && idx < units.length - 1) {
      size /= 1024;
      idx++;
    }
    return '${size.toStringAsFixed(idx == 0 ? 0 : 1)} ${units[idx]}';
  }
}