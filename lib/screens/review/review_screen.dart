import 'package:flutter/material.dart';

import '../../core/network/supabase_config.dart';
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
  List<ReviewModel> _reviews = [];
  bool _isLoading = true;
  String? _loadError;

  String? get _userId => SupabaseConfig.client.auth.currentUser?.id;

  @override
  void initState() {
    super.initState();
    _loadReviews();
  }

  Future<void> _loadReviews() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final reviews = await _repository.getReviews(widget.songId);
      if (!mounted) return;
      setState(() {
        _reviews = reviews;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadError = 'Gagal memuat ulasan: $error';
        _isLoading = false;
      });
    }
  }

  Future<void> _showEditor({ReviewModel? review}) async {
    final controller = TextEditingController(text: review?.comment ?? '');
    var rating = review?.rating ?? 5.0;
    var isSaving = false;
    String? errorMessage;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(review == null ? 'Tulis ulasan' : 'Edit ulasan'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Rating'),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  5,
                  (index) => IconButton(
                    tooltip: '${index + 1} bintang',
                    onPressed: isSaving
                        ? null
                        : () => setDialogState(
                              () => rating = (index + 1).toDouble(),
                            ),
                    icon: Icon(
                      index < rating ? Icons.star : Icons.star_border,
                      color: Colors.amber,
                    ),
                  ),
                ),
              ),
              TextField(
                controller: controller,
                enabled: !isSaving,
                maxLength: 1000,
                minLines: 3,
                maxLines: 5,
                decoration: const InputDecoration(
                  labelText: 'Tulis ulasan Anda',
                  border: OutlineInputBorder(),
                  alignLabelWithHint: true,
                ),
              ),
              if (errorMessage != null)
                Text(
                  errorMessage!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed:
                  isSaving ? null : () => Navigator.pop(dialogContext, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: isSaving
                  ? null
                  : () async {
                      final comment = controller.text.trim();
                      if (comment.isEmpty) {
                        setDialogState(
                            () => errorMessage = 'Ulasan tidak boleh kosong.');
                        return;
                      }

                      setDialogState(() {
                        isSaving = true;
                        errorMessage = null;
                      });
                      try {
                        if (review == null) {
                          await _repository.createReview(
                            songId: widget.songId,
                            rating: rating,
                            comment: comment,
                          );
                        } else {
                          await _repository.updateReview(
                            review: review,
                            rating: rating,
                            comment: comment,
                          );
                        }
                        if (dialogContext.mounted) {
                          Navigator.pop(dialogContext, true);
                        }
                      } catch (error) {
                        setDialogState(() {
                          isSaving = false;
                          errorMessage = 'Gagal menyimpan ulasan: $error';
                        });
                      }
                    },
              child: isSaving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(review == null ? 'Kirim' : 'Simpan'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();

    if (saved == true) await _loadReviews();
  }

  Future<void> _deleteReview(ReviewModel review) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus ulasan?'),
        content: const Text('Ulasan ini akan dihapus permanen.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await _repository.deleteReview(review);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ulasan berhasil dihapus.')),
      );
      await _loadReviews();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menghapus ulasan: $error')),
      );
    }
  }

  String _formatDate(DateTime date) {
    final local = date.toLocal();
    return '${local.day.toString().padLeft(2, '0')}/'
        '${local.month.toString().padLeft(2, '0')}/${local.year}';
  }

  @override
  Widget build(BuildContext context) {
    final ownReview =
        _reviews.where((review) => review.userId == _userId).firstOrNull;

    return Scaffold(
      appBar: AppBar(title: const Text('Ulasan lagu')),
      body: Column(
        children: [
          ListTile(
            title: Text(
              widget.songTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: const Text('Ulasan dan rating pendengar'),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _loadError != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(_loadError!, textAlign: TextAlign.center),
                              const SizedBox(height: 12),
                              OutlinedButton(
                                onPressed: _loadReviews,
                                child: const Text('Coba lagi'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : _reviews.isEmpty
                        ? const Center(
                            child: Text('Belum ada ulasan untuk lagu ini.'),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                            itemCount: _reviews.length,
                            itemBuilder: (context, index) {
                              final review = _reviews[index];
                              final isOwnReview =
                                  review.userId == _userId && _userId != null;
                              return Card(
                                margin: const EdgeInsets.only(bottom: 12),
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              review.userName,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                          if (isOwnReview) ...[
                                            IconButton(
                                              tooltip: 'Edit ulasan',
                                              visualDensity:
                                                  VisualDensity.compact,
                                              onPressed: () =>
                                                  _showEditor(review: review),
                                              icon: const Icon(
                                                Icons.edit_outlined,
                                              ),
                                            ),
                                            IconButton(
                                              tooltip: 'Hapus ulasan',
                                              visualDensity:
                                                  VisualDensity.compact,
                                              onPressed: () =>
                                                  _deleteReview(review),
                                              icon: const Icon(
                                                Icons.delete_outline,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                      Row(
                                        children: [
                                          ...List.generate(
                                            5,
                                            (index) => Icon(
                                              index < review.rating
                                                  ? Icons.star
                                                  : Icons.star_border,
                                              color: Colors.amber,
                                              size: 18,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(_formatDate(review.createdAt)),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Text(review.comment),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
          ),
        ],
      ),
      floatingActionButton: _userId == null || ownReview != null
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _showEditor(),
              icon: const Icon(Icons.rate_review_outlined),
              label: const Text('Beri ulasan'),
            ),
    );
  }
}
