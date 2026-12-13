import 'package:flutter/material.dart';
import '../../features/auth/data/auth_profile_repository.dart';
import '../../features/profile/data/models/user_model.dart';
import '../../core/services/audio_handler.dart';
import '../../widgets/opentune_ui.dart';
import '../../core/network/supabase_config.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  int _tab = 0;
  int _catalogTab = 0;
  String _query = '';
  final _profileRepository = AuthProfileRepository();
  List<Map<String, dynamic>> _users = [];
  List<Map<String, dynamic>> _songs = [];
  List<Map<String, dynamic>> _albums = [];
  List<Map<String, dynamic>> _artists = [];
  List<Map<String, dynamic>> _genres = [];
  final Map<String, String> _loadErrors = {};
  UserModel? _adminProfile;
  String? _profileLoadError;
  bool _isLoadingData = true;

  void _message(String text) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(text),
          behavior: SnackBarBehavior.floating,
          backgroundColor: OpenTuneColors.purple,
        ),
      );

  Future<void> _form({
    required String title,
    required List<String> labels,
    required List<String> initial,
    Set<int> optionalFields = const {},
    required Future<void> Function(List<String>) onSave,
  }) async {
    final result = await showDialog<List<String>>(
      context: context,
      builder: (_) => _AdminFormDialog(
        title: title,
        labels: labels,
        initial: initial,
        optionalFields: optionalFields,
      ),
    );
    if (result != null && mounted) {
      await _saveChanges(() => onSave(result));
    }
  }

  Future<void> _saveChanges(Future<void> Function() action) async {
    try {
      await action();
      if (mounted) _message('Perubahan berhasil disimpan.');
    } on Exception catch (error) {
      if (mounted) _message('Gagal menyimpan perubahan: $error');
    }
  }

  Future<void> _updateCatalogRecord(
    String table,
    String idColumn,
    dynamic id,
    Map<String, dynamic> changes,
  ) async {
    if (id is! num) throw StateError('ID data tidak valid.');
    final changed = await SupabaseConfig.client
        .from(table)
        .update(changes)
        .eq(idColumn, id)
        .select(idColumn)
        .maybeSingle();
    if (changed == null) {
      throw StateError('Data tidak ditemukan atau tidak dapat diubah.');
    }
    await _loadAdminData();
  }

  Future<void> _deleteCatalogRecord(
    String table,
    String idColumn,
    dynamic id,
  ) async {
    if (id is! num) throw StateError('ID data tidak valid.');
    final deleted = await SupabaseConfig.client
        .from(table)
        .delete()
        .eq(idColumn, id)
        .select(idColumn)
        .maybeSingle();
    if (deleted == null) {
      throw StateError('Data tidak ditemukan atau tidak dapat dihapus.');
    }
    await _loadAdminData();
  }

  Future<void> _manageUser({
    required String action,
    required String userId,
    String? role,
  }) async {
    await SupabaseConfig.client.functions.invoke(
      'admin-manage-user',
      body: {
        'action': action,
        'userId': userId,
        if (role != null) 'role': role,
      },
    );
    await _loadAdminData();
  }

  void _delete(String label, Future<void> Function() action) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Konfirmasi hapus'),
        content: Text('Yakin ingin menghapus $label dari Supabase?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              try {
                await action();
                if (mounted) _message('Data berhasil dihapus.');
              } on Exception catch (error) {
                if (mounted) _message('Gagal menghapus data: $error');
              }
            },
            child: const Text('Hapus', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _openProfile() {
    setState(() {
      _tab = 4;
      _query = '';
    });
  }

  void _selectTab(int index) {
    if (index == 4) {
      _openProfile();
      return;
    }
    setState(() {
      _tab = index;
      _query = '';
    });
  }

  @override
  void initState() {
    super.initState();
    _loadAdminData();
  }

  Future<({List<Map<String, dynamic>>? rows, String? error})> _loadRows(
    Future<List<Map<String, dynamic>>> Function(int from, int to) request,
  ) async {
    try {
      const pageSize = 500;
      final rows = <Map<String, dynamic>>[];
      for (var from = 0;; from += pageSize) {
        final page = await request(from, from + pageSize - 1);
        rows.addAll(page);
        if (page.length < pageSize) break;
      }
      return (rows: rows, error: null);
    } on Exception catch (error) {
      return (rows: null, error: error.toString());
    }
  }

  Future<void> _loadAdminData() async {
    setState(() {
      _isLoadingData = true;
      _loadErrors.clear();
      _profileLoadError = null;
    });

    final client = SupabaseConfig.client;
    final results = await Future.wait([
      _loadRows((from, to) async => await client
          .from('users')
          .select('user_id, username, email, role, created_at')
          .order('created_at', ascending: false)
          .range(from, to)),
      _loadRows((from, to) async => await client
          .from('songs')
          .select(
              'song_id, title, artist_id, album_id, genre_id, created_at, artists(name), albums(name), genres(name)')
          .order('created_at', ascending: false)
          .range(from, to)),
      _loadRows((from, to) async => await client
          .from('albums')
          .select('album_id, name, artist_id, release_date, artists(name)')
          .order('created_at', ascending: false)
          .range(from, to)),
      _loadRows((from, to) async => await client
          .from('artists')
          .select('artist_id, name, bio, image')
          .order('name', ascending: true)
          .range(from, to)),
      _loadRows((from, to) async => await client
          .from('genres')
          .select()
          .order('genre_id', ascending: true)
          .range(from, to)),
    ]);

    UserModel? profile;
    String? profileError;
    try {
      profile = await _profileRepository.getCurrentProfile();
    } on Exception catch (error) {
      profileError = error.toString();
    }

    if (!mounted) return;
    setState(() {
      _users = results[0].rows ?? [];
      _songs = results[1].rows ?? [];
      _albums = results[2].rows ?? [];
      _artists = results[3].rows ?? [];
      _genres = results[4].rows ?? [];
      for (var i = 0; i < results.length; i++) {
        final error = results[i].error;
        if (error != null) _loadErrors[_dataKeys[i]] = error;
      }
      _adminProfile = profile;
      _profileLoadError = profileError;
      _isLoadingData = false;
    });
  }

  static const _dataKeys = ['users', 'songs', 'albums', 'artists', 'genres'];

  Widget? _dataStatus(String key) {
    if (_isLoadingData) {
      return const Center(
        child: CircularProgressIndicator(color: OpenTuneColors.purple),
      );
    }
    final error = _loadErrors[key];
    if (error == null) return null;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Gagal memuat data $key dari Supabase:\n$error',
              textAlign: TextAlign.center,
              style: const TextStyle(color: OpenTuneColors.muted),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _loadAdminData,
              icon: const Icon(Icons.refresh),
              label: const Text('Coba lagi'),
            ),
          ],
        ),
      ),
    );
  }

  String _relatedName(dynamic relation) {
    if (relation is Map) return '${relation['name'] ?? ''}';
    if (relation is List && relation.isNotEmpty && relation.first is Map) {
      return '${relation.first['name'] ?? ''}';
    }
    return '-';
  }

  bool _matches(List<String> values) {
    final query = _query.trim().toLowerCase();
    return query.isEmpty || values.join(' ').toLowerCase().contains(query);
  }

  bool _isCurrentUser(Map<String, dynamic> user) {
    final userId = user['user_id'];
    final currentUserId = SupabaseConfig.client.auth.currentUser?.id;
    return userId != null &&
        currentUserId != null &&
        '$userId' == currentUserId;
  }

  Future<void> _editUser(Map<String, dynamic> user) async {
    final userId = '${user['user_id'] ?? ''}';
    if (userId.isEmpty) return;
    final result = await showDialog<_CatalogEditResult>(
      context: context,
      builder: (_) => _RoleEditDialog(
        username: '${user['username'] ?? user['email'] ?? 'pengguna'}',
        currentRole: '${user['role'] ?? 'user'}'.toLowerCase(),
        canModify: !_isCurrentUser(user),
      ),
    );
    if (result == null) return;
    if (result.action == _CatalogEditAction.delete) {
      _delete(
        'akun ${user['username'] ?? user['email'] ?? ''}',
        () => _manageUser(action: 'delete', userId: userId),
      );
      return;
    }
    final role = result.changes['role'];
    if (role is! String) {
      _message('Role pengguna tidak valid.');
      return;
    }
    await _saveChanges(
      () => _manageUser(action: 'set_role', userId: userId, role: role),
    );
  }

  @override
  Widget build(BuildContext context) {
    const titles = [
      'Dashboard Admin',
      'Manajemen Pengguna',
      'Katalog Musik',
      'Manajemen Genre',
      'Profil Admin',
    ];
    final pageTitle = titles[_tab];

    return Scaffold(
      backgroundColor: OpenTuneColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon:
              const Icon(Icons.arrow_back_rounded, color: OpenTuneColors.text),
          onPressed: () => Navigator.maybePop(context),
          tooltip: 'Kembali',
        ),
        title: Row(
          children: [
            Image.asset(
              'assets/images/logo_opentune.png',
              width: 39,
              height: 39,
              fit: BoxFit.contain,
            ),
            const SizedBox(width: 9),
            const Expanded(
              child: Text(
                'OpenTune',
                style: TextStyle(
                  color: OpenTuneColors.purple,
                  fontFamily: 'Poppins',
                  fontWeight: FontWeight.w600,
                  fontSize: 22,
                  letterSpacing: -0.5,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 6,
              ),
              decoration: BoxDecoration(
                color: OpenTuneColors.purplePale,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Text(
                'ADMIN',
                style: TextStyle(
                  color: OpenTuneColors.purple,
                  fontFamily: 'Poppins',
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _isLoadingData ? null : _loadAdminData,
            tooltip: 'Muat ulang data',
            icon: const Icon(Icons.refresh_rounded, color: OpenTuneColors.text),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      pageTitle,
                      textAlign: TextAlign.left,
                      style: const TextStyle(
                        color: OpenTuneColors.text,
                        fontSize: 23,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Kelola pengguna dan katalog musik OpenTune',
                      textAlign: TextAlign.left,
                      style:
                          TextStyle(color: OpenTuneColors.muted, fontSize: 12),
                    ),
                  ),
                  if (_tab != 0) ...[
                    const SizedBox(height: 14),
                    TextField(
                      style: const TextStyle(
                        color: Colors.black,
                        fontFamily: 'Poppins',
                        fontSize: 14,
                        fontWeight: FontWeight.w400,
                      ),
                      cursorColor: OpenTuneColors.purple,
                      onChanged: (value) => setState(() => _query = value),
                      decoration: InputDecoration(
                        hintText: _tab == 2
                            ? 'Cari lagu, album, atau artis...'
                            : 'Cari data...',
                        hintStyle: const TextStyle(
                          color: Colors.grey,
                          fontFamily: 'Poppins',
                          fontSize: 14,
                          fontWeight: FontWeight.w400,
                        ),
                        prefixIcon: const Icon(
                          Icons.search,
                          color: Colors.grey,
                        ),
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: OpenTuneColors.border,
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: OpenTuneColors.border,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: OpenTuneColors.purple,
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
              child: IndexedStack(
                index: _tab,
                children: [
                  _dashboard(),
                  _userPage(),
                  _catalogPage(),
                  _genrePage(),
                  _profilePage(),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBarTheme(
        data: NavigationBarThemeData(
          backgroundColor: Colors.white,
          indicatorColor: OpenTuneColors.purplePale,
          iconTheme: WidgetStateProperty.resolveWith<IconThemeData?>(
            (states) {
              if (states.contains(WidgetState.selected)) {
                return const IconThemeData(
                  color: OpenTuneColors.purple,
                );
              }
              return const IconThemeData(
                color: Colors.grey,
              );
            },
          ),
          labelTextStyle: WidgetStateProperty.resolveWith<TextStyle?>(
            (states) {
              if (states.contains(WidgetState.selected)) {
                return const TextStyle(
                  color: OpenTuneColors.purple,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                );
              }
              return const TextStyle(
                color: Colors.grey,
                fontWeight: FontWeight.w400,
                fontSize: 12,
              );
            },
          ),
        ),
        child: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: _selectTab,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.dashboard_outlined),
              selectedIcon: Icon(Icons.dashboard),
              label: 'Dashboard',
            ),
            NavigationDestination(
              icon: Icon(Icons.people_outline),
              selectedIcon: Icon(Icons.people),
              label: 'Pengguna',
            ),
            NavigationDestination(
              icon: Icon(Icons.library_music_outlined),
              selectedIcon: Icon(Icons.library_music),
              label: 'Katalog',
            ),
            NavigationDestination(
              icon: Icon(Icons.category_outlined),
              selectedIcon: Icon(Icons.category),
              label: 'Genre',
            ),
            NavigationDestination(
              icon: Icon(Icons.account_circle_outlined),
              selectedIcon: Icon(Icons.account_circle),
              label: 'Profil',
            ),
          ],
        ),
      ),
    );
  }

  Widget _dashboard() {
    if (_isLoadingData) {
      return const Center(
        child: CircularProgressIndicator(color: OpenTuneColors.purple),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [OpenTuneColors.purple, Color(0xFF8B6CFA)],
            ),
            borderRadius: BorderRadius.circular(18),
          ),
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: Color(0x33FFFFFF),
                  borderRadius: BorderRadius.all(Radius.circular(14)),
                ),
                child: SizedBox(
                  width: 48,
                  height: 48,
                  child: Icon(
                    Icons.admin_panel_settings_rounded,
                    color: Colors.white,
                    size: 27,
                  ),
                ),
              ),
              SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Selamat datang, Admin!',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 5),
                    Text(
                      'Pantau dan kelola konten OpenTune di satu tempat.',
                      style: TextStyle(color: Colors.white70, height: 1.35),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 1.8,
          children: [
            _stat('Total Pengguna', '${_users.length}',
                Icons.people_alt_outlined),
            _stat('Total Lagu', '${_songs.length}', Icons.music_note_rounded),
            _stat('Total Album', '${_albums.length}', Icons.album_outlined),
            _stat('Total Artis', '${_artists.length}', Icons.mic_none_rounded),
            _stat('Total Genre', '${_genres.length}', Icons.category_rounded),
            _stat(
                'Admin',
                '${_users.where((u) => '${u['role']}'.toLowerCase() == 'admin').length}',
                Icons.admin_panel_settings_outlined),
          ],
        ),
        if (_loadErrors.isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.orange.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.orange.shade200),
            ),
            child: Text(
              'Sebagian data gagal dimuat: ${_loadErrors.keys.join(', ')}. '
              'Periksa koneksi, nama tabel, dan kebijakan RLS.',
              style: TextStyle(color: Colors.orange.shade900, fontSize: 12),
            ),
          ),
        ],
        const SizedBox(height: 22),
        const Text(
          'Akses cepat',
          style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: OpenTuneColors.text),
        ),
        const SizedBox(height: 10),
        _quick(Icons.people_outline, 'Kelola pengguna',
            'Lihat role dan status akun', () => _selectTab(1)),
        _quick(Icons.library_music_outlined, 'Kelola katalog',
            'Lagu, album, dan artis', () => _selectTab(2)),
        _quick(Icons.category_outlined, 'Kelola genre',
            'Tambah, ubah, atau hapus genre', () => _selectTab(3)),
        const SizedBox(height: 8),
        Text(
          'Data dashboard dimuat dari Supabase. '
          'Terakhir diperbarui ${TimeOfDay.now().format(context)}.',
          style: const TextStyle(color: OpenTuneColors.muted, fontSize: 12),
        ),
      ],
    );
  }

  Widget _stat(String label, String value, IconData icon) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: OpenTuneColors.border),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    value,
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: OpenTuneColors.text,
                    ),
                  ),
                ),
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: OpenTuneColors.purplePale,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(icon, color: OpenTuneColors.purple, size: 21),
                ),
              ],
            ),
            const Spacer(),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                color: OpenTuneColors.muted,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      );

  Widget _quick(
          IconData icon, String title, String subtitle, VoidCallback onTap) =>
      Card(
        color: Colors.white,
        elevation: 0,
        margin: const EdgeInsets.only(bottom: 9),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: OpenTuneColors.border),
        ),
        child: ListTile(
          leading: CircleAvatar(
            backgroundColor: OpenTuneColors.purplePale,
            child: Icon(icon, color: OpenTuneColors.purple),
          ),
          title: Text(title,
              style: const TextStyle(
                  color: OpenTuneColors.text, fontWeight: FontWeight.w600)),
          subtitle: Text(subtitle,
              style:
                  const TextStyle(color: OpenTuneColors.muted, fontSize: 12)),
          trailing:
              const Icon(Icons.chevron_right, color: OpenTuneColors.muted),
          onTap: onTap,
        ),
      );

  Widget _userPage() {
    final status = _dataStatus('users');
    if (status != null) return status;

    final items = _users
        .where((user) => _matches([
              '${user['username'] ?? ''}',
              '${user['email'] ?? ''}',
              '${user['role'] ?? ''}',
            ]))
        .toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
      children: [
        _listHeader('${items.length} pengguna dari Supabase'),
        const SizedBox(height: 12),
        if (items.isEmpty)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Belum ada data pengguna.',
                style: TextStyle(color: OpenTuneColors.muted),
              ),
            ),
          ),
        for (final user in items)
          _itemCard(
            icon: Icons.person_outline,
            title: '${user['username'] ?? 'Tanpa username'}',
            subtitle: '${user['email'] ?? '-'}\n'
                'Bergabung: ${user['created_at'] ?? '-'}',
            trailing: IconButton(
              tooltip: _isCurrentUser(user)
                  ? 'Akun admin sendiri tidak dapat diubah'
                  : 'Edit pengguna',
              onPressed: () => _editUser(user),
              icon: const Icon(Icons.edit_outlined),
              color: OpenTuneColors.purple,
            ),
            badge: '${user['role'] ?? 'user'}',
          ),
      ],
    );
  }

  Widget _catalogPage() => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
            child: SegmentedButton<int>(
              segments: const [
                ButtonSegment(
                  value: 0,
                  label: Text('Lagu'),
                  icon: Icon(Icons.music_note_outlined),
                ),
                ButtonSegment(
                  value: 1,
                  label: Text('Album'),
                  icon: Icon(Icons.album_outlined),
                ),
                ButtonSegment(
                  value: 2,
                  label: Text('Artis'),
                  icon: Icon(Icons.mic_none_rounded),
                ),
              ],
              selected: {_catalogTab},
              onSelectionChanged: (selection) =>
                  setState(() => _catalogTab = selection.first),
              showSelectedIcon: false,

              // PENGATURAN WARNA SAJA
              style: ButtonStyle(
                backgroundColor: WidgetStateProperty.resolveWith<Color?>(
                  (states) {
                    if (states.contains(WidgetState.selected)) {
                      return OpenTuneColors.purplePale;
                    }
                    return Colors.white;
                  },
                ),
                foregroundColor: WidgetStateProperty.resolveWith<Color?>(
                  (states) {
                    if (states.contains(WidgetState.selected)) {
                      return OpenTuneColors.purple;
                    }
                    return Colors.grey;
                  },
                ),
                side: WidgetStateProperty.all(
                  const BorderSide(color: Color(0xFFE5E5EA)),
                ),
              ),
            ),
          ),
          Expanded(
            child: IndexedStack(
              index: _catalogTab,
              children: [_songPage(), _albumPage(), _artistPage()],
            ),
          ),
        ],
      );

  Future<void> _editSong(Map<String, dynamic> song) async {
    final result = await showDialog<_CatalogEditResult>(
      context: context,
      builder: (_) => _SongEditDialog(
        song: song,
        artists: _artists,
        albums: _albums,
        genres: _genres,
      ),
    );
    await _applyCatalogEdit(
      result: result,
      table: 'songs',
      idColumn: 'song_id',
      id: song['song_id'],
      label: 'lagu "${song['title'] ?? 'Tanpa judul'}"',
    );
  }

  Future<void> _editAlbum(Map<String, dynamic> album) async {
    final result = await showDialog<_CatalogEditResult>(
      context: context,
      builder: (_) => _AlbumEditDialog(album: album, artists: _artists),
    );
    await _applyCatalogEdit(
      result: result,
      table: 'albums',
      idColumn: 'album_id',
      id: album['album_id'],
      label: 'album "${album['name'] ?? 'Tanpa nama'}"',
    );
  }

  Future<void> _editArtist(Map<String, dynamic> artist) async {
    final result = await showDialog<_CatalogEditResult>(
      context: context,
      builder: (_) => _CatalogFieldsEditDialog(
        title: 'Edit artis',
        labels: const ['Nama artis', 'Bio'],
        keys: const ['name', 'bio'],
        initial: ['${artist['name'] ?? ''}', '${artist['bio'] ?? ''}'],
        optionalFields: const {1},
      ),
    );
    await _applyCatalogEdit(
      result: result,
      table: 'artists',
      idColumn: 'artist_id',
      id: artist['artist_id'],
      label: 'artis "${artist['name'] ?? 'Tanpa nama'}"',
    );
  }

  Future<void> _editGenre(Map<String, dynamic> genre) async {
    final result = await showDialog<_CatalogEditResult>(
      context: context,
      builder: (_) => _CatalogFieldsEditDialog(
        title: 'Edit genre',
        labels: const ['Nama genre', 'Deskripsi'],
        keys: const ['name', 'description'],
        initial: [
          '${genre['name'] ?? ''}',
          '${genre['description'] ?? ''}',
        ],
        optionalFields: const {1},
      ),
    );
    await _applyCatalogEdit(
      result: result,
      table: 'genres',
      idColumn: 'genre_id',
      id: genre['genre_id'],
      label: 'genre "${genre['name'] ?? ''}"',
    );
  }

  Future<void> _applyCatalogEdit({
    required _CatalogEditResult? result,
    required String table,
    required String idColumn,
    required dynamic id,
    required String label,
  }) async {
    if (result == null) return;
    if (result.action == _CatalogEditAction.delete) {
      _delete(label, () => _deleteCatalogRecord(table, idColumn, id));
      return;
    }
    await _saveChanges(
      () => _updateCatalogRecord(
        table,
        idColumn,
        id,
        result.changes,
      ),
    );
  }

  Widget _songPage() {
    final status = _dataStatus('songs');
    if (status != null) return status;

    final items = _songs
        .where((song) => _matches([
              '${song['title'] ?? ''}',
              _relatedName(song['artists']),
              _relatedName(song['albums']),
              _relatedName(song['genres']),
            ]))
        .toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
      children: [
        _listHeader('${items.length} lagu dari Supabase'),
        const SizedBox(height: 12),
        if (items.isEmpty)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Belum ada data lagu.',
                style: TextStyle(color: OpenTuneColors.muted),
              ),
            ),
          ),
        for (final song in items)
          _itemCard(
            icon: Icons.music_note_rounded,
            title: '${song['title'] ?? 'Tanpa judul'}',
            subtitle: '${_relatedName(song['artists'])} • '
                '${_relatedName(song['albums'])}\n'
                'Genre: ${_relatedName(song['genres'])}',
            trailing: IconButton(
              tooltip: 'Edit lagu',
              onPressed: () => _editSong(song),
              icon: const Icon(Icons.edit_outlined),
              color: OpenTuneColors.purple,
            ),
            badge: _relatedName(song['genres']),
          ),
      ],
    );
  }

  Widget _albumPage() {
    final status = _dataStatus('albums');
    if (status != null) return status;

    final items = _albums
        .where((album) => _matches([
              '${album['name'] ?? ''}',
              _relatedName(album['artists']),
              '${album['release_date'] ?? ''}',
            ]))
        .toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
      children: [
        _listHeader('${items.length} album dari Supabase'),
        const SizedBox(height: 12),
        if (items.isEmpty)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Belum ada data album.',
                style: TextStyle(color: OpenTuneColors.muted),
              ),
            ),
          ),
        for (final album in items)
          _itemCard(
            icon: Icons.album_outlined,
            title: '${album['name'] ?? 'Tanpa nama'}',
            subtitle: 'Artis: ${_relatedName(album['artists'])}\n'
                'Tanggal rilis: ${album['release_date'] ?? '-'}',
            trailing: IconButton(
              tooltip: 'Edit album',
              onPressed: () => _editAlbum(album),
              icon: const Icon(Icons.edit_outlined),
              color: OpenTuneColors.purple,
            ),
            badge: '${album['release_date'] ?? 'Album'}',
          ),
      ],
    );
  }

  Widget _artistPage() {
    final status = _dataStatus('artists');
    if (status != null) return status;

    final items = _artists
        .where((artist) => _matches([
              '${artist['name'] ?? ''}',
              '${artist['bio'] ?? ''}',
            ]))
        .toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
      children: [
        _listHeader('${items.length} artis dari Supabase'),
        const SizedBox(height: 12),
        if (items.isEmpty)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Belum ada data artis.',
                style: TextStyle(color: OpenTuneColors.muted),
              ),
            ),
          ),
        for (final artist in items)
          _itemCard(
            icon: Icons.mic_none_rounded,
            title: '${artist['name'] ?? 'Tanpa nama'}',
            subtitle: '${artist['bio'] ?? 'Belum ada bio'}',
            trailing: IconButton(
              tooltip: 'Edit artis',
              onPressed: () => _editArtist(artist),
              icon: const Icon(Icons.edit_outlined),
              color: OpenTuneColors.purple,
            ),
            badge: 'Artis',
          ),
      ],
    );
  }

  Widget _genrePage() {
    final status = _dataStatus('genres');
    if (status != null) return status;

    final items = _genres
        .where((genre) => _matches([
              '${genre['name'] ?? ''}',
              '${genre['description'] ?? ''}',
            ]))
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
      children: [
        _listHeader('${items.length} genre dari Supabase'),
        const SizedBox(height: 12),
        if (items.isEmpty)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Belum ada data genre.',
                style: TextStyle(color: OpenTuneColors.muted),
              ),
            ),
          ),
        for (final genre in items)
          _itemCard(
            icon: Icons.category_outlined,
            title: '${genre['name'] ?? ''}',
            subtitle: '${genre['description'] ?? ''}',
            trailing: IconButton(
              tooltip: 'Edit genre',
              onPressed: () => _editGenre(genre),
              icon: const Icon(Icons.edit_outlined),
              color: OpenTuneColors.purple,
            ),
            badge: 'Genre',
          ),
      ],
    );
  }

  Widget _profilePage() {
    if (_isLoadingData) {
      return const Center(
        child: CircularProgressIndicator(color: OpenTuneColors.purple),
      );
    }
    if (_profileLoadError != null || _adminProfile == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Profil admin gagal dimuat dari Supabase: '
                '${_profileLoadError ?? 'profil tidak ditemukan'}',
                textAlign: TextAlign.center,
                style: const TextStyle(color: OpenTuneColors.muted),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _loadAdminData,
                icon: const Icon(Icons.refresh),
                label: const Text('Coba lagi'),
              ),
            ],
          ),
        ),
      );
    }
    final profile = _adminProfile!;

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 28),
      children: [
        // HEADER PROFIL
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [
                OpenTuneColors.purple,
                Color(0xFF8B6CFA),
              ],
            ),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            children: [
              const CircleAvatar(
                radius: 42,
                backgroundColor: Colors.white,
                child: Icon(
                  Icons.admin_panel_settings_rounded,
                  size: 46,
                  color: OpenTuneColors.purple,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                profile.username,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                profile.email,
                style: const TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  profile.role.toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: OpenTuneColors.purple,
                    backgroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: _editAdminProfile,
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text(
                    'Edit Profil',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 22),

        // INFORMASI PRIBADI
        _profileSection(
          title: 'Informasi Pribadi',
          subtitle: 'Informasi akun administrator',
          icon: Icons.person_outline,
          child: Column(
            children: [
              _profileInfo(
                Icons.alternate_email,
                'Username',
                profile.username,
              ),
              _profileInfo(
                Icons.email_outlined,
                'Email',
                profile.email,
              ),
              _profileInfo(
                Icons.admin_panel_settings_outlined,
                'Role',
                profile.role,
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // KEAMANAN AKUN
        _profileSection(
          title: 'Keamanan Akun',
          subtitle: 'Kelola keamanan administrator',
          icon: Icons.shield_outlined,
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const CircleAvatar(
              backgroundColor: OpenTuneColors.purplePale,
              child: Icon(
                Icons.lock_outline,
                color: OpenTuneColors.purple,
              ),
            ),
            title: const Text(
              'Password',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: OpenTuneColors.text,
              ),
            ),
            subtitle: const Text('Ubah password akun admin'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _changeAdminPassword,
          ),
        ),

        const SizedBox(height: 16),

        // AKTIVITAS AKUN
        _profileSection(
          title: 'Aktivitas Akun',
          subtitle: 'Informasi aktivitas administrator',
          icon: Icons.history,
          child: Column(
            children: [
              _profileInfo(
                Icons.circle,
                'Status Akun',
                'Login aktif',
              ),
              _profileInfo(
                Icons.calendar_today_outlined,
                'Tanggal Bergabung',
                profile.createdAt?.toLocal().toString().split(' ').first ??
                    'Belum tersedia',
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),

        // LOGOUT
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.red,
            padding: const EdgeInsets.symmetric(vertical: 14),
            side: const BorderSide(color: Colors.redAccent),
          ),
          onPressed: _confirmAdminLogout,
          icon: const Icon(Icons.logout),
          label: const Text('Keluar dari Akun'),
        ),

        const SizedBox(height: 12),
        const Center(
          child: Text(
            'OpenTune Admin Panel',
            style: TextStyle(
              color: OpenTuneColors.muted,
              fontSize: 12,
            ),
          ),
        ),
      ],
    );
  }

  Widget _profileSection({
    required String title,
    required String subtitle,
    required IconData icon,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: OpenTuneColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: OpenTuneColors.purple),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: OpenTuneColors.text,
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: OpenTuneColors.muted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(),
          child,
        ],
      ),
    );
  }

  Widget _profileInfo(
    IconData icon,
    String label,
    String value,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 19, color: OpenTuneColors.purple),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: OpenTuneColors.muted,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: const TextStyle(
                    color: OpenTuneColors.text,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _editAdminProfile() {
    _form(
      title: 'Edit Profil Admin',
      labels: const ['Username'],
      initial: [_adminProfile?.username ?? ''],
      onSave: (values) async {
        final profile =
            await _profileRepository.updateProfile(newUsername: values[0]);
        if (mounted) setState(() => _adminProfile = profile);
      },
    );
  }

  Future<void> _changeAdminPassword() async {
    final formKey = GlobalKey<FormState>();
    final newController = TextEditingController();
    final confirmController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ganti Password'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: newController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Password baru',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.length < 8) {
                    return 'Gunakan minimal 8 karakter';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: confirmController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Konfirmasi password baru',
                  border: OutlineInputBorder(),
                ),
                validator: (value) => value != newController.text
                    ? 'Konfirmasi password tidak sama'
                    : null,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: OpenTuneColors.purple,
            ),
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(ctx, true);
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      try {
        await _profileRepository.updatePassword(newController.text);
        if (mounted) _message('Password berhasil diperbarui.');
      } on Exception catch (error) {
        if (mounted) _message('Gagal memperbarui password: $error');
      }
    }
    newController.dispose();
    confirmController.dispose();
  }

  Widget _listHeader(
    String countLabel, [
    String? buttonLabel,
    VoidCallback? onAdd,
  ]) =>
      Row(
        children: [
          Expanded(
              child: Text(countLabel,
                  style: const TextStyle(color: OpenTuneColors.muted))),
          if (buttonLabel != null && onAdd != null)
            FilledButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add, size: 18),
              label: Text(buttonLabel),
            ),
        ],
      );

  void _confirmAdminLogout() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar dari akun?'),
        content: const Text(
          'Apakah kamu yakin ingin keluar dari halaman admin?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red,
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              try {
                await openTuneAudioHandler.stop();
                await SupabaseConfig.client.auth.signOut();
              } catch (error) {
                if (mounted) _message('Gagal logout: $error');
              }
            },
            child: const Text('Ya, Keluar'),
          ),
        ],
      ),
    );
  }

  Widget _itemCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Widget trailing,
    required String badge,
  }) =>
      Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: OpenTuneColors.border),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: OpenTuneColors.purplePale,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: OpenTuneColors.purple),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          color: OpenTuneColors.text,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(subtitle,
                      style: const TextStyle(
                          color: OpenTuneColors.muted,
                          fontSize: 12,
                          height: 1.4)),
                  const SizedBox(height: 7),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: OpenTuneColors.purplePale,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      badge,
                      style: const TextStyle(
                          color: OpenTuneColors.purple,
                          fontSize: 10,
                          fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
            trailing,
          ],
        ),
      );
}

