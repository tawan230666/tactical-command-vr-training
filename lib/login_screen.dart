import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

const _bg = Color(0xFF080D14);
const _border = Color(0xFF253241);
const _cyan = Color(0xFF2196F3);
const _muted = Color(0xFF91A4B7);

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    required this.dashboardBuilder,
    this.authenticate,
    this.showDemoAccount = false,
    super.key,
  });

  final WidgetBuilder dashboardBuilder;
  final Future<bool> Function(String email, String password)? authenticate;
  final bool showDemoAccount;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;
  bool _remember = true;
  bool _loading = false;

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  void _fillDemo() {
    _username.text = 'commander@example.com';
    _password.text = '123456';
    setState(() {});
  }

  Future<void> _login() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    final authenticated = widget.authenticate != null
        ? await widget.authenticate!(_username.text.trim(), _password.text)
        : await _authenticateWithFirebase();
    if (!mounted) return;

    if (!authenticated) {
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('รหัสผู้ใช้งานหรือรหัสผ่านไม่ถูกต้อง'),
          backgroundColor: Color(0xFFB83A48),
        ),
      );
      return;
    }

    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: widget.dashboardBuilder),
    );
  }

  Future<bool> _authenticateWithFirebase() async {
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: _username.text.trim(),
        password: _password.text,
      );
      return true;
    } on FirebaseAuthException catch (_) {
      return false;
    }
  }

  Future<void> _resetPassword() async {
    final email = _username.text.trim();
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('กรอกอีเมลบัญชีให้ถูกต้องก่อนรีเซ็ตรหัสผ่าน'),
        ),
      );
      return;
    }
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('ส่งลิงก์ตั้งรหัสผ่านใหม่ไปที่ $email แล้ว')),
      );
    } on FirebaseAuthException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('ส่งลิงก์ไม่สำเร็จ กรุณาตรวจสอบอีเมลหรือลองใหม่'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: Stack(
        children: [
          const Positioned(
            top: -180,
            right: -150,
            child: _Glow(Color(0x332196F3), 520),
          ),
          const Positioned(
            bottom: -230,
            left: -190,
            child: _Glow(Color(0x242196F3), 580),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      children: [
                        const _Brand(),
                        const SizedBox(height: 30),
                        Container(
                          padding: const EdgeInsets.fromLTRB(30, 30, 30, 26),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [Color(0xF51A2531), Color(0xF5101720)],
                            ),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: .08),
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x80000000),
                                blurRadius: 48,
                                offset: Offset(0, 24),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'เข้าสู่ระบบ',
                                style: TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -.3,
                                ),
                              ),
                              const SizedBox(height: 7),
                              const Text(
                                'ยืนยันตัวตนเพื่อเข้าสู่ศูนย์บัญชาการ',
                                style: TextStyle(color: _muted, fontSize: 13),
                              ),
                              const SizedBox(height: 24),
                              TextFormField(
                                key: const Key('username-field'),
                                controller: _username,
                                // Some Android/IME email layouts disable Shift
                                // or mishandle @. This layout accepts the full
                                // credential character set without filtering.
                                keyboardType: TextInputType.visiblePassword,
                                textCapitalization: TextCapitalization.none,
                                autocorrect: false,
                                enableSuggestions: false,
                                textInputAction: TextInputAction.next,
                                autofillHints: const [AutofillHints.email],
                                decoration: const InputDecoration(
                                  labelText: 'อีเมลผู้บัญชาการ',
                                  hintText: 'กรอกอีเมล Firebase Authentication',
                                  prefixIcon: Icon(Icons.badge_outlined),
                                  border: OutlineInputBorder(),
                                  enabledBorder: OutlineInputBorder(
                                    borderSide: BorderSide(color: _border),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderSide: BorderSide(
                                      color: _cyan,
                                      width: 1.6,
                                    ),
                                  ),
                                ),
                                validator: (value) {
                                  final email = value?.trim() ?? '';
                                  if (email.isEmpty) {
                                    return 'กรุณากรอกอีเมล';
                                  }
                                  if (!RegExp(
                                    r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                                  ).hasMatch(email)) {
                                    return 'รูปแบบอีเมลไม่ถูกต้อง';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 16),
                              TextFormField(
                                key: const Key('password-field'),
                                controller: _password,
                                obscureText: _obscure,
                                textInputAction: TextInputAction.done,
                                onFieldSubmitted: (_) => _login(),
                                decoration: InputDecoration(
                                  labelText: 'รหัสผ่าน',
                                  hintText: 'กรอกรหัสผ่าน',
                                  prefixIcon: const Icon(Icons.lock_outline),
                                  suffixIcon: IconButton(
                                    onPressed: () =>
                                        setState(() => _obscure = !_obscure),
                                    icon: Icon(
                                      _obscure
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                    ),
                                  ),
                                  border: const OutlineInputBorder(),
                                  enabledBorder: const OutlineInputBorder(
                                    borderSide: BorderSide(color: _border),
                                  ),
                                  focusedBorder: const OutlineInputBorder(
                                    borderSide: BorderSide(
                                      color: _cyan,
                                      width: 1.6,
                                    ),
                                  ),
                                ),
                                validator: (value) {
                                  if (value == null || value.isEmpty) {
                                    return 'กรุณากรอกรหัสผ่าน';
                                  }
                                  if (value.length < 6) {
                                    return 'รหัสผ่านต้องมีอย่างน้อย 6 ตัวอักษร';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 12,
                                children: [
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Checkbox(
                                        value: _remember,
                                        onChanged: (value) => setState(
                                          () => _remember = value ?? false,
                                        ),
                                        visualDensity: VisualDensity.compact,
                                      ),
                                      const Text(
                                        'จดจำการเข้าสู่ระบบ',
                                        style: TextStyle(
                                          color: _muted,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                  TextButton(
                                    key: const Key('forgot-password-button'),
                                    onPressed: _resetPassword,
                                    child: const Text('ลืมรหัสผ่าน?'),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              SizedBox(
                                width: double.infinity,
                                height: 54,
                                child: FilledButton.icon(
                                  key: const Key('login-button'),
                                  onPressed: _loading ? null : _login,
                                  icon: _loading
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Icon(Icons.login_rounded),
                                  label: Text(
                                    _loading
                                        ? 'กำลังตรวจสอบ...'
                                        : 'เข้าสู่ศูนย์บัญชาการ',
                                  ),
                                ),
                              ),
                              if (widget.showDemoAccount) ...[
                                const SizedBox(height: 12),
                                SizedBox(
                                  width: double.infinity,
                                  child: OutlinedButton.icon(
                                    key: const Key('demo-account-button'),
                                    onPressed: _fillDemo,
                                    icon: const Icon(
                                      Icons.science_outlined,
                                      size: 18,
                                    ),
                                    label: const Text('ใช้บัญชีสำหรับทดสอบ'),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.lock_outline_rounded,
                              color: _cyan,
                              size: 15,
                            ),
                            SizedBox(width: 7),
                            Text(
                              'SECURE TACTICAL TRAINING SYSTEM',
                              style: TextStyle(
                                color: _muted,
                                fontSize: 10,
                                letterSpacing: 1.3,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand();
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Container(
        width: 64,
        height: 64,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              _cyan.withValues(alpha: .24),
              _cyan.withValues(alpha: .06),
            ],
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _cyan.withValues(alpha: .38)),
        ),
        child: const Icon(Icons.hub_outlined, color: _cyan, size: 32),
      ),
      const SizedBox(height: 15),
      const Text(
        'TACTICAL COMMAND',
        style: TextStyle(
          fontSize: 23,
          fontWeight: FontWeight.w900,
          letterSpacing: 2,
        ),
      ),
      const SizedBox(height: 5),
      const Text(
        'VR TRAINING & ANALYTICS CENTER',
        style: TextStyle(color: _cyan, fontSize: 10, letterSpacing: 2.2),
      ),
    ],
  );
}

class _Glow extends StatelessWidget {
  const _Glow(this.color, this.size);
  final Color color;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: RadialGradient(
        colors: [color, color.withValues(alpha: 0)],
        stops: const [0, 1],
      ),
    ),
  );
}
