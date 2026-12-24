import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/bottom_nav.dart';
import '../widgets/common.dart';
import '../widgets/onboarding_parts.dart' show fadeRoute;
import '../widgets/shapes.dart';
import 'auth_screens.dart';

class _Avatar extends StatelessWidget {
  const _Avatar({this.url});
  final String? url;
  static const size = 72.0;
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: const BoxDecoration(color: AppColors.pink, shape: BoxShape.circle),
        clipBehavior: Clip.antiAlias,
        child: url != null ? AppImage(url!, fit: BoxFit.cover) : const Padding(padding: EdgeInsets.all(18), child: ProfileGlyph(color: AppColors.rose)),
      );
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final user = state.user;
    void open(Widget page) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.only(bottom: kNavHeight + 16),
        children: [
          const PillHeader(title: 'Настройки'),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
            child: Column(children: [
              Material(
                color: AppColors.cream,
                borderRadius: BorderRadius.circular(32),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => open(const PersonalDataScreen()),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 16, 28, 16),
                    child: Row(children: [
                      _Avatar(url: user?.avatarUrl),
                      const SizedBox(width: 17),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(user?.name ?? '', style: AppText.base(size: 21, color: AppColors.ink, weight: FontWeight.w500)),
                          const SizedBox(height: 8),
                          Text('Личные данные', style: AppText.base(size: 13, color: AppColors.muted)),
                        ]),
                      ),
                      const Chevron(),
                    ]),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              CreamCard(
                color: AppColors.pink,
                radius: 32,
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Моя подписка', style: AppText.base(size: 14, color: AppColors.rose)),
                  const SizedBox(height: 12),
                  Text(user?.subscription == 'plus' ? 'Образ+' : 'Базовая',
                      style: AppText.base(size: 25, color: AppColors.ink, weight: FontWeight.w500)),
                  const SizedBox(height: 12),
                  Text('Твой гардероб - всегда под рукой.\nБольше возможностей с подпиской Образ+',
                      style: AppText.base(size: 12.5, color: AppColors.text, height: 1.55)),
                  const SizedBox(height: 22),
                  PrimaryButton(
                    label: 'Открыть Образ+',
                    color: AppColors.rose,
                    height: 44,
                    onTap: () => showSoon(context, 'Подписка Образ+'),
                  ),
                ]),
              ),
              const SizedBox(height: 22),
              CreamCard(
                radius: 32,
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(children: [
                  ListRow(
                    title: 'Уведомления',
                    trailing: Padding(
                      padding: const EdgeInsets.only(right: 0),
                      child: _RoseSwitch(value: state.notifications, onChanged: state.setNotifications),
                    ),
                    onTap: () => state.setNotifications(!state.notifications),
                  ),
                  const RowDivider(),
                  ListRow(title: 'Язык приложения', value: 'Русский', onTap: () => showSoon(context, 'Другие языки')),
                  const RowDivider(),
                  ListRow(title: 'Помощь и поддержка', onTap: () => open(const HelpScreen())),
                  const RowDivider(),
                  ListRow(title: 'О приложении', onTap: () => _about(context)),
                ]),
              ),
              const SizedBox(height: 20),
              CreamCard(
                radius: 32,
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: ListRow(
                  title: 'Выйти из аккаунта',
                  titleStyle: AppText.base(size: 15, color: AppColors.wineBright, weight: FontWeight.w500),
                  trailing: const SizedBox.shrink(),
                  onTap: () => _logout(context),
                ),
              ),
              const SizedBox(height: 20),
              Text('Образ+\nтвой стиль, твои правила',
                  textAlign: TextAlign.center, style: AppText.base(size: 10, color: AppColors.muted, height: 1.2)),
            ]),
          ),
        ],
      ),
    );
  }

  Future<void> _logout(BuildContext context) async {
    final ok = await confirmSheet(
      context,
      title: 'Выйти из аккаунта?',
      text: 'Гардероб и образы сохранятся — войди снова, чтобы продолжить.',
      confirm: 'Выйти',
    );
    if (!ok || !context.mounted) return;
    final state = context.read<AppState>();
    try {
      await state.logout();
      if (context.mounted) {
        Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(fadeRoute(const LoginScreen()), (_) => false);
      }
    } catch (_) {
      if (context.mounted) state.showToast('Не удалось выйти', 'Попробуй ещё раз');
    }
  }

  void _about(BuildContext context) => showAboutDialog(
        context: context,
        applicationName: 'Образ+',
        applicationVersion: '0.1.0',
        children: [
          Text(
            'Автоматизация составления гардероба по индивидуальным особенностям человека с использованием искусственного интеллекта.',
            style: AppText.base(size: 13, height: 1.4),
          ),
        ],
      );
}

class _RoseSwitch extends StatelessWidget {
  const _RoseSwitch({required this.value, required this.onChanged});
  final bool value;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: () => onChanged(!value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: 48,
          height: 28,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(color: value ? AppColors.rose : AppColors.disabled, borderRadius: BorderRadius.circular(14)),
          child: AnimatedAlign(
            duration: const Duration(milliseconds: 180),
            alignment: value ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(width: 22, height: 22, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle)),
          ),
        ),
      );
}

class PersonalDataScreen extends StatelessWidget {
  const PersonalDataScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final user = state.user!;