int? _numericId(dynamic value) => value is num ? value.toInt() : null;

String _entityName(Map<String, dynamic> entity) =>
    '${entity['name'] ?? 'Tanpa nama'}';

enum _CatalogEditAction { save, delete }

class _CatalogEditResult {
  const _CatalogEditResult.save(this.changes)
      : action = _CatalogEditAction.save;

  const _CatalogEditResult.delete()
      : action = _CatalogEditAction.delete,
        changes = const {};

  final _CatalogEditAction action;
  final Map<String, dynamic> changes;
}

InputDecoration _adminEditorDecoration(String label) => InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: OpenTuneColors.muted),
      floatingLabelStyle: const TextStyle(color: OpenTuneColors.purple),
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: OpenTuneColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: OpenTuneColors.purple, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    );

List<Widget> _catalogEditorActions(
  BuildContext context,
  VoidCallback onSave,
) =>
    [
      TextButton.icon(
        style: TextButton.styleFrom(foregroundColor: Colors.red),
        onPressed: () =>
            Navigator.pop(context, const _CatalogEditResult.delete()),
        icon: const Icon(Icons.delete_outline),
        label: const Text('Hapus'),
      ),
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Batal'),
      ),
      FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: OpenTuneColors.purple,
          foregroundColor: Colors.white,
        ),
        onPressed: onSave,
        icon: const Icon(Icons.save_outlined),
        label: const Text('Simpan perubahan'),
      ),
    ];

