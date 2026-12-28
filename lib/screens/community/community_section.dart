import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/community.dart';
import 'package:bagan_pilgrimage/screens/auth/signup_page.dart';
import 'package:bagan_pilgrimage/services/api_client.dart';
import 'package:bagan_pilgrimage/services/app_settings.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';
import 'package:bagan_pilgrimage/widgets/confirm_dialog.dart';

/// Community block under a recommended place / YBS route detail:
/// star rating (average + count, tap to rate), user recommendations,
/// comments (write + delete own) and "အမှားပြင်ရန် အကြံပြုမည်"
/// (suggest a correction to the admin; approved = official).
///
/// Login required: guests see a login prompt. Every backend call fails
/// soft on its own (empty state), so the detail screen never crashes
/// while the endpoints are still rolling out.
class CommunitySection extends StatefulWidget {
  const CommunitySection({
    super.key,
    required this.targetType,
    required this.targetId,
    required this.targetTitle,
    this.initialName = '',
    this.initialEngName = '',
    this.initialDescription = '',
    this.initialFrom = '',
    this.initialTo = '',
    this.cityId = '',
  });

  /// [CommunityTarget.place], [CommunityTarget.ybsRoute] or
  /// [CommunityTarget.transitRoute].
  final String targetType;
  final String targetId;
  final String targetTitle;
  final String initialName;
  final String initialEngName;
  final String initialDescription;

  /// YBS only: current from/to labels.
  final String initialFrom;
  final String initialTo;

  /// Place only: also offer a correction for its city.
  final String cityId;

  @override
  State<CommunitySection> createState() => _CommunitySectionState();
}

class _CommunitySectionState extends State<CommunitySection> {
  RatingSummary? _rating;
  List<UserRecommendation>? _recommendations;
  List<CommunityComment>? _comments;
  bool _ratingFailed = false;
  bool _recommendationsFailed = false;
  bool _commentsFailed = false;
  bool _busy = false;
  final _commentController = TextEditingController();

  bool get _loggedIn => AppSettings.instance.isLoggedIn;

  @override
  void initState() {
    super.initState();
    if (_loggedIn) _load();
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final api = ApiClient.instance;
    // Independent legs: one failing endpoint must not blank the rest.
    try {
      final rating = await api.communityRating(
        widget.targetType,
        widget.targetId,
      );
      if (mounted) {
        setState(() {
          _rating = rating;
          _ratingFailed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _ratingFailed = true);
    }
    try {
      final items = await api.communityRecommendations(
        widget.targetType,
        widget.targetId,
      );
      if (mounted) {
        setState(() {
          _recommendations = items;
          _recommendationsFailed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _recommendationsFailed = true);
    }
    try {
      final items = await api.communityComments(
        widget.targetType,
        widget.targetId,
      );
      if (mounted) {
        setState(() {
          _comments = items;
          _commentsFailed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _commentsFailed = true);
    }
  }

  Future<void> _login() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const SignupPage()),
    );
    if (mounted && _loggedIn) {
      setState(() {});
      _load();
    }
  }

  void _snack(Object error) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(error.toString().replaceFirst('Exception: ', '')),
      ),
    );
  }

