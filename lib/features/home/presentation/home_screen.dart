import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:koala/core/constants/app_colors.dart';
import 'package:koala/services/curriculum_generator.dart';
import 'package:koala/services/progress_service.dart';
import 'package:koala/services/streak_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  LanguageInfo _selectedLanguage = supportedLanguages.first;
  bool _isGenerating = false;
  String? _error;
  Map<String, int> _progressStars = {};
  int _totalXp = 0;
  int _todayXp = 0;
  int _dailyGoal = 20;
  int _currentStreak = 0;

  @override
  void initState() {
    super.initState();
    _restoreLanguage();
    _loadProgress();
    _loadStreak();
  }

  Future<void> _loadProgress() async {
    final progress = await ProgressService.allProgress();
    final stars = <String, int>{};
    int xp = 0;
    for (final entry in progress.entries) {
      final s = entry.value['stars'] as int?;
      if (s != null) stars[entry.key] = s;
      xp += entry.value['xp'] as int? ?? 0;
    }
    final todayXp = await ProgressService.todayXp();
    final settingsBox = await Hive.openBox('settings');
    final dailyGoal = settingsBox.get('dailyGoalXp') as int? ?? 20;
    if (mounted) {
      setState(() {
        _progressStars = stars;
        _totalXp = xp;
        _todayXp = todayXp;
        _dailyGoal = dailyGoal;
      });
    }
  }

  Future<void> _loadStreak() async {
    final streak = await StreakService.getStreak();
    if (mounted) {
      setState(() {
        _currentStreak = streak['currentDays'] as int? ?? 0;
      });
    }
  }

  Future<void> _restoreLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    String savedCode = prefs.getString('selected_language') ?? '';
    if (savedCode.isEmpty) {
      final box = await Hive.openBox('settings');
      savedCode = box.get('onboardingLanguage') as String? ?? 'de';
      if (savedCode != 'de') {
        await prefs.setString('selected_language', savedCode);
      }
    }
    if (savedCode == 'de' || !mounted) return;
    final lang = supportedLanguages.firstWhere(
      (l) => l.code == savedCode,
      orElse: () => supportedLanguages.first,
    );
    await _loadLanguage(lang);
  }

  Future<void> _loadLanguage(LanguageInfo lang) async {
    setState(() {
      _selectedLanguage = lang;
      _error = null;
    });

    if (lang.code == 'de') {
      await CurriculumService().loadLanguage('de', 'German', '');
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('selected_language', 'de');
      if (mounted) setState(() => _isGenerating = false);
      return;
    }

    setState(() => _isGenerating = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      final apiKey = prefs.getString('anthropic_api_key') ?? '';
      await CurriculumService().loadLanguage(lang.code, lang.name, apiKey);
      await prefs.setString('selected_language', lang.code);
      if (mounted) setState(() => _isGenerating = false);
    } catch (e) {
      if (mounted) {
        setState(() {
          _isGenerating = false;
          _error =
              'Could not load ${lang.name} curriculum.\nMake sure your API key is set in the Chat tab.';
        });
      }
    }
  }

  static const _premiumLanguages = {'ka', 'uz'};

  Future<void> _showLanguagePicker() async {
    final picked = await showModalBottomSheet<LanguageInfo>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 20, 16, 8),
              child: Text(
                'Select Language',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
            ...supportedLanguages.map(
              (lang) {
                final isPremium = _premiumLanguages.contains(lang.code);
                return ListTile(
                  title: Text(
                    lang.name,
                    style: TextStyle(
                      color: isPremium ? AppColors.textSecondary : null,
                    ),
                  ),
                  subtitle: Text(lang.nativeName,
                      style: const TextStyle(color: AppColors.textSecondary)),
                  trailing: isPremium
                      ? const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('👑', style: TextStyle(fontSize: 16)),
                            SizedBox(width: 4),
                            Icon(Icons.lock_outline,
                                size: 18, color: AppColors.textSecondary),
                          ],
                        )
                      : _selectedLanguage.code == lang.code
                          ? const Icon(Icons.check, color: AppColors.primary)
                          : null,
                  onTap: () => Navigator.pop(ctx, lang),
                );
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (picked == null || picked.code == _selectedLanguage.code) return;
    if (_premiumLanguages.contains(picked.code)) {
      if (!mounted) return;
      final upgrade = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('${picked.name} is a Premium language'),
          content: const Text(
            'Upgrade to unlock all travel languages for \$7.99/month.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Maybe later'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
              child: const Text('Upgrade'),
            ),
          ],
        ),
      );
      if (!mounted) return;
      if (upgrade == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                'Coming soon — sign up at koalaapp.com to be notified'),
          ),
        );
      }
      return;
    }
    await _loadLanguage(picked);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        title: const Text(
          'Koala',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 24),
        ),
        actions: [
          TextButton.icon(
            onPressed: _showLanguagePicker,
            icon: const Icon(Icons.language, color: Colors.white, size: 18),
            label: Text(
              _selectedLanguage.name,
              style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.w600),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Row(
              children: [
                const Icon(Icons.favorite, color: AppColors.heartRed, size: 20),
                const SizedBox(width: 4),
                const Text('5',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(width: 16),
                const Icon(Icons.local_fire_department,
                    color: AppColors.streakOrange, size: 20),
                const SizedBox(width: 4),
                Text('$_currentStreak',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isGenerating) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const CircularProgressIndicator(color: AppColors.primary),
              const SizedBox(height: 24),
              Text(
                'Generating ${_selectedLanguage.name} curriculum…',
                style: const TextStyle(
                    fontSize: 16, color: AppColors.textPrimary),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              const Text(
                'This may take up to a minute.',
                style: TextStyle(
                    fontSize: 13, color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
      );
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 48, color: AppColors.error),
              const SizedBox(height: 16),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: AppColors.textSecondary, fontSize: 15),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () => _loadLanguage(_selectedLanguage),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Retry'),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () => _loadLanguage(supportedLanguages.first),
                child: const Text('Switch back to German'),
              ),
            ],
          ),
        ),
      );
    }

    final units = CurriculumService().current?.units ?? [];
    final level = _totalXp ~/ 100 + 1;
    final xpInLevel = _totalXp % 100;
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      children: [
        _XpProgressBar(xp: xpInLevel, levelXp: 100, level: level),
        const SizedBox(height: 12),
        _DailyGoalBar(todayXp: _todayXp, goalXp: _dailyGoal),
        const SizedBox(height: 24),
        ...units.asMap().entries.map((entry) {
          final color =
              AppColors.unitColors[entry.key % AppColors.unitColors.length];
          return _UnitSection(
            unit: entry.value,
            color: color,
            progressStars: _progressStars,
          );
        }),
      ],
    );
  }
}

