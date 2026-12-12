import 'package:sqflite/sqflite.dart';

/// Description of a single searchable data source.
///
/// [SearchSource] defines:
/// - which database and which table to search in,
/// - by which columns,
/// - how to order results,
/// - how to transform a raw DB row into the desired result type [T].
///
/// Thanks to the generic parameter [T], [SearchService] can be used for any
/// result type – foods, activities, custom meals, etc.
class SearchSource<T> {
  /// Database connection to read from.
  final Database database;

  /// Name of the table to search in.
  final String tableName;

  /// Columns to filter by using LIKE or exact equality (OR condition).
  /// Most often `['name']`, or `['ean']` with [exactMatch] enabled.
  final List<String> searchColumns;

  /// When true, filters [searchColumns] using exact equality (`col = ?`)
  /// instead of `LIKE '%query%'`, allowing SQLite to use column indexes.
  final bool exactMatch;

  /// Optional fixed WHERE condition (without parameters) appended
  /// to the search condition using AND.
  ///
  /// Example: `'is_used = 1'`
  final String? additionalWhere;

  /// Result ordering (SQL ORDER BY clause).
  ///
  /// Example: `'is_used DESC, name ASC'`
  final String orderBy;

  /// Maximum number of returned results. Null = unlimited.
  ///
  /// IMPORTANT FOR DEVELOPERS / AGENTS:
  /// Always set a reasonable [limit] (e.g., 50–100) when using [SearchService]
  /// in UI or against large tables. Leaving it `null` on a broad single-letter
  /// query can load tens of thousands of rows into memory at once.
  final int? limit;

  /// Function that transforms a single database row into an object of type [T].
  final T Function(Map<String, dynamic> row) fromRow;

  const SearchSource({
    required this.database,
    required this.tableName,
    required this.searchColumns,
    this.exactMatch = false,
    this.additionalWhere,
    this.orderBy = 'name ASC',
    this.limit,
    required this.fromRow,
  });
}

/// Generic search service capable of searching any number of
/// database sources and aggregating results into a single list.
///
/// ## Usage
///
/// ```dart
/// // 1. Create an instance once (or pass it via DI):
/// final searchService = SearchService();
///
/// // 2. Define sources (always set a reasonable `limit` for UI/large tables):
/// final sources = [
///   SearchSource<FoodSearchResult>(
///     database: await FoodDatabase.instance.database,
///     tableName: 'Food',
///     searchColumns: ['name'],
///     orderBy: 'is_used DESC, name ASC',
///     limit: 50,
///     fromRow: (row) => FoodSearchResult(
///       id: row['id'] as int,
///       name: row['name'] as String,
///       source: FoodSource.catalog,
///       kcalPer100: (row['kcal_per_100'] as num).toDouble(),
///       proteinPer100: (row['protein_g'] as num).toDouble(),
///       carbsPer100: (row['carbs_g'] as num).toDouble(),
///       fatPer100: (row['fat_g'] as num).toDouble(),
///       unit: row['unit'] as String? ?? 'g',
///       ean: row['ean'] as String? ?? '',
///     ),
///   ),
/// ];
///
/// // 3. Run the search:
/// final results = await searchService.search<FoodSearchResult>('jablko', sources);
/// ```
class SearchService {
  static const Map<String, String> _diacriticMap = {
    'á': 'a',
    'à': 'a',
    'â': 'a',
    'ä': 'a',
    'ã': 'a',
    'å': 'a',
    'č': 'c',
    'ć': 'c',
    'ç': 'c',
    'ď': 'd',
    'é': 'e',
    'ě': 'e',
    'è': 'e',
    'ê': 'e',
    'ë': 'e',
    'í': 'i',
    'ì': 'i',
    'î': 'i',
    'ï': 'i',
    'ĺ': 'l',
    'ľ': 'l',
    'ł': 'l',
    'ň': 'n',
    'ń': 'n',
    'ñ': 'n',
    'ó': 'o',
    'ò': 'o',
    'ô': 'o',
    'ö': 'o',
    'õ': 'o',
    'ø': 'o',
    'ő': 'o',
    'ř': 'r',
    'ŕ': 'r',
    'š': 's',
    'ś': 's',
    'ť': 't',
    'ú': 'u',
    'ů': 'u',
    'ù': 'u',
    'û': 'u',
    'ü': 'u',
    'ű': 'u',
    'ý': 'y',
    'ÿ': 'y',
    'ž': 'z',
    'ź': 'z',
    'ż': 'z',
  };

