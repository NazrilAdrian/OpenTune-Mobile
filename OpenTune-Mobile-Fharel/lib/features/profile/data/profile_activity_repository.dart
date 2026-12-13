import '../../../core/network/supabase_config.dart';
import '../../song_artist_album/models/song_model.dart';

class ProfileArtistSummary {
  const ProfileArtistSummary({
    required this.name,
    required this.playCount,
    this.imageUrl,
  });

  final String name;
  final int playCount;
  final String? imageUrl;
}

class ProfilePlaylistSummary {
  const ProfilePlaylistSummary({
    required this.name,
    required this.songCount,
    this.coverUrl,
  });

  final String name;
  final int songCount;
  final String? coverUrl;
}

class ProfileActivityRepository {
  Future<List<ProfileArtistSummary>> getTopArtistsThisMonth(
      {int limit = 10}) async {
    final userId = SupabaseConfig.client.auth.currentUser?.id;
    if (userId == null) return [];

    final now = DateTime.now();
    final monthStart = DateTime(now.year, now.month).toUtc();
    final rows = await SupabaseConfig.client
        .from('song_plays')
        .select('songs!inner(artists!inner(name,image))')
        .eq('user_id', userId)
        .gte('played_at', monthStart.toIso8601String())
        .order('played_at', ascending: false)
        .limit(1000);

    final counts = <String, int>{};
    final images = <String, String?>{};
    for (final row in rows) {
      final song = _firstRelation(row['songs']);
      final artist = song == null ? null : _firstRelation(song['artists']);
      final name = artist?['name'] as String?;
      if (name == null || name.trim().isEmpty) continue;

      counts.update(name, (count) => count + 1, ifAbsent: () => 1);
      images.putIfAbsent(name, () => artist?['image'] as String?);
    }

    final artists = counts.entries
        .map((entry) => ProfileArtistSummary(
              name: entry.key,
              playCount: entry.value,
              imageUrl: images[entry.key],
            ))
        .toList()
      ..sort((a, b) {
        final byCount = b.playCount.compareTo(a.playCount);
        return byCount != 0 ? byCount : a.name.compareTo(b.name);
      });

    return artists.take(limit).toList();
  }

  Future<List<SongModel>> getRecentlyPlayed({int limit = 10}) async {
    final userId = SupabaseConfig.client.auth.currentUser?.id;
    if (userId == null) return [];

    final rows = await SupabaseConfig.client
        .from('song_plays')
        .select(
            'played_at, songs!inner(*, artists(name), albums(name, cover_path), genres(name))')
        .eq('user_id', userId)
        .order('played_at', ascending: false)
        .limit(limit * 5);

    final seen = <int>{};
    final songs = <SongModel>[];
    for (final row in rows) {
      final song = _firstRelation(row['songs']);
      if (song == null) continue;
      final model = SongModel.fromJson(song);
      if (seen.add(model.songId)) songs.add(model);
      if (songs.length == limit) break;
    }
    return songs;
  }

  Future<List<ProfilePlaylistSummary>> getMyPlaylists() async {
    final userId = SupabaseConfig.client.auth.currentUser?.id;
    if (userId == null) return [];

    final rows = await SupabaseConfig.client
        .from('playlists')
        .select('name, cover, playlist_songs(song_id)')
        .eq('user_id', userId)
        .order('created_at', ascending: false);

    return rows.map((row) {
      final songs = row['playlist_songs'];
      return ProfilePlaylistSummary(
        name: row['name'] as String,
        songCount: songs is List ? songs.length : 0,
        coverUrl: row['cover'] as String?,
      );
    }).toList();
  }

  Map<String, dynamic>? _firstRelation(dynamic value) {
    if (value is Map) return Map<String, dynamic>.from(value);
    if (value is List && value.isNotEmpty && value.first is Map) {
      return Map<String, dynamic>.from(value.first as Map);
    }
    return null;
  }
}
