import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:koala/core/constants/app_colors.dart';
import 'package:koala/services/word_bank_service.dart';

const _langNames = {
  'de': 'German',
  'nl': 'Dutch',
  'da': 'Danish',
  'id': 'Indonesian',
  'ka': 'Georgian',
  'uz': 'Uzbek',
  'es': 'Spanish',
  'fr': 'French',
  'it': 'Italian',
  'ja': 'Japanese',
};

const _langFlags = {
  'de': '🇩🇪',
  'nl': '🇳🇱',
  'da': '🇩🇰',
  'id': '🇮🇩',
  'ka': '🇬🇪',
  'uz': '🇺🇿',
  'es': '🇪🇸',
  'fr': '🇫🇷',
  'it': '🇮🇹',
  'ja': '🇯🇵',
};

class WordBankScreen extends StatefulWidget {
  const WordBankScreen({super.key});

  @override
  State<WordBankScreen> createState() => _WordBankScreenState();
}

class _WordBankScreenState extends State<WordBankScreen> {
  List<WordBankEntry> _allWords = [];
  String _query = '';
  bool _flashcardMode = false;
  final _controller = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final words = await WordBankService.allWords();
    if (mounted) setState(() => _allWords = words);
  }

  List<WordBankEntry> get _filtered {
    final q = _query.toLowerCase();
    if (q.isEmpty) return _allWords;
    return _allWords
        .where((e) =>
            e.word.toLowerCase().contains(q) ||
            e.translation.toLowerCase().contains(q))
        .toList();
  }

  Map<String, List<WordBankEntry>> _groupedByLang(List<WordBankEntry> entries) {
    final result = <String, List<WordBankEntry>>{};
    for (final e in entries) {
      result.putIfAbsent(e.langCode, () => []).add(e);
    }
    return result;
  }

  Future<void> _delete(WordBankEntry entry) async {
    await WordBankService.removeWord(entry.word, entry.langCode);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        title: const Text('My Words'),
        actions: [
          if (_allWords.isNotEmpty)
            IconButton(
              icon: Icon(
                _flashcardMode ? Icons.list : Icons.style,
                color: Colors.white,
              ),
              tooltip: _flashcardMode ? 'Browse mode' : 'Flashcard mode',
              onPressed: () =>
                  setState(() => _flashcardMode = !_flashcardMode),
            ),
        ],
      ),
      body: _allWords.isEmpty
          ? _buildEmpty()
          : _flashcardMode
              ? _FlashcardMode(
                  words: _allWords,
                  onExit: () => setState(() => _flashcardMode = false),
                )
              : _buildBrowse(),
    );
  }

  Widget _buildEmpty() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.bookmark_outline,
              size: 64,
              color: AppColors.textSecondary,
            ),
            const SizedBox(height: 16),
            const Text(
              'No saved words yet',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Tap the bookmark icon on any word to save it here.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBrowse() {
    final filtered = _filtered;
    final grouped = _groupedByLang(filtered);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: TextField(
            controller: _controller,
            decoration: InputDecoration(
              hintText: 'Search saved words...',
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
            onChanged: (v) => setState(() => _query = v),
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? const Center(
                  child: Text(
                    'No words found.',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.only(bottom: 16),
                  children: grouped.entries
                      .map((e) => _LangSection(
                            langCode: e.key,
                            entries: e.value,
                            onDelete: _delete,
                          ))
                      .toList(),
                ),
        ),
      ],
    );
  }
}

// ─── Language Section ───────────────────────────────────────────────────────

class _LangSection extends StatelessWidget {
  final String langCode;
  final List<WordBankEntry> entries;
  final Future<void> Function(WordBankEntry) onDelete;

  const _LangSection({
    required this.langCode,
    required this.entries,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final flag = _langFlags[langCode] ?? '🌐';
    final name = _langNames[langCode] ?? langCode.toUpperCase();

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ExpansionTile(
        initiallyExpanded: true,
        tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        title: Text(
          '$flag  $name',
          style: const TextStyle(
              fontWeight: FontWeight.bold, color: AppColors.primary),
        ),
        subtitle: Text(
          '${entries.length} ${entries.length == 1 ? 'word' : 'words'}',
          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
        children: entries
            .map((e) => _WordEntryTile(entry: e, onDelete: onDelete))
            .toList(),
      ),
    );
  }
}

// ─── Word Entry Tile ────────────────────────────────────────────────────────

class _WordEntryTile extends StatelessWidget {
  final WordBankEntry entry;
  final Future<void> Function(WordBankEntry) onDelete;

  const _WordEntryTile({required this.entry, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      title: Text(
        entry.word,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            entry.translation,
            style: const TextStyle(
                color: AppColors.textSecondary, fontSize: 13),
          ),
          if (entry.context.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                entry.context,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
      ),
      trailing: IconButton(
        icon: const Icon(Icons.delete_outline,
            color: AppColors.textSecondary, size: 20),
        onPressed: () => onDelete(entry),
        tooltip: 'Remove',
      ),
      isThreeLine: entry.context.isNotEmpty,
    );
  }
}

// ─── Flashcard Mode ─────────────────────────────────────────────────────────

class _FlashcardMode extends StatefulWidget {
  final List<WordBankEntry> words;
  final VoidCallback onExit;

