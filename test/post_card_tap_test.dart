import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bagan_pilgrimage/l10n/generated/app_localizations.dart';
import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/screens/social/post_detail_page.dart';
import 'package:bagan_pilgrimage/widgets/post_media_strip.dart';
import 'package:bagan_pilgrimage/widgets/post_route_map.dart';
import 'package:bagan_pilgrimage/widgets/travel_post_card.dart';

TravelPost _post() => TravelPost(
  id: 'p1',
  title: 'Bagan trip',
  caption: 'Sunrise over the pagodas',
  visibility: PostVisibility.public,
  createdAt: DateTime(2026, 12, 28, 16),
  mode: TransportMode.car,
  authorName: 'Zaw',
  media: const [PostMedia(url: '')],
);


/// A trip post like the ones in the live feed: route track points,
/// no photo, no caption. The route map is most of the card, so
/// tapping it must open the detail (route + photos).
TravelPost _routeOnlyPost() => TravelPost(
  id: 'p2',
  title: 'နေရာ',
  visibility: PostVisibility.public,
  createdAt: DateTime(2026, 12, 20),
  mode: TransportMode.motorcycle,
  authorName: 'Zaw',
  path: const [
    PostPathPoint(latitude: 21.97, longitude: 96.08),
    PostPathPoint(latitude: 21.98, longitude: 96.09),
    PostPathPoint(latitude: 21.99, longitude: 96.10),
  ],
);

Widget _app(Widget child) => MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: ListView(children: [child])),
);

void main() {
  testWidgets('tapping the post photo opens post detail', (tester) async {
    await tester.pumpWidget(_app(TravelPostCard(post: _post())));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(PostMediaStrip));
    await tester.pumpAndSettle();

    expect(find.byType(PostDetailPage), findsOneWidget);
  });

  testWidgets('tapping the post caption opens post detail', (tester) async {
    await tester.pumpWidget(_app(TravelPostCard(post: _post())));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sunrise over the pagodas'));
    await tester.pumpAndSettle();

    expect(find.byType(PostDetailPage), findsOneWidget);
  });

  testWidgets('View action opens post detail', (tester) async {
    await tester.pumpWidget(_app(TravelPostCard(post: _post())));
    await tester.pumpAndSettle();

    await tester.tap(find.text('ကြည့်မည်'));
    await tester.pumpAndSettle();

    expect(find.byType(PostDetailPage), findsOneWidget);
  });

  testWidgets('tapping the route map opens post detail', (tester) async {
    await tester.pumpWidget(_app(TravelPostCard(post: _routeOnlyPost())));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(PostRouteMap));
    await tester.pumpAndSettle();

    expect(find.byType(PostDetailPage), findsOneWidget);
  });

  testWidgets('tapping the route-only post title opens detail',
      (tester) async {
    await tester.pumpWidget(_app(TravelPostCard(post: _routeOnlyPost())));
    await tester.pumpAndSettle();

    await tester.tap(find.text('နေရာ'));
    await tester.pumpAndSettle();

    expect(find.byType(PostDetailPage), findsOneWidget);
  });
}