class _SongEditDialog extends StatefulWidget {
  const _SongEditDialog({
    required this.song,
    required this.artists,
    required this.albums,
    required this.genres,
  });

  final Map<String, dynamic> song;
  final List<Map<String, dynamic>> artists, albums, genres;

  @override
  State<_SongEditDialog> createState() => _SongEditDialogState();
}

class _SongEditDialogState extends State<_SongEditDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  int? _artistId;
  int? _albumId;
  int? _genreId;

  @override
  void initState() {
    super.initState();
    _titleController =
        TextEditingController(text: '${widget.song['title'] ?? ''}');
    _artistId = _numericId(widget.song['artist_id']);
    _albumId = _numericId(widget.song['album_id']);
    _genreId = _numericId(widget.song['genre_id']);
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      actionsAlignment: MainAxisAlignment.spaceBetween,
      actionsOverflowDirection: VerticalDirection.up,
      actionsOverflowButtonSpacing: 8,
      title: const Text(
        'Edit lagu',
        style: TextStyle(color: OpenTuneColors.text),
      ),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _titleController,
                style: const TextStyle(color: OpenTuneColors.text),
                cursorColor: OpenTuneColors.purple,
                decoration: _adminEditorDecoration('Judul lagu'),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Judul lagu wajib diisi'
                    : null,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: _artistId,
                isExpanded: true,
                decoration: _adminEditorDecoration('Artis'),
                items: widget.artists
                    .map(
                      (artist) => DropdownMenuItem<int>(
                        value: _numericId(artist['artist_id']),
                        child: Text(_entityName(artist)),
                      ),
                    )
                    .toList(),
                onChanged: (value) => setState(() => _artistId = value),
                validator: (value) => value == null ? 'Pilih artis' : null,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int?>(
                initialValue: _albumId,
                isExpanded: true,
                decoration: _adminEditorDecoration('Album (opsional)'),
                items: [
                  const DropdownMenuItem<int?>(
                    value: null,
                    child: Text('Tanpa album'),
                  ),
                  ...widget.albums.map(
                    (album) => DropdownMenuItem<int?>(
                      value: _numericId(album['album_id']),
                      child: Text(_entityName(album)),
                    ),
                  ),
                ],
                onChanged: (value) => setState(() => _albumId = value),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int?>(
                initialValue: _genreId,
                isExpanded: true,
                decoration: _adminEditorDecoration('Genre (opsional)'),
                items: [
                  const DropdownMenuItem<int?>(
                    value: null,
                    child: Text('Tanpa genre'),
                  ),
                  ...widget.genres.map(
                    (genre) => DropdownMenuItem<int?>(
                      value: _numericId(genre['genre_id']),
                      child: Text(_entityName(genre)),
                    ),
                  ),
                ],
                onChanged: (value) => setState(() => _genreId = value),
              ),
            ],
          ),
        ),
      ),
      actions: _catalogEditorActions(context, () {
        if (!_formKey.currentState!.validate()) return;
        Navigator.pop(
          context,
          _CatalogEditResult.save(<String, dynamic>{
            'title': _titleController.text.trim(),
            'artist_id': _artistId,
            'album_id': _albumId,
            'genre_id': _genreId,
          }),
        );
      }),
    );
  }
}

