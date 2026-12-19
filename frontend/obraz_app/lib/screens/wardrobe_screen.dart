import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/bottom_nav.dart';
import '../widgets/common.dart';
import '../widgets/outfit_visual.dart';
import '../widgets/shapes.dart';
import 'add_item_screen.dart';
import 'add_outfit_screen.dart';
import 'item_detail_screen.dart';
import 'outfit_detail_screen.dart';

class WardrobeScreen extends StatefulWidget {
  const WardrobeScreen({super.key});
  @override
  State<WardrobeScreen> createState() => _WardrobeScreenState();
}

class _WardrobeScreenState extends State<WardrobeScreen> {
  int _tab = 0; // 0 — гардероб, 1 — наряды
  ClothingCategory? _category;
  String _outfitFilter = 'all'; // all | fav | <occasion code>

  void _push(Widget page) => Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return SafeArea(
      bottom: false,
      child: Column(children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 14, 20, 0),
          child: ScreenHeading(title: 'Гардероб и наряды', showBack: false),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 19, 14, 0),
          child: _Segmented(index: _tab, onChanged: (i) => setState(() => _tab = i)),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 41,
          child: AnimatedSwitcher(
            duration: _switchDuration(context),
            child: KeyedSubtree(
              key: ValueKey(_tab),
              child: _tab == 0 ? _categoryChips() : _outfitChips(state.outfits),
            ),
          ),
        ),
        Expanded(
          child: AnimatedSwitcher(
            duration: _switchDuration(context),
            child: KeyedSubtree(
              key: ValueKey(_tab),
              child: _tab == 0 ? _wardrobe(state) : _outfits(state),
            ),
          ),
        ),
      ]),
    );
  }

  Duration _switchDuration(BuildContext context) => MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : const Duration(milliseconds: 220);

  // ---------- чипы ----------
  Widget _chips(List<(String, bool, VoidCallback)> chips) => ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 19),
        itemCount: chips.length,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (_, i) {
          final (label, selected, onTap) = chips[i];
          return Material(
            color: selected ? AppColors.rose : AppColors.pink,
            shape: const StadiumBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Container(
                constraints: const BoxConstraints(minWidth: 110),
                padding: const EdgeInsets.symmetric(horizontal: 18),
                alignment: Alignment.center,
                child: Text(label,
                    style: AppText.base(size: 18.5, color: selected ? AppColors.wineText : AppColors.rose, weight: FontWeight.w500)),
              ),
            ),
          );
        },
      );

  Widget _categoryChips() => _chips([
        ('Все', _category == null, () => setState(() => _category = null)),
        for (final c in ClothingCategory.values) (c.label, _category == c, () => setState(() => _category = c)),
      ]);

  Widget _outfitChips(List<Outfit> outfits) {
    final occasions = <Occasion>{for (final o in outfits) if (o.occasion != null) o.occasion!}.toList()
      ..sort((a, b) => a.index.compareTo(b.index));
    final ordered = [
      ...occasions.where((o) => o == Occasion.work),
      ...occasions.where((o) => o != Occasion.work),
    ];
    return _chips([
      ('Все', _outfitFilter == 'all', () => setState(() => _outfitFilter = 'all')),
      ('Любимые', _outfitFilter == 'fav', () => setState(() => _outfitFilter = 'fav')),
      for (final o in ordered) (o.label, _outfitFilter == o.code, () => setState(() => _outfitFilter = o.code)),
    ]);
  }

  // ---------- гардероб ----------
  Widget _wardrobe(AppState state) {
    final items = state.items.where((i) => _category == null || i.category == _category).toList();
    return Stack(children: [
      GridView.builder(
        padding: const EdgeInsets.fromLTRB(22, 20, 22, kNavHeight + 90),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 10, crossAxisSpacing: 10),
        itemCount: items.length + 1,
        itemBuilder: (_, i) {
          if (i == 0) return _AddTile(onTap: () => _push(const AddItemScreen()));
          final item = items[i - 1];
          return ItemTile(imageUrl: item.imageUrl, onTap: () => _push(ItemDetailScreen(itemId: item.id)));
        },
      ),
      if (items.isEmpty)
        Align(
          alignment: const Alignment(0, -0.05),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: Text('Тут довольно пусто, может добавить что-нибудь...',
                textAlign: TextAlign.center, style: AppText.base(size: 13.5, color: AppColors.muted)),
          ),
        ),
    ]);
  }

  // ---------- наряды ----------
  Widget _outfits(AppState state) {
    final list = state.outfits.where((o) {
      if (_outfitFilter == 'all') return true;
      if (_outfitFilter == 'fav') return o.favorite;
      return o.occasion?.code == _outfitFilter;
    }).toList();
    void add() => _push(const AddOutfitScreen());
    if (list.isEmpty) return _EmptyStage(onAdd: add);
    return _OutfitStage(
      key: ValueKey('$_outfitFilter-${list.length}'),
      outfits: list,
      onAdd: add,
      onOpen: (o) => _push(OutfitDetailScreen(outfitId: o.id)),
    );
  }
}

