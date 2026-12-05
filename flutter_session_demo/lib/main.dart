import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import 'api.dart' show Api;
import 'session.dart';

const ink = Color(0xff183c3a);
const pine = Color(0xff126451);
const muted = Color(0xff4b635e);
const paper = Color(0xfff3f5ef);
const line = Color(0xffd5dfd6);
const mint = Color(0xffbdeccf);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SemanticsBinding.instance.ensureSemantics();
  runApp(const DemoApp());
}

class DemoApp extends StatelessWidget {
  const DemoApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Личный кабинет',
    debugShowCheckedModeBanner: false,
    locale: const Locale('ru'),
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    supportedLocales: const [Locale('ru')],
    theme: ThemeData(
      useMaterial3: true,
      fontFamily: 'Inter',
      scaffoldBackgroundColor: paper,
      colorScheme: ColorScheme.fromSeed(seedColor: pine).copyWith(
        primary: pine,
        onPrimary: Colors.white,
        surface: Colors.white,
        onSurface: ink,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xfff8faf7),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(9)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: const BorderSide(color: line),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 15,
          vertical: 18,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(54, 46),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
          textStyle: const TextStyle(
            fontFamily: 'Inter',
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 42),
          foregroundColor: ink,
          side: const BorderSide(color: line),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
    ),
    home: const Cabinet(),
  );
}

class Cabinet extends StatefulWidget {
  const Cabinet({super.key});

  @override
  State<Cabinet> createState() => _CabinetState();
}

class _CabinetState extends State<Cabinet> {
  final session = SessionController();
  final email = TextEditingController(text: 'student@example.test');
  final password = TextEditingController(text: 'flutter11');

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    session.dispose();
    super.dispose();
  }

  Widget _login() => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Вход в аккаунт'),
        const SizedBox(height: 7),
        const Text(
          'Учебные данные уже заполнены.',
          style: TextStyle(color: muted),
        ),
        const SizedBox(height: 26),
        TextField(
          controller: email,
          enabled: !session.busy,
          autocorrect: false,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(labelText: 'Почта'),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: password,
          enabled: !session.busy,
          obscureText: true,
          onSubmitted: (_) => session.login(email.text, password.text),
          decoration: const InputDecoration(labelText: 'Пароль'),
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: session.busy
              ? null
              : () => session.login(email.text, password.text),
          child: const Text('Войти'),
        ),
      ],
    ),
  );

  Widget _profile() {
    final student = session.profile;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(child: SectionTitle('Профиль студента')),
              TextButton(
                onPressed: session.busy ? null : session.logout,
                child: const Text('Выйти'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (student == null)
            const Padding(
              padding: EdgeInsets.only(bottom: 18),
              child: Text(
                'Запросите профиль, чтобы получить данные из API.',
                style: TextStyle(color: muted),
              ),
            )
          else ...[
            Text(
              student.name,
              style: const TextStyle(
                fontSize: 28,
                height: 1.15,
                fontWeight: FontWeight.w600,
                letterSpacing: -1,
                color: ink,
              ),
            ),
            const SizedBox(height: 15),
            Wrap(
              spacing: 25,
              runSpacing: 8,
              children: [
                _ProfileItem('Группа', student.group),
                _ProfileItem('Дисциплина', student.course),
              ],
            ),
            const SizedBox(height: 20),
          ],
          FilledButton(
            onPressed: session.busy ? null : session.loadProfile,
            child: const Text('Запросить профиль'),
          ),
        ],
      ),
    );
  }

  Widget _controls() => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionTitle('Условия демонстрации'),
        const SizedBox(height: 8),
        const Text(
          'Кнопки меняют срок токена и возможность обновления текущей сессии.',
          style: TextStyle(color: muted),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton(
              onPressed: session.busy
                  ? null
                  : () => session.changeCondition(expireAccess: true),
              child: const Text('Имитировать истечение'),
            ),
            OutlinedButton(
              onPressed: session.busy
                  ? null
                  : () => session.changeCondition(expireAccess: false),
              child: const Text('Отозвать refresh-токен'),
            ),
          ],
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: session,
    builder: (context, _) {
      final left = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (session.notice case final notice?) ...[
            NoticeBox(message: notice, kind: session.kind),
            const SizedBox(height: 12),
          ],
          if (session.signedIn) ...[
            _profile(),
            const SizedBox(height: 14),
            _controls(),
          ] else
            _login(),
        ],
      );
      final journal = Journal(entries: session.entries);
      return Scaffold(
        body: SafeArea(
          child: SingleChildScrollView(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1190),
                child: LayoutBuilder(
                  builder: (context, bounds) {
                    final wide = bounds.maxWidth >= 860;
                    return Padding(
                      padding: EdgeInsets.fromLTRB(
                        wide ? 42 : 18,
                        wide ? 28 : 18,
                        wide ? 42 : 18,
                        30,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: ink,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Icon(
                                  Icons.school_outlined,
                                  color: mint,
                                  size: 22,
                                ),
                              ),
                              const SizedBox(width: 10),
                              const Expanded(
                                child: Text(
                                  'Сетевые приложения',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: ink,
                                  ),
                                ),
                              ),
                              const Text(
                                Api.usesEmbeddedApi
                                    ? 'Встроенная заглушка'
                                    : 'Локальный API',
                                style: TextStyle(fontSize: 13, color: muted),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          const Divider(color: line, height: 1),
                          SizedBox(height: wide ? 30 : 22),
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 15,
                            runSpacing: 8,
                            children: [
                              Semantics(
                                header: true,
                                child: Text(
                                  'Личный кабинет',
                                  style: TextStyle(
                                    color: ink,
                                    fontWeight: FontWeight.w600,
                                    fontSize: wide ? 46 : 34,
                                    height: 1.1,
                                    letterSpacing: -1.6,
                                  ),
                                ),
                              ),
                              Text(
                                session.signedIn ? 'Вход выполнен' : 'Гость',
                                style: const TextStyle(
                                  color: muted,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: wide ? 22 : 17),
                          if (wide)
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(flex: 11, child: left),
                                const SizedBox(width: 18),
                                Expanded(flex: 9, child: journal),
                              ],
                            )
                          else ...[
                            left,
                            const SizedBox(height: 14),
                            journal,
                          ],
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _ProfileItem extends StatelessWidget {
  const _ProfileItem(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: const TextStyle(color: muted, fontSize: 12)),
      Text(
        value,
        style: const TextStyle(
          color: ink,
          fontWeight: FontWeight.w600,
          fontSize: 15,
        ),
      ),
    ],
  );
}

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.dark = false});
  final Widget child;
  final bool dark;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(24),
    decoration: BoxDecoration(
      color: dark ? ink : Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: dark ? ink : line),
    ),
    child: child,
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.value, {super.key, this.color = ink});
  final String value;
  final Color color;
  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      value,
      style: TextStyle(
        fontSize: 21,
        height: 1.2,
        fontWeight: FontWeight.w600,
        letterSpacing: -.55,
        color: color,
      ),
    ),
  );
}

