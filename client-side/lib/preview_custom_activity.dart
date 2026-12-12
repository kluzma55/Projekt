import 'widgets/app_colors.dart';
import 'widgets/saved_notification.dart';

import 'package:flutter/material.dart';

import 'screens/catalog_activity_screen.dart';
import 'screens/custom_activity_screen.dart';
import 'database/user_database.dart';
import 'models/tables/activity_log.dart';

void main() {
  runApp(
    const MaterialApp(debugShowCheckedModeBanner: false, home: PreviewDiary()),
  );
}

class PreviewDiary extends StatefulWidget {
  const PreviewDiary({super.key});

  @override
  State<PreviewDiary> createState() => _PreviewDiaryState();
}

class _PreviewDiaryState extends State<PreviewDiary> {
  List<ActivityLog> _activities = [];
  double _totalBurnedKcal = 0.0;

  final _database = UserDatabase.instance;
  final _selectedDate = DateTime.now();

  String get _dateKey =>
      '${_selectedDate.year}-'
      '${_selectedDate.month.toString().padLeft(2, '0')}-'
      '${_selectedDate.day.toString().padLeft(2, '0')}';

  @override
  void initState() {
    super.initState();
    _loadActivities();
  }

  Future<void> _loadActivities() async {
    try {
      final activities = await _database.getActivityLogsByDate(_dateKey);

      final total = await _database.getTotalBurnedKcalByDate(_dateKey);

      if (!mounted) return;

      setState(() {
        _activities = activities;
        _totalBurnedKcal = total;
      });
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Aktivity se nepodařilo načíst.'),
          duration: Duration(milliseconds: 2500),
        ),
      );
      debugPrint('Chyba načítání aktivit: $e');
    }
  }

  Future<void> _openActivity() async {
    _showCatalog = true;
    final result = await Navigator.push<ActivityLog>(
      context,
      MaterialPageRoute(
        builder: (context) => StatefulBuilder(
          builder: (context, setScreenState) {
            return _buildActivityScreen(setScreenState);
          },
        ),
      ),
    );

    if (result == null || !mounted) return;

    await _loadActivities();

    if (!mounted) return;

    showSavedNotification(context, 'Aktivita byla zapsána do deníku.');
  }

  bool _showCatalog = true;

  Widget _buildActivityScreen(StateSetter setScreenState) {
    if (_showCatalog) {
      return CatalogActivityScreen(
        selectedDate: _selectedDate,
        onSave: (activity) async {
          await _database.insertActivityLog(activity);
        },
        onCustomActivity: () {
          setScreenState(() {
            _showCatalog = false;
          });
        },
      );
    }

    return CustomActivityScreen(
      selectedDate: _selectedDate,
      onSave: (activity) async {
        await _database.insertActivityLog(activity);
      },
      onCatalogActivity: () {
        setScreenState(() {
          _showCatalog = true;
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Stack(
          children: [
            ListView(
              padding: const EdgeInsets.all(24),
              children: [
                const SizedBox(height: 55),
                const Text(
                  'Deník',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: AppColors.darkGreen,
                  ),
                ),

                const SizedBox(height: 8),

                const Text('Testovací náhled deníku'),

                const SizedBox(height: 16),

                Text(
                  'Výdej z aktivit: ${_totalBurnedKcal.toStringAsFixed(1)} kcal',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.green,
                  ),
                ),

                const SizedBox(height: 24),

                ElevatedButton.icon(
                  onPressed: _openActivity,
                  icon: const Icon(Icons.add),
                  label: const Text('Přidat aktivitu'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.green,
                    foregroundColor: AppColors.white,
                  ),
                ),

                const SizedBox(height: 24),

                for (final activity in _activities)
                  Card(
                    color: AppColors.white,
                    child: ListTile(
                      leading: const Icon(
                        Icons.directions_walk,
                        color: AppColors.green,
                      ),
                      title: Text(activity.activityName),
                      subtitle: Text('${activity.durationMinutes} min'),
                      trailing: Text(
                        '${activity.burnedKcal.toStringAsFixed(1)} kcal',
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