  Future<void> _rate(int stars) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      var rating = await ApiClient.instance.rateCommunityTarget(
        widget.targetType,
        widget.targetId,
        stars,
      );
      // A success-only PUT response parses as average/count 0 and must
      // not wipe the loaded aggregate (Codex P2 on #29): re-fetch the
      // summary, falling back to the previous aggregate.
      if (rating.count == 0 && (_rating?.count ?? 0) > 0) {
        try {
          rating = await ApiClient.instance.communityRating(
            widget.targetType,
            widget.targetId,
          );
        } catch (_) {
          rating = RatingSummary(
            average: _rating!.average,
            count: _rating!.count,
            myStars: stars,
          );
        }
      }
      if (mounted) {
        setState(() {
          // Keep the tapped stars visible even if the response omits them.
          _rating = RatingSummary(
            average: rating.average,
            count: rating.count,
            myStars: rating.myStars ?? stars,
          );
          _ratingFailed = false;
        });
      }
    } catch (error) {
      _snack(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _postComment() async {
    final text = _commentController.text.trim();
    if (text.isEmpty || _busy) return;
    setState(() => _busy = true);
    try {
      final created = await ApiClient.instance.addCommunityComment(
        widget.targetType,
        widget.targetId,
        text,
      );
      if (mounted) {
        _commentController.clear();
        setState(() {
          _comments = [
            if (created.id.isNotEmpty || created.text.isNotEmpty) created,
            ...?_comments,
          ];
          _commentsFailed = false;
        });
      }
    } catch (error) {
      _snack(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteComment(CommunityComment comment) async {
    final confirmed = await confirmAction(
      context,
      title: context.l10n.communityDeleteCommentTitle,
    );
    if (!confirmed || !mounted) return;
    try {
      await ApiClient.instance.deleteCommunityComment(comment.id);
      if (mounted) {
        setState(() {
          _comments = [
            for (final item in _comments ?? const <CommunityComment>[])
              if (item.id != comment.id) item,
          ];
        });
      }
    } catch (error) {
      _snack(error);
    }
  }

  Future<void> _suggestCorrection({required bool forCity}) async {
    final sent = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => CorrectionFormPage(
          targetType: forCity ? CommunityTarget.city : widget.targetType,
          targetId: forCity ? widget.cityId : widget.targetId,
          targetTitle: forCity ? widget.cityId : widget.targetTitle,
          initialName: forCity ? widget.cityId : widget.initialName,
          initialEngName: forCity ? '' : widget.initialEngName,
          initialDescription: forCity ? '' : widget.initialDescription,
          initialFrom: widget.initialFrom,
          initialTo: widget.initialTo,
        ),
      ),
    );
    if (sent == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.communityCorrectionSent)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    if (!_loggedIn) {
      return _CommunityCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _SectionTitle(icon: Icons.people_outline, title: l10n.communityTitle),
            const SizedBox(height: 8),
            Text(l10n.communityLoginHint),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _login,
              icon: const Icon(Icons.login),
              label: const Text('Login'),
            ),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionTitle(icon: Icons.people_outline, title: l10n.communityTitle),
        const SizedBox(height: 12),
        _ratingCard(context),
        const SizedBox(height: 12),
        _recommendationsCard(context),
        const SizedBox(height: 12),
        _commentsCard(context),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: () => _suggestCorrection(forCity: false),
            icon: const Icon(Icons.edit_note_outlined),
            label: Text(l10n.communitySuggestCorrection),
            style: FilledButton.styleFrom(
              backgroundColor: Brand.terracotta,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ),
        if (widget.cityId.isNotEmpty &&
            widget.targetType == CommunityTarget.place) ...[
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => _suggestCorrection(forCity: true),
              icon: const Icon(Icons.location_city_outlined),
              label: Text(l10n.communitySuggestCityCorrection),
            ),
          ),
        ],
        const SizedBox(height: 8),
        Text(l10n.communityCorrectionHint, style: theme.textTheme.bodySmall),
      ],
    );
  }

  Widget _ratingCard(BuildContext context) {
    final l10n = context.l10n;
    final rating = _rating;
    return _CommunityCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionTitle(icon: Icons.star_outline, title: l10n.communityRatingTitle),
          const SizedBox(height: 8),
          if (_ratingFailed)
            Text(l10n.communityUnavailable)
          else if (rating == null)
            const Center(child: CircularProgressIndicator())
          else ...[
            Row(
              children: [
                Text(
                  rating.count == 0
                      ? '–'
                      : rating.average.toStringAsFixed(1),
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    color: Brand.terracotta,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Stars(value: rating.average),
                    Text(
                      rating.count == 0
                          ? l10n.communityNoRatings
                          : l10n.communityRatingCount('${rating.count}'),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                for (var star = 1; star <= 5; star++)
                  IconButton(
                    tooltip: '$star',
                    onPressed: _busy ? null : () => _rate(star),
                    icon: Icon(
                      (rating.myStars ?? 0) >= star
                          ? Icons.star
                          : Icons.star_border,
                      color: Brand.gold,
                      size: 32,
                    ),
                  ),
              ],
            ),
            Text(
              rating.myStars == null
                  ? l10n.communityTapToRate
                  : l10n.communityMyRating('${rating.myStars}'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }

  Widget _recommendationsCard(BuildContext context) {
    final l10n = context.l10n;
    final items = _recommendations;
    return _CommunityCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionTitle(
            icon: Icons.recommend_outlined,
            title: l10n.communityRecommendationsTitle,
          ),
          const SizedBox(height: 8),
          if (_recommendationsFailed)
            Text(l10n.communityUnavailable)
          else if (items == null)
            const Center(child: CircularProgressIndicator())
          else if (items.isEmpty)
            Text(l10n.communityNoRecommendations)
          else
            for (final item in items) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Avatar(name: item.authorName),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.authorName.isEmpty ? '—' : item.authorName,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        if (item.stars != null)
                          _Stars(value: item.stars!.toDouble(), size: 16),
                        if (item.title.isNotEmpty)
                          Text(
                            item.title,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        if (item.text.isNotEmpty) Text(item.text),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
            ],
        ],
      ),
    );
  }

  Widget _commentsCard(BuildContext context) {
    final l10n = context.l10n;
    final items = _comments;
    return _CommunityCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionTitle(
            icon: Icons.mode_comment_outlined,
            title: l10n.communityCommentsTitle,
          ),
          const SizedBox(height: 8),
          if (_commentsFailed)
            Text(l10n.communityUnavailable)
          else if (items == null)
            const Center(child: CircularProgressIndicator())
          else if (items.isEmpty)
            Text(l10n.communityNoComments)
          else
            for (final item in items) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Avatar(name: item.authorName),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.authorName.isEmpty ? '—' : item.authorName,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(item.text),
                        if (item.createdAt != null)
                          Text(
                            _dateLabel(item.createdAt!),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                      ],
                    ),
                  ),
                  if (item.isMine && item.id.isNotEmpty)
                    IconButton(
                      tooltip: 'Delete',
                      onPressed: () => _deleteComment(item),
                      icon: const Icon(Icons.delete_outline),
                    ),
                ],
              ),
              const SizedBox(height: 12),
            ],
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: _commentController,
                  minLines: 1,
                  maxLines: 4,
                  textInputAction: TextInputAction.newline,
                  decoration: InputDecoration(
                    hintText: l10n.communityCommentHint,
                    border: const OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _busy ? null : _postComment,
                style: FilledButton.styleFrom(
                  backgroundColor: Brand.terracotta,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Post'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

String _dateLabel(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

class _CommunityCard extends StatelessWidget {
  const _CommunityCard({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Brand.cream,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Brand.terracotta.withValues(alpha: 0.25)),
      ),
      child: child,
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.icon, required this.title});
  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: Brand.terracotta),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: Brand.terracotta,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}

