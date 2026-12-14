import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/shapes.dart';
import 'outfit_detail_screen.dart';

class StylistFormScreen extends StatefulWidget {
  const StylistFormScreen({super.key});
  @override
  State<StylistFormScreen> createState() => _StylistFormScreenState();
}

class _StylistFormScreenState extends State<StylistFormScreen> {
  final _desc = TextEditingController();
  final Set<Occasion> _occasions = {Occasion.casual};
  Weather _weather = Weather.warm;
  Atmosphere _atmosphere = Atmosphere.minimal;
  final List<String> _itemIds = [];
  String? _instructions;

  @override
  void dispose() {
    _desc.dispose();
    super.dispose();
  }

  Future<void> _pickItems() async {
    final state = context.read<AppState>();
    final picked = {..._itemIds};
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: AppColors.cream,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.75,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 4),
              child: Text('Стилизовать одежду', style: AppText.base(size: 20, color: AppColors.wineText, weight: FontWeight.w500)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 0, 22, 12),
              child: Text('Стилист построит образ вокруг этих вещей', style: AppText.base(size: 13, color: AppColors.muted)),
            ),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 10, crossAxisSpacing: 10),
                itemCount: state.items.length,
                itemBuilder: (_, i) {
                  final it = state.items[i];
                  final sel = picked.contains(it.id);
                  return DecoratedBox(
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.border)),
                    child: ItemTile(
                      imageUrl: it.imageUrl,
                      selected: sel,
                      onTap: () => setSheet(() => sel ? picked.remove(it.id) : picked.add(it.id)),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: PrimaryButton(label: 'Готово', icon: Icons.check, onTap: () => Navigator.pop(ctx)),
            ),
          ]),
        ),
      ),
    );
    setState(() => _itemIds
      ..clear()
      ..addAll(picked));
  }

  void _submit() {
    final req = OutfitRequest(
      occasions: _occasions.toList()..sort((a, b) => a.index.compareTo(b.index)),
      weather: _weather,
      description: _desc.text.trim().isEmpty ? null : _desc.text.trim(),
      atmosphere: _atmosphere,
      itemIds: List.of(_itemIds),
      instructions: _instructions,
    );
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => StylistLoadingScreen(request: req)));
  }

  Widget _card(String title, List<Widget> children) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: CreamCard(
          radius: 34,
          padding: const EdgeInsets.fromLTRB(17, 22, 17, 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: AppText.base(size: 26, color: AppColors.wine, weight: FontWeight.w500, height: 1.2)),
            const SizedBox(height: 16),
            ...children,
          ]),
        ),
      );

  Widget _pills<T>(Iterable<T> values, String Function(T) label, bool Function(T) selected, void Function(T) onTap) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final v in values)
            SelectPill(
              label: label(v),
              selected: selected(v),
              style: PillStyle.outlined,
              size: 12.3,
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8.5),
              onTap: () => setState(() => onTap(v)),
            ),
        ],
      );

  Widget _extraRow(Widget title, VoidCallback onTap, {bool divider = true}) => Column(children: [
        InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Row(children: [Expanded(child: title), const Chevron(size: 15), const SizedBox(width: 10)]),
          ),
        ),
        if (divider) const Divider(height: 1, color: AppColors.line),
      ]);

  @override
  Widget build(BuildContext context) {
    final muted = AppText.base(size: 13, color: AppColors.muted, height: 1.3);
    final n = _itemIds.length;
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
          children: [
            const Align(alignment: Alignment.centerLeft, child: RoundBackButton()),
            const SizedBox(height: 23),
            _card('К какому событию вы подбираете наряд?', [
              TextField(
                controller: _desc,
                style: AppText.base(size: 15, color: AppColors.ink),
                decoration: InputDecoration(
                  hintText: 'Опишите случай...',
                  hintStyle: AppText.base(size: 15, color: AppColors.muted),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: const BorderSide(color: AppColors.border, width: 1.2)),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: const BorderSide(color: AppColors.rose, width: 1.2)),
                ),
              ),
              const SizedBox(height: 14),
              _pills<Occasion>(Occasion.values, (o) => o.label, _occasions.contains,
                  (o) => _occasions.contains(o) ? (_occasions.length > 1 ? _occasions.remove(o) : null) : _occasions.add(o)),
            ]),
            _card('Какая погода?', [
              _pills<Weather>(Weather.values, (w) => w.label, (w) => w == _weather, (w) => _weather = w),
            ]),
            _card('Дополнительно', [
              _extraRow(
                Text.rich(TextSpan(children: [
                  TextSpan(text: 'Атмосфера - ', style: muted),
                  TextSpan(text: _atmosphere.label, style: AppText.base(size: 13, color: AppColors.wine, weight: FontWeight.w700)),
                ])),
                () async {
                  final a = await pickFromSheet(context, title: 'Атмосфера', options: Atmosphere.values, label: (a) => a.label, selected: _atmosphere);
                  if (a != null) setState(() => _atmosphere = a);
                },
              ),
              _extraRow(
                Text(
                  n == 0
                      ? 'Стилизовать определенную одежду'
                      : 'Стилизовать определенную одежду - $n ${plural(n, 'предмет', 'предмета', 'предметов')} ${plural(n, 'выбран', 'выбрано', 'выбрано')}',
                  style: muted,
                ),
                _pickItems,
              ),
              _extraRow(
                Text(_instructions == null ? 'Дополнительные инструкции' : 'Инструкции: $_instructions',
                    maxLines: 2, overflow: TextOverflow.ellipsis, style: muted),
                () async {
                  final t = await promptText(context, title: 'Дополнительные инструкции', initial: _instructions, hint: 'Например, без каблуков', maxLines: 3);
                  if (t != null) setState(() => _instructions = t.trim().isEmpty ? null : t.trim());
                },
                divider: false,
              ),
            ]),
            const SizedBox(height: 6),
            PrimaryButton(label: 'Создать наряд', icon: Icons.check, height: 50, onTap: _submit),
          ],
        ),
      ),
    );
  }
}

