import 'package:flutter/material.dart';

import 'playlist_model.dart';

/// Artwork collage made from the first four distinct album covers in order.
class PlaylistCover extends StatelessWidget {
  const PlaylistCover({super.key, required this.playlist});

  final Playlist playlist;

  List<String> get _covers {
    final covers = <String>[];
    for (final song in playlist.songs) {
      final url = song.coverUrl?.trim();
      if (url == null || url.isEmpty || covers.contains(url)) continue;
      covers.add(url);
      if (covers.length == 4) break;
    }
    return covers;
  }

  @override
  Widget build(BuildContext context) {
    final covers = _covers;
    if (covers.isEmpty) return _placeholder();
    if (covers.length < 4) return _image(covers.first);

    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Column(
        children: [
          Expanded(
            child: Row(
              children: [
                Expanded(child: _image(covers[0])),
                const SizedBox(width: 2),
                Expanded(child: _image(covers[1])),
              ],
            ),
          ),
          const SizedBox(height: 2),
          Expanded(
            child: Row(
              children: [
                Expanded(child: _image(covers[2])),
                const SizedBox(width: 2),
                Expanded(child: _image(covers[3])),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _image(String url) => Image.network(
        url,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (_, __, ___) => _placeholder(),
      );

  Widget _placeholder() => Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: playlist.colors,
          ),
        ),
        child: Center(
          child: Icon(
            playlist.icon,
            size: 44,
            color: Colors.white.withAlpha(220),
          ),
        ),
      );
}