class NoticeBox extends StatelessWidget {
  const NoticeBox({super.key, required this.message, required this.kind});
  final String message;
  final NoticeKind kind;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, icon) = switch (kind) {
      NoticeKind.failure => (
        const Color(0xfffce4dd),
        const Color(0xff7c3023),
        Icons.error_outline,
      ),
      NoticeKind.success => (
        const Color(0xffd8efdf),
        const Color(0xff20563d),
        Icons.check_circle_outline,
      ),
      NoticeKind.info => (
        const Color(0xfff8edcc),
        const Color(0xff745419),
        Icons.info_outline,
      ),
    };
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Row(
          children: [
            Icon(icon, color: fg, size: 21),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                message,
                style: TextStyle(color: fg, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class Journal extends StatelessWidget {
  const Journal({super.key, required this.entries});
  final List<RequestEntry> entries;

  @override
  Widget build(BuildContext context) => Panel(
    dark: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Журнал запросов', color: Colors.white),
        const SizedBox(height: 6),
        const Text(
          'Последние 6 ответов API в порядке отправки',
          style: TextStyle(color: Color(0xffc1d6ce), fontSize: 13),
        ),
        const SizedBox(height: 18),
        if (entries.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 22),
            child: Text(
              'Запросов пока нет.',
              style: TextStyle(color: Colors.white),
            ),
          ),
        for (final e in entries) ...[
          const Divider(color: Color(0xff375853), height: 1),
          Semantics(
            container: true,
            excludeSemantics: true,
            label: '${e.status ?? '—'} ${e.method} ${e.path}. ${e.label}',
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 45,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    decoration: BoxDecoration(
                      color: e.status != null && e.status! < 300
                          ? mint
                          : const Color(0xfff8cebf),
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      e.status?.toString() ?? '—',
                      style: const TextStyle(
                        color: ink,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${e.method}  ${e.path}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          e.label,
                          style: const TextStyle(
                            color: Color(0xffc1d6ce),
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    ),
  );
}