class _AlbumEditDialog extends StatefulWidget {
  const _AlbumEditDialog({
    required this.album,
    required this.artists,
  });

  final Map<String, dynamic> album;
  final List<Map<String, dynamic>> artists;

  @override
  State<_AlbumEditDialog> createState() => _AlbumEditDialogState();
}

class _AlbumEditDialogState extends State<_AlbumEditDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _releaseDateController;
  int? _artistId;

  @override
  void initState() {
    super.initState();
    _nameController =
        TextEditingController(text: '${widget.album['name'] ?? ''}');
    final releaseDate = '${widget.album['release_date'] ?? ''}';
    _releaseDateController = TextEditingController(
      text:
          releaseDate.length >= 10 ? releaseDate.substring(0, 10) : releaseDate,
    );
    _artistId = _numericId(widget.album['artist_id']);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _releaseDateController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      actionsAlignment: MainAxisAlignment.spaceBetween,
      actionsOverflowDirection: VerticalDirection.up,
      actionsOverflowButtonSpacing: 8,
      title: const Text(
        'Edit album',
        style: TextStyle(color: OpenTuneColors.text),
      ),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nameController,
                style: const TextStyle(color: OpenTuneColors.text),
                cursorColor: OpenTuneColors.purple,
                decoration: _adminEditorDecoration('Nama album'),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Nama album wajib diisi'
                    : null,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: _artistId,
                isExpanded: true,
                decoration: _adminEditorDecoration('Artis'),
                items: widget.artists
                    .map(
                      (artist) => DropdownMenuItem<int>(
                        value: _numericId(artist['artist_id']),
                        child: Text(_entityName(artist)),
                      ),
                    )
                    .toList(),
                onChanged: (value) => setState(() => _artistId = value),
                validator: (value) => value == null ? 'Pilih artis' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _releaseDateController,
                style: const TextStyle(color: OpenTuneColors.text),
                cursorColor: OpenTuneColors.purple,
                decoration:
                    _adminEditorDecoration('Tanggal rilis (YYYY-MM-DD)'),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) return null;
                  return DateTime.tryParse(value.trim()) == null
                      ? 'Gunakan format YYYY-MM-DD'
                      : null;
                },
              ),
            ],
          ),
        ),
      ),
      actions: _catalogEditorActions(context, () {
        if (!_formKey.currentState!.validate()) return;
        final releaseDate = _releaseDateController.text.trim();
        Navigator.pop(
          context,
          _CatalogEditResult.save(<String, dynamic>{
            'name': _nameController.text.trim(),
            'artist_id': _artistId,
            'release_date': releaseDate.isEmpty
                ? null
                : DateTime.parse(releaseDate)
                    .toIso8601String()
                    .substring(0, 10),
          }),
        );
      }),
    );
  }
}

