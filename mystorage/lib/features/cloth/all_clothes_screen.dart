import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../data/models/cloth.dart';
import '../../data/models/tag.dart';
import '../../data/repositories/cloth_repository.dart';
import '../../l10n/app_localizations.dart';
import '../../services/ai_tag_service.dart';
import '../../core/widgets/app_loading.dart';

enum _ViewMode { grid, tree }

class AllClothesScreen extends StatefulWidget {
  const AllClothesScreen({super.key});

  @override
  State<AllClothesScreen> createState() => _AllClothesScreenState();
}

class _AllClothesScreenState extends State<AllClothesScreen>
    with SingleTickerProviderStateMixin {
  final _repo = ClothRepository();
  final _aiService = AiTagService();
  late final TabController _tab;

  List<Cloth> _clothes = [];
  bool _loading = true;
  String? _error;
  _ViewMode _viewMode = _ViewMode.grid;
  int _tabIndex = 0;

  bool _classifying = false;
  int _classifyDone = 0;
  int _classifyTotal = 0;

  static const _groupOrder = ['아우터', '상위', '하위', '액세사리'];

  static const _outerKw = ['코트', '트렌치', '패딩', '다운', '가디건', '재킷', '잠바', '바람막이', '조끼', '점퍼', 'coat', 'jacket', 'parka', 'down', 'cardigan', 'windbreaker', 'vest', 'blazer'];
  static const _topKw = ['티셔츠', '반팔', '롱슬리브', '셔츠', '블라우스', '니트', '스웨터', '후드', '맨투맨', '탑', '크롭', 't-shirt', 'tshirt', 'shirt', 'blouse', 'knit', 'sweater', 'hoodie', 'sweatshirt', 'top'];
  static const _bottomKw = ['청바지', '데님', '슬랙스', '트라우저', '치노', '면바지', '숏팬츠', '팬츠', '스커트', '원피스', '점프수트', 'jeans', 'denim', 'pants', 'trousers', 'shorts', 'skirt', 'dress', 'jumpsuit'];
  static const _accKw = ['모자', '비니', '스카프', '넥타이', '벨트', '가방', '장갑', '양말', 'hat', 'cap', 'beanie', 'scarf', 'tie', 'belt', 'bag', 'gloves', 'socks'];

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 2, vsync: this);
    _tab.addListener(() {
      if (!_tab.indexIsChanging && mounted) {
        setState(() => _tabIndex = _tab.index);
      }
    });
    _load();
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() { _loading = true; _error = null; });
    final start = DateTime.now();
    try {
      final clothes = await _repo.fetchAllByOrg();
      final elapsed = DateTime.now().difference(start).inMilliseconds;
      if (elapsed < 3000) {
        await Future.delayed(Duration(milliseconds: 3000 - elapsed));
      }
      if (mounted) setState(() { _clothes = clothes; _loading = false; });
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  bool _hasUncategorized() =>
      _clothes.any((c) => c.tags.every((t) => t.category != 'group'));

  static String? _deriveGroup(Cloth cloth) {
    // 1순위: type 태그 (가장 신뢰도 높음)
    final typeTag = cloth.tags
        .where((t) => t.category == 'type')
        .map((t) => t.name.toLowerCase())
        .firstOrNull;
    if (typeTag != null) {
      if (_outerKw.any((k) => typeTag.contains(k))) return '아우터';
      if (_topKw.any((k) => typeTag.contains(k))) return '상위';
      if (_bottomKw.any((k) => typeTag.contains(k))) return '하위';
      if (_accKw.any((k) => typeTag.contains(k))) return '액세사리';
    }

    // 2순위: 옷 이름 + 모든 태그 값을 합쳐서 키워드 탐색
    final combined = [
      if (cloth.name != null) cloth.name!.toLowerCase(),
      ...cloth.tags.map((t) => t.name.toLowerCase()),
    ].join(' ');

    if (combined.isEmpty) return null;
    if (_outerKw.any((k) => combined.contains(k))) return '아우터';
    if (_topKw.any((k) => combined.contains(k))) return '상위';
    if (_bottomKw.any((k) => combined.contains(k))) return '하위';
    if (_accKw.any((k) => combined.contains(k))) return '액세사리';

    return null;
  }

  Future<void> _autoClassify() async {
    final uncategorized = _clothes
        .where((c) => c.tags.every((t) => t.category != 'group'))
        .toList();
    if (uncategorized.isEmpty) return;

    setState(() {
      _classifying = true;
      _classifyDone = 0;
      _classifyTotal = uncategorized.length;
    });

    int classified = 0;

    for (final cloth in uncategorized) {
      try {
        String? group = _deriveGroup(cloth);

        if (group == null && cloth.photoUrl != null) {
          final result = await _aiService.analyzeUrl(cloth.photoUrl!);
          group = result.tags
              .where((t) => t.category == 'group')
              .map((t) => t.name)
              .firstOrNull;
        }

        if (group != null) {
          final updatedTags = [
            ...cloth.tags.map((t) => Tag(
                  id: '',
                  name: t.name,
                  category: t.category,
                  aiGenerated: t.aiGenerated,
                )),
            Tag(id: '', name: group, category: 'group', aiGenerated: true),
          ];
          await _repo.updateTags(cloth.id, updatedTags);
          classified++;
        }
      } catch (_) {}
      if (mounted) setState(() => _classifyDone++);
    }

    await _load();
    if (mounted) {
      setState(() => _classifying = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).classifyDone(classified)),
          backgroundColor: const Color(0xFF8B7355),
        ),
      );
    }
  }

  Map<String, List<Cloth>> _groupByStorage() {
    final map = <String, List<Cloth>>{};
    for (final c in _clothes) {
      map.putIfAbsent(c.storageName ?? '', () => []).add(c);
    }
    return Map.fromEntries(
      map.entries.toList()
        ..sort((a, b) {
          if (a.key.isEmpty) return 1;
          if (b.key.isEmpty) return -1;
          return a.key.compareTo(b.key);
        }),
    );
  }

  Map<String, List<Cloth>> _groupByCategory() {
    final map = <String, List<Cloth>>{};
    for (final c in _clothes) {
      final groupTag = c.tags
          .where((t) => t.category == 'group')
          .map((t) => t.name)
          .firstOrNull;
      map.putIfAbsent(groupTag ?? '', () => []).add(c);
    }
    final ordered = <String, List<Cloth>>{};
    for (final g in _groupOrder) {
      if (map.containsKey(g)) ordered[g] = map[g]!;
    }
    if (map.containsKey('')) ordered[''] = map['']!;
    return ordered;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final showClassifyFab =
        _tabIndex == 1 && !_classifying && !_loading && _hasUncategorized();

    return Scaffold(
      backgroundColor: const Color(0xFFF7F3EE),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF7F3EE),
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, size: 20, color: Color(0xFF2C2416)),
          onPressed: () => context.pop(),
        ),
        title: Text(
          l10n.allClothesTitle.toUpperCase(),
          style: GoogleFonts.cormorant(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            letterSpacing: 3,
            color: const Color(0xFF2C2416),
          ).copyWith(fontFamilyFallback: const ['ChosunSm']),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: Icon(
              _viewMode == _ViewMode.grid
                  ? Icons.format_list_bulleted
                  : Icons.grid_view,
              size: 20,
              color: const Color(0xFF2C2416),
            ),
            onPressed: () => setState(() {
              _viewMode = _viewMode == _ViewMode.grid
                  ? _ViewMode.tree
                  : _ViewMode.grid;
            }),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(49),
          child: Column(
            children: [
              const Divider(height: 1, color: Color(0xFFE8E0D5)),
              TabBar(
                controller: _tab,
                labelColor: const Color(0xFF2C2416),
                unselectedLabelColor: const Color(0xFFBBAA95),
                indicatorColor: const Color(0xFF8B7355),
                indicatorWeight: 1.5,
                labelStyle: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                ).copyWith(fontFamilyFallback: const ['ChosunSm']),
                unselectedLabelStyle: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ).copyWith(fontFamilyFallback: const ['ChosunSm']),
                tabs: [
                  Tab(text: l10n.byStorage),
                  Tab(text: l10n.byCategory),
                ],
              ),
            ],
          ),
        ),
      ),
      body: _loading
          ? const AppLoading()
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        l10n.loadFailed,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          color: const Color(0xFF9B8E7E),
                        ).copyWith(fontFamilyFallback: const ['ChosunSm']),
                      ),
                      const SizedBox(height: 12),
                      TextButton(onPressed: _load, child: Text(l10n.retry)),
                    ],
                  ),
                )
              : _clothes.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.checkroom, size: 44, color: Color(0xFFD5C9BB)),
                          const SizedBox(height: 20),
                          Text(
                            l10n.addClothHint,
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              color: const Color(0xFF9B8E7E),
                            ).copyWith(fontFamilyFallback: const ['ChosunSm']),
                          ),
                        ],
                      ),
                    )
                  : Column(
                      children: [
                        if (_classifying)
                          LinearProgressIndicator(
                            value: _classifyTotal > 0
                                ? _classifyDone / _classifyTotal
                                : null,
                            backgroundColor: const Color(0xFFE8E0D5),
                            valueColor: const AlwaysStoppedAnimation(
                              Color(0xFF8B7355),
                            ),
                            minHeight: 2,
                          ),
                        Expanded(
                          child: TabBarView(
                            controller: _tab,
                            children: [
                              _ClothesView(
                                grouped: _groupByStorage(),
                                showStorageName: false,
                                viewMode: _viewMode,
                                onRefresh: _load,
                              ),
                              _ClothesView(
                                grouped: _groupByCategory(),
                                showStorageName: true,
                                uncategorizedLabel: l10n.groupUncategorized,
                                viewMode: _viewMode,
                                onRefresh: _load,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
      floatingActionButton: showClassifyFab
          ? FloatingActionButton.extended(
              onPressed: _autoClassify,
              backgroundColor: const Color(0xFF8B7355),
              foregroundColor: Colors.white,
              elevation: 0,
              icon: const Icon(Icons.auto_fix_high, size: 18),
              label: Text(
                l10n.autoClassify,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ).copyWith(fontFamilyFallback: const ['ChosunSm']),
              ),
            )
          : null,
    );
  }
}

class _ClothesView extends StatelessWidget {
  final Map<String, List<Cloth>> grouped;
  final bool showStorageName;
  final String? uncategorizedLabel;
  final _ViewMode viewMode;
  final VoidCallback onRefresh;

  const _ClothesView({
    required this.grouped,
    required this.showStorageName,
    required this.viewMode,
    required this.onRefresh,
    this.uncategorizedLabel,
  });

  String _sectionLabel(String key, AppLocalizations l10n) =>
      key.isEmpty ? (uncategorizedLabel ?? l10n.groupUncategorized) : key;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final keys = grouped.keys.toList();

    if (viewMode == _ViewMode.tree) {
      return ListView(
        padding: const EdgeInsets.only(top: 8, bottom: 100),
        children: keys.map((key) {
          return _TreeSection(
            label: _sectionLabel(key, l10n),
            clothes: grouped[key]!,
            isEmpty: key.isEmpty,
            showStorageName: showStorageName,
            onRefresh: onRefresh,
          );
        }).toList(),
      );
    }

    return CustomScrollView(
      slivers: [
        for (final key in keys) ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                  20, key == keys.first ? 24 : 32, 20, 10),
              child: Row(
                children: [
                  Text(
                    _sectionLabel(key, l10n).toUpperCase(),
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: key.isEmpty
                          ? const Color(0xFFBBAA95)
                          : const Color(0xFF8B7355),
                      letterSpacing: 1.2,
                    ).copyWith(fontFamilyFallback: const ['ChosunSm']),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${grouped[key]!.length}',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      color: const Color(0xFFBBAA95),
                    ).copyWith(fontFamilyFallback: const ['ChosunSm']),
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverGrid(
              delegate: SliverChildBuilderDelegate(
                (_, i) {
                  final cloth = grouped[key]![i];
                  return _AllClothCard(
                    cloth: cloth,
                    showStorageName: showStorageName,
                    onTap: () => context
                        .push('/cloth/${cloth.id}')
                        .then((_) => onRefresh()),
                  );
                },
                childCount: grouped[key]!.length,
              ),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                childAspectRatio: 0.78,
                mainAxisSpacing: 20,
                crossAxisSpacing: 12,
              ),
            ),
          ),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: 100)),
      ],
    );
  }
}

