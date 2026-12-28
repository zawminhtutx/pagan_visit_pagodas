import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bagan_pilgrimage/l10n/generated/app_localizations.dart';
import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/screens/social/post_detail_page.dart';
import 'package:bagan_pilgrimage/widgets/post_media_strip.dart';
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
}
