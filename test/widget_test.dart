import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sun_reader/core/platform/local_network_channel.dart';
import 'package:sun_reader/core/theme/sun_reader_theme.dart';
import 'package:sun_reader/features/landing/quire_landing_page.dart';
import 'package:sun_reader/features/library/data/book_metadata_extractor.dart';
import 'package:sun_reader/features/library/domain/book.dart';
import 'package:sun_reader/features/library/presentation/library_controller.dart';
import 'package:sun_reader/features/opds/data/opds_client.dart';
import 'package:sun_reader/features/reader/data/tts_audio_handler.dart';
import 'package:sun_reader/features/reader/domain/annotation.dart';
import 'package:sun_reader/features/reader/domain/locator.dart';
import 'package:sun_reader/features/reader/domain/reader_engine.dart';
import 'package:sun_reader/features/reader/domain/reader_preferences.dart';
import 'package:sun_reader/features/reader/domain/tts_controller.dart';
import 'package:sun_reader/features/reader/domain/typography_profile.dart';
import 'package:sun_reader/features/reader/presentation/reader_shell_screen.dart';
import 'package:sun_reader/features/sync/domain/sync_payload.dart';

void main() {
  test('ReaderLocator preserves CFI and progression across JSON round-trip', () {
    final now = DateTime.utc(2026, 12, 31);
    final locator = ReaderLocator(
      href: 'chapter1.xhtml',
      mediaType: 'application/xhtml+xml',
      progression: 0.42,
      totalProgression: 0.15,
      cfi: '/6/4[chap01]!/4/2/1:0',
      updatedAt: now,
    );

    final restored = ReaderLocator.fromJson(locator.toJson());
    expect(restored.href, 'chapter1.xhtml');
    expect(restored.cfi, '/6/4[chap01]!/4/2/1:0');
    expect(restored.totalProgression, 0.15);
    expect(restored.updatedAt, now);

    final rawRestored = ReaderLocator.fromJson({
      'href': 'chapter2.xhtml',
      'type': 'application/xhtml+xml',
      'locations': {'progression': 0.5, 'cssSelector': '#p12'},
      'updatedAt': now.toIso8601String(),
    });
    expect(
      (rawRestored.toJson()['locations'] as Map<String, dynamic>)['cssSelector'],
      '#p12',
    );
  });

  test('TypographyProfile forces !important overrides when enabled', () {
    const profile = TypographyProfile(
      id: 'default',
      name: 'Serif Override',
      fontFamily: 'Literata',
      overridePublisherStyles: true,
    );

    final css = profile.buildUserCss();
    expect(css, contains('font-family: "Literata", sans-serif !important;'));
    expect(css, contains('hyphens: auto !important;'));
  });

  test('BookMetadataExtractor parses EPUB OPF title, author, series, and cover', () {
    final archive = Archive();
    const containerXml = '''
<?xml version="1.0"?>
<container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
  <rootfiles>
    <rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/>
  </rootfiles>
</container>
''';
    const opfXml = '''
<?xml version="1.0"?>
<package xmlns="http://www.idpf.org/2007/opf" version="2.0">
  <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
    <dc:title>The Book of Sun</dc:title>
    <dc:creator>Gene Wolfe</dc:creator>
    <meta name="calibre:series" content="Book of the New Sun"/>
    <meta name="calibre:series_index" content="2"/>
  </metadata>
  <manifest>
    <item id="cover" href="images/cover.png" media-type="image/png" properties="cover-image"/>
  </manifest>
</package>
''';
    final fakePng = [137, 80, 78, 71];
    archive.addFile(ArchiveFile('META-INF/container.xml', containerXml.length, utf8.encode(containerXml)));
    archive.addFile(ArchiveFile('OEBPS/content.opf', opfXml.length, utf8.encode(opfXml)));
    archive.addFile(ArchiveFile('OEBPS/images/cover.png', fakePng.length, fakePng));

    final meta = BookMetadataExtractor.extractEpubMetadataFromArchive(
      archive,
      fallbackTitle: 'fallback',
    );
    expect(meta.title, 'The Book of Sun');
    expect(meta.authors, 'Gene Wolfe');
    expect(meta.series, 'Book of the New Sun');
    expect(meta.seriesIndex, 2.0);
    expect(meta.coverExt, '.png');
    expect(meta.coverBytes, fakePng);
  });

  test('groupBooks groups by series in index order and puts standalones last', () {
    final now = DateTime.utc(2026, 12, 31);
    final books = [
      Book(
        id: 'b2',
        title: 'Book Two',
        authors: 'Author A',
        series: 'Saga',
        seriesIndex: 2,
        format: BookFormat.epub,
        filePath: 'b2.epub',
        addedAt: now,
      ),
      Book(
        id: 'solo',
        title: 'Solo',
        authors: 'Author B',
        format: BookFormat.epub,
        filePath: 'solo.epub',
        addedAt: now,
      ),
      Book(
        id: 'b1',
        title: 'Book One',
        authors: 'Author A',
        series: 'Saga',
        seriesIndex: 1,
        format: BookFormat.epub,
        filePath: 'b1.epub',
        addedAt: now,
      ),
    ];

    final bySeries = groupBooks(books, LibraryGroupMode.series);
    expect(bySeries.map((g) => g.label), ['Saga', 'Standalone Volumes']);
    expect(bySeries.first.books.map((b) => b.id), ['b1', 'b2']);
    expect(bySeries.first.averageProgression, 0.0);

    final byAuthor = groupBooks(books, LibraryGroupMode.author);
    expect(byAuthor.map((g) => g.label), ['Author A', 'Author B']);
    expect(byAuthor.first.books.length, 2);
  });

  test('TypographyProfile regex cleanup and JSON serialization round-trip', () {
    const profile = TypographyProfile(
      id: 'p1',
      name: 'Clean Serif',
      fontFamily: 'Literata',
      fontSizePt: 20,
      scrollMode: true,
      regexRules: [
        RegexCleanupRule(pattern: r'\s*\[Watermark\]', replacement: ''),
      ],
    );

    final restored = TypographyProfile.fromJson(profile.toJson());
    expect(restored.fontFamily, 'Literata');
    expect(restored.scrollMode, isTrue);
    expect(
      restored.applyRegexCleanup('Chapter One [Watermark]'),
      'Chapter One',
    );
  });

  test('ReaderPreferences round-trips tap zones and filter state', () {
    const prefs = ReaderPreferences(
      themeMode: ReaderThemeMode.sepia,
      pageTurnAnimation: PageTurnAnimation.slide,
      hardwareAccelerationEnabled: false,
      warmFilterEnabled: true,
      warmFilterOpacity: 0.35,
      pdfInvertColors: true,
      pdfZoomLock: true,
    );

    final restored = ReaderPreferences.fromJson(prefs.toJson());
    expect(restored.themeMode, ReaderThemeMode.sepia);
    expect(restored.pageTurnAnimation, PageTurnAnimation.slide);
    expect(restored.hardwareAccelerationEnabled, isFalse);
    expect(restored.warmFilterEnabled, isTrue);
    expect(restored.warmFilterOpacity, 0.35);
    expect(restored.pdfInvertColors, isTrue);
    expect(restored.pdfZoomLock, isTrue);
    expect(restored.tapZoneGrid.length, 9);
  });

  test('SunTtsAudioHandler splits long text into clean sentences', () {
    final sentences = SunTtsAudioHandler.splitSentences(
      'First sentence.  Second sentence!\nThird question? Final part',
    );
    expect(sentences, [
      'First sentence.',
      'Second sentence!',
      'Third question?',
      'Final part',
    ]);
    const cfg = TtsConfig(rate: 1.25, pitch: 1.1);
    expect(cfg.copyWith(rate: 1.5).rate, 1.5);
  });

  test('OpdsClient parses Atom XML feed with covers, acquisition, and next links', () {
    const atom = '''
<?xml version="1.0" encoding="utf-8"?>
<feed xmlns="http://www.w3.org/2005/Atom">
  <title>Calibre Library</title>
  <link rel="next" href="/opds/page/2" type="application/atom+xml"/>
  <link rel="search" href="/opds/search?query={searchTerms}" type="application/atom+xml"/>
  <entry>
    <id>urn:uuid:1</id>
    <title>Dune</title>
    <author><name>Frank Herbert</name></author>
    <link rel="http://opds-spec.org/image" href="/covers/1.jpg" type="image/jpeg"/>
    <link rel="http://opds-spec.org/acquisition" href="/get/epub/1" type="application/epub+zip"/>
  </entry>
</feed>
''';
    final feed = OpdsClient.parseAtomXml(Uri.parse('http://10.0.2.2:8080/opds'), atom);
    expect(feed.title, 'Calibre Library');
    expect(feed.nextPageHref, 'http://10.0.2.2:8080/opds/page/2');
    expect(feed.searchTemplateHref, 'http://10.0.2.2:8080/opds/search?query={searchTerms}');
    expect(feed.entries.length, 1);
    expect(feed.entries.first.title, 'Dune');
    expect(feed.entries.first.authors, ['Frank Herbert']);
    expect(feed.entries.first.coverHref, 'http://10.0.2.2:8080/covers/1.jpg');
    expect(feed.entries.first.links.first.shortFormatLabel, 'EPUB');
    expect(
      OpdsClient.normalizeFeedUri('192.168.0.2:8080/opds').toString(),
      'http://192.168.0.2:8080/opds',
    );
    expect(
      OpdsClient.normalizeFeedUri('192.168.0.2:8080').toString(),
      'http://192.168.0.2:8080',
    );
    expect(LocalNetworkChannel.isLocalNetworkHost('192.168.0.2'), isTrue);
    expect(LocalNetworkChannel.isLocalNetworkHost('10.0.2.2'), isTrue);
    expect(LocalNetworkChannel.isLocalNetworkHost('calibre.local'), isTrue);
    expect(LocalNetworkChannel.isLocalNetworkHost('standardebooks.org'), isFalse);
  });

  test('BookSyncPayload.merge applies LWW progress and respects tombstones', () {
    final t1 = DateTime.utc(2027, 1, 1, 10);
    final t2 = DateTime.utc(2027, 1, 1, 11);
    final locOld = ReaderLocator(
      href: 'ch1.xhtml',
      mediaType: 'application/xhtml+xml',
      totalProgression: 0.2,
      updatedAt: t1,
    );
    final locNew = ReaderLocator(
      href: 'ch4.xhtml',
      mediaType: 'application/xhtml+xml',
      totalProgression: 0.65,
      updatedAt: t2,
    );

    final local = BookSyncPayload(
      bookId: 'book1',
      updatedAt: t1,
      progress: locOld,
      annotations: [
        ReaderAnnotation(
          id: 'hl1',
          bookId: 'book1',
          kind: AnnotationKind.highlight,
          locator: locOld,
          createdAt: t1,
          updatedAt: t1,
        ),
      ],
    );

    final remote = BookSyncPayload(
      bookId: 'book1',
      updatedAt: t2,
      progress: locNew,
      annotations: [
        ReaderAnnotation(
          id: 'hl1',
          bookId: 'book1',
          kind: AnnotationKind.highlight,
          locator: locOld,
          createdAt: t1,
          updatedAt: t2,
          deletedAt: t2,
        ),
      ],
    );

    final merged = BookSyncPayload.merge(local, remote);
    expect(merged.progress?.totalProgression, 0.65);
    expect(merged.annotations.single.isDeleted, isTrue);

    final roundTrip = BookSyncPayload.fromJson(merged.toJson());
    expect(roundTrip.progress?.href, 'ch4.xhtml');
    expect(roundTrip.annotations.single.deletedAt, t2);
  });

  test('SunReaderTheme syncs Paper, Night, and E-Ink tokens cleanly', () {
    final paperTheme = SunReaderTheme.fromPreferences(
      const ReaderPreferences(themeMode: ReaderThemeMode.paper),
    );
    final paperPalette = paperTheme.extension<SunPalette>()!;
    expect(paperPalette.canvasWarm, const Color(0xFFF8F4EC));
    expect(paperPalette.surfaceElevated, const Color(0xFFEFE9DC));
    expect(paperPalette.surfacePaperWhite, const Color(0xFFFCF9F4));
    expect(paperPalette.ink, const Color(0xFF211D19));
    expect(paperPalette.accent, const Color(0xFFA84426));
    expect(paperPalette.isEInk, isFalse);

    final nightTheme = SunReaderTheme.fromPreferences(
      const ReaderPreferences(themeMode: ReaderThemeMode.night),
    );
    final nightPalette = nightTheme.extension<SunPalette>()!;
    expect(nightPalette.canvasWarm, const Color(0xFF171614));
    expect(nightPalette.ink, const Color(0xFFD1CCC4));

    final eInkTheme = SunReaderTheme.fromPreferences(
      const ReaderPreferences(eInkMode: true),
    );
    final eInkPalette = eInkTheme.extension<SunPalette>()!;
    expect(eInkPalette.isEInk, isTrue);
    expect(eInkPalette.canvasWarm, Colors.white);
    expect(eInkPalette.ink, Colors.black);
  });

  test('resolveChapterTitle reads locator title or falls back to TOC href', () {
    final now = DateTime.utc(2027, 1, 1);
    const toc = [
      TocEntry(
        title: 'Part I',
        href: 'part1.xhtml',
        children: [TocEntry(title: 'Chapter One', href: 'ch1.xhtml#start')],
      ),
    ];

    final byTitle = ReaderLocator(
      href: 'ch2.xhtml',
      mediaType: 'application/xhtml+xml',
      title: 'Chapter Two',
      updatedAt: now,
    );
    expect(resolveChapterTitle(byTitle, toc, bookTitle: 'Dune'), 'Chapter Two');

    final byHref = ReaderLocator(
      href: 'ch1.xhtml#p4',
      mediaType: 'application/xhtml+xml',
      updatedAt: now,
    );
    expect(resolveChapterTitle(byHref, toc, bookTitle: 'Dune'), 'Chapter One');
  });

  testWidgets(
      'QuireLandingApp switches themes, turns pages, and opens legal pages', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(const QuireLandingApp());
    await tester.pump();

    expect(find.text('Quire'), findsOneWidget);
    expect(find.text('A calm place for books that belong to you.'), findsOneWidget);
    expect(find.textContaining('(1/3)'), findsOneWidget);

    await tester.tap(find.text('E-Ink'));
    await tester.pump();
    await tester.tap(find.text('Next'));
    await tester.pump();

    expect(find.textContaining('(2/3)'), findsOneWidget);

    await tester.tap(find.text('Privacy'));
    await tester.pump();
    expect(find.text('Privacy Policy'), findsNWidgets(2));
    expect(find.text('No Analytics, Ads, or Accounts'), findsOneWidget);

    await tester.tap(find.text('Terms'));
    await tester.pump();
    expect(find.text('Terms & Conditions'), findsNWidgets(2));
    expect(find.text('User Content & Copyright Responsibility'), findsOneWidget);

    await tester.tap(find.text('Back to Quire'));
    await tester.pump();
    expect(find.text('A calm place for books that belong to you.'), findsOneWidget);
  });
}
