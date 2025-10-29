// Guilherme Silva Cavalcanti - 98928

import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:lottie/lottie.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'firebase_options.dart';
import 'package:http/http.dart' as http;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const SafeKeyApp());
}

class SafeKeyApp extends StatelessWidget {
  const SafeKeyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SafeKey',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
      ),
      initialRoute: SplashScreen.route,
      routes: {
        SplashScreen.route: (_) => const SplashScreen(),
        IntroScreen.route: (_) => const IntroScreen(),
        LoginScreen.route: (_) => const LoginScreen(),
        HomeScreen.route: (_) => const AuthGate(child: HomeScreen()),
        NewPasswordScreen.route: (_) =>
            const AuthGate(child: NewPasswordScreen()),
      },
      debugShowCheckedModeBanner: false,
    );
  }
}

class AuthGate extends StatelessWidget {
  final Widget child;
  const AuthGate({super.key, required this.child});
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        if (snap.data == null) return const LoginScreen();
        return child;
      },
    );
  }
}

class CustomTextField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final bool obscure;
  final String? Function(String?)? validator;
  final TextInputType? keyboardType;
  const CustomTextField({
    super.key,
    required this.controller,
    required this.label,
    this.obscure = false,
    this.validator,
    this.keyboardType,
  });
  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
      obscureText: obscure,
      validator: validator,
      keyboardType: keyboardType,
    );
  }
}

class FirestoreService {
  final _db = FirebaseFirestore.instance;
  String get _uid => FirebaseAuth.instance.currentUser!.uid;
  Stream<List<Map<String, dynamic>>> passwordsStream() {
    return _db
        .collection('users')
        .doc(_uid)
        .collection('passwords')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map((d) => {'id': d.id, ...d.data()}).toList());
  }
  Future<void> addPassword({required String label, required String password}) async {
    await _db.collection('users').doc(_uid).collection('passwords').add({
      'label': label,
      'password': password,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
  Future<void> deletePassword(String id) async {
    await _db.collection('users').doc(_uid).collection('passwords').doc(id).delete();
  }
}

class PasswordApiService {
  final String baseUrl;
  PasswordApiService({this.baseUrl = 'https://safekey-api-a1bd9aa97953.herokuapp.com'});
  Future<String> generatePassword({
    int length = 16,
    bool uppercase = true,
    bool lowercase = true,
    bool numbers = true,
    bool symbols = false,
  }) async {
    final uri = Uri.parse('$baseUrl/generate');
    final body = {
      'length': length,
      'includeLowercase': lowercase,
      'includeUppercase': uppercase,
      'includeNumbers': numbers,
      'includeSymbols': symbols,
    };
    try {
      final res = await http.post(uri, headers: {'accept': 'application/json','Content-Type': 'application/json'}, body: jsonEncode(body));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data is Map && data['password'] is String) return data['password'] as String;
        return res.body.toString().trim();
      }
      throw Exception('API ${res.statusCode}: ${res.body}');
    } catch (_) {
      return _localGenerate(length: length, uppercase: uppercase, lowercase: lowercase, numbers: numbers, symbols: symbols);
    }
  }
  String _localGenerate({required int length, required bool uppercase, required bool lowercase, required bool numbers, required bool symbols}) {
    const upp = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
    const low = 'abcdefghijklmnopqrstuvwxyz';
    const num = '0123456789';
    const sym = r'!@#$%^&*()-_=+[]{};:,.?/';
    var pool = '';
    if (uppercase) pool += upp;
    if (lowercase) pool += low;
    if (numbers) pool += num;
    if (symbols) pool += sym;
    if (pool.isEmpty) pool = low;
    final rand = Random.secure();
    final buf = StringBuffer();
    final groups = <String>[];
    if (uppercase) groups.add(upp);
    if (lowercase) groups.add(low);
    if (numbers) groups.add(num);
    if (symbols) groups.add(sym);
    for (final g in groups) buf.write(g[rand.nextInt(g.length)]);
    while (buf.length < length) buf.write(pool[rand.nextInt(pool.length)]);
    final chars = buf.toString().split('');
    for (var i = chars.length - 1; i > 0; i--) {
      final j = rand.nextInt(i + 1);
      final tmp = chars[i];
      chars[i] = chars[j];
      chars[j] = tmp;
    }
    return chars.join();
  }
}

class PreferencesService {
  Future<bool> shouldShowIntro() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('show_intro') ?? true;
  }
  Future<void> setShowIntro(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('show_intro', value);
  }
}

