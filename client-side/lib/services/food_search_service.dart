import '../database/food_database.dart';
import '../database/user_database.dart';
import '../models/in_memory/food_search_result.dart';
import 'search_service.dart';

/// Specialized search service for foods.
///
/// Combines results from:
/// - [FoodDatabase] (food.db → Food table) – catalog foods
/// - [UserDatabase] (app.db → CustomFood table) – user's custom foods
///
/// Internally uses the generic [SearchService], so filtering and sorting logic
/// can be easily extended or overridden.
///
/// ## Usage example
///
/// ```dart
/// final service = FoodSearchService();
///
/// // Search "jablk" in both databases at once (always pass `limit` in UI!):
/// final results = await service.searchByName('jablk', limit: 50);
///
/// // Search only in custom foods:
/// final custom = await service.searchCustomFoods('tyčinka', limit: 50);
///
/// // Search by EAN (prepared for future scanner):
/// final byEan = await service.searchByEan('8590000000012');
/// ```
class FoodSearchService {
  final SearchService _searchService;
  final FoodDatabase _foodDb;
  final UserDatabase _userDb;

  FoodSearchService({
    SearchService? searchService,
    FoodDatabase? foodDatabase,
    UserDatabase? userDatabase,
  })  : _searchService = searchService ?? SearchService(),
        _foodDb = foodDatabase ?? FoodDatabase.instance,
        _userDb = userDatabase ?? UserDatabase.instance;

  // ---------------------------------------------------------------------------
  // Public API
  // ---------------------------------------------------------------------------

  /// Searches [query] in catalog foods, custom foods, and custom meals at once.
  ///
  /// Custom foods and custom meals are sorted before catalog foods.
  /// If [query] is empty, returns all records (respecting [limit]).
  ///
  /// IMPORTANT FOR DEVELOPERS / AGENTS:
  /// Always pass a [limit] (e.g., `limit: 50`) when calling this from a UI
  /// screen so broad queries (like `"a"`) don't load the entire food catalog
  /// into memory.
  Future<List<FoodSearchResult>> searchByName(
    String query, {
    int? limit,
  }) async {
    if (limit != null && limit <= 0) return [];
    final sources = await _buildNameSources(limit: limit, includeMeals: true);
    return _searchService.search<FoodSearchResult>(
      query,
      sources,
      limit: limit,
    );
  }

  /// Searches [query] only in catalog and custom foods (excluding recipes).
  Future<List<FoodSearchResult>> searchIngredients(
    String query, {
    int? limit,
  }) async {
    if (limit != null && limit <= 0) return [];
    final sources = await _buildNameSources(limit: limit, includeMeals: false);
    return _searchService.search<FoodSearchResult>(
      query,
      sources,
      limit: limit,
    );
  }

  /// Searches only in catalog (food.db → Food).
  Future<List<FoodSearchResult>> searchCatalogFoods(
    String query, {
    int? limit,
  }) async {
    final source = await _buildCatalogSource(limit: limit);
    return _searchService.searchSingle<FoodSearchResult>(query, source);
  }

  /// Searches only in custom foods (app.db → CustomFood).
  Future<List<FoodSearchResult>> searchCustomFoods(
    String query, {
    int? limit,
  }) async {
    final source = await _buildCustomSource(limit: limit);
    return _searchService.searchSingle<FoodSearchResult>(query, source);
  }

  /// Searches only in custom recipes/meals (app.db → CustomMeal).
  Future<List<FoodSearchResult>> searchCustomMeals(
    String query, {
    int? limit,
  }) async {
    final source = await _buildCustomMealSource(limit: limit);
    if (source == null) return [];
    return _searchService.searchSingle<FoodSearchResult>(query, source);
  }

  /// Searches by EAN code in both databases (prepared for EAN scanner).
  ///
  /// Returns an empty list if no food has a matching EAN.
  Future<List<FoodSearchResult>> searchByEan(String ean) async {
    if (ean.trim().isEmpty) return [];
    final sources = await _buildEanSources();
    return _searchService.search<FoodSearchResult>(ean.trim(), sources);
  }