class _XpProgressBar extends StatelessWidget {
  final int xp;
  final int levelXp;
  final int level;

  const _XpProgressBar(
      {required this.xp, required this.levelXp, required this.level});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Level $level',
                style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: AppColors.textSecondary)),
            Text('$xp / $levelXp XP',
                style: const TextStyle(
                    color: AppColors.textSecondary, fontSize: 12)),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: xp / levelXp,
            minHeight: 10,
            backgroundColor: Colors.grey[300],
            valueColor: const AlwaysStoppedAnimation(AppColors.xpGold),
          ),
        ),
      ],
    );
  }
}

class _DailyGoalBar extends StatelessWidget {
  final int todayXp;
  final int goalXp;

  const _DailyGoalBar({required this.todayXp, required this.goalXp});

  @override
  Widget build(BuildContext context) {
    final done = todayXp >= goalXp;
    final progress = (todayXp / goalXp).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              done ? 'Daily goal complete!' : 'Daily goal',
              style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppColors.textSecondary),
            ),
            Row(
              children: [
                if (done) ...[
                  const Icon(Icons.check_circle,
                      color: AppColors.correct, size: 14),
                  const SizedBox(width: 4),
                ],
                Text('$todayXp / $goalXp XP',
                    style: const TextStyle(
                        color: AppColors.textSecondary, fontSize: 12)),
              ],
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 10,
            backgroundColor: Colors.grey[300],
            valueColor: AlwaysStoppedAnimation(
                done ? AppColors.correct : AppColors.accent),
          ),
        ),
      ],
    );
  }
}

class _UnitSection extends StatelessWidget {
  final CurriculumUnit unit;
  final Color color;
  final Map<String, int> progressStars;

  const _UnitSection({
    required this.unit,
    required this.color,
    required this.progressStars,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(unit.title,
                  style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 18)),
              const SizedBox(height: 4),
              Text(unit.description,
                  style:
                      const TextStyle(color: Colors.white70, fontSize: 13)),
            ],
          ),
        ),
        const SizedBox(height: 16),
        ...unit.lessons.asMap().entries.map((entry) {
          final i = entry.key;
          final lesson = entry.value;
          return _LessonNode(
            lesson: lesson,
            color: color,
            isLast: i == unit.lessons.length - 1,
            stars: progressStars[lesson.id],
          );
        }),
        const SizedBox(height: 32),
      ],
    );
  }
}

class _LessonNode extends StatelessWidget {
  final CurriculumLesson lesson;
  final Color color;
  final bool isLast;
  final int? stars;

  const _LessonNode({
    required this.lesson,
    required this.color,
    required this.isLast,
    this.stars,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Column(
          children: [
            GestureDetector(
              onTap: () => context.push('/lesson/${lesson.id}'),
              child: Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                        color: color.withValues(alpha: 0.4),
                        blurRadius: 8,
                        offset: const Offset(0, 4))
                  ],
                ),
                child: stars != null
                    ? Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.check, color: Colors.white, size: 20),
                          const SizedBox(height: 2),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: List.generate(
                              3,
                              (i) => Icon(
                                i < stars! ? Icons.star : Icons.star_border,
                                color: i < stars!
                                    ? AppColors.xpGold
                                    : Colors.white54,
                                size: 13,
                              ),
                            ),
                          ),
                        ],
                      )
                    : const Icon(Icons.star, color: Colors.white, size: 28),
              ),
            ),
            if (!isLast) Container(width: 3, height: 32, color: Colors.grey[300]),
          ],
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Text(
            lesson.title,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 15,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
