import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/community.dart';
import 'package:bagan_pilgrimage/screens/auth/signup_page.dart';
import 'package:bagan_pilgrimage/services/api_client.dart';
import 'package:bagan_pilgrimage/services/app_settings.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';
import 'package:bagan_pilgrimage/widgets/confirm_dialog.dart';


/// "Report wrong info / အချက်အလက် မှားနေသည်" entry for a transit
/// line (and, with [initialStopIndex], one of its stops). Guests get
/// a login-required notice; logged-in users get the shared
/// [CorrectionFormPage] in transit-report mode, posting to
/// `POST /transit-correction-reports`. Status shows in Settings → My
/// correction suggestions.
class TransitReportButton extends StatelessWidget {
  const TransitReportButton({
    super.key,
    required this.targetType,
    required this.city,
    required this.lineId,
    required this.lineName,
    this.stops = const [],
    this.initialStopIndex = -1,
    this.compact = false,
    this.initialFrom = '',
    this.initialTo = '',
  });

  /// [CommunityTarget.ybsRoute] or [CommunityTarget.transitRoute].
  final String targetType;
  final String city;
  final String lineId;
  final String lineName;
  final List<TransitCorrectionStop> stops;
  final int initialStopIndex;

  /// Icon-only trailing button for a stop row.
  final bool compact;

  /// Current terminals, prefilled for a Yangon `line_changed`
  /// report's suggestedFrom/suggestedTo.
  final String initialFrom;
  final String initialTo;

