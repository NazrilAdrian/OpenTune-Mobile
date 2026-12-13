import '../../core/network/supabase_config.dart';
import '../../features/song_artist_album/repositories/song_repository.dart';
import 'playlist_model.dart';
import 'playlist_store.dart';

/// Persists each user's playlists and their ordered song membership in Supabase.
class PlaylistRepository {
  final _client = SupabaseConfig.client;

  String _userId() {
    final id = _client.auth.currentUser?.id;
    if (id == null) throw StateError('Login diperlukan untuk mengelola playlist.');
    return id;
  }

  Future<List<Playlist>> getMyPlaylists() async {
    final userId = _userId();
    final rows = await _client
        .from('playlists')
        .select('playlist_id, name, cover, playlist_songs(song_id, created_at)')
        .eq('user_id', userId)
        .order('created_at', ascending: false);

    final raw = rows.asMap().entries.map((entry) {
      final row = entry.value;
      final songRows = row['playlist_songs'];
      final songs = <Song>[];
      if (songRows is List) {
        final orderedRows = List<dynamic>.of(songRows)
          ..sort((a, b) => '${a['created_at']}'.compareTo('${b['created_at']}'));
        for (final songRow in orderedRows) {
          final songId = int.tryParse('${songRow['song_id']}');
          if (songId == null) continue;
          songs.add(Song(id: '$songId', title: '', artist: ''));
        }
      }
      final style = coverStyles[entry.key % coverStyles.length];
      return Playlist(
        id: '${row['playlist_id']}',
        name: row['name'] as String,
        icon: style.icon,
        colors: style.colors,
        songs: songs,
      );
    }).toList();
    final songIds = raw
        .expand((playlist) => playlist.songs)
        .map((song) => int.tryParse(song.id))
        .whereType<int>()
        .toSet()
        .toList();
    if (songIds.isEmpty) return raw;
    final songModels = await SongRepository().getSongsByIds(songIds);
    final songsById = {for (final song in songModels) song.songId: song};
    for (final playlist in raw) {
      for (var i = 0; i < playlist.songs.length; i++) {
        final id = int.tryParse(playlist.songs[i].id);
        final model = id == null ? null : songsById[id];
        if (model != null) {
          playlist.songs[i] = Song(
            id: '${model.songId}',
            title: model.title,
            artist: model.artistName ?? '',
            coverUrl: coverUrlForPath(model.albumCoverPath ?? model.coverPath),
          );
        }
      }
    }
    return raw;
  }

  Future<Playlist> create(String name) async {
    final row = await _client
        .from('playlists')
        .insert({'user_id': _userId(), 'name': name})
        .select('playlist_id')
        .single();
    final style = coverStyles[DateTime.now().microsecondsSinceEpoch % coverStyles.length];
    return Playlist(
      id: '${row['playlist_id']}',
      name: name,
      icon: style.icon,
      colors: style.colors,
    );
  }

  Future<({bool liked, String playlistId})> toggleLikedSong(Song song) async {
    final userId = _userId();
    var row = await _client
        .from('playlists')
        .select('playlist_id, playlist_songs(song_id)')
        .eq('user_id', userId)
        .eq('name', PlaylistStore.likedPlaylistName)
        .maybeSingle();
    if (row == null) {
      final playlist = await create(PlaylistStore.likedPlaylistName);
      row = {'playlist_id': playlist.id, 'playlist_songs': <dynamic>[]};
    }
    final songId = int.tryParse(song.id);
    if (songId == null) throw ArgumentError('Lagu tidak memiliki ID database yang valid.');
    final members = row['playlist_songs'];
    final alreadyLiked = members is List && members.any(
      (member) => '${member['song_id']}' == '$songId',
    );
    final playlistId = '${row['playlist_id']}';
    if (alreadyLiked) {
      await _client
          .from('playlist_songs')
          .delete()
          .eq('playlist_id', playlistId)
          .eq('song_id', songId);
      return (liked: false, playlistId: playlistId);
    }
    await _client.from('playlist_songs').insert({
      'playlist_id': playlistId,
      'song_id': songId,
    });
    return (liked: true, playlistId: playlistId);
  }

  Future<void> rename(Playlist playlist, String name) async {
    await _client.from('playlists').update({'name': name}).eq('playlist_id', playlist.id).eq('user_id', _userId());
  }

  Future<void> delete(Playlist playlist) async {
    await _client.from('playlists').delete().eq('playlist_id', playlist.id).eq('user_id', _userId());
  }

  Future<void> addSong(Playlist playlist, Song song) async {
    final songId = int.tryParse(song.id);
    if (songId == null) throw ArgumentError('Lagu tidak memiliki ID database yang valid.');
    await _client.from('playlist_songs').insert({
      'playlist_id': playlist.id,
      'song_id': songId,
    });
  }

  String? coverUrlForPath(String? path) {
    if (path == null || path.trim().isEmpty) return null;
    final value = path.trim();
    if (Uri.tryParse(value)?.hasAuthority == true) return value;
    return _client.storage.from('covers').getPublicUrl(value);
  }

  Future<void> removeSong(Playlist playlist, Song song) async {
    final songId = int.tryParse(song.id);
    if (songId == null) return;
    await _client
        .from('playlist_songs')
        .delete()
        .eq('playlist_id', playlist.id)
        .eq('song_id', songId);
  }
}