    Future<void> edit(String title, String field, String? initial) async {
      final v = await promptText(context, title: title, initial: initial);
      if (v != null && v.trim().isNotEmpty) await state.updateUser({field: v.trim()});
    }

    Future<void> editAvatar() async {
      try {
        final file = await ImagePicker().pickImage(source: ImageSource.gallery);
        if (file != null && context.mounted) {
          await state.updateAvatar(PickedPhoto(await file.readAsBytes(), file.name));
        }
      } catch (_) {
        if (context.mounted) state.showToast('Не удалось изменить фото', 'Попробуй выбрать другой файл');
      }
    }

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: kNavHeight + 16),
          children: [
            PillHeader(title: 'Личные данные', onBack: () => Navigator.pop(context)),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                CreamCard(
                  radius: 32,
                  padding: const EdgeInsets.fromLTRB(14, 18, 14, 18),
                  child: Row(children: [
                    _Avatar(url: user.avatarUrl),
                    const SizedBox(width: 17),
                    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(user.name, style: AppText.base(size: 21, color: AppColors.ink, weight: FontWeight.w500)),
                      const SizedBox(height: 10),
                      Material(
                        color: AppColors.pink,
                        shape: const StadiumBorder(),
                        child: InkWell(
                          customBorder: const StadiumBorder(),
                          onTap: editAvatar,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            child: Text('Изменить фото', style: AppText.base(size: 14, color: AppColors.wineBright)),
                          ),
                        ),
                      ),
                    ]),
                  ]),
                ),
                const SectionLabel('Профиль', top: 20),
                CreamCard(
                  radius: 32,
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Column(children: [
                    ListRow(title: 'Имя', subtitle: user.name, onTap: () => edit('Имя', 'name', user.name)),
                    const RowDivider(),
                    ListRow(title: 'Ник', subtitle: user.nickname ?? 'Изменить ник', onTap: () => edit('Ник', 'nickname', user.nickname)),
                  ]),
                ),
                const SectionLabel('Вход и безопасность', top: 20),
                CreamCard(
                  radius: 32,
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Column(children: [
                    ListRow(title: 'Электронная почта', subtitle: 'Изменить почту', onTap: () => edit('Электронная почта', 'email', user.email)),
                    const RowDivider(),
                    ListRow(title: 'Пароль', subtitle: 'Сменить пароль', onTap: () => showSoon(context, 'Смена пароля')),
                  ]),
                ),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  static const _faq = [
    ('Как добавить вещь в гардероб?',
        'Открой «Гардероб» и нажми на плитку с плюсом. Сфотографируй вещь или выбери фото из галереи — фон удалится автоматически. Потом заполни описание и сохрани.'),
    ('Как создать наряд?',
        'Во вкладке «Наряды» нажми на манекен с плюсом и выбери вещи из гардероба. Или попроси ИИ-стилиста на главной подобрать образ под повод и погоду.'),
    ('Как изменить данные профиля?', 'Настройки → карточка профиля → «Личные данные». Там можно поменять имя, ник и почту.'),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.bg,
        body: SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.only(bottom: kNavHeight + 16),
            children: [
              PillHeader(title: 'Помощь и поддержка', onBack: () => Navigator.pop(context)),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  CreamCard(
                    color: AppColors.pink,
                    radius: 32,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Напиши нам', style: AppText.base(size: 21, color: AppColors.ink, weight: FontWeight.w500)),
                      const SizedBox(height: 14),
                      Text('Расскажи, что случилось, или поделись идеей, как сделать приложение лучше.',
                          style: AppText.base(size: 13, color: AppColors.text, height: 1.5)),
                      const SizedBox(height: 14),
                      PrimaryButton(
                        label: 'Написать в поддержку',
                        color: AppColors.wineBright,
                        height: 44,
                        onTap: () async {
                          final text = await promptText(context, title: 'Сообщение в поддержку', hint: 'Что случилось?', maxLines: 4);
                          if (text != null && text.trim().isNotEmpty && context.mounted) {
                            context.read<AppState>().showToast('Сообщение отправлено', 'Ответим на почту');
                          }
                        },
                      ),
                    ]),
                  ),
                  const SectionLabel('Частые вопросы', top: 26),
                  CreamCard(
                    radius: 32,
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Column(children: [
                      for (var i = 0; i < _faq.length; i++) ...[
                        if (i > 0) const RowDivider(),
                        _FaqRow(q: _faq[i].$1, a: _faq[i].$2),
                      ],
                    ]),
                  ),
                ]),
              ),
            ],
          ),
        ),
      );
}

class _FaqRow extends StatefulWidget {
  const _FaqRow({required this.q, required this.a});
  final String q;
  final String a;
  @override
  State<_FaqRow> createState() => _FaqRowState();
}

class _FaqRowState extends State<_FaqRow> {
  bool _open = false;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: () => setState(() => _open = !_open),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 19, 28, 19),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(widget.q, style: AppText.base(size: 14.5, color: AppColors.ink))),
              AnimatedRotation(turns: _open ? 0.25 : 0, duration: const Duration(milliseconds: 180), child: const Chevron()),
            ]),
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              child: _open
                  ? Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(widget.a, style: AppText.base(size: 13, color: AppColors.muted, height: 1.45)),
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ]),
        ),
      );
}
