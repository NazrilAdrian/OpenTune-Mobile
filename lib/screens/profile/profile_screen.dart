import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import '../../core/services/audio_handler.dart';
import '../../features/auth/data/auth_profile_repository.dart';
import '../../features/profile/data/models/user_model.dart';
import '../../features/profile/data/profile_activity_repository.dart';
import '../../features/song_artist_album/models/song_model.dart';
import '../../screens/playlist/playlist_cover.dart';
import '../../screens/playlist/playlist_detail_screen.dart';
import '../../screens/playlist/playlist_model.dart';
import '../../screens/playlist/playlist_repository.dart';
import '../../screens/playlist/playlist_store.dart';
import '../../widgets/mini_player_bar.dart';
import '../../widgets/profile_dropdown_button.dart';
import '../../widgets/opentune_ui.dart';
import 'edit_profile_screen.dart';

// ─── Screen ───────────────────────────────────────────────────────────────────

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _repo = AuthProfileRepository();
  final _activityRepository = ProfileActivityRepository();
  final _playlistRepository = PlaylistRepository();
  late final Future<UserModel?> _profileFuture;
  late final Future<List<SongModel>> _recentlyPlayedFuture;
  late Future<List<Playlist>> _playlistsFuture;
  List<SongModel>? _recentlyPlayedOverride;
  final _recentlyPlayedController = ScrollController();
  final _playlistsController = ScrollController();
  int _profileRefreshKey = 0;
  int _recentPlaySelectionId = 0;

  @override
  void initState() {
    super.initState();
    _profileFuture = _repo.getCurrentProfile();
    _recentlyPlayedFuture = _activityRepository.getRecentlyPlayed();
    _playlistsFuture = _playlistRepository.getMyPlaylists();
  }

  @override
  void dispose() {
    _recentlyPlayedController.dispose();
    _playlistsController.dispose();
    super.dispose();
  }

  Widget _buildInitialAvatar(String username, {double size = 88}) {
    final trimmedUsername = username.trim();
    final initial = trimmedUsername.isEmpty
        ? '?'
        : trimmedUsername.substring(0, 1).toUpperCase();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      color: const Color(0xFFE9D5FF),
      child: Text(
        initial,
        style: TextStyle(
          color: const Color(0xFF5634EC),
          fontSize: size * 0.5,
          fontWeight: FontWeight.w700,
          fontFamily: 'Poppins',
        ),
      ),
    );
  }

  Widget _buildRecentlyPlayed() {
    return FutureBuilder<List<SongModel>>(
      future: _recentlyPlayedFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SizedBox(
            height: 100,
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return _buildActivityMessage(
            'Gagal memuat riwayat putar: ${snapshot.error}',
          );
        }
        final songs = _recentlyPlayedOverride ?? snapshot.data ?? [];
        if (songs.isEmpty) {
          return _buildActivityMessage(
            'Belum ada riwayat putar. Putar lagu untuk mulai mengisi bagian ini.',
          );
        }

        return SizedBox(
          height: 140,
          child: _buildMouseScrollableList(
            controller: _recentlyPlayedController,
            itemCount: songs.length,
            separatorBuilder: (_, __) => const SizedBox(width: 14),
            itemBuilder: (context, index) {
              final song = songs[index];
              final cover = song.coverPath ?? song.albumCoverPath ?? '';
              return InkWell(
                onTap: () => _playRecentlyPlayed(songs, index),
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 104,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SongCover(
                        coverImage: cover,
                        width: 104,
                        height: 90,
                        radius: 8,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        song.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0F0F1A),
                          fontFamily: 'Poppins',
                        ),
                      ),
                      Text(
                        song.artistName ?? 'Unknown artist',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFF6B7280),
                          fontFamily: 'Poppins',
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildMyPlaylists() {
    return FutureBuilder<List<Playlist>>(
      future: _playlistsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SizedBox(
            height: 100,
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return _buildActivityMessage(
            'Gagal memuat playlist dari database: ${snapshot.error}',
          );
        }
        final playlists = snapshot.data ?? [];
        if (playlists.isEmpty) {
          return _buildActivityMessage(
            'Belum ada playlist tersimpan.',
          );
        }

        return SizedBox(
          height: 140,
          child: _buildMouseScrollableList(
            controller: _playlistsController,
            itemCount: playlists.length,
            separatorBuilder: (_, __) => const SizedBox(width: 14),
            itemBuilder: (context, index) {
              final playlist = playlists[index];
              return InkWell(
                onTap: () => _openPlaylist(playlist, playlists),
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 104,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 104,
                        height: 90,
                        child: PlaylistCover(playlist: playlist),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        playlist.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0F0F1A),
                          fontFamily: 'Poppins',
                        ),
                      ),
                      Text(
                        '${playlist.songCount} songs',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFF6B7280),
                          fontFamily: 'Poppins',
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildActivityMessage(String message) {
    return SizedBox(
      height: 76,
      child: Center(
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Color(0xFF6B7280),
            fontSize: 12,
            fontFamily: 'Poppins',
          ),
        ),
      ),
    );
  }

  Future<void> _playRecentlyPlayed(List<SongModel> songs, int index) async {
    final song = songs[index];
    final selectionId = ++_recentPlaySelectionId;
    try {
      await requestPlaybackNotificationPermission(context);
      await openTuneAudioHandler.playSong(song);
      if (!mounted || selectionId != _recentPlaySelectionId) return;
      setState(() {
        _recentlyPlayedOverride = [
          song,
          ...songs.where((item) => item.songId != song.songId),
        ];
      });
    } catch (error) {
      if (!mounted || selectionId != _recentPlaySelectionId) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Audio gagal diputar: $error')),
      );
    }
  }

  Future<void> _openPlaylist(
      Playlist playlist, List<Playlist> playlists) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => PlaylistDetailScreen(
          playlist: playlist,
          otherNames: playlists
              .where((item) => item.id != playlist.id)
              .map((item) => item.name)
              .toList(),
          onRename: (newName) async {
            await _playlistRepository.rename(playlist, newName);
            playlist.name = newName;
            PlaylistStore.instance.replaceAll(playlists);
          },
          onDelete: () async {
            await _playlistRepository.delete(playlist);
            PlaylistStore.instance.removePlaylist(playlist);
          },
        ),
      ),
    );
    if (!mounted) return;
    setState(() {
      _playlistsFuture = _playlistRepository.getMyPlaylists();
    });
  }

  Widget _buildMouseScrollableList({
    required ScrollController controller,
    required int itemCount,
    required IndexedWidgetBuilder itemBuilder,
    required IndexedWidgetBuilder separatorBuilder,
  }) {
    return ScrollConfiguration(
      behavior: const _ProfileScrollBehavior(),
      child: Listener(
        onPointerSignal: (event) {
          if (event is! PointerScrollEvent || !controller.hasClients) return;
          final delta = event.scrollDelta;
          final offset = delta.dx.abs() > delta.dy.abs() ? delta.dx : delta.dy;
          final position = controller.position;
          controller.jumpTo(
            (position.pixels + offset)
                .clamp(
                  position.minScrollExtent,
                  position.maxScrollExtent,
                )
                .toDouble(),
          );
        },
        child: ListView.separated(
          controller: controller,
          scrollDirection: Axis.horizontal,
          itemCount: itemCount,
          separatorBuilder: separatorBuilder,
          itemBuilder: itemBuilder,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAFAFD),
      appBar: AppBar(
        backgroundColor: const Color(0xFFFAFAFD),
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        automaticallyImplyLeading: false,
        titleSpacing: 16,
        title: Row(
          children: [
            if (Navigator.canPop(context))
              IconButton(
                icon: const Icon(Icons.arrow_back, color: Color(0xFF5634EC)),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: () => Navigator.pop(context),
              ),
            if (Navigator.canPop(context)) const SizedBox(width: 8),
            Image.asset(
              'assets/images/logo_opentune.png',
              width: 34,
              height: 34,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border:
                      Border.all(color: const Color(0xFF5634EC), width: 1.5),
                ),
                child: const Icon(Icons.headphones,
                    color: Color(0xFF5634EC), size: 16),
              ),
            ),
            const SizedBox(width: 8),
            const Text(
              'OpenTune',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Color(0xFF5634EC),
                fontFamily: 'Poppins',
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: ProfileDropdownButton(
              key: ValueKey(_profileRefreshKey),
              size: 38,
              currentScreen: CurrentScreenType.profile,
            ),
          ),
        ],
      ),
      bottomNavigationBar: const SafeArea(
        top: false,
        child: MiniPlayerBar(),
      ),
      body: FutureBuilder<UserModel?>(
        future: _profileFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Text('Gagal memuat profil: ${snapshot.error}'),
            );
          }
          final user = snapshot.data;
          if (user == null) {
            return const Center(child: Text('Profil tidak ditemukan.'));
          }
          return SafeArea(
            child: SingleChildScrollView(
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 30),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── 1. Hero Profile Banner ─────────────────────────────────────
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color(0xFFC7B8F5),
                          Color(0xFFDCCDFE),
                          Color(0xFFEADBFF),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color:
                              const Color(0xFFC7B8F5).withValues(alpha: 0.35),
                          blurRadius: 16,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        // Avatar (ClipOval + Image.network as per lecturer rule)
                        Container(
                          width: 88,
                          height: 88,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.12),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: ClipOval(
                            child: user.profilePicture == null
                                ? _buildInitialAvatar(user.username)
                                : Image.network(
                                    user.profilePicture!,
                                    width: 88,
                                    height: 88,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => Container(
                                      child: _buildInitialAvatar(user.username),
                                    ),
                                  ),
                          ),
                        ),
                        const SizedBox(width: 18),
                        // Name & Details
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                user.username,
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF0F0F1A),
                                  fontFamily: 'Poppins',
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                user.email,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: Color(0xFF4B5563),
                                  fontFamily: 'Poppins',
                                ),
                              ),
                              const SizedBox(height: 12),
                              ElevatedButton(
                                onPressed: () async {
                                  final profileUpdated =
                                      await Navigator.push<bool>(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => const EditProfileScreen(),
                                    ),
                                  );
                                  if (!mounted) return;
                                  setState(() {
                                    if (profileUpdated == true) {
                                      _profileRefreshKey++;
                                    }
                                  });
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF5634EC),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 18,
                                    vertical: 8,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  elevation: 0,
                                ),
                                child: const Text(
                                  'Edit Profile',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                    fontFamily: 'Poppins',
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // ── 2. Recently Played Card ────────────────────────────────────
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFFF1F1F5)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.02),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Recently Played',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF111827),
                            fontFamily: 'Poppins',
                          ),
                        ),
                        const SizedBox(height: 14),
                        _buildRecentlyPlayed(),
                      ],
                    ),
                  ),

                  // ── 3. My Playlist Card ────────────────────────────────────────
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFFF1F1F5)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.02),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'My Playlist',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF111827),
                            fontFamily: 'Poppins',
                          ),
                        ),
                        const SizedBox(height: 14),
                        _buildMyPlaylists(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ProfileScrollBehavior extends MaterialScrollBehavior {
  const _ProfileScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
        ...super.dragDevices,
        PointerDeviceKind.mouse,
      };
}