  static final RegExp _punctuationPattern =
      RegExp(r'[^\p{L}\p{N}\s]+', unicode: true);
  static final RegExp _whitespacePattern = RegExp(r'\s+');

  /// Normalizes [text] for accent-, punctuation-, and case-insensitive search.
  static String normalizeText(String text) {
    final lower = text.toLowerCase();
    final buffer = StringBuffer();
    for (final rune in lower.runes) {
      final char = String.fromCharCode(rune);
      if (char == 'ß') {
        buffer.write('ss');
      } else {
        buffer.write(_diacriticMap[char] ?? char);
      }
    }
    return buffer
        .toString()
        .replaceAll(_punctuationPattern, ' ')
        .replaceAll(_whitespacePattern, ' ')
        .trim();
  }

  /// Returns match priority for [candidates] against [query]:
  /// `0` = starts with query, `1` = word starts with query,
  /// `2` = contains query elsewhere, `3` = matches ignoring spaces, `-1` = no match.
  static int matchRank(Iterable<String> candidates, String query) {
    final trimmedRaw = query.trim().toLowerCase();
    if (trimmedRaw.isEmpty) return 0;

    final normalizedQuery = normalizeText(trimmedRaw);
    if (normalizedQuery.isEmpty) {
      for (final raw in candidates) {
        final lower = raw.toLowerCase();
        if (lower.startsWith(trimmedRaw)) return 0;
        if (lower.contains(trimmedRaw)) return 2;
      }
      return -1;
    }

    final compactQuery = normalizedQuery.replaceAll(' ', '');
    int bestRank = -1;

    void updateBest(int rank) {
      if (bestRank == -1 || rank < bestRank) {
        bestRank = rank;
      }
    }

    for (final raw in candidates) {
      final normalized = normalizeText(raw);
      if (normalized.isEmpty) continue;

      if (normalized.startsWith(normalizedQuery)) {
        return 0;
      }
      if (normalized.contains(' $normalizedQuery')) {
        updateBest(1);
      } else if (normalized.contains(normalizedQuery)) {
        updateBest(2);
      } else if (!normalizedQuery.contains(' ')) {
        final compact = normalized.replaceAll(' ', '');
        if (compact.startsWith(compactQuery)) {
          updateBest(1);
        } else if (compact.contains(compactQuery)) {
          updateBest(3);
        }
      }
    }

    return bestRank;
  }

  /// Searches [query] across all given [sources] and returns an aggregated list
  /// of results of type [T].
  ///
  /// - If [query] is an empty string or whitespace, returns all records
  ///   (according to each source's [limit] and the overall [limit]).
  /// - When [query] is non-empty (and [SearchSource.exactMatch] is false),
  ///   matching is case-, punctuation-, and diacritic-insensitive, and prefix
  ///   matches are ordered before substring matches across sources.
  Future<List<T>> search<T>(
    String query,
    List<SearchSource<T>> sources, {
    int? limit,
  }) async {
    if (limit != null && limit <= 0) return [];
    final trimmed = query.trim();

    if (trimmed.isEmpty) {
      final results = <T>[];
      for (final source in sources) {
        final remaining = limit != null ? limit - results.length : null;
        if (remaining != null && remaining <= 0) break;

        final effectiveLimit = _minLimit(source.limit, remaining);
        if (effectiveLimit != null && effectiveLimit <= 0) continue;

        final rows = await _querySourceRows(
          trimmed,
          source,
          limitOverride: effectiveLimit,
        );
        results.addAll(rows.map((entry) => source.fromRow(entry.row)));
      }
      return results;
    }

    final rankedItems = <({T item, int rank, int sourceIndex, int rowIndex})>[];
    for (int sourceIndex = 0; sourceIndex < sources.length; sourceIndex++) {
      final source = sources[sourceIndex];
      final effectiveLimit = _minLimit(source.limit, limit);
      if (effectiveLimit != null && effectiveLimit <= 0) continue;

      final rows = await _querySourceRows(
        trimmed,
        source,
        limitOverride: effectiveLimit,
      );
      for (int rowIndex = 0; rowIndex < rows.length; rowIndex++) {
        rankedItems.add((
          item: source.fromRow(rows[rowIndex].row),
          rank: rows[rowIndex].rank,
          sourceIndex: sourceIndex,
          rowIndex: rowIndex,
        ));
      }
    }

    rankedItems.sort((a, b) {
      final rankCmp = a.rank.compareTo(b.rank);
      if (rankCmp != 0) return rankCmp;
      final srcCmp = a.sourceIndex.compareTo(b.sourceIndex);
      if (srcCmp != 0) return srcCmp;
      return a.rowIndex.compareTo(b.rowIndex);
    });

    final capped =
        limit != null && rankedItems.length > limit
            ? rankedItems.take(limit)
            : rankedItems;
    return capped.map((entry) => entry.item).toList();
  }

