import '../../core/network/supabase_config.dart';
import 'review_model.dart';

class ReviewRepository {
  Future<List<ReviewModel>> getReviews(int songId) async {
    final rows = await SupabaseConfig.client
        .from('song_reviews')
        .select()
        .eq('song_id', songId)
        .order('created_at', ascending: false);

    return rows.map((row) {
      final rawId = row['id'] ?? row['review_id'];
      final idColumn = row['id'] != null ? 'id' : 'review_id';
      if (rawId == null) {
        throw const FormatException(
          'Kolom id/review_id tidak ditemukan pada song_reviews.',
        );
      }

      final rawUserId = row['user_id'];
      if (rawUserId == null) {
        throw const FormatException('Kolom user_id kosong pada song_reviews.');
      }

      final rawRating = row['rating'];
      if (rawRating is! num) {
        throw const FormatException(
          'Rating review tidak valid pada song_reviews.',
        );
      }

      final rawComment = row['comment'] ?? row['review_text'];
      if (rawComment is! String) {
        throw const FormatException(
            'Kolom comment tidak ditemukan pada song_reviews.');
      }

      final rawCreatedAt = row['created_at'];
      if (rawCreatedAt is! String) {
        throw const FormatException(
          'Kolom created_at tidak ditemukan pada song_reviews.',
        );
      }

      return ReviewModel(
        id: rawId.toString(),
        idColumn: idColumn,
        userId: rawUserId.toString(),
        userName:
            (row['reviewer_name'] ?? row['username'] ?? 'Pengguna').toString(),
        rating: rawRating.toDouble(),
        comment: rawComment,
        createdAt: DateTime.parse(rawCreatedAt),
      );
    }).toList();
  }

  Future<void> createReview({
    required int songId,
    required double rating,
    required String comment,
  }) async {
    final user = SupabaseConfig.client.auth.currentUser;
    if (user == null) {
      throw StateError('Login diperlukan untuk memberi ulasan.');
    }

    final metadataName = user.userMetadata?['username'];
    final username = metadataName is String && metadataName.trim().isNotEmpty
        ? metadataName.trim()
        : user.email?.split('@').first ?? 'Pengguna';

    await SupabaseConfig.client.from('song_reviews').insert({
      'song_id': songId,
      'user_id': user.id,
      'username': username,
      'reviewer_name': username,
      'rating': rating.round(),
      'comment': comment.trim(),
    });
  }

  Future<void> updateReview({
    required ReviewModel review,
    required double rating,
    required String comment,
  }) async {
    final userId = _requireUserId();
    final updated = await SupabaseConfig.client
        .from('song_reviews')
        .update({
          'rating': rating.round(),
          'comment': comment.trim(),
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq(review.idColumn, review.id)
        .eq('user_id', userId)
        .select(review.idColumn);
    if (updated.isEmpty) {
      throw StateError('Ulasan tidak ditemukan atau bukan milik akun ini.');
    }
  }

  Future<void> deleteReview(ReviewModel review) async {
    final userId = _requireUserId();
    final deleted = await SupabaseConfig.client
        .from('song_reviews')
        .delete()
        .eq(review.idColumn, review.id)
        .eq('user_id', userId)
        .select(review.idColumn);
    if (deleted.isEmpty) {
      throw StateError('Ulasan tidak ditemukan atau bukan milik akun ini.');
    }
  }

  String _requireUserId() {
    final userId = SupabaseConfig.client.auth.currentUser?.id;
    if (userId == null) throw StateError('Login diperlukan untuk operasi ini.');
    return userId;
  }
}