// ── 파일 탐색기 스타일 트리 ──────────────────────────────

class _TreeSection extends StatefulWidget {
  final String label;
  final List<Cloth> clothes;
  final bool isEmpty;
  final bool showStorageName;
  final VoidCallback onRefresh;

  const _TreeSection({
    required this.label,
    required this.clothes,
    required this.isEmpty,
    required this.showStorageName,
    required this.onRefresh,
  });

  @override
  State<_TreeSection> createState() => _TreeSectionState();
}

class _TreeSectionState extends State<_TreeSection> {
  bool _expanded = true;

  @override
  Widget build(BuildContext context) {
    final accentColor = widget.isEmpty
        ? const Color(0xFFBBAA95)
        : const Color(0xFF8B7355);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: () => setState(() => _expanded = !_expanded),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Row(
              children: [
                Icon(
                  _expanded ? Icons.folder_open : Icons.folder,
                  size: 18,
                  color: accentColor,
                ),
                const SizedBox(width: 10),
                Text(
                  widget.label.toUpperCase(),
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: accentColor,
                    letterSpacing: 1.2,
                  ).copyWith(fontFamilyFallback: const ['ChosunSm']),
                ),
                const SizedBox(width: 8),
                Text(
                  '${widget.clothes.length}',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    color: const Color(0xFFBBAA95),
                  ).copyWith(fontFamilyFallback: const ['ChosunSm']),
                ),
                const Spacer(),
                Icon(
                  _expanded
                      ? Icons.keyboard_arrow_up
                      : Icons.keyboard_arrow_down,
                  size: 16,
                  color: const Color(0xFFBBAA95),
                ),
              ],
            ),
          ),
        ),
        if (_expanded)
          Padding(
            padding: const EdgeInsets.only(left: 20),
            child: Column(
              children: widget.clothes.asMap().entries.map((e) {
                final isLast = e.key == widget.clothes.length - 1;
                final cloth = e.value;
                return _TreeClothItem(
                  cloth: cloth,
                  isLast: isLast,
                  showStorageName: widget.showStorageName,
                  onTap: () => context
                      .push('/cloth/${cloth.id}')
                      .then((_) => widget.onRefresh()),
                );
              }).toList(),
            ),
          ),
        const Divider(
          height: 1,
          indent: 20,
          endIndent: 20,
          color: Color(0xFFE8E0D5),
        ),
      ],
    );
  }
}