class _CatalogFieldsEditDialog extends StatefulWidget {
  const _CatalogFieldsEditDialog({
    required this.title,
    required this.labels,
    required this.keys,
    required this.initial,
    this.optionalFields = const {},
  });

  final String title;
  final List<String> labels;
  final List<String> keys;
  final List<String> initial;
  final Set<int> optionalFields;

  @override
  State<_CatalogFieldsEditDialog> createState() =>
      _CatalogFieldsEditDialogState();
}

class _CatalogFieldsEditDialogState extends State<_CatalogFieldsEditDialog> {
  final _formKey = GlobalKey<FormState>();
  late final List<TextEditingController> _controllers;

  @override
  void initState() {
    super.initState();
    _controllers = List.generate(
      widget.labels.length,
      (index) => TextEditingController(text: widget.initial[index]),
    );
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      actionsAlignment: MainAxisAlignment.spaceBetween,
      actionsOverflowDirection: VerticalDirection.up,
      actionsOverflowButtonSpacing: 8,
      title: Text(
        widget.title,
        style: const TextStyle(
          color: OpenTuneColors.text,
          fontWeight: FontWeight.w700,
        ),
      ),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var index = 0; index < widget.labels.length; index++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: TextFormField(
                    controller: _controllers[index],
                    style: const TextStyle(color: OpenTuneColors.text),
                    cursorColor: OpenTuneColors.purple,
                    decoration: _adminEditorDecoration(widget.labels[index]),
                    validator: (value) =>
                        !widget.optionalFields.contains(index) &&
                                (value == null || value.trim().isEmpty)
                            ? '${widget.labels[index]} wajib diisi'
                            : null,
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: _catalogEditorActions(context, () {
        if (!_formKey.currentState!.validate()) return;
        final changes = <String, dynamic>{};
        for (var index = 0; index < widget.keys.length; index++) {
          final value = _controllers[index].text.trim();
          changes[widget.keys[index]] =
              widget.optionalFields.contains(index) && value.isEmpty
                  ? null
                  : value;
        }
        Navigator.pop(context, _CatalogEditResult.save(changes));
      }),
    );
  }
}

