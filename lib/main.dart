import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:async';
import 'dart:math';

void main() {
  runApp(
    ChangeNotifierProvider(
      create: (_) => GameState(),
      child: const ZooTilesApp(),
    ),
  );
}

// ── 동물 타입 ─────────────────────────────────────────────────
enum Animal { snake, parrot, lion, monkey, elephant }

// 고정 순서 리스트 (enum.values 대신 사용 — 웹 안정)
const kAnimals = [
  Animal.snake,
  Animal.parrot,
  Animal.lion,
  Animal.monkey,
  Animal.elephant,
];

extension AnimalExt on Animal {
  String get label {
    switch (this) {
      case Animal.snake:    return '뱀';
      case Animal.parrot:   return '새';
      case Animal.lion:     return '사자';
      case Animal.monkey:   return '원숭이';
      case Animal.elephant: return '코끼리';
    }
  }
  String get short {
    switch (this) {
      case Animal.snake:    return '뱀';
      case Animal.parrot:   return '새';
      case Animal.lion:     return '사';
      case Animal.monkey:   return '원';
      case Animal.elephant: return '코';
    }
  }
  String get asset {
    switch (this) {
      case Animal.snake:    return 'assets/icons/snake.png';
      case Animal.parrot:   return 'assets/icons/parrot.png';
      case Animal.lion:     return 'assets/icons/lion.png';
      case Animal.monkey:   return 'assets/icons/monkey.png';
      case Animal.elephant: return 'assets/icons/elephant.png';
    }
  }
  Color get color {
    switch (this) {
      case Animal.snake:    return const Color(0xFF00B355);
      case Animal.parrot:   return const Color(0xFF3DA4FC);
      case Animal.lion:     return const Color(0xFFFFD152);
      case Animal.monkey:   return const Color(0xFFFF914D);
      case Animal.elephant: return const Color(0xFF9E9E9E);
    }
  }
}

// ── 로그 엔트리 ──────────────────────────────────────────────
enum LogType { round, reveal, board, erase, reset, system }

class LogEntry {
  final DateTime time;
  final LogType type;
  final String message;
  final String? emoji;
  LogEntry({required this.type, required this.message, this.emoji})
      : time = DateTime.now();
}

// ── 슬롯 상태 ─────────────────────────────────────────────────
enum SlotState { hidden, spinning, revealed }

class TileSlot {
  final Animal result;
  SlotState state;
  TileSlot({required this.result, this.state = SlotState.hidden});
}

// ── 게임 상태 ─────────────────────────────────────────────────
class GameState extends ChangeNotifier {
  List<Animal> _bagA = _makeBag();
  List<Animal> _bagB = _makeBag();

  List<TileSlot>? slotsA;
  List<TileSlot>? slotsB;

  final List<List<Animal?>> board =
      List.generate(5, (_) => List.filled(5, null));

  Animal? selectedAnimal;
  bool eraseMode = false;
  int currentRound = 0;

  // ── 로그 ──────────────────────────────────────────────────
  final List<LogEntry> logs = [];

  void addLog(LogType type, String message, {String? emoji}) {
    logs.add(LogEntry(type: type, message: message, emoji: emoji));
    if (logs.length > 200) logs.removeAt(0); // 최대 200줄 유지
    notifyListeners();
  }

  bool get hasSlots => slotsA != null || slotsB != null;
  int get remainA => _bagA.length;
  int get remainB => _bagB.length;

  static List<Animal> _makeBag() {
    final bag = <Animal>[];
    for (final a in kAnimals) {
      bag.addAll(List.filled(4, a));
    }
    return bag;
  }

  void prepareRound() {
    if (_bagA.length < 4 || _bagB.length < 4) return;
    final rng = Random();
    _bagA.shuffle(rng);
    _bagB.shuffle(rng);
    final drawnA = _bagA.sublist(0, 4);
    final drawnB = _bagB.sublist(0, 4);
    _bagA = _bagA.sublist(4);
    _bagB = _bagB.sublist(4);
    currentRound++;
    slotsA = drawnA.map((a) => TileSlot(result: a)).toList();
    slotsB = drawnB.map((a) => TileSlot(result: a)).toList();
    addLog(LogType.round,
        'Round $currentRound 시작 — 주머니 A: ${_bagA.length}개, B: ${_bagB.length}개 남음',
        emoji: '🎲');
    notifyListeners();
  }

