import 'package:flutter/material.dart';
import '../models/bookmark.dart';
import '../models/surah.dart';
import '../services/quran_data_service.dart';

class BookmarksScreen extends StatelessWidget {
  final List<QuranBookmark> bookmarks;
  final void Function(Surah surah, {int? verseNumber, int? pageNumber})
      onBookmarkClick;
  final ValueChanged<QuranBookmark>? onRemoveBookmark;

  const BookmarksScreen({
    super.key,
    required this.bookmarks,
    required this.onBookmarkClick,
    this.onRemoveBookmark,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (bookmarks.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.bookmark_border,
                size: 64,
                color: theme.colorScheme.secondary,
              ),
              const SizedBox(height: 16),
              Text(
                "لا توجد علامات محفوظة حتى الآن",
                style: TextStyle(
                  fontSize: 16,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                "اضغط على أيقونة النجمة ⭐ أو احفظ أي آية أثناء القراءة للرجوع إليها سريعاً",
                style: TextStyle(
                  fontSize: 13,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: bookmarks.length,
      separatorBuilder: (context, index) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final bookmark = bookmarks[index];
        final surah = QuranDataService.instance.getSurahByNumber(
          bookmark.surahNumber,
        );
        final title = bookmark.isVerseBookmark
            ? "سورة ${bookmark.surahNameArabic} • آية ${bookmark.verseNumber}"
            : "سورة ${bookmark.surahNameArabic}";
        final subtitle = bookmark.verseSnippet != null &&
                bookmark.verseSnippet!.isNotEmpty
            ? "${bookmark.verseSnippet} (صفحة ${bookmark.pageNumber})"
            : "صفحة ${bookmark.pageNumber}";

        return Material(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(12),
          child: ListTile(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            leading: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: bookmark.isVerseBookmark
                    ? theme.colorScheme.primary
                    : theme.colorScheme.secondary,
                borderRadius: BorderRadius.circular(10),
              ),
              alignment: Alignment.center,
              child: Text(
                bookmark.surahNumber.toString(),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            title: Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text(
              subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: onRemoveBookmark != null
                ? IconButton(
                    icon: const Icon(Icons.delete_outline, color: Colors.amber),
                    tooltip: "حذف العلامة",
                    onPressed: () => onRemoveBookmark!(bookmark),
                  )
                : const Icon(Icons.bookmark, color: Colors.amber),
            onTap: surah == null
                ? null
                : () => onBookmarkClick(
                      surah,
                      verseNumber: bookmark.verseNumber,
                      pageNumber: bookmark.pageNumber,
                    ),
          ),
        );
      },
    );
  }
}
