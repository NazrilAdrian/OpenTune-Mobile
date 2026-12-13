import 'package:flutter/material.dart';

import '../../core/network/supabase_config.dart';
import '../../widgets/opentune_ui.dart';
import 'review_model.dart';
import 'review_repository.dart';

class ReviewScreen extends StatefulWidget {
  const ReviewScreen({
    super.key,
    required this.songId,
    required this.songTitle,
  });

  final int songId;
  final String songTitle;

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  final ReviewRepository _repository = ReviewRepository();
  late Future<List<ReviewModel>> _reviewsFuture;

  @override
  void initState() {
    super.initState();
    _loadReviews();
  }

  void _loadReviews() {
    _reviewsFuture = _repository.getSongReviews(widget.songId);
  }

  Widget _purpleDialogTheme(Widget child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(
            primary: OpenTuneColors.purple,
            secondary: OpenTuneColors.purpleLight,
            surface: OpenTuneColors.purplePale,
            onPrimary: Colors.white,
            onSurface: OpenTuneColors.text,
          ),
        ),
        child: child,
      );

  Future<void> _showReviewDialog({ReviewModel? review}) async {
    final isEditing = review != null;
    double currentRating = review?.rating ?? 5.0;
    var isSubmitting = false;
    final commentController = TextEditingController(text: review?.comment);
    final messenger = ScaffoldMessenger.of(context);

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return _purpleDialogTheme(
          StatefulBuilder(
            builder: (context, setDialogState) {
              return AlertDialog(
                backgroundColor: OpenTuneColors.purplePale,
                surfaceTintColor: Colors.transparent,
                title: Text(
                  isEditing ? 'Edit Ulasan & Rating' : 'Beri Ulasan & Rating',
                  style: const TextStyle(
                    color: OpenTuneColors.purple,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Pilih Bintang:',
                      style: TextStyle(color: OpenTuneColors.text),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(5, (index) {
                        return IconButton(
                          icon: Icon(
                            index < currentRating
                                ? Icons.star
                                : Icons.star_border,
                            color: index < currentRating
                                ? OpenTuneColors.purple
                                : OpenTuneColors.purpleLight,
                          ),
                          onPressed: () {
                            setDialogState(() {
                              currentRating = (index + 1).toDouble();
                            });
                          },
                        );
                      }),
                    ),
                    TextField(
                      controller: commentController,
                      maxLines: 3,
                      maxLength: 500,
                      style: const TextStyle(color: OpenTuneColors.text),
                      decoration: InputDecoration(
                        labelText: isEditing
                            ? 'Edit ulasan Anda...'
                            : 'Tulis ulasan Anda...',
                        labelStyle:
                            const TextStyle(color: OpenTuneColors.purple),
                        hintStyle: const TextStyle(color: OpenTuneColors.muted),
                        enabledBorder: const OutlineInputBorder(
                          borderSide:
                              BorderSide(color: OpenTuneColors.purpleLight),
                        ),
                        focusedBorder: const OutlineInputBorder(
                          borderSide: BorderSide(color: OpenTuneColors.purple),
                        ),
                      ),
                    ),
                  ],
                ),
                actions: [
                  TextButton(
                    onPressed: isSubmitting
                        ? null
                        : () => Navigator.pop(dialogContext),
                    child: const Text('Batal'),
                  ),
                  ElevatedButton(
                    onPressed: isSubmitting
                        ? null
                        : () async {
                            final comment = commentController.text.trim();
                            if (comment.isEmpty) return;
                            setDialogState(() => isSubmitting = true);
                            try {
                              if (isEditing) {
                                await _repository.updateSongReview(
                                  reviewId: review.id,
                                  rating: currentRating.toInt(),
                                  comment: comment,
                                );
                              } else {
                                await _repository.addSongReview(
                                  songId: widget.songId,
                                  rating: currentRating.toInt(),
                                  comment: comment,
                                );
                              }
                              if (!mounted) return;
                              setState(_loadReviews);
                              if (dialogContext.mounted) {
                                Navigator.pop(dialogContext);
                              }
                            } catch (error) {
                              if (!mounted) return;
                              if (dialogContext.mounted) {
                                setDialogState(() => isSubmitting = false);
                              }
                              messenger
                                ..hideCurrentSnackBar()
                                ..showSnackBar(SnackBar(
                                  content: Text(
                                    isEditing
                                        ? 'Gagal menyimpan perubahan ulasan: $error'
                                        : 'Gagal mengirim ulasan: $error',
                                  ),
                                  behavior: SnackBarBehavior.floating,
                                ));
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: OpenTuneColors.purple,
                      foregroundColor: Colors.white,
                    ),
                    child: isSubmitting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(isEditing ? 'Simpan' : 'Kirim'),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
    commentController.dispose();
  }

  Future<void> _confirmDeleteReview(ReviewModel review) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => _purpleDialogTheme(
        AlertDialog(
          backgroundColor: OpenTuneColors.purplePale,
          surfaceTintColor: Colors.transparent,
          title: const Text(
            'Hapus ulasan?',
            style: TextStyle(
              color: OpenTuneColors.purple,
              fontWeight: FontWeight.w700,
            ),
          ),
          content: const Text(
            'Ulasan yang dihapus tidak dapat dikembalikan.',
            style: TextStyle(color: OpenTuneColors.text),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: OpenTuneColors.purple,
                foregroundColor: Colors.white,
              ),
              child: const Text('Hapus'),
            ),
          ],
        ),
      ),
    );
    if (shouldDelete != true) return;

    try {
      await _repository.deleteSongReview(review.id);
      if (!mounted) return;
      setState(_loadReviews);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(
          content: Text('Ulasan berhasil dihapus.'),
          behavior: SnackBarBehavior.floating,
        ));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text('Gagal menghapus ulasan: $error'),
          behavior: SnackBarBehavior.floating,
        ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(
        colorScheme: const ColorScheme.light(
          primary: OpenTuneColors.purple,
          secondary: OpenTuneColors.purpleLight,
          surface: OpenTuneColors.card,
          onSurface: OpenTuneColors.text,
        ),
        scaffoldBackgroundColor: OpenTuneColors.background,
      ),
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: OpenTuneColors.background,
          foregroundColor: OpenTuneColors.text,
          title: const Text(
            'Ulasan Lagu',
            style: TextStyle(color: OpenTuneColors.text),
          ),
        ),
        body: FutureBuilder<List<ReviewModel>>(
          future: _reviewsFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(color: OpenTuneColors.purple),
              );
            }
            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Gagal memuat ulasan: ${snapshot.error}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: OpenTuneColors.text),
                      ),
                      const SizedBox(height: 12),
                      TextButton(
                        onPressed: () => setState(_loadReviews),
                        child: const Text('Coba lagi'),
                      ),
                    ],
                  ),
                ),
              );
            }

            final reviews = snapshot.data ?? [];
            final currentUserId = SupabaseConfig.client.auth.currentUser?.id;
            if (reviews.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'Belum ada ulasan untuk "${widget.songTitle}". Jadilah yang pertama!',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: OpenTuneColors.muted),
                  ),
                ),
              );
            }

            return ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: reviews.length,
              itemBuilder: (context, index) {
                final review = reviews[index];
                return Card(
                  color: OpenTuneColors.card,
                  margin:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                review.userName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: OpenTuneColors.text,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Row(
                              children: List.generate(5, (star) {
                                return Icon(
                                  star < review.rating
                                      ? Icons.star
                                      : Icons.star_border,
                                  color: Colors.amber,
                                  size: 16,
                                );
                              }),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          review.comment,
                          style: const TextStyle(color: OpenTuneColors.text),
                        ),
                        if (review.userId == currentUserId) ...[
                          const SizedBox(height: 4),
                          Align(
                            alignment: Alignment.centerRight,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: 'Edit ulasan',
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () =>
                                      _showReviewDialog(review: review),
                                  icon: const Icon(
                                    Icons.edit_outlined,
                                    color: OpenTuneColors.purple,
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Hapus ulasan',
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () => _confirmDeleteReview(review),
                                  icon: const Icon(
                                    Icons.delete_outline,
                                    color: OpenTuneColors.purple,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _showReviewDialog,
          backgroundColor: OpenTuneColors.purple,
          foregroundColor: Colors.white,
          label: const Text('Beri Ulasan'),
          icon: const Icon(Icons.rate_review),
        ),
      ),
    );
  }
}