  Future<void> _open(BuildContext context) async {
    final l10n = context.l10n;
    if (!AppSettings.instance.isLoggedIn) {
      final login = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(l10n.transitReportWrongInfo),
          content: Text(l10n.transitReportLoginRequired),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: Brand.terracotta,
                foregroundColor: Colors.white,
              ),
              child: const Text('Login'),
            ),
          ],
        ),
      );
      if (login != true || !context.mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const SignupPage()),
      );
      if (!context.mounted || !AppSettings.instance.isLoggedIn) return;
    }
    final sent = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => CorrectionFormPage(
          targetType: targetType,
          targetId: lineId,
          targetTitle: lineName,
          transitCity: city,
          transitLineId: lineId,
          transitLineName: lineName,
          transitStops: stops,
          initialStopIndex: initialStopIndex,
          initialFrom: initialFrom,
          initialTo: initialTo,
        ),
      ),
    );
    if (sent == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.transitReportSent)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (compact) {
      return IconButton(
        tooltip: context.l10n.transitReportWrongInfo,
        icon: const Icon(
          Icons.report_problem_outlined,
          color: Brand.terracotta,
          size: 20,
        ),
        onPressed: () => _open(context),
      );
    }
    return OutlinedButton.icon(
      onPressed: () => _open(context),
      icon: const Icon(Icons.report_problem_outlined),
      label: Text(context.l10n.transitReportWrongInfo),
      style: OutlinedButton.styleFrom(
        foregroundColor: Brand.terracotta,
        backgroundColor: Brand.cream,
        side: const BorderSide(color: Brand.terracotta),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      ),
    );
  }
}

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
    this.transitCity = '',
    this.transitLineId = '',
    this.transitLineName = '',
    this.transitStops = const [],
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

  /// Transit line only: when [transitLineId] is set, the correction
  /// button becomes a "Report wrong info" transit report posting to
  /// `POST /transit-correction-reports` instead of `/corrections`.
  final String transitCity;
  final String transitLineId;
  final String transitLineName;
  final List<TransitCorrectionStop> transitStops;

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
          transitCity: forCity ? '' : widget.transitCity,
          transitLineId: forCity ? '' : widget.transitLineId,
          transitLineName: forCity ? '' : widget.transitLineName,
          transitStops: forCity ? const [] : widget.transitStops,
        ),
      ),
    );
    if (sent == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.transitLineId.isNotEmpty && !forCity
                ? context.l10n.transitReportSent
                : context.l10n.communityCorrectionSent,
          ),
        ),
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
            icon: Icon(
              widget.transitLineId.isNotEmpty
                  ? Icons.report_problem_outlined
                  : Icons.edit_note_outlined,
            ),
            label: Text(
              widget.transitLineId.isNotEmpty
                  ? l10n.transitReportWrongInfo
                  : l10n.communitySuggestCorrection,
            ),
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
    this.transitCity = '',
    this.transitLineId = '',
    this.transitLineName = '',
    this.transitStops = const [],
    this.initialStopIndex = -1,
  });

  final String targetType;
  final String targetId;
  final String targetTitle;
  final String initialName;
  final String initialEngName;
  final String initialDescription;
  final String initialFrom;
  final String initialTo;

  /// Transit-report mode (line/stop wrong-info report) when
  /// [transitLineId] is non-empty; see [TransitReportButton].
  final String transitCity;
  final String transitLineId;
  final String transitLineName;
  final List<TransitCorrectionStop> transitStops;

  /// Preselected stop in [transitStops], or -1 for the whole line.
  final int initialStopIndex;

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
  late final _suggestedName = TextEditingController();
  late final _suggestedLat = TextEditingController();
  late final _suggestedLng = TextEditingController();
  late String _issueType = widget.initialStopIndex >= 0
      ? TransitIssueType.wrongStopName
      : TransitIssueType.wrongRoute;
  late int _stopIndex = widget.initialStopIndex;
  bool _busy = false;

  bool get _isTransitReport => widget.transitLineId.isNotEmpty;

  TransitCorrectionStop? get _selectedStop =>
      _stopIndex >= 0 && _stopIndex < widget.transitStops.length
      ? widget.transitStops[_stopIndex]
      : null;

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
      _suggestedName,
      _suggestedLat,
      _suggestedLng,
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

  String _issueLabel(String issueType) {
    final l10n = context.l10n;
    return switch (issueType) {
      TransitIssueType.wrongStopName => l10n.transitIssueWrongStopName,
      TransitIssueType.stopMissing => l10n.transitIssueStopMissing,
      TransitIssueType.stopRemoved => l10n.transitIssueStopRemoved,
      TransitIssueType.wrongLocation => l10n.transitIssueWrongLocation,
      TransitIssueType.wrongRoute => l10n.transitIssueWrongRoute,
      TransitIssueType.lineNoLongerRuns =>
        l10n.transitIssueLineNoLongerRuns,
      _ => l10n.transitIssueOther,
    };
  }

  void _transitSnack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  /// Per-issue required fields, matching the backend's 400 rules so
  /// users are told here instead of hitting a server error.
  String? _transitRequirementError() {
    final l10n = context.l10n;
    final stop = _selectedStop;
    final suggestedName = _suggestedName.text.trim();
    final hasCoords = _suggestedLat.text.trim().isNotEmpty &&
        _suggestedLng.text.trim().isNotEmpty;
    return switch (_issueType) {
      TransitIssueType.wrongStopName => stop == null
          ? l10n.transitReportNeedStop
          : suggestedName.isEmpty
          ? l10n.transitReportNeedSuggestedName
          : null,
      TransitIssueType.wrongLocation => stop == null
          ? l10n.transitReportNeedStop
          : !hasCoords
          ? l10n.transitReportNeedCoords
          : null,
      TransitIssueType.stopMissing => suggestedName.isEmpty
          ? l10n.transitReportNeedSuggestedName
          : !hasCoords
          ? l10n.transitReportNeedCoords
          : null,
      TransitIssueType.stopRemoved =>
        stop == null ? l10n.transitReportNeedStop : null,
      TransitIssueType.wrongRoute => _lineChangeSatisfied()
          ? null
          : l10n.transitReportNeedLineChange,
      _ => null,
    };
  }

  /// `line_changed`: a suggested name, or (Yangon only) a changed
  /// from/to terminal.
  bool _lineChangeSatisfied() {
    if (_suggestedName.text.trim().isNotEmpty) return true;
    if (widget.transitCity != 'yangon') return false;
    final from = _from.text.trim();
    final to = _to.text.trim();
    return (from.isNotEmpty && from != widget.initialFrom.trim()) ||
        (to.isNotEmpty && to != widget.initialTo.trim());
  }

  Future<void> _submitTransitReport() async {
    final description = _reason.text.trim();
    if (description.isEmpty) {
      _transitSnack(context.l10n.transitReportNeedDescription);
      return;
    }
    final requirementError = _transitRequirementError();
    if (requirementError != null) {
      _transitSnack(requirementError);
      return;
    }
    final latText = _suggestedLat.text.trim();
    final lngText = _suggestedLng.text.trim();
    double? suggestedLatitude;
    double? suggestedLongitude;
    if (latText.isNotEmpty || lngText.isNotEmpty) {
      suggestedLatitude = double.tryParse(latText);
      suggestedLongitude = double.tryParse(lngText);
      if (suggestedLatitude == null ||
          suggestedLongitude == null ||
          suggestedLatitude < -90 ||
          suggestedLatitude > 90 ||
          suggestedLongitude < -180 ||
          suggestedLongitude > 180) {
        _transitSnack(context.l10n.transitReportBadLocation);
        return;
      }
    }
    final stop = _selectedStop;
    final isYangonLineChange = _issueType == TransitIssueType.wrongRoute &&
        widget.transitCity == 'yangon';
    setState(() => _busy = true);
    try {
      await ApiClient.instance.proposeTransitCorrection(
        city: widget.transitCity,
        lineId: widget.transitLineId,
        lineName: widget.transitLineName.isNotEmpty
            ? widget.transitLineName
            : widget.targetTitle,
        stopId: stop?.id,
        stopName: stop?.name,
        issueType: _issueType,
        description: description,
        suggestedName: _suggestedName.text.trim(),
        suggestedLatitude: suggestedLatitude,
        suggestedLongitude: suggestedLongitude,
        suggestedFrom: isYangonLineChange ? _from.text.trim() : null,
        suggestedTo: isYangonLineChange ? _to.text.trim() : null,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        final l10n = context.l10n;
        _transitSnack(switch (error) {
          ApiException(statusCode: 409) => l10n.transitReportDuplicate,
          ApiException(statusCode: 429) => l10n.transitReportRateLimited,
          ApiException(statusCode: 404) => l10n.transitReportNotFound,
          _ => error.toString().replaceFirst('Exception: ', ''),
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submit() async {
    if (_isTransitReport) {
      await _submitTransitReport();
      return;
    }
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
    TextInputType? keyboardType,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextField(
        controller: controller,
        maxLines: maxLines,
        keyboardType: keyboardType,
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
      backgroundColor: _isTransitReport ? Brand.cream : null,
      appBar: AppBar(
        title: Text(
          _isTransitReport
              ? l10n.transitReportWrongInfo
              : l10n.communitySuggestCorrection,
        ),
      ),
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
          if (_isTransitReport) ...[
            Text(
              l10n.transitReportIssueType,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: Brand.terracotta,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final issueType in TransitIssueType.all)
                  ChoiceChip(
                    label: Text(_issueLabel(issueType)),
                    selected: _issueType == issueType,
                    selectedColor: Brand.terracotta,
                    labelStyle: TextStyle(
                      color: _issueType == issueType
                          ? Colors.white
                          : Brand.terracotta,
                    ),
                    side: const BorderSide(color: Brand.terracotta),
                    backgroundColor: Colors.white,
                    onSelected: (_) =>
                        setState(() => _issueType = issueType),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            if (widget.transitStops.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: DropdownButtonFormField<int>(
                  value: _stopIndex,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: l10n.transitReportStop,
                    border: const OutlineInputBorder(),
                    filled: true,
                    fillColor: Colors.white,
                  ),
                  items: [
                    DropdownMenuItem<int>(
                      value: -1,
                      child: Text(l10n.transitReportWholeLine),
                    ),
                    for (var i = 0; i < widget.transitStops.length; i++)
                      DropdownMenuItem<int>(
                        value: i,
                        child: Text(
                          widget.transitStops[i].name,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (value) =>
                      setState(() => _stopIndex = value ?? -1),
                ),
              ),
            if (_selectedStop?.latitude != null &&
                _selectedStop?.longitude != null) ...[
              Text(
                '${l10n.transitReportCurrentCoords}: '
                '${_selectedStop!.latitude}, ${_selectedStop!.longitude}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 16),
            ],
            _field(_suggestedName, l10n.transitReportSuggestedName),
            if (_issueType == TransitIssueType.wrongRoute &&
                widget.transitCity == 'yangon') ...[
              _field(_from, l10n.transitReportSuggestedFrom),
              _field(_to, l10n.transitReportSuggestedTo),
            ],
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _field(
                    _suggestedLat,
                    l10n.transitReportSuggestedLat,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                      signed: true,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _field(
                    _suggestedLng,
                    l10n.transitReportSuggestedLng,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                      signed: true,
                    ),
                  ),
                ),
              ],
            ),
          ] else if (_isYbs) ...[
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
          if (!_isTransitReport)
            _field(
              _locationNote,
              l10n.communityFieldLocationNote,
              maxLines: 2,
            ),
          _field(
            _reason,
            _isTransitReport
                ? l10n.transitReportDescription
                : l10n.communityFieldReason,
            maxLines: 3,
          ),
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
    // Correction suggestions and transit wrong-info reports share
    // this list; one endpoint failing must not hide the other.
    final items = <CorrectionProposal>[];
    var failures = 0;
    try {
      items.addAll(await ApiClient.instance.myCorrections());
    } catch (_) {
      failures++;
    }
    try {
      items.addAll(await ApiClient.instance.myTransitCorrections());
    } catch (_) {
      failures++;
    }
    if (!mounted) return;
    if (failures == 2) {
      setState(() => _failed = true);
      return;
    }
    items.sort((a, b) {
      final aDate = a.createdAt;
      final bDate = b.createdAt;
      if (aDate == null && bDate == null) return 0;
      if (aDate == null) return 1;
      if (bDate == null) return -1;
      return bDate.compareTo(aDate);
    });
    setState(() => _items = items);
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
      CommunityTarget.transitCorrection =>
        l10n.communityTargetTransitCorrection,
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
                        if (item.reviewNote.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            item.reviewNote,
                            style: const TextStyle(
                              fontStyle: FontStyle.italic,
                            ),
                          ),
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
