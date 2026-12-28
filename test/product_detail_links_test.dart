import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghosst/screens/product_detail.dart';
import 'package:ghosst/services/models.dart';
import 'package:ghosst/theme.dart';

void main() {
  test('productLinks extracts de-duplicated links and trims punctuation', () {
    final links = productLinks(
      'Download: https://www.mediafire.com/file/abc123/app.apk. '
      'Mirror (http://example.com/mirror), again https://www.mediafire.com/file/abc123/app.apk '
      'and www.example.org/fallback',
    );
    expect(links, [
      'https://www.mediafire.com/file/abc123/app.apk',
      'http://example.com/mirror',
      'www.example.org/fallback',
    ]);
  });

  testWidgets('product detail highlights links and tap copies automatically', (
    tester,
  ) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      );
    });

    const link = 'https://www.mediafire.com/file/abc123/app.apk';
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: ProductDetailScreen(
          product: Product(
            id: 'p1',
            name: 'Ghosst Pro',
            cost: 300,
            active: true,
            description: 'Grab the file here: $link Thanks!',
          ),
          coins: 500,
          stock: 4,
          onRefresh: () async {},
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Copy link'), findsNothing);
    TextSpan? findLinkSpan(InlineSpan span) {
      if (span is! TextSpan) return null;
      if (span.text == link && span.recognizer != null) return span;
      for (final child in span.children ?? const <InlineSpan>[]) {
        final found = findLinkSpan(child);
        if (found != null) return found;
      }
      return null;
    }

    final richText = tester.widget<RichText>(
      find.byWidgetPredicate(
        (widget) =>
            widget is RichText && widget.text.toPlainText().contains(link),
      ),
    );
    final span = findLinkSpan(richText.text);
    expect(span, isNotNull);
    expect(span!.style?.decoration, TextDecoration.underline);
    expect(span.style?.color, AppColors.primary);

    await tester.ensureVisible(find.byWidget(richText));
    await tester.pump();
    await tester.tapOnText(find.textRange.ofSubstring(link));
    await tester.pump();

    expect(copied, link);
    expect(find.text('Link copied'), findsOneWidget);
  });
}
