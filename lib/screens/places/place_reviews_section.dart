import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/screens/auth/signup_page.dart';
import 'package:bagan_pilgrimage/widgets/offline_notice.dart';
import 'package:bagan_pilgrimage/widgets/post_time.dart';

/// နေရာပို့စ် / review section on a shared place: why it is worth visiting,
/// photos, likes and comments. Reviews live on the backend SharedPlace, so
/// this only shows for shared places.
class PlaceReviewsSection extends StatefulWidget {
  const PlaceReviewsSection({super.key, required this.place});
  final Pagoda place;

  @override
  State<PlaceReviewsSection> createState() => _PlaceReviewsSectionState();
}

class _PlaceReviewsSectionState extends State<PlaceReviewsSection> {
  List<PlaceReview>? _reviews;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final reviews = await ApiClient.instance.placeReviews(widget.place.id);
      if (mounted) {
        setState(() {
          _reviews = reviews;
          _error = null;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }
  }

  Future<bool> _requireLogin() async {
    if (AppSettings.instance.isLoggedIn) return true;
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const SignupPage()));
    return mounted && AppSettings.instance.isLoggedIn;
  }

  void _snack(Object error) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
    );
  }

  Future<void> _write() async {
    if (!await _requireLogin()) return;
    if (!mounted) return;
    final created = await showModalBottomSheet<PlaceReview>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _WriteReviewSheet(placeId: widget.place.id),
    );
    if (created != null && mounted) {
      setState(() => _reviews = [created, ...?_reviews]);
    }
  }

  Future<void> _toggleLike(PlaceReview review) async {
    if (!await ensureOnline(context)) return;
    if (!await _requireLogin()) return;
    try {
      final result = await ApiClient.instance.setPlaceReviewLike(
        widget.place.id,
        review.id,
        liked: !review.likedByMe,
      );
      if (!mounted) return;
      setState(() {
        _reviews = [
          for (final item in _reviews ?? const <PlaceReview>[])
            if (item.id == review.id)
              item.copyWith(likedByMe: result.liked, likeCount: result.likeCount, reaction: result.reaction)
            else
              item,
        ];
      });
    } catch (error) {
      _snack(error);
    }
  }

  Future<void> _comments(PlaceReview review) async {
    final count = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) =>
          _CommentsSheet(placeId: widget.place.id, review: review),
    );
    if (count != null && mounted) {
      setState(() {
        _reviews = [
          for (final item in _reviews ?? const <PlaceReview>[])
            if (item.id == review.id) item.copyWith(commentCount: count) else item,
        ];
      });
    }
  }

  Future<void> _delete(PlaceReview review) async {
    try {
      await ApiClient.instance.deletePlaceReview(widget.place.id, review.id);
      if (!mounted) return;
      setState(() {
        _reviews = [
          for (final item in _reviews ?? const <PlaceReview>[])
            if (item.id != review.id) item,
        ];
      });
    } catch (error) {
      _snack(error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final reviews = _reviews;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'နေရာပို့စ် / သုံးသပ်ချက်',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const Spacer(),
            FilledButton.tonalIcon(
              onPressed: _write,
              icon: const Icon(Icons.rate_review_outlined),
              label: const Text('ရေးမည်'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_error != null)
          Text('သုံးသပ်ချက်များ ဆွဲမရပါ။ နောက်မှ ပြန်ကြိုးစားပါ။')
        else if (reviews == null)
          const Center(child: CircularProgressIndicator())
        else if (reviews.isEmpty)
          const Text('သုံးသပ်ချက် မရှိသေးပါ။ ပထမဆုံး ရေးပေးပါ။')
        else
          for (final review in reviews)
            _ReviewCard(
              review: review,
              mine: review.authorId == AppSettings.instance.authUserId,
              onLike: () => _toggleLike(review),
              onComments: () => _comments(review),
              onDelete: () => _delete(review),
            ),
      ],
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({
    required this.review,
    required this.mine,
    required this.onLike,
    required this.onComments,
    required this.onDelete,
  });
  final PlaceReview review;
  final bool mine;
  final VoidCallback onLike;
  final VoidCallback onComments;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundImage: review.authorAvatar.startsWith('http')
                      ? NetworkImage(review.authorAvatar)
                      : null,
                  child: review.authorAvatar.startsWith('http')
                      ? null
                      : const Icon(Icons.person_outline),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        review.authorName,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      PostTimeText(review.createdAt),
                    ],
                  ),
                ),
                if (review.rating != null)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 1; i <= 5; i++)
                        Icon(
                          i <= review.rating!
                              ? Icons.star
                              : Icons.star_border,
                          size: 16,
                          color: Colors.amber,
                        ),
                    ],
                  ),
                if (mine)
                  IconButton(
                    tooltip: 'ဖျက်ရန်',
                    onPressed: onDelete,
                    icon: const Icon(Icons.delete_outline),
                  ),
              ],
            ),
            if (review.text.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(review.text),
            ],
            if (review.images.isNotEmpty) ...[
              const SizedBox(height: 8),
              SizedBox(
                height: 120,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: review.images.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (_, index) => ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: _ReviewImage(source: review.images[index]),
                  ),
                ),
              ),
            ],
            Row(
              children: [
                IconButton(
                  tooltip: 'ကြိုက်သည်',
                  onPressed: onLike,
                  icon: Icon(
                    review.likedByMe ? Icons.favorite : Icons.favorite_border,
                    color: review.likedByMe ? Colors.red : null,
                  ),
                ),
                Text('${review.likeCount}'),
                const SizedBox(width: 16),
                IconButton(
                  tooltip: 'မှတ်ချက်',
                  onPressed: onComments,
                  icon: const Icon(Icons.mode_comment_outlined),
                ),
                Text('${review.commentCount}'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ReviewImage extends StatelessWidget {
  const _ReviewImage({required this.source});
  final String source;

  @override
  Widget build(BuildContext context) {
    if (source.startsWith('data:image')) {
      final comma = source.indexOf(',');
      if (comma > 0) {
        try {
          return Image.memory(
            base64Decode(source.substring(comma + 1)),
            width: 160,
            fit: BoxFit.cover,
          );
        } catch (_) {
          return const SizedBox(width: 160, child: Icon(Icons.broken_image));
        }
      }
    }
    return Image.network(
      source,
      width: 160,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) =>
          const SizedBox(width: 160, child: Icon(Icons.broken_image)),
    );
  }
}

class _WriteReviewSheet extends StatefulWidget {
  const _WriteReviewSheet({required this.placeId});
  final String placeId;

  @override
  State<_WriteReviewSheet> createState() => _WriteReviewSheetState();
}

class _WriteReviewSheetState extends State<_WriteReviewSheet> {
  final _text = TextEditingController();
  final _images = <String>[];
  int? _rating;
  bool _saving = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _pickPhotos() async {
    final picked = await ImagePicker().pickMultiImage(
      maxWidth: 1280,
      imageQuality: 70,
      limit: 6 - _images.length,
    );
    for (final file in picked) {
      final bytes = await file.readAsBytes();
      // Backend caps each image string at ~1.5 MB; skip anything larger.
      if (bytes.length > 1_000_000) continue;
      _images.add('data:image/jpeg;base64,${base64Encode(bytes)}');
    }
    if (mounted) setState(() {});
  }

  Future<void> _save() async {
    if (_text.text.trim().isEmpty && _images.isEmpty) return;
    setState(() => _saving = true);
    try {
      final review = await ApiClient.instance.createPlaceReview(
        widget.placeId,
        text: _text.text.trim(),
        images: _images,
        rating: _rating,
      );
      if (mounted) Navigator.pop(context, review);
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          4,
          20,
          20 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'ဘာကြောင့် သွားသင့်လဲ',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                for (var i = 1; i <= 5; i++)
                  IconButton(
                    onPressed: () => setState(() => _rating = i),
                    icon: Icon(
                      _rating != null && i <= _rating!
                          ? Icons.star
                          : Icons.star_border,
                      color: Colors.amber,
                    ),
                  ),
              ],
            ),
            TextField(
              controller: _text,
              maxLines: 5,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: 'ဒီနေရာကို ဘာကြောင့် သွားသင့်လဲ ရေးပါ…',
              ),
            ),
            const SizedBox(height: 12),
            if (_images.isNotEmpty)
              SizedBox(
                height: 80,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _images.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (_, index) => ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: _ReviewImage(source: _images[index]),
                  ),
                ),
              ),
            Row(
              children: [
                TextButton.icon(
                  onPressed: _images.length >= 6 ? null : _pickPhotos,
                  icon: const Icon(Icons.photo_library_outlined),
                  label: Text('ပုံထည့်မည် (${_images.length}/6)'),
                ),
                const Spacer(),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: Text(_saving ? 'တင်နေသည်…' : 'တင်မည်'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CommentsSheet extends StatefulWidget {
  const _CommentsSheet({required this.placeId, required this.review});
  final String placeId;
  final PlaceReview review;

  @override
  State<_CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<_CommentsSheet> {
  final _text = TextEditingController();
  List<PlaceReviewComment>? _comments;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final comments = await ApiClient.instance.placeReviewComments(
        widget.placeId,
        widget.review.id,
      );
      if (mounted) setState(() => _comments = comments);
    } catch (_) {
      if (mounted) setState(() => _comments = const []);
    }
  }

  Future<void> _add() async {
    if (!AppSettings.instance.isLoggedIn) {
      await Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => const SignupPage()));
      if (!mounted || !AppSettings.instance.isLoggedIn) return;
    }
    final text = _text.text.trim();
    if (text.isEmpty) return;
    try {
      final comment = await ApiClient.instance.addPlaceReviewComment(
        widget.placeId,
        widget.review.id,
        text,
      );
      _text.clear();
      if (mounted) setState(() => _comments = [...?_comments, comment]);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    }
  }

  Future<void> _delete(PlaceReviewComment comment) async {
    try {
      await ApiClient.instance.deletePlaceReviewComment(
        widget.placeId,
        widget.review.id,
        comment.id,
      );
      if (!mounted) return;
      setState(() {
        _comments = [
          for (final item in _comments ?? const <PlaceReviewComment>[])
            if (item.id != comment.id) item,
        ];
      });
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final comments = _comments;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          4,
          20,
          20 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'မှတ်ချက်များ',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            if (comments == null)
              const Center(child: CircularProgressIndicator())
            else if (comments.isEmpty)
              const Text('မှတ်ချက် မရှိသေးပါ။')
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 320),
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final comment in comments)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          comment.authorName,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(comment.text),
                            const SizedBox(height: 2),
                            PostTimeText(comment.createdAt, compact: true),
                          ],
                        ),
                        trailing:
                            comment.authorId ==
                                AppSettings.instance.authUserId
                            ? IconButton(
                                tooltip: 'ဖျက်ရန်',
                                onPressed: () => _delete(comment),
                                icon: const Icon(Icons.delete_outline),
                              )
                            : null,
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _text,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      hintText: 'မှတ်ချက်ရေးပါ…',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(onPressed: _add, child: const Text('ပို့မည်')),
              ],
            ),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () =>
                    Navigator.pop(context, _comments?.length),
                child: const Text('ပိတ်မည်'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