class _TreeClothItem extends StatelessWidget {
  final Cloth cloth;
  final bool isLast;
  final bool showStorageName;
  final VoidCallback onTap;

  const _TreeClothItem({
    required this.cloth,
    required this.isLast,
    required this.showStorageName,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final subtitle = showStorageName
        ? cloth.storageName
        : cloth.tags.isNotEmpty
            ? cloth.tags.take(3).map((t) => t.name).join('  ·  ')
            : null;

    return InkWell(
      onTap: onTap,
      child: SizedBox(
        height: 70,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              width: 28,
              height: 70,
              child: CustomPaint(
                painter: _TreeLinePainter(isLast: isLast),
              ),
            ),
            const SizedBox(width: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: SizedBox(
                width: 50,
                height: 50,
                child: cloth.photoUrl != null
                    ? Image.network(
                        cloth.photoUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => _thumb(),
                      )
                    : _thumb(),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    cloth.name ?? l10n.noName,
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF2C2416),
                    ).copyWith(fontFamilyFallback: const ['ChosunSm']),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        if (showStorageName)
                          const Padding(
                            padding: EdgeInsets.only(right: 3),
                            child: Icon(
                              Icons.inventory_2_outlined,
                              size: 10,
                              color: Color(0xFFBBAA95),
                            ),
                          ),
                        Flexible(
                          child: Text(
                            subtitle,
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              color: const Color(0xFF9B8E7E),
                            ).copyWith(
                                fontFamilyFallback: const ['ChosunSm']),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right,
              size: 16,
              color: Color(0xFFBBAA95),
            ),
            const SizedBox(width: 16),
          ],
        ),
      ),
    );
  }

  Widget _thumb() => Container(
        color: const Color(0xFFEDE7DD),
        child: const Center(
          child: Icon(Icons.checkroom, size: 22, color: Color(0xFFBBAA95)),
        ),
      );
}

