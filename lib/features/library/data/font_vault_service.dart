import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import '../../../core/errors/app_exception.dart';
import '../../../core/storage/file_vault.dart';

class CustomFontEntry {
  const CustomFontEntry({required this.familyName, required this.file});

  final String familyName;
  final File file;
}

class GoogleFontSuggestion {
  const GoogleFontSuggestion(this.family, this.category);

  final String family;
  final String category;
}

/// Manages sideloaded `.ttf`/`.otf` fonts and keyless Google Fonts downloads.
class FontVaultService {
  FontVaultService(this._vault, {http.Client? httpClient})
      : _http = httpClient ?? http.Client();

  final FileVault _vault;
  final http.Client _http;
  final Set<String> _loadedFamilies = {};

  static const curatedGoogleFonts = [
    GoogleFontSuggestion('Literata', 'Editorial Serif'),
    GoogleFontSuggestion('Crimson Pro', 'Book Serif'),
    GoogleFontSuggestion('EB Garamond', 'Classic Garamond'),
    GoogleFontSuggestion('Lora', 'Contemporary Serif'),
    GoogleFontSuggestion('Merriweather', 'Screen Serif'),
    GoogleFontSuggestion('Newsreader', 'Long-form Serif'),
    GoogleFontSuggestion('Spectral', 'Display & Body Serif'),
    GoogleFontSuggestion('Libre Baskerville', 'High-Contrast Serif'),
    GoogleFontSuggestion('Source Serif 4', 'Archival Serif'),
    GoogleFontSuggestion('Cormorant Garamond', 'Fine Serif'),
    GoogleFontSuggestion('Bitter', 'Slab Serif'),
    GoogleFontSuggestion('Atkinson Hyperlegible', 'Low-Vision Sans'),
    GoogleFontSuggestion('Lexend', 'Reading Fluency Sans'),
    GoogleFontSuggestion('Inter', 'Clean UI Sans'),
  ];

  Future<List<CustomFontEntry>> listAndRegisterFonts() async {
    final files = await _vault.listCustomFonts();
    final entries = <CustomFontEntry>[];
    for (final file in files) {
      final family = p.basenameWithoutExtension(file.path);
      if (_loadedFamilies.add(family)) {
        final loader = FontLoader(family)
          ..addFont(file.readAsBytes().then((b) => ByteData.sublistView(b)));
        await loader.load();
      }
      entries.add(CustomFontEntry(familyName: family, file: file));
    }
    entries.sort((a, b) => a.familyName.compareTo(b.familyName));
    return entries;
  }

  Future<List<CustomFontEntry>> pickAndImportFonts() async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['ttf', 'otf'],
    );
    for (final item in picked) {
      final path = item.path;
      if (path != null) await _vault.importFont(File(path));
    }
    return listAndRegisterFonts();
  }

  /// Fetches a `.ttf` directly from Google Fonts CSS2 without any API key or account.
  Future<List<CustomFontEntry>> installFromGoogleFonts(String familyName) async {
    final cleanName = familyName.trim();
    if (cleanName.isEmpty) {
      throw const StorageException('Enter a Google Font family name.');
    }

    final cssUri = Uri.https('fonts.googleapis.com', '/css2', {
      'family': '$cleanName:wght@400',
      'display': 'swap',
    });

    // Non-browser User-Agent prompts Google Fonts CSS2 to return direct .ttf URLs.
    final cssRes = await _http.get(
      cssUri,
      headers: const {'User-Agent': 'Dart/3.14 (dart:io)'},
    );
    if (cssRes.statusCode >= 400) {
      throw StorageException(
        'Could not find "$cleanName" on Google Fonts (HTTP ${cssRes.statusCode}).',
      );
    }

    final match = RegExp(r'url\((https://[^)]+\.ttf)\)').firstMatch(cssRes.body);
    final ttfUrl = match?.group(1);
    if (ttfUrl == null) {
      throw StorageException('No downloadable .ttf found for "$cleanName".');
    }

    final fontRes = await _http.get(Uri.parse(ttfUrl));
    if (fontRes.statusCode >= 400 || fontRes.bodyBytes.isEmpty) {
      throw StorageException('Failed to download "$cleanName" font file.');
    }

    await _vault.saveFontBytes(cleanName, fontRes.bodyBytes, ext: '.ttf');
    _loadedFamilies.remove(cleanName);
    return listAndRegisterFonts();
  }

  Future<List<CustomFontEntry>> deleteFont(CustomFontEntry entry) async {
    await _vault.deleteFont(entry.file);
    _loadedFamilies.remove(entry.familyName);
    return listAndRegisterFonts();
  }
}
