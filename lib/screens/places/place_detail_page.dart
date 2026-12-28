import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/screens/places/add_custom_place_page.dart';
import 'package:bagan_pilgrimage/screens/places/place_report_sheet.dart';
import 'package:bagan_pilgrimage/screens/places/place_reviews_section.dart';
import 'package:bagan_pilgrimage/screens/community/community_section.dart';
import 'package:bagan_pilgrimage/screens/routes/navigation_route_page.dart';
import 'package:bagan_pilgrimage/screens/auth/signup_page.dart';
import 'package:bagan_pilgrimage/screens/social/compose_post_page.dart';

class PlaceDetailPage extends StatefulWidget {
  const PlaceDetailPage({super.key, required this.place});
  final Pagoda place;

  @override
  State<PlaceDetailPage> createState() => _PlaceDetailPageState();
}

class _PlaceDetailPageState extends State<PlaceDetailPage> {
  final _store = JourneyStore();
  late Pagoda _place = widget.place;

  Future<void> _share() async {
    if (!AppSettings.instance.isLoggedIn) {
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const SignupPage()),
      );
      if (!mounted || !AppSettings.instance.isLoggedIn) return;
    }
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Text(
                context.l10n.shareWithWhom,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
            for (final item in [
              PostVisibility.public,
              PostVisibility.friends,
            ])
              ListTile(
                leading: Icon(item.icon),
                title: Text(item.label),
                subtitle: Text(item.hint),
                onTap: () => Navigator.pop(context, item.apiValue),
              ),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: Text(context.l10n.writeAsPost),
              onTap: () => Navigator.pop(context, 'POST'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || choice == null) return;
    if (choice == 'POST') {
      final data = await BaganRepository.loadLocal();
      if (!mounted) return;
      await Navigator.of(context).push<TravelPost>(
        MaterialPageRoute(
          builder: (_) => ComposePostPage(data: data, place: _place),
        ),
      );
      return;
    }
    try {
      final saved = await ApiClient.instance.publishSharedPlace({
        ..._place.toLocalJson(),
        'visibility': choice,
      });
      if (!mounted) return;
      setState(() => _place = Pagoda.fromSharedJson({
        ...saved,
        'clientId': _place.clientId.isEmpty ? _place.id : _place.clientId,
      }));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            choice == 'FRIENDS'
                ? context.l10n.sharedToFriends(_place.mmName)
                : context.l10n.sharedToEveryone(_place.mmName),
          ),
        ),
      );
      // POST /places may warn about possible duplicates (warning only —
      // the place is already published).
      final possible = PlaceDuplicate.listFrom(saved['possibleDuplicates']);
      if (possible.isNotEmpty && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _isMy
                  ? 'ဆင်တူသော နေရာ ရှိနိုင်သည်: ${possible.first.displayName}'
                  : 'A similar place may exist: ${possible.first.displayName}',
            ),
          ),
        );
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }


  bool get _isMy => Localizations.localeOf(context).languageCode == 'my';

  /// Report someone else's shared place (နေရာ တိုင်ကြားရန်). The sheet
  /// routes to signup first when logged out, like reviews do.
  Future<void> _report() async {
    final sent = await showPlaceReportSheet(context, place: _place);
    if (!mounted || !sent) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _isMy
              ? 'တိုင်ကြားချက် ပို့ပြီးပါပြီ။ ကျေးဇူးတင်ပါသည်။'
              : 'Report sent. Thank you.',
        ),
      ),
    );
  }

  Future<void> _edit() async {
    if (!_place.ownedBy(AppSettings.instance.authUserId)) return;
    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => AddCustomPlacePage(existing: _place),
      ),
    );
    if (result == null) return;
    if (_place.isCustom) {
      await _store.updateCustomPlace(const UserJourney.empty(), result);
    } else if (_place.isShared) {
      try {
        await ApiClient.instance.updateSharedPlace(_place.id, {
          ...result,
          'visibility': _place.visibility,
        });
      } catch (error) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', '')),
          ),
        );
        return;
      }
    }
    if (!mounted) return;
    setState(() => _place = Pagoda.fromLocalJson({
      ...result,
      'id': _place.id,
      'authorId': _place.authorId,
      'authorName': _place.authorName,
      'visibility': _place.visibility,
    }));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.placeUpdated(_place.mmName))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final place = _place;
    return Scaffold(
      appBar: AppBar(
        title: Text(place.mmName),
        actions: [
          IconButton(
            tooltip: context.l10n.share,
            onPressed: _share,
            icon: const Icon(Icons.share_outlined),
          ),
          if (place.ownedBy(AppSettings.instance.authUserId))
            IconButton(
              tooltip: context.l10n.edit,
              onPressed: _edit,
              icon: const Icon(Icons.edit_outlined),
            ),
          if (place.isShared &&
              place.authorId != AppSettings.instance.authUserId)
            IconButton(
              tooltip: _isMy ? 'နေရာ တိုင်ကြားရန်' : 'Report place',
              onPressed: _report,
              icon: const Icon(Icons.flag_outlined),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Icon(place.kind.icon, size: 56, color: place.kind.color),
          const SizedBox(height: 8),
          Text(place.kind.label, style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 8),
          Text(place.mmName, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 4),
          Text(place.engName, style: Theme.of(context).textTheme.titleMedium),
          if (place.authorName.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              context.l10n.sharedBy(place.authorName),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
          const SizedBox(height: 24),
          LocationCard(place: place),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _share,
            icon: const Icon(Icons.share_outlined),
            label: Text(context.l10n.shareToEveryoneOrFriends),
          ),
          const SizedBox(height: 12),
          PlaceActions(place: place),
          FriendPlaceStates(
            key: ValueKey('friend-states-${place.id}'),
            place: place,
          ),
          const SizedBox(height: 24),
          PersonalContent(place: place),
          if (!place.isCustom) ...[
            const SizedBox(height: 24),
            CommunitySection(
              key: ValueKey('community-${place.id}'),
              targetType: CommunityTarget.place,
              targetId: place.id,
              targetTitle: place.mmName,
              initialName: place.mmName,
              initialEngName: place.engName,
              initialDescription: place.description ?? '',
              cityId: place.cityId,
            ),
          ],
          if (place.isShared) ...[
            const SizedBox(height: 24),
            PlaceReviewsSection(place: place),
          ],
        ],
      ),
    );
  }
}

