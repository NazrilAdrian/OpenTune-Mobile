import 'package:flutter/foundation.dart';

import 'playlist_model.dart';

/// Shared in-memory playlist state used by the player and playlist screens.
class PlaylistStore extends ChangeNotifier {
  PlaylistStore._();

  static final PlaylistStore instance = PlaylistStore._();
  static const likedPlaylistName = 'Lagu yang Disukai';

  final List<Playlist> playlists = [];
  final Set<String> _likedSongIds = {};
  int _createdCount = 0;
  String? _likedPlaylistId;

  Playlist? get likedPlaylist {
    for (final playlist in playlists) {
      if (playlist.id == _likedPlaylistId ||
          (_likedPlaylistId == null && playlist.name == likedPlaylistName)) {
        return playlist;
      }
    }
    return null;
  }

  void replaceAll(List<Playlist> items) {
    playlists
      ..clear()
      ..addAll(items);
    _likedPlaylistId = null;
    _likedSongIds.clear();
    final liked = likedPlaylist;
    if (liked != null) {
      _likedPlaylistId = liked.id;
      _likedSongIds.addAll(liked.songs.map(_songKey));
    }
    notifyListeners();
  }

  bool isLiked(String id) => id.isNotEmpty && _likedSongIds.contains(id);

  Playlist create(String name, {List<Song> songs = const []}) {
    final style = coverStyles[_createdCount++ % coverStyles.length];
    final playlist = Playlist(
      name: name,
      icon: style.icon,
      colors: style.colors,
      songs: List<Song>.of(songs),
    );
    playlists.insert(0, playlist);
    if (name == likedPlaylistName) _likedPlaylistId = playlist.id;
    notifyListeners();
    return playlist;
  }

  bool toggleLikedSong(Song song) {
    final id = _songKey(song);
    if (!_likedSongIds.add(id)) {
      _likedSongIds.remove(id);
      likedPlaylist?.songs.removeWhere((item) => _songKey(item) == id);
      notifyListeners();
      return false;
    }

    var playlist = likedPlaylist;
    if (playlist == null) {
      playlist = create(likedPlaylistName, songs: [song]);
    } else if (!playlist.songs.any((item) => _songKey(item) == id)) {
      playlist.songs.add(song);
      notifyListeners();
    }
    return true;
  }

  void setLikedSong(Song song, bool liked, {String? playlistId}) {
    final id = _songKey(song);
    var playlist = likedPlaylist;
    if (liked) {
      _likedSongIds.add(id);
      if (playlist == null) {
        final style = coverStyles[_createdCount++ % coverStyles.length];
        playlist = Playlist(
          id: playlistId,
          name: likedPlaylistName,
          icon: style.icon,
          colors: style.colors,
        );
        playlists.insert(0, playlist);
      }
      _likedPlaylistId = playlist.id;
      if (!playlist.songs.any((item) => _songKey(item) == id)) {
        playlist.songs.add(song);
      }
    } else {
      _likedSongIds.remove(id);
      playlist?.songs.removeWhere((item) => _songKey(item) == id);
      if (playlist != null && playlist.id == _likedPlaylistId) {
        notifyListeners();
        return;
      }
    }
    notifyListeners();
  }

  bool removeSongFromPlaylist(Playlist playlist, Song song) {
    final id = _songKey(song);
    final index = playlist.songs.indexWhere((item) => _songKey(item) == id);
    if (index < 0) return false;
    playlist.songs.removeAt(index);
    if (playlist.id == _likedPlaylistId) _likedSongIds.remove(id);
    notifyListeners();
    return true;
  }

  void removePlaylist(Playlist playlist) {
    playlists.removeWhere((item) => item.id == playlist.id);
    if (playlist.id == _likedPlaylistId) {
      _likedPlaylistId = null;
      _likedSongIds.clear();
    }
    notifyListeners();
  }

  String _songKey(Song song) =>
      song.id.isEmpty ? '${song.title}:${song.artist}' : song.id;
}
