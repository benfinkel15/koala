import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:string_similarity/string_similarity.dart';
import 'package:koala/core/constants/app_colors.dart';
import 'package:koala/content/german/curriculum.dart';
import 'package:koala/services/audio_service.dart';
import 'package:koala/services/curriculum_generator.dart';
import 'package:koala/services/progress_service.dart';
import 'package:koala/services/streak_service.dart';
import 'package:koala/services/word_bank_service.dart';

part 'exercise_widgets.dart';

class LessonScreen extends StatefulWidget {
  final String lessonId;
  const LessonScreen({super.key, required this.lessonId});

  @override
  State<LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends State<LessonScreen> {
  static const _sttLocales = {
    'de': 'de_DE', 'nl': 'nl_NL', 'da': 'da_DK',
    'id': 'id_ID', 'ka': 'ka_GE', 'uz': 'uz_UZ',
    'es': 'es_ES', 'fr': 'fr_FR', 'it': 'it_IT', 'ja': 'ja_JP',
  };

  int _currentIndex = 0;
  String? _selectedAnswer;
  bool _answered = false;
  bool _lastCorrect = false;
  String _correctAnswer = '';
  String _explanation = '';
  String _speakText = '';
  int _hearts = 5;
  int _mistakes = 0;
  int _xp = 0;
  late List<Map<String, dynamic>> _exercises;
  final Set<int> _requeuedIndices = {};

  @override
  void initState() {
    super.initState();
    final activeExercises =
        CurriculumService().current?.exercises[widget.lessonId] ??
            lessonExercises[widget.lessonId] ??
            [];
    _exercises = List<Map<String, dynamic>>.from(activeExercises);
  }

  void _onAnswer(bool correct, {required String correctAnswer, String explanation = '', String speakText = ''}) {
    if (_answered) return;
    setState(() {
      _answered = true;
      _lastCorrect = correct;
      _correctAnswer = correctAnswer;
      _explanation = explanation;
      _speakText = speakText;
      if (correct) {
        _xp += 10;
      } else {
        _mistakes++;
        _hearts = (_hearts - 1).clamp(0, 5);
        if (!_requeuedIndices.contains(_currentIndex)) {
          _requeuedIndices.add(_currentIndex);
          _exercises.add(_exercises[_currentIndex]);
        }
      }
    });
    if (speakText.isNotEmpty) AudioService().speak(speakText);
  }

  void _onNext() {
    if (_currentIndex < _exercises.length - 1) {
      setState(() {
        _currentIndex++;
        _selectedAnswer = null;
        _answered = false;
        _lastCorrect = false;
      });
    } else {
      _showComplete();
    }
  }

  void _showComplete() async {
    final stars = ProgressService.starsForHearts(_hearts);
    await ProgressService.saveLesson(
      lessonId: widget.lessonId,
      stars: stars,
      xp: _xp,
    );
    await StreakService.recordPractice();
    final streakData = await StreakService.getStreak();
    final streakDays = streakData['currentDays'] as int? ?? 0;
    if (!mounted) return;

    final displayStars = _mistakes == 0 ? 3 : (_mistakes <= 2 ? 2 : 1);
    final earnedXp = _xp;

    showGeneralDialog(
      context: context,
      barrierDismissible: false,
      barrierLabel: 'Lesson Complete',
      barrierColor: Colors.black54,
      transitionDuration: const Duration(milliseconds: 400),
      transitionBuilder: (ctx, anim, _, child) {
        final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
        return SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 1),
            end: Offset.zero,
          ).animate(curved),
          child: FadeTransition(opacity: curved, child: child),
        );
      },
      pageBuilder: (ctx, _, __) => _LessonCompleteOverlay(
        stars: displayStars,
        xp: earnedXp,
        streakDays: streakDays,
        onNextLesson: () {
          Navigator.of(ctx).pop();
          context.go('/home');
        },
        onPracticeAgain: () {
          Navigator.of(ctx).pop();
          setState(() {
            final activeExercises =
                CurriculumService().current?.exercises[widget.lessonId] ??
                    lessonExercises[widget.lessonId] ??
                    [];
            _exercises = List<Map<String, dynamic>>.from(activeExercises);
            _currentIndex = 0;
            _selectedAnswer = null;
            _answered = false;
            _lastCorrect = false;
            _hearts = 5;
            _mistakes = 0;
            _xp = 0;
            _requeuedIndices.clear();
          });
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_exercises.isEmpty) {
      return Scaffold(
        appBar: AppBar(leading: BackButton(onPressed: () => context.go('/home'))),
        body: const Center(child: Text('No exercises found for this lesson.')),
      );
    }

    final exercise = _exercises[_currentIndex];
    final progress = (_currentIndex + 1) / _exercises.length;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: AppColors.textSecondary),
          onPressed: () => context.go('/home'),
        ),
        title: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 10,
            backgroundColor: Colors.grey[200],
            valueColor: const AlwaysStoppedAnimation(AppColors.primary),
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Row(
              children: [
                const Icon(Icons.favorite, color: AppColors.heartRed, size: 20),
                const SizedBox(width: 4),
                Text('$_hearts', style: const TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: _buildExercise(exercise),
            ),
          ),
          if (_answered)
            _AnswerFooter(
              correct: _lastCorrect,
              correctAnswer: _correctAnswer,
              explanation: _explanation,
              speakText: _speakText,
              onNext: _onNext,
              lessonId: widget.lessonId,
              exerciseIndex: _currentIndex,
              exerciseText: (_exercises[_currentIndex]['prompt']
                      as String? ??
                  _exercises[_currentIndex]['sentence'] as String? ??
                  _exercises[_currentIndex]['verb'] as String? ??
                  ''),
            ),
        ],
      ),
    );
  }

  Widget _buildExercise(Map<String, dynamic> exercise) {
    switch (exercise['type']) {
      case 'multipleChoice':
        return _MultipleChoice(
          key: ValueKey(_currentIndex),
          exercise: exercise,
          selectedAnswer: _selectedAnswer,
          answered: _answered,
          onAnswer: (answer, correct) {
            setState(() => _selectedAnswer = answer);
            final options = List<String>.from(exercise['options']);
            final correctText = options[exercise['correct'] as int];
            final explanation = exercise['explanation'] as String? ?? '';
            _onAnswer(correct, correctAnswer: correctText, explanation: explanation, speakText: exercise['ttsText'] as String? ?? correctText);
          },
        );
      case 'tapToBuild':
        return _TapToBuild(
          key: ValueKey(_currentIndex),
          exercise: exercise,
          answered: _answered,
          onAnswer: (correct) {
            final explanation = exercise['explanation'] as String? ?? '';
            final target = exercise['target'] as String;
            _onAnswer(correct, correctAnswer: target, explanation: explanation, speakText: exercise['ttsText'] as String? ?? target);
          },
        );
      case 'fillBlank':
        return _FillBlank(
          key: ValueKey(_currentIndex),
          exercise: exercise,
          answered: _answered,
          onAnswer: (correct) {
            final explanation = exercise['explanation'] as String? ?? '';
            final correctWord = exercise['correct'] as String;
            final fullSentence = (exercise['sentence'] as String).replaceFirst('___', correctWord);
            _onAnswer(correct, correctAnswer: correctWord, explanation: explanation, speakText: exercise['ttsText'] as String? ?? fullSentence);
          },
        );
      case 'conjugationTable':
        return _ConjugationTable(
          key: ValueKey(_currentIndex),
          exercise: exercise,
          answered: _answered,
          onAnswer: (correct) {
            final answers = List<String>.from(exercise['answers']);
            final pronouns = List<String>.from(exercise['pronouns']);
            final table = pronouns.asMap().entries
                .map((e) => '${e.value} → ${answers[e.key]}')
                .join(',  ');
            final explanation = exercise['explanation'] as String? ??
                'The full conjugation of "${exercise['verb']}" is: $table';
            _onAnswer(correct, correctAnswer: table, explanation: explanation);
          },
        );
      default:
        return Text('Unknown exercise type: ${exercise['type']}');
    }
  }
}

