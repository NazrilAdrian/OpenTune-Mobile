import '../../core/network/supabase_config.dart';
import 'review_model.dart';

class ReviewRepository {
  Future<List<ReviewModel>> getSongReviews(int songId) async {
    final rows = await SupabaseConfig.client
        .from('song_reviews')
        .select('review_id, user_id, username, rating, comment, created_at')
        .eq('song_id', songId)
        .order('created_at', ascending: false);
    return rows
        .map((row) => ReviewModel.fromJson(Map<String, dynamic>.from(row)))
        .toList();
  }

  Future<void> addSongReview({
    required int songId,
    required int rating,
    required String comment,
  }) async {
    final client = SupabaseConfig.client;
    final user = client.auth.currentUser;
    if (user == null) {
      throw StateError('Login diperlukan untuk mengirim ulasan.');
    }

    final metadataName = user.userMetadata?['username']?.toString().trim();
    final emailName = user.email?.split('@').first.trim();
    final userName = metadataName?.isNotEmpty == true
        ? metadataName!
        : emailName?.isNotEmpty == true
            ? emailName!
            : 'Pengguna';

    await client.from('song_reviews').insert({
      'song_id': songId,
      'user_id': user.id,
      'username': userName,
      'reviewer_name': userName,
      'rating': rating,
      'comment': comment.trim(),
    });
  }

  Future<void> updateSongReview({
    required int reviewId,
    required int rating,
    required String comment,
  }) async {
    final client = SupabaseConfig.client;
    final userId = client.auth.currentUser?.id;
    if (userId == null) {
      throw StateError('Login diperlukan untuk mengubah ulasan.');
    }

    final updated = await client
        .from('song_reviews')
        .update({
          'rating': rating,
          'comment': comment.trim(),
        })
        .eq('review_id', reviewId)
        .eq('user_id', userId)
        .select('review_id')
        .maybeSingle();
    if (updated == null) {
      throw StateError('Ulasan tidak ditemukan atau bukan milik Anda.');
    }
  }

  Future<void> deleteSongReview(int reviewId) async {
    final client = SupabaseConfig.client;
    final userId = client.auth.currentUser?.id;
    if (userId == null) {
      throw StateError('Login diperlukan untuk menghapus ulasan.');
    }

    final deleted = await client
        .from('song_reviews')
        .delete()
        .eq('review_id', reviewId)
        .eq('user_id', userId)
        .select('review_id')
        .maybeSingle();
    if (deleted == null) {
      throw StateError('Ulasan tidak ditemukan atau bukan milik Anda.');
    }
  }
}