  void setSlotState(String group, int index, SlotState state) {
    final slots = group == 'A' ? slotsA : slotsB;
    if (slots == null || index >= slots.length) return;
    slots[index].state = state;
    if (state == SlotState.revealed) {
      final animal = slots[index].result;
      addLog(LogType.reveal,
          '그룹 $group ${index + 1}번 공개 → ${animal.label}',
          emoji: '🔓');
    }
    notifyListeners();
  }

  void setBoard(int col, int row) {
    final colLabel = ['A', 'B', 'C', 'D', 'E'][col];
    final rowLabel = '${row + 1}';
    final prev = board[col][row];
    if (eraseMode) {
      if (prev != null) {
        board[col][row] = null;
        addLog(LogType.erase, '게임판 ($colLabel$rowLabel) 지움 ← ${prev.label}', emoji: '🧹');
      }
    } else if (prev != null && selectedAnimal == prev) {
      // 같은 타일 재클릭 → 지우기
      board[col][row] = null;
      addLog(LogType.erase, '게임판 ($colLabel$rowLabel) 지움 ← ${prev.label}', emoji: '🧹');
    } else if (selectedAnimal != null) {
      board[col][row] = selectedAnimal;
      final overwrite = prev != null ? ' (${prev.label} 덮어씀)' : '';
      addLog(LogType.board, '게임판 ($colLabel$rowLabel) ← ${selectedAnimal!.label}$overwrite', emoji: '📌');
    }
    notifyListeners();
  }

  void selectAnimal(Animal? a) {
    selectedAnimal = a;
    eraseMode = false;
    notifyListeners();
  }

  void toggleErase() {
    eraseMode = !eraseMode;
    selectedAnimal = null;
    notifyListeners();
  }

  void resetGame() {
    _bagA = _makeBag();
    _bagB = _makeBag();
    slotsA = null;
    slotsB = null;
    for (int c = 0; c < 5; c++) {
      for (int r = 0; r < 5; r++) {
        board[c][r] = null;
      }
    }
    currentRound = 0;
    selectedAnimal = null;
    eraseMode = false;
    logs.clear();
    addLog(LogType.reset, '게임이 초기화되었습니다.', emoji: '🔄');
    notifyListeners();
  }
}

// ── 앱 루트 ───────────────────────────────────────────────────
class ZooTilesApp extends StatelessWidget {
  const ZooTilesApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '동물원 타일',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2E7D52),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
      ),
      home: const MainScreen(),
    );
  }
}