  /// Searches in a single specific source.
  Future<List<T>> searchSingle<T>(
    String query,
    SearchSource<T> source,
  ) async {
    if (source.limit != null && source.limit! <= 0) return [];
    final trimmed = query.trim();
    final rows = await _querySourceRows(trimmed, source);
    return rows.map((entry) => source.fromRow(entry.row)).toList();
  }

  // ---------------------------------------------------------------------------
  // Internal methods
  // ---------------------------------------------------------------------------

  static int? _minLimit(int? a, int? b) {
    if (a == null) return b;
    if (b == null) return a;
    return a < b ? a : b;
  }

  Future<List<({Map<String, dynamic> row, int rank})>> _querySourceRows<T>(
    String trimmedQuery,
    SearchSource<T> source, {
    int? limitOverride,
  }) async {
    final whereParts = <String>[];
    final whereArgs = <dynamic>[];
    final useSqlExact = trimmedQuery.isNotEmpty && source.exactMatch;

    if (useSqlExact) {
      final conditions =
          source.searchColumns.map((col) => '$col = ?').join(' OR ');
      whereParts.add('($conditions)');
      for (var _ in source.searchColumns) {
        whereArgs.add(trimmedQuery);
      }
    }

    if (source.additionalWhere != null &&
        source.additionalWhere!.isNotEmpty) {
      whereParts.add('(${source.additionalWhere})');
    }

    final whereClause =
        whereParts.isNotEmpty ? whereParts.join(' AND ') : null;
    final effectiveLimit = limitOverride ?? source.limit;

    final rawRows = await source.database.query(
      source.tableName,
      where: whereClause,
      whereArgs: whereArgs.isNotEmpty ? whereArgs : null,
      orderBy: source.orderBy,
      limit: (trimmedQuery.isEmpty || useSqlExact) ? effectiveLimit : null,
    );

    if (trimmedQuery.isEmpty || useSqlExact) {
      return rawRows.map((row) => (row: row, rank: 0)).toList();
    }

    final matched = <({Map<String, dynamic> row, int rank, int index})>[];
    for (int i = 0; i < rawRows.length; i++) {
      final row = rawRows[i];
      final values = source.searchColumns
          .map((col) => row[col]?.toString() ?? '')
          .where((v) => v.isNotEmpty);
      final rank = matchRank(values, trimmedQuery);
      if (rank >= 0) {
        matched.add((row: row, rank: rank, index: i));
      }
    }

    matched.sort((a, b) {
      final rankCmp = a.rank.compareTo(b.rank);
      if (rankCmp != 0) return rankCmp;
      return a.index.compareTo(b.index);
    });

    final capped =
        effectiveLimit != null && matched.length > effectiveLimit
            ? matched.take(effectiveLimit)
            : matched;
    return capped.map((entry) => (row: entry.row, rank: entry.rank)).toList();
  }
}