// ─── Answer Footer ─────────────────────────────────────────────────────────

enum _SpeakState { idle, listening, result }

class _AnswerFooter extends StatefulWidget {
  final bool correct;
  final String correctAnswer;
  final String explanation;
  final String speakText;
  final VoidCallback onNext;
  final String lessonId;
  final int exerciseIndex;
  final String exerciseText;

  const _AnswerFooter({
    required this.correct,
    required this.correctAnswer,
    required this.explanation,
    required this.speakText,
    required this.onNext,
    required this.lessonId,
    required this.exerciseIndex,
    required this.exerciseText,
  });

  @override
  State<_AnswerFooter> createState() => _AnswerFooterState();
}

class _AnswerFooterState extends State<_AnswerFooter> {
  final _stt = SpeechToText();
  _SpeakState _speakState = _SpeakState.idle;
  double _score = 0;
  bool _sttAvailable = false;
  bool _wordSaved = false;

  @override
  void initState() {
    super.initState();
    if (widget.speakText.isNotEmpty) _initStt();
  }

  Future<void> _initStt() async {
    final available = await _stt.initialize(
      onStatus: (status) {
        if (!mounted) return;
        if ((status == 'done' || status == 'notListening') &&
            _speakState == _SpeakState.listening) {
          setState(() => _speakState = _SpeakState.idle);
        }
      },
    );
    if (mounted) setState(() => _sttAvailable = available);
  }