class _Stars extends StatelessWidget {
  const _Stars({required this.value, this.size = 20});
  final double value;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var star = 1; star <= 5; star++)
          Icon(
            value >= star
                ? Icons.star
                : value >= star - 0.5
                ? Icons.star_half
                : Icons.star_border,
            color: Brand.gold,
            size: size,
          ),
      ],
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.name});
  final String name;

  @override
  Widget build(BuildContext context) {
    final trimmed = name.trim();
    return CircleAvatar(
      backgroundColor: Brand.terracotta,
      foregroundColor: Colors.white,
      child: Text(trimmed.isEmpty ? '?' : trimmed.characters.first),
    );
  }
}

/// Propose-correction form. Only changed, non-empty fields go into
/// `changes`; a reason is always required.
class CorrectionFormPage extends StatefulWidget {
  const CorrectionFormPage({
    super.key,
    required this.targetType,
    required this.targetId,
    required this.targetTitle,
    this.initialName = '',
    this.initialEngName = '',
    this.initialDescription = '',
    this.initialFrom = '',
    this.initialTo = '',
  });

  final String targetType;
  final String targetId;
  final String targetTitle;
  final String initialName;
  final String initialEngName;
  final String initialDescription;
  final String initialFrom;
  final String initialTo;

  @override
  State<CorrectionFormPage> createState() => _CorrectionFormPageState();
}

class _CorrectionFormPageState extends State<CorrectionFormPage> {
  late final _name = TextEditingController(text: widget.initialName);
  late final _engName = TextEditingController(text: widget.initialEngName);
  late final _description =
      TextEditingController(text: widget.initialDescription);
  late final _locationNote = TextEditingController();
  late final _from = TextEditingController(text: widget.initialFrom);
  late final _to = TextEditingController(text: widget.initialTo);
  late final _stopsNote = TextEditingController();
  late final _reason = TextEditingController();
  bool _busy = false;

  /// YBS and Bangkok/Prague transit lines share the from/to/stops-note
  /// correction form.
  bool get _isYbs =>
      widget.targetType == CommunityTarget.ybsRoute ||
      widget.targetType == CommunityTarget.transitRoute;