class PersonalContent extends StatefulWidget {
  const PersonalContent({super.key, required this.place});
  final Pagoda place;

  @override
  State<PersonalContent> createState() => _PersonalContentState();
}

class _PersonalContentState extends State<PersonalContent> {
  final _store = JourneyStore();
  UserJourney? _journey;

  @override
  void initState() {
    super.initState();
    _store.load().then((journey) {
      if (mounted) setState(() => _journey = journey);
    });
  }

  Future<void> _edit({required bool history}) async {
    final current = _journey;
    if (current == null) return;
    final controller = TextEditingController(
      text: history
          ? current.historyOverrides[widget.place.id] ??
                widget.place.description ??
                ''
          : current.notes[widget.place.id] ?? '',
    );
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(history ? context.l10n.editHistory : context.l10n.personalNote),
        content: TextField(
          controller: controller,
          maxLines: 8,
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: Text(context.l10n.save),
          ),
        ],
      ),
    );
    if (result == null) return;
    final updated = history
        ? await _store.saveHistoryOverride(current, widget.place.id, result)
        : await _store.saveNote(current, widget.place.id, result);
    if (mounted) setState(() => _journey = updated);
  }

  @override
  Widget build(BuildContext context) {
    final journey = _journey;
    if (journey == null) return const SizedBox.shrink();
    final history =
        journey.historyOverrides[widget.place.id] ?? widget.place.description;
    final note = journey.notes[widget.place.id];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              context.l10n.historyAndAbout,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const Spacer(),
            IconButton(
              onPressed: () => _edit(history: true),
              icon: const Icon(Icons.edit_outlined),
              tooltip: context.l10n.editHistory,
            ),
          ],
        ),
        Text(
          history?.trim().isNotEmpty == true
              ? history!
              : context.l10n.noHistoryYet,
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Text(
              context.l10n.personalNote,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const Spacer(),
            IconButton(
              onPressed: () => _edit(history: false),
              icon: const Icon(Icons.edit_note),
              tooltip: context.l10n.writeNote,
            ),
          ],
        ),
        Text(note?.trim().isNotEmpty == true ? note! : context.l10n.noNoteYet),
      ],
    );
  }
}

class PlaceActions extends StatefulWidget {
  const PlaceActions({super.key, required this.place});
  final Pagoda place;

  @override
  State<PlaceActions> createState() => _PlaceActionsState();
}

class _PlaceActionsState extends State<PlaceActions> {
  // Marks are stored per city; use the place's own city so the server key
  // matches what friends query, even from the all-cities explore list.
  late final _store = JourneyStore(
    widget.place.cityId.isEmpty ? null : widget.place.cityId,
  );
  UserJourney? _journey;

