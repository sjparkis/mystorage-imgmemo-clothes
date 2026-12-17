import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/widgets/app_loading.dart';
import '../../data/repositories/storage_repository.dart';
import '../../data/repositories/cloth_repository.dart';
import '../../data/repositories/user_settings_repository.dart';
import '../../data/models/storage_location.dart';
import '../../l10n/app_localizations.dart';
import 'storage_card.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _repo = StorageRepository();
  final _clothRepo = ClothRepository();
  final _settingsRepo = UserSettingsRepository();
  List<StorageLocation> _normalStorages = [];
  List<StorageLocation> _systemStorages = [];
  Map<String, int> _clothCounts = {};
  Map<String, dynamic> _visibility = {'show_trash': true, 'show_sale': true};
  bool _loading = true;
  String? _error;
  static const _minLoadMs = 3000;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() { _loading = true; _error = null; });
    final start = DateTime.now();
    try {
      final orgId = await _repo.getOrCreateOrgId();
      await Future.wait([
        _repo.ensureSystemStorages(orgId),
        _settingsRepo.ensureUserSettings(),
      ]);
      final results = await Future.wait([
        _repo.fetchAll(),
        _clothRepo.fetchCountsByOrg(),
        _settingsRepo.fetchSettings(),
      ]);
      final elapsed = DateTime.now().difference(start).inMilliseconds;
      if (elapsed < _minLoadMs) {
        await Future.delayed(Duration(milliseconds: _minLoadMs - elapsed));
      }
      if (mounted) {
        final allStorages = results[0] as List<StorageLocation>;
        setState(() {
          _normalStorages = allStorages.where((s) => !s.isSystem).toList();
          _systemStorages = allStorages.where((s) => s.isSystem).toList();
          _clothCounts = results[1] as Map<String, int>;
          _visibility = results[2] as Map<String, dynamic>;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  Widget _buildGroupedGrid() {
    final grouped = <String?, List<StorageLocation>>{};
    for (final s in _normalStorages) {
      grouped.putIfAbsent(s.locationName, () => []).add(s);
    }
    final keys = grouped.keys.toList()
      ..sort((a, b) {
        if (a == null) return 1;
        if (b == null) return -1;
        return a.compareTo(b);
      });

    return CustomScrollView(
      slivers: [
        for (final key in keys) ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(20, key == keys.first ? 24 : 32, 20, 10),
              child: Row(
                children: [
                  const Icon(Icons.place_outlined, size: 13, color: Color(0xFF8B7355)),
                  const SizedBox(width: 6),
                  Text(
                    key ?? AppLocalizations.of(context).noLocation,
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: key != null
                          ? const Color(0xFF8B7355)
                          : const Color(0xFFBBAA95),
                      letterSpacing: 1.2,
                    ).copyWith(fontFamilyFallback: const ['ChosunSm']),
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverGrid(
              delegate: SliverChildBuilderDelegate(
                (_, i) {
                  final s = grouped[key]![i];
                  return StorageCard(
                    storage: s,
                    clothCount: _clothCounts[s.id] ?? 0,
                    onTap: () async {
                      await context.push('/storage/${s.id}');
                      _load();
                    },
                  );
                },
                childCount: grouped[key]!.length,
              ),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 12,
                mainAxisSpacing: 20,
                childAspectRatio: 0.78,
              ),
            ),
          ),
        ],
        if (_systemStorages.isNotEmpty) ..._buildSystemSection(),
        const SliverToBoxAdapter(child: SizedBox(height: 100)),
      ],
    );
  }

  List<Widget> _buildSystemSection() {
    final l10n = AppLocalizations.of(context);
    final visible = _systemStorages.where((s) {
      if (s.isTrash) return _visibility['show_trash'] ?? true;
      if (s.isForSale) return _visibility['show_sale'] ?? true;
      return false;
    }).toList();

    if (visible.isEmpty) return [];

    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 32, 20, 10),
          child: Row(
            children: [
              const Icon(Icons.folder_special_outlined, size: 13, color: Color(0xFF8B7355)),
              const SizedBox(width: 6),
              Text(
                l10n.systemStorages,
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF8B7355),
                  letterSpacing: 1.2,
                ).copyWith(fontFamilyFallback: const ['ChosunSm']),
              ),
            ],
          ),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        sliver: SliverGrid(
          delegate: SliverChildBuilderDelegate(
            (_, i) {
              final s = visible[i];
              return StorageCard(
                storage: s,
                clothCount: _clothCounts[s.id] ?? 0,
                onTap: () async {
                  await context.push('/storage/${s.id}');
                  _load();
                },
              );
            },
            childCount: visible.length,
          ),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 12,
            mainAxisSpacing: 20,
            childAspectRatio: 0.78,
          ),
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F3EE),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF7F3EE),
        surfaceTintColor: Colors.transparent,
        title: Text(
          'MYSTORAGE',
          style: GoogleFonts.cormorant(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            letterSpacing: 4,
            color: const Color(0xFF2C2416),
          ).copyWith(fontFamilyFallback: const ['ChosunSm']),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.search, size: 20, color: Color(0xFF2C2416)),
            onPressed: () => context.push('/search'),
          ),
          IconButton(
            icon: const Icon(Icons.qr_code_scanner, size: 20, color: Color(0xFF2C2416)),
            onPressed: () => context.push('/qr-scan'),
          ),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: Color(0xFFE8E0D5)),
        ),
      ),
      body: _loading
          ? const AppLoading()
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(AppLocalizations.of(context).loadFailed,
                          style: GoogleFonts.inter(
                              fontSize: 13, color: const Color(0xFF9B8E7E)).copyWith(fontFamilyFallback: const ['ChosunSm'])),
                      const SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 32),
                        child: Text(
                          _error!,
                          style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFFCC5C5C)).copyWith(fontFamilyFallback: const ['ChosunSm']),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextButton(onPressed: _load, child: Text(AppLocalizations.of(context).retry)),
                    ],
                  ),
                )
              : _normalStorages.isEmpty && _systemStorages.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.inventory_2_outlined,
                              size: 44, color: Color(0xFFD5C9BB)),
                          const SizedBox(height: 20),
                          Text(
                            'YOUR COLLECTION',
                            style: GoogleFonts.cormorant(
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF2C2416),
                              letterSpacing: 3,
                            ).copyWith(fontFamilyFallback: const ['ChosunSm']),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            AppLocalizations.of(context).addStorageHint,
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              color: const Color(0xFF9B8E7E),
                              letterSpacing: 0.5,
                            ).copyWith(fontFamilyFallback: const ['ChosunSm']),
                          ),
                        ],
                      ),
                    )
                  : _buildGroupedGrid(),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          await context.push('/storage/add');
          _load();
        },
        backgroundColor: const Color(0xFF8B7355),
        foregroundColor: Colors.white,
        elevation: 0,
        child: const Icon(Icons.add, size: 20),
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Color(0xFFFFFBF7),
          border: Border(top: BorderSide(color: Color(0xFFE8E0D5))),
        ),
        child: NavigationBar(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          shadowColor: Colors.transparent,
          elevation: 0,
          height: 60,
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.home_outlined),
              selectedIcon: const Icon(Icons.home),
              label: AppLocalizations.of(context).navHome,
            ),
            NavigationDestination(
              icon: const Icon(Icons.checkroom_outlined),
              selectedIcon: const Icon(Icons.checkroom),
              label: AppLocalizations.of(context).allClothesTitle,
            ),
            NavigationDestination(
              icon: const Icon(Icons.search_outlined),
              selectedIcon: const Icon(Icons.search),
              label: AppLocalizations.of(context).navSearch,
            ),
            const NavigationDestination(
              icon: Icon(Icons.qr_code_scanner_outlined),
              selectedIcon: Icon(Icons.qr_code_scanner),
              label: 'QR',
            ),
            NavigationDestination(
              icon: const Icon(Icons.auto_fix_high_outlined),
              selectedIcon: const Icon(Icons.auto_fix_high),
              label: AppLocalizations.of(context).navAiOrganize,
            ),
            NavigationDestination(
              icon: const Icon(Icons.person_outline),
              selectedIcon: const Icon(Icons.person),
              label: AppLocalizations.of(context).navMy,
            ),
          ],
          selectedIndex: 0,
          onDestinationSelected: (i) {
            switch (i) {
              case 1: context.push('/all-clothes');
              case 2: context.push('/search');
              case 3: context.push('/qr-scan');
              case 4: context.push('/organize');
              case 5: context.push('/profile').then((_) => _load());
            }
          },
        ),
      ),
    );
  }
}
