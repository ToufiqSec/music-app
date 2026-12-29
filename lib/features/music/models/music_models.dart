import 'package:audio_service/audio_service.dart';

/// Core Music Track Model representing both online streamable & locally cached tracks.
class YoutubeTrack {
  final String id;
  final String title;
  final String artist;
  final int durationSeconds;
  final String thumbnailUrl;
  final String? audioStreamUrl;
  final bool isDownloaded;
  final String? localFilePath;
  final String? album;
  final String? composer;

  String get thumbnail => thumbnailUrl;

  const YoutubeTrack({
    required this.id,
    required this.title,
    required this.artist,
    required this.durationSeconds,
    this.thumbnailUrl = '',
    this.audioStreamUrl,
    this.isDownloaded = false,
    this.localFilePath,
    this.album,
    this.composer,
  });

  YoutubeTrack copyWith({
    String? id,
    String? title,
    String? artist,
    int? durationSeconds,
    String? thumbnailUrl,
    String? audioStreamUrl,
    bool? isDownloaded,
    String? localFilePath,
    String? album,
    String? composer,
  }) {
    return YoutubeTrack(
      id: id ?? this.id,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      audioStreamUrl: audioStreamUrl ?? this.audioStreamUrl,
      isDownloaded: isDownloaded ?? this.isDownloaded,
      localFilePath: localFilePath ?? this.localFilePath,
      album: album ?? this.album,
      composer: composer ?? this.composer,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'artist': artist,
      'durationSeconds': durationSeconds,
      'thumbnailUrl': thumbnailUrl,
      'audioStreamUrl': audioStreamUrl,
      'isDownloaded': isDownloaded,
      'localFilePath': localFilePath,
      'album': album,
      'composer': composer,
    };
  }

  factory YoutubeTrack.fromJson(Map<String, dynamic> json) {
    return YoutubeTrack(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? 'Unknown Title',
      artist: json['artist']?.toString() ?? 'Unknown Artist',
      durationSeconds: (json['durationSeconds'] as num?)?.toInt() ?? 0,
      thumbnailUrl: json['thumbnailUrl']?.toString() ?? '',
      audioStreamUrl: json['audioStreamUrl']?.toString(),
      isDownloaded: json['isDownloaded'] as bool? ?? false,
      localFilePath: json['localFilePath']?.toString(),
      album: json['album']?.toString(),
      composer: json['composer']?.toString(),
    );
  }

  static String _resolveArtUrl(String raw) {
    var url = raw.trim();
    if (url.isEmpty) return '';
    if (url.startsWith('http://')) {
      url = 'https://${url.substring(7)}';
    }
    if (url.contains('ytimg.com') || url.contains('youtube.com')) {
      if (url.contains('/maxresdefault.jpg')) {
        url = url.replaceAll('/maxresdefault.jpg', '/hqdefault.jpg');
      } else if (url.contains('/default.jpg') &&
          !url.contains('/hqdefault.jpg') &&
          !url.contains('/mqdefault.jpg')) {
        url = url.replaceAll('/default.jpg', '/hqdefault.jpg');
      }
    }
    if (url.contains('jiosaavn') || url.contains('saavncdn')) {
      url = url.replaceAll('50x50', '500x500').replaceAll('150x150', '500x500');
    }
    return url;
  }

  MediaItem toMediaItem() {
    final resolvedArt = _resolveArtUrl(thumbnailUrl);
    return MediaItem(
      id: id,
      title: title,
      artist: artist,
      album: album,
      duration: Duration(seconds: durationSeconds),
      artUri: resolvedArt.isNotEmpty ? Uri.tryParse(resolvedArt) : null,
      extras: {
        'audioStreamUrl': audioStreamUrl,
        'localFilePath': localFilePath,
        'isDownloaded': isDownloaded,
        'album': album,
        'composer': composer,
      },
    );
  }

  factory YoutubeTrack.fromMediaItem(MediaItem item) {
    return YoutubeTrack(
      id: item.id,
      title: item.title,
      artist: item.artist ?? 'Unknown Artist',
      durationSeconds: item.duration?.inSeconds ?? 0,
      thumbnailUrl: item.artUri?.toString() ?? '',
      audioStreamUrl: item.extras?['audioStreamUrl'] as String?,
      isDownloaded: item.extras?['isDownloaded'] as bool? ?? false,
      localFilePath: item.extras?['localFilePath'] as String?,
      album: item.extras?['album'] as String?,
      composer: item.extras?['composer'] as String?,
    );
  }
}