// ── 메인 화면 ─────────────────────────────────────────────────
class MainScreen extends StatelessWidget {
  const MainScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<GameState>();
    return Scaffold(
      backgroundColor: const Color(0xFFF0EDE6),
      body: SafeArea(
        child: LayoutBuilder(builder: (ctx, constraints) {
          final isWide = constraints.maxWidth > 600;
          // 전체를 세로 스크롤로 감쌈 — 아래로 내리면 로그 노출
          return SingleChildScrollView(
            child: ConstrainedBox(
              // 최소 높이는 화면 전체 (뽑기+게임판이 화면 꽉 채움)
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Column(
                children: [
                  // ── 헤더 ──
                  _Header(round: state.currentRound),
                  // ── 메인 영역 (뽑기 + 게임판) ──
                  SizedBox(
                    // 헤더 높이(≈48) 제외한 화면 높이만큼 고정
                    height: constraints.maxHeight - 48,
                    child: isWide
                        ? Row(children: [
                            // 뽑기 패널: flex 5 (중간)
                            Expanded(flex: 5, child: _DrawPanel()),
                            Container(
                                width: 1,
                                color: const Color(0xFFD0CCC4)),
                            // 게임판 패널: flex 4 (살짝 좁게)
                            Expanded(flex: 4, child: _BoardPanel()),
                          ])
                        : _TabLayout(),
                  ),
                  // ── 로그 패널 (스크롤 내리면 나타남) ──
                  const Divider(height: 1, color: Color(0xFFD0CCC4)),
                  const _LogPanel(),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }
}

// ── 헤더 ──────────────────────────────────────────────────────
class _Header extends StatelessWidget {
  final int round;
  const _Header({required this.round});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: const BoxDecoration(
        color: Color(0xFF2E7D52),
        border: Border(bottom: BorderSide(color: Color(0xFF256644))),
      ),
      child: Row(children: [
        const Text('🦁', style: TextStyle(fontSize: 22)),
        const SizedBox(width: 10),
        const Text('동물원 타일',
            style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold)),
        const SizedBox(width: 12),
        if (round > 0)
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                  color: Colors.white.withValues(alpha: 0.8)),
            ),
            child: Text('Round $round',
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold)),
          ),
        const Spacer(),
        TextButton.icon(
          onPressed: () => _confirmReset(context),
          icon: const Icon(Icons.refresh, size: 16, color: Colors.white70),
          label: const Text('초기화',
              style: TextStyle(color: Colors.white70, fontSize: 12)),
          style: TextButton.styleFrom(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 4)),
        ),
      ]),
    );
  }

  void _confirmReset(BuildContext context) {
    showDialog(
      context: context,
      builder: (d) => AlertDialog(
        backgroundColor: Colors.white,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Text('게임 초기화',
            style: TextStyle(color: Color(0xFF2D3748))),
        content: const Text('모든 타일과 게임판을 초기화합니다.',
            style: TextStyle(color: Color(0xFF718096))),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(d),
              child: const Text('취소',
                  style: TextStyle(color: Color(0xFF718096)))),
          ElevatedButton(
            onPressed: () {
              context.read<GameState>().resetGame();
              Navigator.pop(d);
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red[700]),
            child: const Text('초기화'),
          ),
        ],
      ),
    );
  }
}

// ── 좌측: 타일 뽑기 패널 ──────────────────────────────────────
class _DrawPanel extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final state = context.watch<GameState>();

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 헤더 행
          Row(children: [
            const Text('🎲', style: TextStyle(fontSize: 16)),
            const SizedBox(width: 6),
            const Text('타일 뽑기',
                style: TextStyle(
                    color: Color(0xFF2D3748),
                    fontSize: 15,
                    fontWeight: FontWeight.bold)),
            const Spacer(),
            _BagCounter(labelA: state.remainA, labelB: state.remainB),
          ]),
          const SizedBox(height: 8),

          // 슬롯 그룹 A / B + 하단 다음라운드 버튼 / 초기 뽑기 버튼
          if (state.hasSlots) ...[
            const SizedBox(height: 14),
            _groupHeader('A', const Color(0xFF4299E1)),
            const SizedBox(height: 8),
            Expanded(
              child: _SlotRow(
                  group: 'A', color: const Color(0xFF4299E1)),
            ),
            const SizedBox(height: 12),
            _groupHeader('B', const Color(0xFFED8936)),
            const SizedBox(height: 8),
            Expanded(
              child: _SlotRow(
                  group: 'B', color: const Color(0xFFED8936)),
            ),
            const SizedBox(height: 12),
            // 다음 라운드 버튼 — 그룹B 아래
            SizedBox(
              width: double.infinity,
              height: 44,
              child: ElevatedButton.icon(
                onPressed: (state.remainA >= 4 && state.remainB >= 4)
                    ? () => state.prepareRound()
                    : null,
                icon: const Icon(Icons.casino, size: 18),
                label: Text(
                  '다음 라운드 (Round ${state.currentRound + 1})',
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF00B355),
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: const Color(0xFFCBD5E0),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
              ),
            ),
            if (state.remainA < 4 || state.remainB < 4)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Center(
                  child: Text('🎉 모든 타일이 소진되었습니다!',
                      style: TextStyle(
                          color: Colors.amber[700], fontSize: 11)),
                ),
              ),
          ] else ...[
            // 초기 상태: 뽑기 시작 버튼 + 안내
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton.icon(
                onPressed: () => state.prepareRound(),
                icon: const Icon(Icons.casino, size: 20),
                label: const Text(
                  '타일 뽑기 시작',
                  style: TextStyle(
                      fontSize: 14, fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF00B355),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
              ),
            ),
            Expanded(
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text('🎲', style: TextStyle(fontSize: 44)),
                    const SizedBox(height: 10),
                    Text('버튼을 눌러 타일을 뽑으세요',
                        style: TextStyle(
                            color: const Color(0xFF718096),
                            fontSize: 13)),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _groupHeader(String label, Color color) {
    return Row(children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: color.withValues(alpha: 0.5)),
        ),
        child: Text('그룹 $label',
            style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.bold)),
      ),
      const SizedBox(width: 8),
      Text('각 칸을 탭해서 공개!',
          style: TextStyle(color: const Color(0xFF718096), fontSize: 11)),
    ]);
  }
}

