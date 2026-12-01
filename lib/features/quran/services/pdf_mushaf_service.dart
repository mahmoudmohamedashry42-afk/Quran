import 'package:flutter/foundation.dart';
import 'package:pdfx/pdfx.dart';

/// Service responsible for opening and rendering authentic Mushaf pages
/// directly from [assets/quran/Holy-Quran-Mushaf.pdf].
class PdfMushafService {
  PdfMushafService._();

  static final PdfMushafService instance = PdfMushafService._();

  static const String defaultPdfAssetPath = 'assets/quran/Holy-Quran-Mushaf.pdf';

  PdfDocument? _document;
  Future<PdfDocument?>? _inFlightLoad;
  final Map<int, Uint8List> _pageImageCache = {};

  bool get isLoaded => _document != null;
  int get pageCount => _document?.pagesCount ?? 604;

  Future<PdfDocument?> loadDocument({String path = defaultPdfAssetPath}) async {
    if (_document != null) return _document;
    if (_inFlightLoad != null) return _inFlightLoad;

    _inFlightLoad = _openPdfDocument(path);
    try {
      _document = await _inFlightLoad;
    } catch (e) {
      if (kDebugMode) {
        print('Error loading Mushaf PDF asset ($path): $e');
      }
      _document = null;
    } finally {
      _inFlightLoad = null;
    }
    return _document;
  }

  Future<PdfDocument?> _openPdfDocument(String path) async {
    return await PdfDocument.openAsset(path);
  }

  /// Renders Mushaf page [pageNumber] (1..604) as PNG image bytes.
  Future<Uint8List?> renderPageImage(
    int pageNumber, {
    double scale = 2.0,
  }) async {
    final clamped = pageNumber.clamp(1, 604);
    if (_pageImageCache.containsKey(clamped)) {
      return _pageImageCache[clamped]!;
    }

    final doc = await loadDocument();
    if (doc == null) return null;

    final targetPage = clamped.clamp(1, doc.pagesCount);
    try {
      final page = await doc.getPage(targetPage);
      final pageImage = await page.render(
        width: page.width * scale,
        height: page.height * scale,
        format: PdfPageImageFormat.png,
      );
      await page.close();

      if (pageImage != null) {
        _pageImageCache[clamped] = pageImage.bytes;
        return pageImage.bytes;
      }
    } catch (e) {
      if (kDebugMode) {
        print('Error rendering PDF page $pageNumber: $e');
      }
    }
    return null;
  }

  void clearCache() {
    _pageImageCache.clear();
  }

  Future<void> dispose() async {
    clearCache();
    await _document?.close();
    _document = null;
  }
}