  const _FlashcardMode({required this.words, required this.onExit});

  @override
  State<_FlashcardMode> createState() => _FlashcardModeState();
}

class _FlashcardModeState extends State<_FlashcardMode>
    with SingleTickerProviderStateMixin {
  late List<WordBankEntry> _queue;
  int _index = 0;
  bool _flipped = false;
  bool _sessionDone = false;
  int _reviewed = 0;
  late AnimationController _flipCtrl;
  late Animation<double> _flipAnim;

  @override
  void initState() {
    super.initState();
    _queue = List.from(widget.words);
    _flipCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _flipAnim = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _flipCtrl, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _flipCtrl.dispose();
    super.dispose();
  }

  void _flip() {
    if (_flipped) {
      _flipCtrl.reverse();
    } else {
      _flipCtrl.forward();
    }
    setState(() => _flipped = !_flipped);
  }

  void _gotIt() {
    setState(() {
      _reviewed++;
      _flipped = false;
      _flipCtrl.reset();
      if (_index < _queue.length - 1) {
        _index++;
      } else {
        _sessionDone = true;
      }
    });
  }

  void _reviewAgain() {
    setState(() {
      final card = _queue[_index];
      _queue.add(card);
      _reviewed++;
      _flipped = false;
      _flipCtrl.reset();
      if (_index < _queue.length - 1) {
        _index++;
      } else {
        _sessionDone = true;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_sessionDone) {
      return _buildDone();
    }

    final entry = _queue[_index];
    final total = widget.words.length;
    final progress = (_index + 1) / _queue.length;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${_index + 1} / ${_queue.length}',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    '$total cards',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 6,
                  backgroundColor: Colors.grey[200],
                  valueColor:
                      const AlwaysStoppedAnimation(AppColors.primary),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: GestureDetector(
            onTap: _flip,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: AnimatedBuilder(
                animation: _flipAnim,
                builder: (context, child) {
                  final angle = _flipAnim.value * math.pi;
                  final showBack = angle > math.pi / 2;
                  return Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, 0.001)
                      ..rotateY(angle),
                    child: showBack
                        ? Transform(
                            alignment: Alignment.center,
                            transform: Matrix4.identity()..rotateY(math.pi),
                            child: _CardFace(
                              isBack: true,
                              entry: entry,
                            ),
                          )
                        : _CardFace(
                            isBack: false,
                            entry: entry,
                          ),
                  );
                },
              ),
            ),
          ),
        ),
        if (_flipped)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _reviewAgain,
                    icon: const Icon(Icons.replay, size: 18),
                    label: const Text('Review again'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.incorrect,
                      side: const BorderSide(color: AppColors.incorrect),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _gotIt,
                    icon: const Icon(Icons.check, size: 18),
                    label: const Text('Got it'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.correct,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
            child: Text(
              'Tap the card to reveal the answer',
              style: const TextStyle(
                  color: AppColors.textSecondary, fontSize: 14),
            ),
          ),
      ],
    );
  }

  Widget _buildDone() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.celebration,
                size: 72, color: AppColors.xpGold)
                .animate()
                .scale(
                    begin: const Offset(0.3, 0.3),
                    duration: 500.ms,
                    curve: Curves.elasticOut),
            const SizedBox(height: 20),
            Text(
              'Session complete!',
              style: const TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ).animate(delay: 150.ms).fadeIn().slideY(begin: 0.3),
            const SizedBox(height: 8),
            Text(
              '$_reviewed cards reviewed.',
              style: const TextStyle(
                  fontSize: 16, color: AppColors.textSecondary),
            ).animate(delay: 250.ms).fadeIn(),
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: widget.onExit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                child: const Text('Back to Word Bank',
                    style: TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ).animate(delay: 350.ms).fadeIn().slideY(begin: 0.3),
          ],
        ),
      ),
    );
  }
}

// ─── Card Face ───────────────────────────────────────────────────────────────

class _CardFace extends StatelessWidget {
  final bool isBack;
  final WordBankEntry entry;

  const _CardFace({required this.isBack, required this.entry});

  @override
  Widget build(BuildContext context) {
    final flag = _langFlags[entry.langCode] ?? '🌐';

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: isBack ? AppColors.primary.withOpacity(0.07) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isBack
              ? AppColors.primary.withOpacity(0.3)
              : AppColors.primary.withOpacity(0.15),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              flag,
              style: const TextStyle(fontSize: 32),
            ),
            const SizedBox(height: 20),
            if (!isBack) ...[
              Text(
                entry.word,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 36,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Tap to reveal translation',
                style: TextStyle(
                    color: AppColors.textSecondary, fontSize: 14),
              ),
            ] else ...[
              Text(
                entry.translation,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
              if (entry.context.isNotEmpty) ...[
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    entry.context,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 14,
                      fontStyle: FontStyle.italic,
                      color: AppColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