  Future<void> _saveWord() async {
    final langCode = CurriculumService().currentCode;
    final word = widget.speakText.isNotEmpty
        ? widget.speakText
        : widget.correctAnswer;
    if (word.isEmpty) return;
    final entry = WordBankEntry(
      word: word,
      translation: widget.correctAnswer,
      langCode: langCode,
      context: widget.exerciseText,
      addedAt: DateTime.now().toIso8601String(),
    );
    await WordBankService.addWord(entry);
    if (!mounted) return;
    setState(() => _wordSaved = true);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Saved to Word Bank')),
    );
  }

  Future<void> _startListening() async {
    setState(() => _speakState = _SpeakState.listening);
    await _stt.listen(
      onResult: (result) {
        if (!result.finalResult || !mounted) return;
        final score = StringSimilarity.compareTwoStrings(
          widget.speakText.toLowerCase(),
          result.recognizedWords.toLowerCase(),
        );
        setState(() {
          _score = score;
          _speakState = _SpeakState.result;
        });
      },
      listenFor: const Duration(seconds: 7),
      pauseFor: const Duration(seconds: 3),
      localeId: _LessonScreenState._sttLocales[CurriculumService().currentCode] ?? 'de_DE',
    );
  }

  @override
  void dispose() {
    _stt.cancel();
    super.dispose();
  }

  Widget _buildSpeakRow() {
    switch (_speakState) {
      case _SpeakState.idle:
        return Row(
          children: [
            const Text('Say it aloud:',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: _startListening,
              child: const Icon(Icons.mic, color: AppColors.primary, size: 22),
            ),
          ],
        );
      case _SpeakState.listening:
        return const Row(
          children: [
            SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                  strokeWidth: 2, color: AppColors.primary),
            ),
            SizedBox(width: 8),
            Text('Listening…',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
          ],
        );
      case _SpeakState.result:
        final label = _score >= 0.85
            ? 'Excellent!'
            : _score >= 0.6
                ? 'Good try!'
                : 'Keep practicing';
        final color = _score >= 0.85
            ? AppColors.correct
            : _score >= 0.6
                ? AppColors.xpGold
                : AppColors.incorrect;
        return Row(
          children: [
            Icon(Icons.record_voice_over, color: color, size: 18),
            const SizedBox(width: 6),
            Text(label,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: color)),
            const SizedBox(width: 4),
            GestureDetector(
              onTap: () => setState(() => _speakState = _SpeakState.idle),
              child: const Icon(Icons.refresh,
                  size: 16, color: AppColors.textSecondary),
            ),
          ],
        );
    }
  }

  Future<void> _showFlagSheet(BuildContext context) async {
    const options = ['Wrong translation', 'Unnatural phrasing', 'Other'];
    final picked = await showModalBottomSheet<String>(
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
                'Report an issue',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
            ...options.map(
              (opt) => ListTile(
                title: Text(opt),
                onTap: () => Navigator.pop(ctx, opt),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (picked == null || !context.mounted) return;
    final box = await Hive.openBox('flagged');
    final key = '${widget.lessonId}_${widget.exerciseIndex}';
    await box.put(key, {
      'issue': picked,
      'exercise': widget.exerciseText,
      'ts': DateTime.now().toIso8601String(),
    });
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Thanks! We'll review this.")),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: widget.correct
          ? AppColors.correct.withOpacity(0.1)
          : AppColors.incorrect.withOpacity(0.1),
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                  widget.correct ? Icons.check_circle : Icons.cancel,
                  color: widget.correct ? AppColors.correct : AppColors.incorrect,
                  size: 32),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          widget.correct ? 'Correct! +10 XP' : 'Not quite!',
                          style: TextStyle(
                            color: widget.correct
                                ? AppColors.correct
                                : AppColors.incorrect,
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                          ),
                        ),
                        if (widget.speakText.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: () => AudioService().speak(widget.speakText),
                            child: Icon(Icons.volume_up,
                                color: widget.correct
                                    ? AppColors.correct
                                    : AppColors.incorrect,
                                size: 22),
                          ),
                        ],
                      ],
                    ),
                    if (!widget.correct && widget.correctAnswer.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Correct answer: ${widget.correctAnswer}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                    if (!widget.correct && widget.explanation.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        widget.explanation,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                icon: Icon(
                  _wordSaved
                      ? Icons.bookmark
                      : Icons.bookmark_add_outlined,
                  color: _wordSaved
                      ? AppColors.primary
                      : AppColors.textSecondary,
                  size: 20,
                ),
                tooltip: _wordSaved ? 'Saved' : 'Save to Word Bank',
                onPressed: _wordSaved ? null : _saveWord,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
              const SizedBox(width: 8),
              IconButton(
                icon: const Icon(Icons.flag_outlined,
                    color: AppColors.textSecondary, size: 20),
                tooltip: 'Report an issue',
                onPressed: () => _showFlagSheet(context),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: widget.onNext,
                style: ElevatedButton.styleFrom(
                  backgroundColor:
                      widget.correct ? AppColors.correct : AppColors.incorrect,
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('Next',
                    style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          if (widget.speakText.isNotEmpty && _sttAvailable) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: _buildSpeakRow(),
            ),
          ],
        ],
      ),
    );
  }
}

