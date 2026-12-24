import 'package:flutter/services.dart' show TextInput;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/repository.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/onboarding_parts.dart';
import 'color_type_intro_screen.dart';
import 'shell.dart';

final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
const _minPasswordLength = 8;

String _errorText(Object e) {
  if (e is ApiException) {
    if (e.statusCode == 401) return 'Неверная почта или пароль';
    if (e.statusCode == 409) return 'Аккаунт с такой почтой уже есть';
    return e.message;
  }
  return 'Не удалось связаться с сервером. Попробуй ещё раз';
}

/// Шаг 4: регистрация.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  String? _validate() {
    if (_name.text.trim().isEmpty) return 'Введи имя';
    if (!_emailPattern.hasMatch(_email.text.trim())) return 'Проверь адрес электронной почты';
    if (_password.text.length < _minPasswordLength) return 'Пароль должен быть не короче $_minPasswordLength символов';
    return null;
  }

  Future<void> _submit() async {
    if (_busy) return;
    final invalid = _validate();
    setState(() => _error = invalid);
    if (invalid != null) return;
    setState(() => _busy = true);
    try {
      final active = await context.read<AppState>().register(_name.text.trim(), _email.text.trim(), _password.text);
      if (!mounted) return;
      TextInput.finishAutofillContext();
      if (!active) {
        Navigator.of(context).pushReplacement(fadeRoute(LoginScreen(
          initialEmail: _email.text.trim(),
          message: 'Отправили письмо. Подтверди почту по ссылке, затем войди.',
        )));
        return;
      }
      Navigator.of(context).pushReplacement(fadeRoute(const ColorTypeIntroScreen()));
    } catch (e) {
      if (mounted) setState(() => _error = _errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => _AuthLayout(
        title: 'Добро пожаловать\nв Образ+',
        text: 'Твой личный ИИ-стилист уже ждёт внутри. Давай знакомиться!',
        error: _error,
        fields: [
          _AuthField(controller: _name, hint: 'Введи имя', autofill: AutofillHints.name, keyboard: TextInputType.name, capitalize: true),
          _AuthField(controller: _email, hint: 'Введи электронную почту', autofill: AutofillHints.email, keyboard: TextInputType.emailAddress),
          _AuthField(controller: _password, hint: 'Введи пароль', autofill: AutofillHints.newPassword, password: true, onSubmit: _submit),
        ],
        switchLabel: 'У меня уже есть аккаунт',
        onSwitch: _busy ? null : () => Navigator.of(context).pushReplacement(fadeRoute(const LoginScreen())),
        step: 3,
        buttonLabel: 'Создать аккаунт',
        busy: _busy,
        onSubmit: _submit,
        footer: Text(
          'Продолжая, вы соглашаетесь с Политикой конфиденциальности и обработкой персональных данных.',
          textAlign: TextAlign.center,
          style: AppText.base(size: 11, color: AppColors.muted, height: 1.4),
        ),
      );
}

/// Вход для тех, у кого уже есть аккаунт.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.initialEmail = '', this.message});

  final String initialEmail;
  final String? message;
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  late final _email = TextEditingController(text: widget.initialEmail);
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  String? _validate() {
    if (!_emailPattern.hasMatch(_email.text.trim())) return 'Проверь адрес электронной почты';
    if (_password.text.isEmpty) return 'Введи пароль';
    return null;
  }

  Future<void> _submit() async {
    if (_busy) return;
    final invalid = _validate();
    setState(() => _error = invalid);
    if (invalid != null) return;
    setState(() => _busy = true);
    try {
      await context.read<AppState>().login(_email.text.trim(), _password.text);
      if (!mounted) return;
      TextInput.finishAutofillContext();
      Navigator.of(context).pushAndRemoveUntil(fadeRoute(const MainShell()), (_) => false);
    } catch (e) {
      if (mounted) setState(() => _error = _errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => _AuthLayout(
        title: 'С возвращением\nв Образ+',
        text: widget.message ?? 'Твой ИИ-стилист соскучился. Войди, чтобы продолжить собирать образы',
        error: _error,
        fields: [
          _AuthField(controller: _email, hint: 'Введи электронную почту', autofill: AutofillHints.email, keyboard: TextInputType.emailAddress),
          _AuthField(controller: _password, hint: 'Введи пароль', autofill: AutofillHints.password, password: true, onSubmit: _submit),
        ],
        switchLabel: 'Создать новый аккаунт',
        onSwitch: _busy ? null : () => Navigator.of(context).pushReplacement(fadeRoute(const RegisterScreen())),
        buttonLabel: 'Войти',
        busy: _busy,
        onSubmit: _submit,
      );
}

class _AuthLayout extends StatelessWidget {
  const _AuthLayout({
    required this.title,
    required this.text,
    required this.fields,
    required this.switchLabel,
    required this.onSwitch,
    required this.buttonLabel,
    required this.onSubmit,
    required this.busy,
    this.error,
    this.step,
    this.footer,
  });

  final String title;
  final String text;
  final List<Widget> fields;
  final String switchLabel;
  final VoidCallback? onSwitch;
  final String buttonLabel;
  final VoidCallback onSubmit;
  final bool busy;
  final String? error;
  final int? step;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.bg,
        body: SafeArea(
          child: Column(children: [
            const OnboardingHeader(),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 40, 20, 16),
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                child: Column(children: [
                  OnboardingTitle(title: title, text: text),
                  const SizedBox(height: 18),
                  AutofillGroup(
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
                      decoration: BoxDecoration(color: AppColors.cream, borderRadius: BorderRadius.circular(32)),
                      child: Column(children: [
                        for (var i = 0; i < fields.length; i++) ...[
                          if (i > 0) const Divider(height: 1, thickness: 1, color: AppColors.line),
                          fields[i],
                        ],
                      ]),
                    ),
                  ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 180),
                    child: error == null
                        ? const SizedBox(width: double.infinity)
                        : Padding(
                            padding: const EdgeInsets.only(top: 14),
                            child: Semantics(
                              liveRegion: true,
                              child: Text(error!, textAlign: TextAlign.center, style: AppText.base(size: 13.5, color: AppColors.wineBright, height: 1.4)),
                            ),
                          ),
                  ),
                  const SizedBox(height: 22),
                  UnderlineLink(label: switchLabel, onTap: onSwitch),
                ]),
              ),
            ),
            OnboardingBottom(step: step, label: buttonLabel, onTap: onSubmit, busy: busy, footer: footer),
          ]),
        ),
      );
}