  @override
  void initState() {
    super.initState();
    _store.load().then((journey) {
      if (mounted) setState(() => _journey = journey);
    });
  }

  Future<void> _toggle({required bool visited}) async {
    final current = _journey;
    if (current == null) return;
    final sharedPlaceId = widget.place.isShared ? widget.place.id : '';
    final updated = visited
        ? await _store.toggleVisited(
            current,
            widget.place.id,
            sharedPlaceId: sharedPlaceId,
          )
        : await _store.toggleFavorite(
            current,
            widget.place.id,
            sharedPlaceId: sharedPlaceId,
          );
    if (mounted) setState(() => _journey = updated);
  }

  @override
  Widget build(BuildContext context) {
    final journey = _journey;
    if (journey == null) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(8),
          child: CircularProgressIndicator(),
        ),
      );
    }
    final visited = journey.isVisited(widget.place.id);
    final favorite = journey.isFavorite(widget.place.id);
    return Row(
      children: [
        Expanded(
          child: FilledButton.tonalIcon(
            onPressed: () => _toggle(visited: true),
            icon: Icon(
              visited ? Icons.check_circle : Icons.check_circle_outline,
            ),
            label: Text(visited ? context.l10n.visited : context.l10n.markVisited),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: FilledButton.tonalIcon(
            onPressed: () => _toggle(visited: false),
            icon: Icon(favorite ? Icons.favorite : Icons.favorite_border),
            label: Text(favorite ? context.l10n.markedWantToGo : context.l10n.wantToGo),
          ),
        ),
      ],
    );
  }
}

class LocationCard extends StatelessWidget {
  const LocationCard({super.key, required this.place});
  final Pagoda place;
  @override
  Widget build(BuildContext context) {
    final text = place.hasLocation
        ? '${place.latitude!.toStringAsFixed(5)}, ${place.longitude!.toStringAsFixed(5)}'
        : context.l10n.noLocationYet;
    return Card(
      child: ListTile(
        leading: Icon(
          place.hasLocation
              ? Icons.location_on_outlined
              : Icons.location_off_outlined,
        ),
        title: Text(context.l10n.location),
        subtitle: Text(text),
        trailing: place.hasLocation ? const Icon(Icons.directions) : null,
        onTap: place.hasLocation
            ? () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => NavigationRoutePage(destination: place),
                ),
              )
            : null,
      ),
    );
  }
}

/// Friends who want to go / have visited this place (သူငယ်ချင်းနဲ့ ညှိရန်).
/// Server-side this is accepted friends only, blocked excluded, and shared
/// places keep their visibility. Hidden when logged out or nobody marked it.
class FriendPlaceStates extends StatefulWidget {
  const FriendPlaceStates({super.key, required this.place});
  final Pagoda place;

  @override
  State<FriendPlaceStates> createState() => _FriendPlaceStatesState();
}

class _FriendPlaceStatesState extends State<FriendPlaceStates> {
  List<PlaceState> _states = const [];

  @override
  void initState() {
    super.initState();
    if (!AppSettings.instance.isLoggedIn) return;
    ApiClient.instance
        .friendPlaceStates(
          cityId: widget.place.cityId,
          placeId: widget.place.id,
        )
        .then((states) {
          if (mounted) setState(() => _states = states);
        })
        .catchError((_) {});
  }

  Widget _row(
    BuildContext context,
    String label,
    IconData icon,
    List<PlaceState> states,
  ) {
    if (states.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18),
              const SizedBox(width: 6),
              Text(label, style: Theme.of(context).textTheme.titleSmall),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final state in states)
                Chip(
                  avatar: CircleAvatar(
                    backgroundImage: state.userAvatar.startsWith('http')
                        ? NetworkImage(state.userAvatar)
                        : null,
                    child: state.userAvatar.startsWith('http')
                        ? null
                        : Text(state.displayName.characters.first),
                  ),
                  label: Text(state.displayName),
                ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final wantToGo = [
      for (final state in _states)
        if (state.wantToGo) state,
    ];
    final visited = [
      for (final state in _states)
        if (state.visited) state,
    ];
    if (wantToGo.isEmpty && visited.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        Text(
          context.l10n.friends,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        _row(context, context.l10n.wantToGoPeople, Icons.favorite_border, wantToGo),
        _row(context, context.l10n.visitedPeople, Icons.check_circle_outline, visited),
      ],
    );
  }
}
