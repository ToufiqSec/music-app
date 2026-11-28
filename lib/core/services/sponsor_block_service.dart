import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class SkipSegment {
  final Duration start;
  final Duration end;
  final String category;

  const SkipSegment({
    required this.start,
    required this.end,
    required this.category,
  });

  bool contains(Duration position) {
    return position >= start && position < end;
  }
}

/// Fetches non-music segments (intros, outros, off-topic sections) from the
/// public SponsorBlock API for YouTube tracks so playback jumps straight to music.
class SponsorBlockService {
  static final Map<String, List<SkipSegment>> _cache = {};

  static Future<List<SkipSegment>> fetchSegments(String videoId) async {
    if (!RegExp(r'^[a-zA-Z0-9_-]{11}$').hasMatch(videoId)) {
      return const [];
    }
    if (_cache.containsKey(videoId)) {
      return _cache[videoId]!;
    }

    try {
      final uri = Uri.https('sponsor.ajay.app', '/api/skipSegments', {
        'videoID': videoId,
        'categories': '["music_offtopic","sponsor"]',
      });
      final res = await http.get(uri).timeout(const Duration(seconds: 2));
      if (res.statusCode == 200) {
        final list = json.decode(res.body) as List<dynamic>;
        final segments = <SkipSegment>[];
        for (final item in list) {
          final seg = item['segment'] as List<dynamic>?;
          if (seg != null && seg.length >= 2) {
            final startSec = (seg[0] as num).toDouble();
            final endSec = (seg[1] as num).toDouble();
            if (endSec > startSec) {
              segments.add(SkipSegment(
                start: Duration(milliseconds: (startSec * 1000).round()),
                end: Duration(milliseconds: (endSec * 1000).round()),
                category: item['category']?.toString() ?? 'music_offtopic',
              ));
            }
          }
        }
        _cache[videoId] = segments;
        return segments;
      }
    } catch (e) {
      debugPrint('[SponsorBlock] Skip lookup skipped for $videoId: $e');
    }
    _cache[videoId] = const [];
    return const [];
  }
}