class _RoleEditDialog extends StatefulWidget {
  const _RoleEditDialog({
    required this.username,
    required this.currentRole,
    required this.canModify,
  });

  final String username;
  final String currentRole;
  final bool canModify;

  @override
  State<_RoleEditDialog> createState() => _RoleEditDialogState();
}

class _RoleEditDialogState extends State<_RoleEditDialog> {
  late String _role;

  @override
  void initState() {
    super.initState();
    _role = widget.currentRole == 'admin' ? 'admin' : 'user';
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      actionsAlignment: MainAxisAlignment.spaceBetween,
      actionsOverflowDirection: VerticalDirection.up,
      actionsOverflowButtonSpacing: 8,
      title: const Text(
        'Edit pengguna',
        style: TextStyle(color: OpenTuneColors.text),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButtonFormField<String>(
            initialValue: _role,
            decoration: _adminEditorDecoration(widget.username),
            items: const [
              DropdownMenuItem(value: 'user', child: Text('User')),
              DropdownMenuItem(value: 'admin', child: Text('Admin')),
            ],
            onChanged: widget.canModify
                ? (value) {
                    if (value != null) setState(() => _role = value);
                  }
                : null,
          ),
          if (!widget.canModify) ...[
            const SizedBox(height: 12),
            const Text(
              'Akun admin yang sedang digunakan tidak dapat diubah atau dihapus.',
              style: TextStyle(color: OpenTuneColors.muted),
            ),
          ],
        ],
      ),
      actions: widget.canModify
          ? _catalogEditorActions(context, () {
              Navigator.pop(
                context,
                _CatalogEditResult.save({'role': _role}),
              );
            })
          : [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Tutup'),
              ),
            ],
    );
  }
}