class HomeScreen extends StatelessWidget {
  static const route = '/home';
  const HomeScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser!;
    final fs = FirestoreService();
    return Scaffold(
      appBar: AppBar(
        title: Row(children: [Image.asset('assets/images/logo.png', height: 24), const SizedBox(width: 8), const Text('SafeKey')]),
        actions: [IconButton(icon: const Icon(Icons.logout), onPressed: () async => await FirebaseAuth.instance.signOut())],
      ),
      floatingActionButton: FloatingActionButton(onPressed: () => Navigator.of(context).pushNamed(NewPasswordScreen.route), child: const Icon(Icons.add)),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(padding: const EdgeInsets.all(12), child: Text('Logado: ${user.email}', style: Theme.of(context).textTheme.bodyMedium)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: ClipRRect(borderRadius: BorderRadius.circular(12), child: Lottie.asset('assets/lottie/premium.json', height: 90, fit: BoxFit.contain)),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: StreamBuilder<List<Map<String, dynamic>>>(
              stream: fs.passwordsStream(),
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
                if (snap.hasError) return Center(child: Text('Erro: ${snap.error}'));
                final items = snap.data ?? [];
                if (items.isEmpty) return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [Image.asset('assets/images/empty_state.png', width: 260), const SizedBox(height: 12), const Text('Nenhuma senha salva ainda.')]));
                return ListView.separated(
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, i) => _PasswordTile(id: items[i]['id'], label: items[i]['label'] ?? '(sem rótulo)', password: items[i]['password'] ?? '', onDelete: () => fs.deletePassword(items[i]['id'])),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _PasswordTile extends StatefulWidget {
  final String id;
  final String label;
  final String password;
  final VoidCallback onDelete;
  const _PasswordTile({required this.id, required this.label, required this.password, required this.onDelete});
  @override
  State<_PasswordTile> createState() => _PasswordTileState();
}

class _PasswordTileState extends State<_PasswordTile> {
  bool _obscure = true;
  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(widget.label),
      subtitle: Text(_obscure ? '••••••••••••' : widget.password),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off), onPressed: () => setState(() => _obscure = !_obscure)),
          IconButton(icon: const Icon(Icons.delete_outline), onPressed: widget.onDelete),
        ],
      ),
      onTap: () async {
        await Clipboard.setData(ClipboardData(text: widget.password));
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Senha copiada!')));
      },
    );
  }
}

class IntroScreen extends StatefulWidget {
  static const route = '/intro';
  const IntroScreen({super.key});
  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends State<IntroScreen> {
  final PageController _controller = PageController();
  int _index = 0;
  bool _dontShowAgain = false;
  final _pages = const [
    ('Bem-vindo ao SafeKey','Gere e salve senhas fortes com poucos toques.','assets/lottie/intro1.json'),
    ('Tudo na nuvem','Autenticação com Firebase e senhas no Firestore.','assets/lottie/intro2.json'),
    ('Seu fluxo','Ajuste tamanho e tipos e salve com um rótulo.','assets/lottie/intro3.json'),
  ];
  Future<void> _finish() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('show_intro', !_dontShowAgain);
    if (!mounted) return;
    Navigator.of(context).pushReplacementNamed(HomeScreen.route);
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Row(children: [Image.asset('assets/images/logo.png', height: 24), const SizedBox(width: 8), const Text('Introdução')])),
      body: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: _controller,
              onPageChanged: (i) => setState(() => _index = i),
              itemCount: _pages.length,
              itemBuilder: (_, i) {
                final (title, subtitle, anim) = _pages[i];
                return Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Lottie.asset(anim, height: 220),
                      const SizedBox(height: 16),
                      Text(title, style: Theme.of(context).textTheme.headlineSmall, textAlign: TextAlign.center),
                      const SizedBox(height: 8),
                      Text(subtitle, style: Theme.of(context).textTheme.bodyLarge, textAlign: TextAlign.center),
                      if (i == _pages.length - 1) ...[
                        const SizedBox(height: 18),
                        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Checkbox(value: _dontShowAgain, onChanged: (v) => setState(() => _dontShowAgain = v ?? false)),
                          const Text('Não mostrar novamente')
                        ])
                      ]
                    ],
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              TextButton(
                onPressed: _index == 0 ? null : () => _controller.previousPage(duration: const Duration(milliseconds: 200), curve: Curves.easeOut),
                child: const Text('Voltar'),
              ),
              ElevatedButton(
                onPressed: () {
                  if (_index == _pages.length - 1) _finish(); else _controller.nextPage(duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
                },
                child: Text(_index == _pages.length - 1 ? 'Concluir' : 'Avançar'),
              )
            ]),
          )
        ],
      ),
    );
  }
}