class StylistLoadingScreen extends StatefulWidget {
  const StylistLoadingScreen({super.key, required this.request});
  final OutfitRequest request;
  @override
  State<StylistLoadingScreen> createState() => _StylistLoadingScreenState();
}

class _StylistLoadingScreenState extends State<StylistLoadingScreen> {
  bool _cancelled = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _run();
  }

  @override
  void dispose() {
    _cancelled = true;
    super.dispose();
  }

  Future<void> _run() async {
    setState(() => _error = null);
    try {
      final outfit = await context.read<AppState>().generateOutfit(widget.request, isCancelled: () => _cancelled);
      if (!mounted || _cancelled) return;
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => OutfitDetailScreen(outfitId: outfit.id)));
    } catch (e) {
      if (mounted && !_cancelled) setState(() => _error = '$e');
    }
  }

  void _cancel() {
    _cancelled = true;
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.bg,
        body: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
              child: Row(children: [
                RoundBackButton(onTap: _cancel),
                Expanded(
                  child: Text('ИИ-стилист', textAlign: TextAlign.center, style: AppText.base(size: 20, color: AppColors.wineText, weight: FontWeight.w500)),
                ),
                const SizedBox(width: 50),
              ]),
            ),
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(22, 26, 22, 30),
                    decoration: BoxDecoration(color: AppColors.cream, borderRadius: BorderRadius.circular(34)),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      const BrandMark(),
                      const SizedBox(height: 16),
                      if (_error == null) const AppSpinner(size: 34) else
                        Container(
                          width: 42,
                          height: 42,
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(color: AppColors.pink, shape: BoxShape.circle),
                          child: Text('!', style: AppText.base(size: 18, color: AppColors.wine, weight: FontWeight.w700)),
                        ),
                      const SizedBox(height: 22),
                      Text(_error == null ? 'Подбираем наряд' : 'Не получилось подобрать',
                          style: AppText.base(size: 23, color: AppColors.wineText, weight: FontWeight.w500)),
                      const SizedBox(height: 14),
                      Text(_error ?? 'Учитываем повод, погоду и твои пожелания',
                          textAlign: TextAlign.center, style: AppText.base(size: 13.5, color: AppColors.muted, height: 1.5)),
                      if (_error != null) ...[
                        const SizedBox(height: 18),
                        PrimaryButton(label: 'Попробовать ещё раз', onTap: _run),
                      ],
                    ]),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: OutlineButton(label: 'Отменить подбор', height: 49, onTap: _cancel),
            ),
          ]),
        ),
      );
}

/// Знак «Образ+»: розовый цветок и рукописная надпись.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.scale = 1});
  final double scale;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: 130 * scale,
        height: 64 * scale,
        child: Stack(alignment: Alignment.centerLeft, children: [
          Positioned(left: 0, child: Flower(size: 62 * scale, fill: AppColors.pink)),
          Positioned(
            left: 22 * scale,
            top: 2 * scale,
            child: Text('Образ+', style: AppText.script(size: 34 * scale, color: AppColors.rose)),
          ),
        ]),
      );
}
