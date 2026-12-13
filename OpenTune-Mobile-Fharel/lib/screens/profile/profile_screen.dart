import 'package:flutter/material.dart';
import '../../features/auth/data/auth_profile_repository.dart';
import '../../features/profile/data/models/user_model.dart';
import '../../features/profile/data/profile_activity_repository.dart';
import '../../features/song_artist_album/models/song_model.dart';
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
  late final Future<UserModel?> _profileFuture;
  late final Future<List<ProfileArtistSummary>> _topArtistsFuture;
  late final Future<List<SongModel>> _recentlyPlayedFuture;
  late final Future<List<ProfilePlaylistSummary>> _playlistsFuture;
  int _profileRefreshKey = 0;

  @override
  void initState() {
    super.initState();
    _profileFuture = _repo.getCurrentProfile();
    _topArtistsFuture = _activityRepository.getTopArtistsThisMonth();
    _recentlyPlayedFuture = _activityRepository.getRecentlyPlayed();
    _playlistsFuture = _activityRepository.getMyPlaylists();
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
          color: Color(0xFF5634EC),
          fontSize: size * 0.5,
          fontWeight: FontWeight.w700,
          fontFamily: 'Poppins',
        ),
      ),
    );
  }

  Widget _buildTopArtists() {
    return FutureBuilder<List<ProfileArtistSummary>>(
      future: _topArtistsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SizedBox(
            height: 92,
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return _buildActivityMessage(
            'Gagal memuat top artist: ${snapshot.error}',
          );
        }
        final artists = snapshot.data ?? [];
        if (artists.isEmpty) {
          return _buildActivityMessage(
            'Belum ada lagu yang diputar bulan ini.',
          );
        }

        return SizedBox(
          height: 120,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: artists.length,
            separatorBuilder: (_, __) => const SizedBox(width: 16),
            itemBuilder: (context, index) {
              final artist = artists[index];
              return SizedBox(
                width: 82,
                child: Column(
                  children: [
                    Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.1),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: ClipOval(
                        child: artist.imageUrl == null ||
                                artist.imageUrl!.isEmpty
                            ? _buildInitialAvatar(artist.name, size: 68)
                            : Image.network(
                                artist.imageUrl!,
                                width: 68,
                                height: 68,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) =>
                                    _buildInitialAvatar(artist.name, size: 68),
                              ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      artist.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F0F1A),
                        fontFamily: 'Poppins',
                      ),
                    ),
                    Text(
                      '${artist.playCount} plays',
                      style: const TextStyle(
                        fontSize: 10,
                        color: Color(0xFF6B7280),
                        fontFamily: 'Poppins',
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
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
        final songs = snapshot.data ?? [];
        if (songs.isEmpty) {
          return _buildActivityMessage(
            'Belum ada riwayat putar. Putar lagu untuk mulai mengisi bagian ini.',
          );
        }

        return SizedBox(
          height: 140,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: songs.length,
            separatorBuilder: (_, __) => const SizedBox(width: 14),
            itemBuilder: (context, index) {
              final song = songs[index];
              final cover = song.coverPath ?? song.albumCoverPath ?? '';
              return SizedBox(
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
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildMyPlaylists() {
    return FutureBuilder<List<ProfilePlaylistSummary>>(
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
            'Belum ada playlist tersimpan. Modul Playlist saat ini masih menyimpan playlist sementara di aplikasi.',
          );
        }

        return SizedBox(
          height: 140,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: playlists.length,
            separatorBuilder: (_, __) => const SizedBox(width: 14),
            itemBuilder: (context, index) {
              final playlist = playlists[index];
              return SizedBox(
                width: 104,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: playlist.coverUrl == null ||
                              playlist.coverUrl!.isEmpty
                          ? _buildPlaylistCoverPlaceholder()
                          : Image.network(
                              playlist.coverUrl!,
                              width: 104,
                              height: 90,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) =>
                                  _buildPlaylistCoverPlaceholder(),
                            ),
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

  Widget _buildPlaylistCoverPlaceholder() {
    return Container(
      width: 104,
      height: 90,
      color: const Color(0xFFDDD6FE),
      child: const Icon(
        Icons.queue_music,
        color: Color(0xFF7C3AED),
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

                  // ── 2. Top Artist This Month ───────────────────────────────────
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
                          'Top artist this month',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF111827),
                            fontFamily: 'Poppins',
                          ),
                        ),
                        const SizedBox(height: 16),
                        _buildTopArtists(),
                      ],
                    ),
                  ),

                  // ── 3. Recently Played Card ────────────────────────────────────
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

                  // ── 4. My Plasylist Card ───────────────────────────────────────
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
