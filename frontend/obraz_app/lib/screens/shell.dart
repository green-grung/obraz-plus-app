import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/bottom_nav.dart';
import 'home_screen.dart';
import 'settings_screen.dart';
import 'wardrobe_screen.dart';

/// Три вкладки с собственными навигаторами: подэкраны (Личные данные, Помощь)
/// открываются внутри вкладки и сохраняют нижнюю панель. Полноэкранные
/// сценарии (добавление вещи, ИИ-стилист, карточки) идут через root navigator.
class MainShell extends StatefulWidget {
  const MainShell({super.key});
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with SingleTickerProviderStateMixin {
  int _index = 1;
  final _keys = List.generate(3, (_) => GlobalKey<NavigatorState>());
  late final _tabTransition = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
    value: 1,
  );

  @override
  void dispose() {
    _tabTransition.dispose();
    super.dispose();
  }

  void _select(int i) {
    if (i == _index) {
      _keys[i].currentState?.popUntil((r) => r.isFirst);
    } else {
      setState(() => _index = i);
      if (MediaQuery.disableAnimationsOf(context)) {
        _tabTransition.value = 1;
      } else {
        _tabTransition.forward(from: 0);
      }
    }
  }

  Widget _tab(int i, Widget root) => Navigator(
        key: _keys[i],
        onGenerateRoute: (_) => PageRouteBuilder(
          pageBuilder: (_, _, _) => root,
          transitionDuration: Duration.zero,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final nav = _keys[_index].currentState;
        if (nav != null && nav.canPop()) {
          nav.pop();
        } else if (_index != 1) {
          _select(1);
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.bg,
        body: !state.ready
            ? const Center(child: CircularProgressIndicator(color: AppColors.rose))
            : Stack(
                children: [
                  Positioned.fill(
                    child: FadeTransition(
                      opacity: _tabTransition.drive(
                        Tween(begin: 0.45, end: 1.0).chain(CurveTween(curve: Curves.easeOut)),
                      ),
                      child: IndexedStack(
                        index: _index,
                        children: [
                          _tab(0, const SettingsScreen()),
                          _tab(1, HomeScreen(onOpenWardrobe: () => _select(2))),
                          _tab(2, const WardrobeScreen()),
                        ],
                      ),
                    ),
                  ),
                  if (state.toast != null)
                    Positioned(
                      left: 20,
                      right: 20,
                      bottom: kNavHeight + 6,
                      child: _Toast(title: state.toast!.title, subtitle: state.toast!.subtitle),
                    ),
                  Positioned(left: 0, right: 0, bottom: 0, child: BottomNav(index: _index, onTap: _select)),
                ],
              ),
      ),
    );
  }
}

class _Toast extends StatelessWidget {
  const _Toast({required this.title, this.subtitle});
  final String title;
  final String? subtitle;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 250),
        builder: (_, v, child) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, (1 - v) * 12), child: child)),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
          decoration: BoxDecoration(
            color: AppColors.cream,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: AppColors.border, width: 1.2),
          ),
          child: Row(children: [
            Container(
              width: 38,
              height: 38,
              decoration: const BoxDecoration(color: AppColors.successBg, shape: BoxShape.circle),
              child: const Icon(Icons.check, size: 18, color: AppColors.success),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(title, style: AppText.base(size: 15, color: AppColors.wineText, weight: FontWeight.w600)),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  Text(subtitle!, style: AppText.base(size: 12, color: AppColors.muted)),
                ],
              ]),
            ),
          ]),
        ),
      );
}