// ── 슬롯 한 줄 (4개) ──────────────────────────────────────────
class _SlotRow extends StatelessWidget {
  final String group;
  final Color color;
  const _SlotRow({required this.group, required this.color});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<GameState>();
    final slots = group == 'A' ? state.slotsA : state.slotsB;
    if (slots == null) return const SizedBox.shrink();

    return Row(
      children: List.generate(4, (i) {
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: _RouletteTile(
              key: ValueKey('$group-$i-${state.currentRound}'),
              slot: slots[i],
              group: group,
              index: i,
              groupColor: color,
            ),
          ),
        );
      }),
    );
  }
}

// ── 룰렛 타일 (원판 룰렛) ────────────────────────────────────
class _RouletteTile extends StatefulWidget {
  final TileSlot slot;
  final String group;
  final int index;
  final Color groupColor;

  const _RouletteTile({
    super.key,
    required this.slot,
    required this.group,
    required this.index,
    required this.groupColor,
  });

  @override
  State<_RouletteTile> createState() => _RouletteTileState();
}

class _RouletteTileState extends State<_RouletteTile>
    with SingleTickerProviderStateMixin {
  // 바운스 컨트롤러
  late AnimationController _bounceCtrl;
  late Animation<double> _bounceAnim;

  // 타이머 기반 순환
  Timer? _timer;
  int _currentIdx = 0;   // 현재 보여주는 동물 인덱스
  int _elapsed = 0;      // 경과 ms
  int _intervalMs = 80;  // 현재 타이머 간격

  bool _revealed = false;
  bool _spinning = false;

  static const _totalMs = 2200; // 전체 스핀 시간

  @override
  void initState() {
    super.initState();
    _bounceCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 480),
    );
    _bounceAnim = TweenSequence([
      TweenSequenceItem(
          tween: Tween(begin: 1.0, end: 1.22)
              .chain(CurveTween(curve: Curves.easeOut)),
          weight: 30),
      TweenSequenceItem(
          tween: Tween(begin: 1.22, end: 0.92)
              .chain(CurveTween(curve: Curves.easeIn)),
          weight: 30),
      TweenSequenceItem(
          tween: Tween(begin: 0.92, end: 1.04)
              .chain(CurveTween(curve: Curves.easeOut)),
          weight: 20),
      TweenSequenceItem(
          tween: Tween(begin: 1.04, end: 1.0)
              .chain(CurveTween(curve: Curves.easeIn)),
          weight: 20),
    ]).animate(_bounceCtrl);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _bounceCtrl.dispose();
    super.dispose();
  }

  void _startSpin() {
    if (_revealed || _spinning) return;

    final rng = Random();
    _elapsed = 0;
    _intervalMs = 60; // 처음엔 빠르게
    _currentIdx = rng.nextInt(kAnimals.length); // 랜덤 시작 위치

    setState(() => _spinning = true);
    _scheduleTick();
  }

  void _scheduleTick() {
    _timer?.cancel();
    _timer = Timer(Duration(milliseconds: _intervalMs), () {
      if (!mounted) return;
      _elapsed += _intervalMs;

      // 1400ms 이후부터 점점 감속
      if (_elapsed > 1400) {
        _intervalMs = (_intervalMs * 1.15).clamp(60, 500).round();
      }

      // 종료 조건: 시간 초과 AND 현재 인덱스가 결과 동물
      final resultIdx = kAnimals.indexOf(widget.slot.result);
      if (_elapsed >= _totalMs && _currentIdx == resultIdx) {
        _finish();
        return;
      }

      // 아직 결과 동물 아니거나 시간 부족하면 계속 순환
      // (시간이 다 됐어도 결과 동물이 될 때까지 한 바퀴 더)
      setState(() {
        _currentIdx = (_currentIdx + 1) % kAnimals.length;
      });
      _scheduleTick();
    });
  }

  void _finish() {
    _timer?.cancel();
    setState(() {
      _spinning = false;
      _revealed = true;
    });
    context.read<GameState>().setSlotState(
        widget.group, widget.index, SlotState.revealed);
    _bounceCtrl.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final showHidden   = !_spinning && !_revealed;
    final showSpinning = _spinning && !_revealed;

    return GestureDetector(
      onTap: showHidden ? _startSpin : null,
      child: AnimatedBuilder(
        animation: _bounceCtrl,
        builder: (_, __) => Transform.scale(
          scale: _revealed ? _bounceAnim.value : 1.0,
          child: SizedBox.expand(
            child: showHidden
                ? _buildHidden()
                : (showSpinning
                    ? _buildSpinning(kAnimals[_currentIdx])
                    : _buildRevealed()),
          ),
        ),
      ),
    );
  }

  // ? 카드
  Widget _buildHidden() {
    return Container(
      decoration: BoxDecoration(
        color: widget.groupColor.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: widget.groupColor.withValues(alpha: 0.45), width: 1.5),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: widget.groupColor.withValues(alpha: 0.15),
              shape: BoxShape.circle,
              border: Border.all(
                  color: widget.groupColor.withValues(alpha: 0.5),
                  width: 1.5),
            ),
            child: Center(
              child: Text('?',
                  style: TextStyle(
                      color: widget.groupColor,
                      fontSize: 26,
                      fontWeight: FontWeight.bold)),
            ),
          ),
          const SizedBox(height: 8),
          Text('탭!',
              style: TextStyle(
                  color: widget.groupColor.withValues(alpha: 0.7),
                  fontSize: 12,
                  fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  // 순환 중: 현재 동물 이미지를 빠르게 교체
  Widget _buildSpinning(Animal current) {
    return AnimatedSwitcher(
      duration: Duration(milliseconds: (_intervalMs * 0.7).round().clamp(30, 200)),
      transitionBuilder: (child, anim) => FadeTransition(
        opacity: anim,
        child: ScaleTransition(scale: Tween(begin: 0.85, end: 1.0).animate(anim), child: child),
      ),
      child: Container(
        key: ValueKey(_currentIdx),
        decoration: BoxDecoration(
          color: current.color.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: current.color.withValues(alpha: 0.5), width: 1.5),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Expanded(
              flex: 3,
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Image.asset(current.asset, fit: BoxFit.contain),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(current.label,
                  style: TextStyle(
                      color: current.color,
                      fontSize: 12,
                      fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  // 결과 공개
  Widget _buildRevealed() {
    final animal = widget.slot.result;
    return Container(
      decoration: BoxDecoration(
        color: animal.color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: animal.color.withValues(alpha: 0.85), width: 2),
        boxShadow: [
          BoxShadow(
              color: animal.color.withValues(alpha: 0.4),
              blurRadius: 14,
              spreadRadius: 1)
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Expanded(
            flex: 3,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Image.asset(animal.asset, fit: BoxFit.contain),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(animal.label,
                style: TextStyle(
                    color: animal.color,
                    fontSize: 12,
                    fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}

// ── 주머니 카운터 ─────────────────────────────────────────────
class _BagCounter extends StatelessWidget {
  final int labelA;
  final int labelB;
  const _BagCounter({required this.labelA, required this.labelB});

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      _chip('A', labelA, const Color(0xFF4299E1)),
      const SizedBox(width: 6),
      _chip('B', labelB, const Color(0xFFED8936)),
    ]);
  }

  Widget _chip(String label, int count, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text('주머니$label: $count',
          style: TextStyle(
              color: color, fontSize: 11, fontWeight: FontWeight.bold)),
    );
  }
}

// ── 우측: 게임판 패널 ─────────────────────────────────────────
class _BoardPanel extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final state = context.watch<GameState>();

    // 타일 카운트 집계
    final counts = <Animal, int>{};
    for (final col in state.board) {
      for (final cell in col) {
        if (cell != null) counts[cell] = (counts[cell] ?? 0) + 1;
      }
    }

    return Container(
      color: const Color(0xFFEBF4FF),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── 헤더 ──
          Row(children: [
            const Text('🗺️', style: TextStyle(fontSize: 15)),
            const SizedBox(width: 6),
            const Text('게임판',
                style: TextStyle(
                    color: Color(0xFF2D3748),
                    fontSize: 14,
                    fontWeight: FontWeight.bold)),
            const SizedBox(width: 8),
            Text('${_countTiles(state.board)} / 20',
                style: const TextStyle(
                    color: Color(0xFF718096), fontSize: 11)),
          ]),
          const SizedBox(height: 8),

          // ── 메인 영역: 그리드 + 오른쪽 사이드 ──
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ── 5×5 그리드 (Expanded) ──
                Expanded(child: _buildGrid(context, state)),
                const SizedBox(width: 8),
                // ── 오른쪽 사이드: 동물별 선택+카운트 ──
                _buildSidePanel(context, state, counts),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // 5×5 그리드
  Widget _buildGrid(BuildContext context, GameState state) {
    return LayoutBuilder(builder: (ctx, bc) {
      // 셀 크기: 가로 기준으로 계산 (행 번호 22px, 패딩 제외)
      // 가로 = 5셀 * (cellSize + 4px padding)
      // 세로도 동일하게 정사각형
      final availW = bc.maxWidth - 22; // 행번호 폭 제외
      final cellSize = (availW - 4 * 4) / 5; // 5칸, 패딩 4px*4개

      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 열 라벨 (A~E) — cellSize 기준으로 정확히 맞춤
          Row(children: [
            const SizedBox(width: 22),
            ...List.generate(5, (col) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: SizedBox(
                width: cellSize,
                child: Center(
                  child: Text(
                    ['A', 'B', 'C', 'D', 'E'][col],
                    style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF718096)),
                  ),
                ),
              ),
            )),
          ]),
          const SizedBox(height: 4),
          // 5개 행
          ...List.generate(5, (rowFromTop) {
            final row = 4 - rowFromTop;
            return Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  // 행 번호
                  SizedBox(
                    width: 22,
                    child: Center(
                      child: Text('${row + 1}',
                          style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF718096))),
                    ),
                  ),
                  // 5개 셀
                  ...List.generate(5, (col) {
                    final animal = state.board[col][row];
                    final isSelected = state.selectedAnimal == animal &&
                        animal != null;
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: GestureDetector(
                        onTap: () => state.setBoard(col, row),
                        child: SizedBox(
                          width: cellSize,
                          height: cellSize,
                          child: animal == null
                              ? Container(
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFE2E8F0),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                        color: const Color(0xFFCBD5E0)),
                                  ),
                                )
                              : Stack(children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: Image.asset(animal.asset,
                                        width: cellSize,
                                        height: cellSize,
                                        fit: BoxFit.contain),
                                  ),
                                  // 같은 타일 선택 중이면 재클릭 힌트 오버레이
                                  if (isSelected)
                                    Container(
                                      decoration: BoxDecoration(
                                        color: Colors.red
                                            .withValues(alpha: 0.15),
                                        borderRadius:
                                            BorderRadius.circular(8),
                                        border: Border.all(
                                            color: Colors.red
                                                .withValues(alpha: 0.6),
                                            width: 1.5),
                                      ),
                                    ),
                                ]),
                        ),
                      ),
                    );
                  }),
                ],
              ),
            );
          }),
          // 하단 라인 + 안내
          Padding(
            padding: const EdgeInsets.only(left: 22, top: 2),
            child: Row(
              children: List.generate(5, (_) => Expanded(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  height: 2,
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E0),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              )),
            ),
          ),
          const SizedBox(height: 2),
          const Padding(
            padding: EdgeInsets.only(left: 22),
            child: Text('▲ 아래(1행)부터 쌓임',
                style: TextStyle(fontSize: 9, color: Color(0xFFAEB8C2))),
          ),
        ],
      );
    });
  }

  // 오른쪽 사이드: 동물별 (선택버튼 + 카운트) + 지우기 버튼
  Widget _buildSidePanel(
      BuildContext context, GameState state, Map<Animal, int> counts) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        // 동물 5개
        ...kAnimals.map((a) {
          final sel = state.selectedAnimal == a && !state.eraseMode;
          final n = counts[a] ?? 0;
          return GestureDetector(
            onTap: () => state.selectAnimal(sel ? null : a),
            child: Container(
              width: 52,
              padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 4),
              decoration: BoxDecoration(
                color: sel
                    ? a.color.withValues(alpha: 0.2)
                    : const Color(0xFFF0F4F8),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: sel ? a.color : const Color(0xFFCBD5E0),
                  width: sel ? 2 : 1,
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: Image.asset(a.asset,
                        width: 26, height: 26, fit: BoxFit.contain),
                  ),
                  const SizedBox(height: 2),
                  Container(
                    height: 1,
                    color: sel
                        ? a.color.withValues(alpha: 0.3)
                        : const Color(0xFFCBD5E0),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$n',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: n > 0 ? a.color : const Color(0xFFAEB8C2),
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
        // 지우기 버튼
        GestureDetector(
          onTap: () => state.toggleErase(),
          child: Container(
            width: 52,
            padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 4),
            decoration: BoxDecoration(
              color: state.eraseMode
                  ? Colors.red.withValues(alpha: 0.12)
                  : const Color(0xFFF0F4F8),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: state.eraseMode ? Colors.red : const Color(0xFFCBD5E0),
                width: state.eraseMode ? 2 : 1,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.delete_outline,
                    size: 26,
                    color: state.eraseMode
                        ? Colors.red
                        : const Color(0xFF718096)),
                const SizedBox(height: 2),
                Container(height: 1, color: const Color(0xFFCBD5E0)),
                const SizedBox(height: 2),
                Text(
                  '지우기',
                  style: TextStyle(
                    fontSize: 8,
                    fontWeight: state.eraseMode
                        ? FontWeight.bold
                        : FontWeight.normal,
                    color: state.eraseMode
                        ? Colors.red
                        : const Color(0xFF718096),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  int _countTiles(List<List<Animal?>> board) {
    int n = 0;
    for (final col in board) {
      for (final cell in col) {
        if (cell != null) n++;
      }
    }
    return n;
  }
}

// ── 좁은 화면용 탭 ────────────────────────────────────────────
class _TabLayout extends StatefulWidget {
  @override
  State<_TabLayout> createState() => _TabLayoutState();
}

class _TabLayoutState extends State<_TabLayout>
    with SingleTickerProviderStateMixin {
  late TabController _tab;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        TabBar(
          controller: _tab,
          labelColor: const Color(0xFF00B355),
          unselectedLabelColor: const Color(0xFF718096),
          indicatorColor: const Color(0xFF00B355),
          tabs: const [
            Tab(text: '🎲 타일 뽑기'),
            Tab(text: '🗺️ 게임판'),
          ],
        ),
        Expanded(
          child: TabBarView(
            controller: _tab,
            children: [_DrawPanel(), _BoardPanel()],
          ),
        ),
      ],
    );
  }
}

// ── 게임 로그 패널 ────────────────────────────────────────────
class _LogPanel extends StatefulWidget {
  const _LogPanel();

  @override
  State<_LogPanel> createState() => _LogPanelState();
}

class _LogPanelState extends State<_LogPanel> {
  final ScrollController _scroll = ScrollController();
  bool _expanded = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  // 로그 타입별 스타일
  static const _typeColors = {
    LogType.round:  Color(0xFF2E7D52),
    LogType.reveal: Color(0xFF3182CE),
    LogType.board:  Color(0xFFDD6B20),
    LogType.erase:  Color(0xFF9B2C2C),
    LogType.reset:  Color(0xFF6B46C1),
    LogType.system: Color(0xFF718096),
  };

  static const _typeBg = {
    LogType.round:  Color(0xFFE6F4EE),
    LogType.reveal: Color(0xFFEBF8FF),
    LogType.board:  Color(0xFFFFF5E6),
    LogType.erase:  Color(0xFFFFF5F5),
    LogType.reset:  Color(0xFFF5F0FF),
    LogType.system: Color(0xFFF7FAFC),
  };

  String _timeStr(DateTime t) {
    final h = t.hour.toString().padLeft(2, '0');
    final m = t.minute.toString().padLeft(2, '0');
    final s = t.second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  void didUpdateWidget(_LogPanel old) {
    super.didUpdateWidget(old);
    // 새 로그 추가 시 자동 스크롤
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<GameState>();
    final logs = state.logs;
    final panelH = _expanded ? 200.0 : 120.0;

    return Container(
      color: const Color(0xFFFAF9F7),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // ── 헤더 바 ──
          GestureDetector(
            onTap: () => setState(() => _expanded = !_expanded),
            child: Container(
              height: 32,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: const BoxDecoration(
                color: Color(0xFFF0EDE6),
              ),
              child: Row(children: [
                const Text('📋', style: TextStyle(fontSize: 13)),
                const SizedBox(width: 6),
                const Text('게임 로그',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF2D3748))),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2E7D52).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text('${logs.length}',
                      style: const TextStyle(
                          fontSize: 10,
                          color: Color(0xFF2E7D52),
                          fontWeight: FontWeight.bold)),
                ),
                const Spacer(),
                // 지우기 버튼
                if (logs.isNotEmpty)
                  GestureDetector(
                    onTap: () {
                      state.logs.clear();
                      state.addLog(LogType.system, '로그가 지워졌습니다.', emoji: '🗑️');
                    },
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8),
                      child: Text('지우기',
                          style: TextStyle(fontSize: 10, color: Color(0xFF718096))),
                    ),
                  ),
                Icon(
                  _expanded ? Icons.expand_more : Icons.expand_less,
                  size: 16,
                  color: const Color(0xFF718096),
                ),
              ]),
            ),
          ),
          // ── 로그 목록 ──
          SizedBox(
            height: panelH,
            child: logs.isEmpty
                ? Center(
                    child: Text('아직 기록이 없습니다.',
                        style: TextStyle(
                            fontSize: 12, color: Colors.grey[400])),
                  )
                : ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 6),
                    itemCount: logs.length,
                    itemBuilder: (_, i) {
                      final entry = logs[i];
                      final color = _typeColors[entry.type]!;
                      final bg = _typeBg[entry.type]!;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // 타임스탬프
                            SizedBox(
                              width: 62,
                              child: Text(
                                _timeStr(entry.time),
                                style: const TextStyle(
                                    fontSize: 10,
                                    color: Color(0xFF9EA9B4),
                                    fontFeatures: [
                                      FontFeature.tabularFigures()
                                    ]),
                              ),
                            ),
                            // 이모지 + 메시지
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: bg,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                      color: color.withValues(alpha: 0.25)),
                                ),
                                child: Row(children: [
                                  if (entry.emoji != null) ...[
                                    Text(entry.emoji!,
                                        style:
                                            const TextStyle(fontSize: 12)),
                                    const SizedBox(width: 5),
                                  ],
                                  Expanded(
                                    child: Text(entry.message,
                                        style: TextStyle(
                                            fontSize: 11,
                                            color: color,
                                            fontWeight: FontWeight.w500)),
                                  ),
                                ]),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