class _Segmented extends StatelessWidget {
  const _Segmented({required this.index, required this.onChanged});
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Container(
        height: 49,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: AppColors.wine, borderRadius: BorderRadius.circular(25)),
        child: Stack(children: [
          AnimatedAlign(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            alignment: index == 0 ? Alignment.centerLeft : Alignment.centerRight,
            child: FractionallySizedBox(
              widthFactor: 0.5,
              child: Container(decoration: BoxDecoration(color: AppColors.rose, borderRadius: BorderRadius.circular(21))),
            ),
          ),
          Row(children: [
            for (final (i, label) in [(0, 'Гардероб'), (1, 'Наряды')])
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(i),
                  child: Center(
                    child: Text(label,
                        style: AppText.base(size: 19, weight: FontWeight.w500, color: index == i ? AppColors.cream : const Color(0xFFE99AAA))),
                  ),
                ),
              ),
          ]),
        ]),
      );
}

class _AddTile extends StatelessWidget {
  const _AddTile({required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.pink,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: const Center(child: Icon(Icons.add_rounded, size: 64, color: AppColors.rose)),
        ),
      );
}

const _stageHeight = 500.0;

class _StageEllipse extends StatelessWidget {
  const _StageEllipse();
  @override
  Widget build(BuildContext context) => Positioned(
        left: 21,
        right: 12,
        top: 352,
        height: 98,
        child: Container(decoration: const BoxDecoration(color: AppColors.pink, borderRadius: BorderRadius.all(Radius.elliptical(180, 49)))),
      );
}

class _EmptyStage extends StatelessWidget {
  const _EmptyStage({required this.onAdd});
  final VoidCallback onAdd;
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: kNavHeight),
        child: Column(children: [
          const SizedBox(height: 44),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: Text('Тут довольно пусто, может добавить что-нибудь...',
                textAlign: TextAlign.center, style: AppText.base(size: 13.5, color: AppColors.muted)),
          ),
          SizedBox(
            height: 480,
            child: Stack(children: [
              const Positioned(left: 21, right: 12, top: 304, height: 98, child: DecoratedBox(decoration: BoxDecoration(color: AppColors.pink, borderRadius: BorderRadius.all(Radius.elliptical(180, 49)))))
              ,
              for (final (x, y) in [(26.0, 86.0), (279.0, 86.0), (151.0, 132.0)])
                Positioned(left: x, top: y, child: GestureDetector(onTap: onAdd, child: const Mannequin())),
            ]),
          ),
        ]),
      );
}

class _OutfitStage extends StatefulWidget {
  const _OutfitStage({super.key, required this.outfits, required this.onAdd, required this.onOpen});
  final List<Outfit> outfits;
  final VoidCallback onAdd;
  final ValueChanged<Outfit> onOpen;
  @override
  State<_OutfitStage> createState() => _OutfitStageState();
}

class _OutfitStageState extends State<_OutfitStage> {
  late final _ctrl = PageController(viewportFraction: 0.36, initialPage: 1);
  double _page = 1;

  @override
  void initState() {
    super.initState();
    _ctrl.addListener(() => setState(() => _page = _ctrl.page ?? 1));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final current = _page.round();
    return Column(children: [
      const SizedBox(height: 12),
      SizedBox(
        height: _stageHeight,
        child: Stack(children: [
          const _StageEllipse(),
          PageView.builder(
            controller: _ctrl,
            padEnds: true,
            itemCount: widget.outfits.length + 1,
            itemBuilder: (_, i) {
              final distance = (i - _page).abs().clamp(0.0, 1.0);
              final scale = 1 - distance * 0.12;
              void tap() {
                if (i != current) {
                  _ctrl.animateToPage(i, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
                } else if (i == 0) {
                  widget.onAdd();
                } else {
                  widget.onOpen(widget.outfits[i - 1]);
                }
              }

              if (i == 0) {
                return GestureDetector(
                  onTap: i == current ? widget.onAdd : tap,
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: Padding(padding: const EdgeInsets.only(bottom: 90), child: Transform.scale(scale: scale, child: const Mannequin())),
                  ),
                );
              }
              final o = widget.outfits[i - 1];
              return GestureDetector(
                onTap: tap,
                child: OverflowBox(
                  maxWidth: 190,
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: Padding(
                      padding: EdgeInsets.only(bottom: o.imageUrl != null ? 3 : 40),
                      child: Transform.scale(
                        scale: scale,
                        alignment: Alignment.bottomCenter,
                        child: OutfitVisual(outfit: o, height: o.imageUrl != null ? 472 : 340, width: 180),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ]),
      ),
    ]);
  }
}