  // ---------------------------------------------------------------------------
  // Factories for SearchSource
  // ---------------------------------------------------------------------------

  static FoodSearchResult _rowToResult(
    Map<String, dynamic> row,
    FoodSource source,
  ) {
    return FoodSearchResult(
      id: row['id'] as int,
      name: row['name'] as String,
      source: source,
      kcalPer100: (row['kcal_per_100'] as num).toDouble(),
      proteinPer100: (row['protein_g'] as num).toDouble(),
      carbsPer100: (row['carbs_g'] as num).toDouble(),
      fatPer100: (row['fat_g'] as num).toDouble(),
      sugarsPer100: (row['sugars_g'] as num?)?.toDouble(),
      saturatedFatPer100: (row['saturated_fat_g'] as num?)?.toDouble(),
      fibersPer100: (row['fibers_g'] as num?)?.toDouble(),
      saltPer100: (row['salt_g'] as num?)?.toDouble(),
      unit: (row['unit'] as String?) ?? 'g',
      ean: (row['ean'] as String?) ?? '',
      isActive: (row['is_active'] as int? ?? 1) == 1,
    );
  }

  Future<SearchSource<FoodSearchResult>> _buildCatalogSource({
    int? limit,
  }) async {
    final db = await _foodDb.database;
    return SearchSource<FoodSearchResult>(
      database: db,
      tableName: 'Food',
      searchColumns: const ['name', 'ean'],
      additionalWhere: 'is_active = 1',
      orderBy: 'is_used DESC, name ASC',
      limit: limit,
      fromRow: (row) => _rowToResult(row, FoodSource.catalog),
    );
  }

  Future<SearchSource<FoodSearchResult>> _buildCustomSource({
    int? limit,
  }) async {
    final db = await _userDb.database;
    return SearchSource<FoodSearchResult>(
      database: db,
      tableName: 'CustomFood',
      searchColumns: const ['name', 'ean'],
      orderBy: 'name ASC',
      limit: limit,
      fromRow: (row) => _rowToResult(row, FoodSource.custom),
    );
  }

  Future<SearchSource<FoodSearchResult>?> _buildCustomMealSource({
    int? limit,
  }) async {
    final db = await _userDb.database;
    final tables = await db.rawQuery(
      "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'CustomMeal' LIMIT 1",
    );
    if (tables.isEmpty) return null;
    return SearchSource<FoodSearchResult>(
      database: db,
      tableName: 'CustomMeal',
      searchColumns: const ['name'],
      orderBy: 'name ASC',
      limit: limit,
      fromRow: (row) => _rowToResult(row, FoodSource.meal),
    );
  }

  Future<List<SearchSource<FoodSearchResult>>> _buildNameSources({
    int? limit,
    bool includeMeals = true,
  }) async {
    final mealSource =
        includeMeals ? await _buildCustomMealSource(limit: limit) : null;
    return [
      await _buildCustomSource(limit: limit),
      ?mealSource,
      await _buildCatalogSource(limit: limit),
    ];
  }

  Future<List<SearchSource<FoodSearchResult>>> _buildEanSources() async {
    final foodDb = await _foodDb.database;
    final userDb = await _userDb.database;

    return [
      SearchSource<FoodSearchResult>(
        database: userDb,
        tableName: 'CustomFood',
        searchColumns: const ['ean'],
        exactMatch: true,
        orderBy: 'name ASC',
        limit: 1,
        fromRow: (row) => _rowToResult(row, FoodSource.custom),
      ),
      SearchSource<FoodSearchResult>(
        database: foodDb,
        tableName: 'Food',
        searchColumns: const ['ean'],
        exactMatch: true,
        additionalWhere: 'is_active = 1',
        orderBy: 'name ASC',
        limit: 1,
        fromRow: (row) => _rowToResult(row, FoodSource.catalog),
      ),
    ];
  }
}