class _AdminFormDialog extends StatefulWidget {
  const _AdminFormDialog({
    required this.title,
    required this.labels,
    required this.initial,
    required this.optionalFields,
  });

  final String title;
  final List<String> labels;
  final List<String> initial;
  final Set<int> optionalFields;

  @override
  State<_AdminFormDialog> createState() => _AdminFormDialogState();
}

class _AdminFormDialogState extends State<_AdminFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final List<TextEditingController> _controllers;

  @override
  void initState() {
    super.initState();
    _controllers = List.generate(
      widget.labels.length,
      (i) => TextEditingController(
        text: i < widget.initial.length ? widget.initial[i] : '',
      ),
    );
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      title: Text(
        widget.title,
        style: const TextStyle(
          color: OpenTuneColors.text,
          fontWeight: FontWeight.w700,
        ),
      ),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < widget.labels.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: TextFormField(
                    controller: _controllers[i],
                    style: const TextStyle(
                      color: OpenTuneColors.text,
                      fontFamily: 'Poppins',
                      fontSize: 14,
                    ),
                    cursorColor: OpenTuneColors.purple,
                    decoration: InputDecoration(
                      labelText: widget.labels[i],
                      labelStyle: const TextStyle(
                        color: OpenTuneColors.muted,
                      ),
                      floatingLabelStyle: const TextStyle(
                        color: OpenTuneColors.purple,
                      ),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(
                          color: OpenTuneColors.border,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(
                          color: OpenTuneColors.purple,
                          width: 1.5,
                        ),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 14,
                      ),
                    ),
                    validator: (value) => !widget.optionalFields.contains(i) &&
                            (value == null || value.trim().isEmpty)
                        ? '${widget.labels[i]} wajib diisi'
                        : null,
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: OpenTuneColors.purple,
            foregroundColor: Colors.white,
          ),
          onPressed: () {
            if (_formKey.currentState!.validate()) {
              Navigator.pop(
                context,
                _controllers
                    .map((controller) => controller.text.trim())
                    .toList(),
              );
            }
          },
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
