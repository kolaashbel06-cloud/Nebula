import 'dart:typed_data';

/// Un fichier joint à un message (envoyé à Gemini en base64).
class Attachment {
  const Attachment({
    required this.name,
    required this.mimeType,
    required this.bytes,
  });

  final String name;
  final String mimeType;
  final Uint8List bytes;

  bool get isImage => mimeType.startsWith('image/');
  bool get isAudio => mimeType.startsWith('audio/');
  bool get isPdf => mimeType == 'application/pdf';

  static const Map<String, String> _mimes = {
    'png': 'image/png',
    'jpg': 'image/jpeg',
    'jpeg': 'image/jpeg',
    'webp': 'image/webp',
    'gif': 'image/gif',
    'pdf': 'application/pdf',
    'mp3': 'audio/mpeg',
    'wav': 'audio/wav',
    'm4a': 'audio/mp4',
    'ogg': 'audio/ogg',
    'flac': 'audio/flac',
    'aac': 'audio/aac',
    'opus': 'audio/opus',
    'txt': 'text/plain',
    'md': 'text/plain',
    'csv': 'text/plain',
    'json': 'text/plain',
    'html': 'text/plain',
    'xml': 'text/plain',
    'dart': 'text/plain',
    'py': 'text/plain',
    'js': 'text/plain',
    'java': 'text/plain',
    'kt': 'text/plain',
    'c': 'text/plain',
    'cpp': 'text/plain',
  };

  static List<String> get supportedExtensions => _mimes.keys.toList();

  static String? mimeFromExtension(String? extension) {
    if (extension == null) return null;
    return _mimes[extension.toLowerCase()];
  }
}