class LoginScreen extends StatefulWidget {
  static const route = '/login';
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;
  Future<void> _signin() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(email: _email.text.trim(), password: _password.text);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Bem-vindo!')));
    } on FirebaseAuthException catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message ?? 'Falha ao entrar')));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }
  Future<void> _signup() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      await FirebaseAuth.instance.createUserWithEmailAndPassword(email: _email.text.trim(), password: _password.text);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Conta criada!')));
    } on FirebaseAuthException catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message ?? 'Falha ao registrar')));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Row(children: [Image.asset('assets/images/logo.png', height: 24), const SizedBox(width: 8), const Text('Login')])),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CustomTextField(controller: _email, label: 'E-mail', keyboardType: TextInputType.emailAddress, validator: (v) => (v == null || !v.contains('@')) ? 'Informe um e-mail válido' : null),
                  const SizedBox(height: 12),
                  CustomTextField(controller: _password, label: 'Senha', obscure: true, validator: (v) => (v == null || v.length < 6) ? 'Mínimo 6 caracteres' : null),
                  const SizedBox(height: 16),
                  _loading ? const CircularProgressIndicator() : Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    ElevatedButton(onPressed: _signin, child: const Text('Entrar')),
                    OutlinedButton(onPressed: _signup, child: const Text('Registrar'))
                  ])
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class NewPasswordScreen extends StatefulWidget {
  static const route = '/new';
  const NewPasswordScreen({super.key});
  @override
  State<NewPasswordScreen> createState() => _NewPasswordScreenState();
}

class _NewPasswordScreenState extends State<NewPasswordScreen> {
  final _api = PasswordApiService();
  final _fs = FirestoreService();
  double _length = 16;
  bool _upper = true;
  bool _lower = true;
  bool _numbers = true;
  bool _symbols = false;
  String? _result;
  bool _expansion = true;
  bool _loading = false;
  Future<void> _generate() async {
    setState(() => _loading = true);
    final pwd = await _api.generatePassword(length: _length.toInt(), uppercase: _upper, lowercase: _lower, numbers: _numbers, symbols: _symbols);
    setState(() => _result = pwd);
    setState(() => _loading = false);
  }
  Future<void> _save() async {
    if (_result == null || _result!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Gere uma senha primeiro.')));
      return;
    }
    final labelController = TextEditingController();
    final label = await showDialog<String?>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Salvar senha'),
        content: TextField(controller: labelController, decoration: const InputDecoration(labelText: 'Rótulo')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, null), child: const Text('Cancelar')),
          ElevatedButton(onPressed: () => Navigator.pop(context, labelController.text.trim()), child: const Text('Salvar')),
        ],
      ),
    );
    if (label == null || label.isEmpty) return;
    await _fs.addPassword(label: label, password: _result!);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Senha salva!')));
    Navigator.of(context).pop();
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Nova senha'), actions: [
        IconButton(icon: const Icon(Icons.info_outline), onPressed: () => showAboutDialog(context: context, applicationName: 'SafeKey', applicationVersion: '1.0.0', children: const [Text('Gera senhas fortes e salva no Firestore por usuário.')])),
      ]),
      floatingActionButton: FloatingActionButton(onPressed: _save, child: const Icon(Icons.save)),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            ExpansionPanelList(
              expansionCallback: (_, isOpen) => setState(() => _expansion = !isOpen),
              children: [
                ExpansionPanel(
                  isExpanded: _expansion,
                  headerBuilder: (_, __) => const ListTile(title: Text('Opções de geração')),
                  body: Column(
                    children: [
                      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('Tamanho'), Text(_length.toInt().toString())]),
                      Slider(value: _length, min: 6, max: 64, divisions: 58, label: _length.toInt().toString(), onChanged: (v) => setState(() => _length = v)),
                      SwitchListTile(value: _upper, onChanged: (v) => setState(() => _upper = v), title: const Text('Letras maiúsculas')),
                      SwitchListTile(value: _lower, onChanged: (v) => setState(() => _lower = v), title: const Text('Letras minúsculas')),
                      SwitchListTile(value: _numbers, onChanged: (v) => setState(() => _numbers = v), title: const Text('Números')),
                      SwitchListTile(value: _symbols, onChanged: (v) => setState(() => _symbols = v), title: const Text('Símbolos')),
                      const SizedBox(height: 8),
                      _loading ? const CircularProgressIndicator() : ElevatedButton.icon(onPressed: _generate, icon: const Icon(Icons.bolt), label: const Text('Gerar senha')),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_result != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Resultado', style: TextStyle(fontWeight: FontWeight.bold)), const SizedBox(height: 8), SelectableText(_result!)]),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class SplashScreen extends StatefulWidget {
  static const route = '/';
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _boot();
  }
  Future<void> _boot() async {
    await Future.delayed(const Duration(milliseconds: 600));
    final prefs = await SharedPreferences.getInstance();
    final shouldShowIntro = prefs.getBool('show_intro') ?? true;
    final user = FirebaseAuth.instance.currentUser;
    if (shouldShowIntro) {
      if (!mounted) return;
      Navigator.of(context).pushReplacementNamed(IntroScreen.route);
      return;
    }
    if (user == null) {
      if (!mounted) return;
      Navigator.of(context).pushReplacementNamed(LoginScreen.route);
    } else {
      if (!mounted) return;
      Navigator.of(context).pushReplacementNamed(HomeScreen.route);
    }
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(body: Center(child: Lottie.asset('assets/lottie/splash.json', width: 220)));
  }
}