/// Поле без рамки внутри кремовой карточки.
class _AuthField extends StatefulWidget {
  const _AuthField({
    required this.controller,
    required this.hint,
    required this.autofill,
    this.keyboard = TextInputType.text,
    this.password = false,
    this.capitalize = false,
    this.onSubmit,
  });

  final TextEditingController controller;
  final String hint;
  final String autofill;
  final TextInputType keyboard;
  final bool password;
  final bool capitalize;
  final VoidCallback? onSubmit;

  @override
  State<_AuthField> createState() => _AuthFieldState();
}

class _AuthFieldState extends State<_AuthField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) => TextField(
        controller: widget.controller,
        keyboardType: widget.password ? TextInputType.visiblePassword : widget.keyboard,
        obscureText: widget.password && _hidden,
        autocorrect: !widget.password && widget.keyboard != TextInputType.emailAddress,
        enableSuggestions: !widget.password,
        textCapitalization: widget.capitalize ? TextCapitalization.words : TextCapitalization.none,
        autofillHints: [widget.autofill],
        textInputAction: widget.onSubmit != null ? TextInputAction.done : TextInputAction.next,
        onSubmitted: widget.onSubmit == null ? null : (_) => widget.onSubmit!(),
        style: AppText.base(size: 15.5, color: AppColors.ink),
        decoration: InputDecoration(
          hintText: widget.hint,
          hintStyle: AppText.base(size: 15.5, color: AppColors.muted),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 19),
          suffixIcon: widget.password
              ? IconButton(
                  tooltip: _hidden ? 'Показать пароль' : 'Скрыть пароль',
                  onPressed: () => setState(() => _hidden = !_hidden),
                  icon: Icon(_hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined, color: AppColors.rose, size: 20),
                )
              : null,
        ),
      );
}