class _TreeLinePainter extends CustomPainter {
  final bool isLast;
  const _TreeLinePainter({required this.isLast});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFD5C9BB)
      ..strokeWidth = 1.0
      ..strokeCap = StrokeCap.round;

    final x = size.width * 0.5;
    final midY = size.height * 0.5;

    // 세로선: 마지막 항목은 중간까지, 아니면 끝까지
    canvas.drawLine(Offset(x, 0), Offset(x, isLast ? midY : size.height), paint);
    // 가로선: 중간에서 오른쪽으로
    canvas.drawLine(Offset(x, midY), Offset(size.width, midY), paint);
  }

  @override
  bool shouldRepaint(_TreeLinePainter old) => old.isLast != isLast;
}

// ── 그리드 카드 ──────────────────────────────────────────

class _AllClothCard extends StatelessWidget {
  final Cloth cloth;
  final bool showStorageName;
  final VoidCallback onTap;

  const _AllClothCard({
    required this.cloth,
    required this.showStorageName,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return GestureDetector(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: cloth.photoUrl != null
                  ? Image.network(
                      cloth.photoUrl!,
                      fit: BoxFit.cover,
                      width: double.infinity,
                      errorBuilder: (_, __, ___) => _placeholder(),
                    )
                  : _placeholder(),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            cloth.name ?? l10n.noName,
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF2C2416),
              letterSpacing: 0.2,
            ).copyWith(fontFamilyFallback: const ['ChosunSm']),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          if (showStorageName && cloth.storageName != null) ...[
            const SizedBox(height: 2),
            Row(
              children: [
                const Icon(Icons.inventory_2_outlined,
                    size: 10, color: Color(0xFFBBAA95)),
                const SizedBox(width: 3),
                Flexible(
                  child: Text(
                    cloth.storageName!,
                    style: GoogleFonts.inter(
                      fontSize: 10,
                      color: const Color(0xFFBBAA95),
                      letterSpacing: 0.3,
                    ).copyWith(fontFamilyFallback: const ['ChosunSm']),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ] else if (!showStorageName && cloth.tags.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              cloth.tags.take(3).map((t) => t.name).join('  ·  '),
              style: GoogleFonts.inter(
                fontSize: 10,
                color: const Color(0xFF9B8E7E),
                letterSpacing: 0.3,
              ).copyWith(fontFamilyFallback: const ['ChosunSm']),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
  }

  Widget _placeholder() => Container(
        color: const Color(0xFFEDE7DD),
        child: const Center(
          child: Icon(Icons.checkroom, size: 36, color: Color(0xFFBBAA95)),
        ),
      );
}