  @override
  void dispose() {
    for (final controller in [
      _name,
      _engName,
      _description,
      _locationNote,
      _from,
      _to,
      _stopsNote,
      _reason,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Map<String, dynamic> _changes() {
    final changes = <String, dynamic>{};
    void addChanged(String key, String value, String initial) {
      final trimmed = value.trim();
      if (trimmed.isNotEmpty && trimmed != initial.trim()) {
        changes[key] = trimmed;
      }
    }

    void addNote(String key, String value) {
      final trimmed = value.trim();
      if (trimmed.isNotEmpty) changes[key] = trimmed;
    }

    if (_isYbs) {
      addChanged('from', _from.text, widget.initialFrom);
      addChanged('to', _to.text, widget.initialTo);
      addNote('stopsNote', _stopsNote.text);
    } else {
      addChanged('name', _name.text, widget.initialName);
      addChanged('engName', _engName.text, widget.initialEngName);
      addChanged('description', _description.text, widget.initialDescription);
    }
    addNote('locationNote', _locationNote.text);
    return changes;
  }

  Future<void> _submit() async {
    final changes = _changes();
    final reason = _reason.text.trim();
    if (changes.isEmpty || reason.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.communityCorrectionNeedChange)),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      await ApiClient.instance.proposeCorrection(
        targetType: widget.targetType,
        targetId: widget.targetId,
        changes: changes,
        reason: reason,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error.toString().replaceFirst('Exception: ', ''),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextField(
        controller: controller,
        maxLines: maxLines,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.communitySuggestCorrection)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            widget.targetTitle,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: Brand.terracotta,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(l10n.communityCorrectionHint),
          const SizedBox(height: 20),
          if (_isYbs) ...[
            _field(_from, l10n.communityFieldFrom),
            _field(_to, l10n.communityFieldTo),
            _field(_stopsNote, l10n.communityFieldStopsNote, maxLines: 3),
          ] else ...[
            _field(_name, l10n.communityFieldName),
            _field(_engName, l10n.communityFieldEngName),
            _field(
              _description,
              l10n.communityFieldDescription,
              maxLines: 4,
            ),
          ],
          _field(_locationNote, l10n.communityFieldLocationNote, maxLines: 2),
          _field(_reason, l10n.communityFieldReason, maxLines: 3),
          FilledButton.icon(
            onPressed: _busy ? null : _submit,
            icon: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.send_outlined),
            label: const Text('Send'),
            style: FilledButton.styleFrom(
              backgroundColor: Brand.terracotta,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ],
      ),
    );
  }
}

/// "My correction suggestions" — proposals the user sent to the admin,
/// with pending / approved / rejected status.
class MyProposalsPage extends StatefulWidget {
  const MyProposalsPage({super.key});

  @override
  State<MyProposalsPage> createState() => _MyProposalsPageState();
}

class _MyProposalsPageState extends State<MyProposalsPage> {
  List<CorrectionProposal>? _items;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    if (AppSettings.instance.isLoggedIn) _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final items = await ApiClient.instance.myCorrections();
      if (mounted) setState(() => _items = items);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _login() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const SignupPage()),
    );
    if (mounted && AppSettings.instance.isLoggedIn) {
      setState(() {});
      _load();
    }
  }

  String _targetLabel(BuildContext context, CorrectionProposal item) {
    final l10n = context.l10n;
    final kind = switch (item.targetType) {
      CommunityTarget.city => l10n.communityTargetCity,
      CommunityTarget.ybsRoute => l10n.communityTargetYbsRoute,
      CommunityTarget.transitRoute => 'Transit route',
      _ => l10n.communityTargetPlace,
    };
    final title = item.targetTitle.isNotEmpty
        ? item.targetTitle
        : item.targetId;
    return title.isEmpty ? kind : '$kind · $title';
  }

  (String, Color) _status(BuildContext context, String status) {
    final l10n = context.l10n;
    return switch (status) {
      'approved' => (l10n.communityStatusApproved, Colors.green),
      'rejected' => (l10n.communityStatusRejected, Colors.red),
      'pending' => (l10n.communityStatusPending, Brand.terracotta),
      _ => (status, Brand.terracotta),
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.communityMyProposals)),
      body: !AppSettings.instance.isLoggedIn
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(l10n.communityLoginHint, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _login,
                      icon: const Icon(Icons.login),
                      label: const Text('Login'),
                    ),
                  ],
                ),
              ),
            )
          : _failed
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(l10n.communityUnavailable),
                  const SizedBox(height: 12),
                  FilledButton(onPressed: _load, child: const Text('Retry')),
                ],
              ),
            )
          : _items == null
          ? const Center(child: CircularProgressIndicator())
          : _items!.isEmpty
          ? Center(child: Text(l10n.communityNoProposals))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: _items!.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final item = _items![index];
                  final (statusLabel, statusColor) =
                      _status(context, item.status);
                  return _CommunityCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                _targetLabel(context, item),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            Chip(
                              label: Text(statusLabel),
                              side: BorderSide(color: statusColor),
                              labelStyle: TextStyle(color: statusColor),
                              backgroundColor: Colors.white,
                            ),
                          ],
                        ),
                        if (item.changesSummary.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(item.changesSummary),
                        ],
                        if (item.reason.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(item.reason),
                        ],
                        if (item.createdAt != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            _dateLabel(item.createdAt!),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ),
    );
  }
}
