import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../data/repository.dart' show ApiException;
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/outfit_visual.dart';
import '../widgets/shapes.dart';
import 'add_outfit_screen.dart';
import 'outfit_detail_screen.dart';

class StylistFormScreen extends StatefulWidget {
  const StylistFormScreen({super.key});
  @override
  State<StylistFormScreen> createState() => _StylistFormScreenState();
}

class _StylistFormScreenState extends State<StylistFormScreen> {
  final _desc = TextEditingController();
  Occasion _occasion = Occasion.casual;
  Season _season = Season.spring;
  Atmosphere _atmosphere = Atmosphere.minimal;
  final List<String> _itemIds = [];
  String? _instructions;
  bool _useColorType = true;
  bool _useKibbe = true;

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
    if (!mounted) return;
    setState(() => _itemIds
      ..clear()
      ..addAll(picked));
  }

  Future<void> _editInstructions() async {
    var instructions = _instructions ?? '';
    final profile = context.read<AppState>().profile;
    final hasColorType = profile?.colorType != null;
    final hasKibbe = profile?.kibbeType != null;
    var colorType = hasColorType && _useColorType;
    var kibbe = hasKibbe && _useKibbe;
    final result = await showModalBottomSheet<(bool, bool, String)>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cream,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(20, 22, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Дополнительные инструкции', style: AppText.base(size: 21, color: AppColors.wineText)),
              const SizedBox(height: 12),
              CheckboxListTile(
                title: const Text('Подобрать с учётом цветотипа'),
                contentPadding: EdgeInsets.zero,
                value: colorType,
                subtitle: hasColorType ? null : const Text('Сначала определи цветотип'),
                onChanged: hasColorType ? (value) => update(() => colorType = value ?? false) : null,
              ),
              CheckboxListTile(
                title: const Text('Подобрать с учётом типа по Кибби'),
                contentPadding: EdgeInsets.zero,
                value: kibbe,
                subtitle: hasKibbe ? null : const Text('Сначала определи тип по Кибби'),
                onChanged: hasKibbe ? (value) => update(() => kibbe = value ?? false) : null,
              ),
              const SizedBox(height: 8),
              TextFormField(
                initialValue: instructions,
                onChanged: (value) => instructions = value,
                maxLength: 500,
                maxLines: 3,
                decoration: const InputDecoration(hintText: 'Например, образ в стиле гранж'),
              ),
              const SizedBox(height: 12),
              PrimaryButton(
                label: 'Готово',
                onTap: () => Navigator.pop(context, (colorType, kibbe, instructions.trim())),
              ),
            ]),
          ),
        ),
      ),
    );
    if (!mounted || result == null) return;
    setState(() {
      _useColorType = result.$1;
      _useKibbe = result.$2;
      _instructions = result.$3.isEmpty ? null : result.$3;
    });
  }

  void _submit() {
    final profile = context.read<AppState>().profile;
    final req = OutfitRequest(
      occasion: _occasion,
      season: _season,
      description: _desc.text.trim().isEmpty ? null : _desc.text.trim(),
      atmosphere: _atmosphere,
      itemIds: List.of(_itemIds),
      instructions: _instructions,
      useColorType: profile?.colorType != null && _useColorType,
      useKibbe: profile?.kibbeType != null && _useKibbe,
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
            const ScreenHeading(title: 'Ваш ИИ-стилист', subtitle: 'Готов собрать вам образ'),
            const SizedBox(height: 23),
            _card('К какому событию вы подбираете наряд?', [
              TextField(
                controller: _desc,
                maxLength: 500,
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
              _pills<Occasion>(Occasion.values, (o) => o.label, (o) => o == _occasion, (o) => _occasion = o),
            ]),
            _card('Какой сезон?', [
              _pills<Season>(Season.values, (s) => s.label, (s) => s == _season, (s) => _season = s),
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
                _editInstructions,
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
      final state = context.read<AppState>();
      final outfits = await state.generateOutfits(widget.request, isCancelled: () => _cancelled);
      if (!mounted || _cancelled) return;
      if (outfits.isEmpty) throw 'Сервер не вернул варианты';
      if (AppConfig.useMock) {
        await state.refreshOutfits();
        if (!mounted || _cancelled) return;
        Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => OutfitDetailScreen(outfitId: outfits.first.id)));
      } else {
        Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => _StylistResults(outfits: outfits)));
      }
    } catch (e) {
      if (mounted && !_cancelled) {
        setState(() => _error = e is ApiException ? e.message : '$e');
      }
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
                      Text(_error ?? 'Учитываем повод, сезон и вещи из гардероба',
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

class _StylistResults extends StatefulWidget {
  const _StylistResults({required this.outfits});
  final List<Outfit> outfits;

  @override
  State<_StylistResults> createState() => _StylistResultsState();
}

class _StylistResultsState extends State<_StylistResults> {
  final _pages = PageController();
  int _index = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _move(int index) => _pages.animateToPage(
        index,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.bg,
        body: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.all(20),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Expanded(child: ScreenHeading(title: 'Подборка нарядов', subtitle: 'Вариант ${_index + 1} из ${widget.outfits.length}')),
                Row(children: [
                  IconButton(
                    tooltip: 'Предыдущий вариант',
                    onPressed: _index == 0 ? null : () => _move(_index - 1),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  IconButton(
                    tooltip: 'Следующий вариант',
                    onPressed: _index + 1 == widget.outfits.length ? null : () => _move(_index + 1),
                    icon: const Icon(Icons.chevron_right),
                  ),
                ]),
              ]),
            ),
            Expanded(
              child: PageView.builder(
                controller: _pages,
                itemCount: widget.outfits.length,
                onPageChanged: (index) => setState(() => _index = index),
                itemBuilder: (_, index) {
                  final outfit = widget.outfits[index];
                  return ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    children: [
                      Center(child: OutfitVisual(outfit: outfit, height: 330)),
                      const SizedBox(height: 12),
                      Text(outfit.name, style: AppText.base(size: 24)),
                      if (outfit.explanation case final explanation?) ...[
                        const SizedBox(height: 8),
                        Text(explanation, style: AppText.base(height: 1.4)),
                      ],
                    ],
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: PrimaryButton(
                label: widget.outfits[_index].previewOnly ? 'Готово' : 'Выбрать наряд',
                onTap: () async {
                  if (widget.outfits[_index].previewOnly) {
                    Navigator.of(context).pop();
                    return;
                  }
                  final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
                    builder: (_) => AddOutfitScreen(
                      existing: widget.outfits[_index],
                      initialStep: 2,
                      savingCandidate: true,
                    ),
                  ));
                  if (saved == true && context.mounted) Navigator.of(context).pop();
                },
              ),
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