// ─── Lesson Complete Overlay ────────────────────────────────────────────────

class _LessonCompleteOverlay extends StatelessWidget {
  final int stars;
  final int xp;
  final int streakDays;
  final VoidCallback onNextLesson;
  final VoidCallback onPracticeAgain;

  const _LessonCompleteOverlay({
    required this.stars,
    required this.xp,
    required this.streakDays,
    required this.onNextLesson,
    required this.onPracticeAgain,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Star row
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(3, (i) {
                  final filled = i < stars;
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Icon(
                      filled ? Icons.star_rounded : Icons.star_outline_rounded,
                      color: filled ? AppColors.xpGold : AppColors.textSecondary,
                      size: 56,
                    )
                        .animate(delay: Duration(milliseconds: 150 * i))
                        .scale(begin: const Offset(0.3, 0.3), duration: 400.ms, curve: Curves.elasticOut)
                        .fadeIn(duration: 250.ms),
                  );
                }),
              ),
              const SizedBox(height: 28),
              // Title
              const Text(
                'Lesson Complete!',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              )
                  .animate()
                  .slideY(begin: 0.3, duration: 400.ms, curve: Curves.easeOut)
                  .fadeIn(duration: 350.ms),
              const SizedBox(height: 20),
              // XP earned
              Text(
                '+$xp XP',
                style: const TextStyle(
                  fontSize: 40,
                  fontWeight: FontWeight.w900,
                  color: AppColors.xpGold,
                ),
              )
                  .animate(delay: 200.ms)
                  .slideY(begin: 0.4, duration: 400.ms, curve: Curves.easeOut)
                  .fadeIn(duration: 350.ms),
              const SizedBox(height: 16),
              // Streak
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.streakOrange.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Text(
                  '🔥 $streakDays day streak!',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              )
                  .animate(delay: 350.ms)
                  .slideY(begin: 0.3, duration: 400.ms, curve: Curves.easeOut)
                  .fadeIn(duration: 350.ms),
              const SizedBox(height: 48),
              // Next Lesson button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: onNextLesson,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.correct,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                    textStyle: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  child: const Text('Next Lesson'),
                ),
              )
                  .animate(delay: 500.ms)
                  .slideY(begin: 0.3, duration: 400.ms, curve: Curves.easeOut)
                  .fadeIn(duration: 350.ms),
              const SizedBox(height: 12),
              // Practice Again button
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: onPracticeAgain,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.textPrimary,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    side: const BorderSide(color: AppColors.textSecondary),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                    textStyle: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                  child: const Text('Practice Again'),
                ),
              )
                  .animate(delay: 580.ms)
                  .slideY(begin: 0.3, duration: 400.ms, curve: Curves.easeOut)
                  .fadeIn(duration: 350.ms),
            ],
          ),
        ),
      ),
    );
  }
}
