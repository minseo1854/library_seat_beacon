import 'package:flutter/material.dart';
import '../services/firebase_service.dart';
import 'home_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _userIdController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _loading = false;

  static const Color _primaryBlue = Color(0xFF5B6FE8);

  @override
  void dispose() {
    _userIdController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _onConfirm() async {
    final userId = _userIdController.text.trim();
    if (userId.isEmpty) {
      _show('이용자번호를 입력해줘.');
      return;
    }

    setState(() => _loading = true);
    try {
      await FirebaseService.instance.testConnection(userId).timeout(
            const Duration(seconds: 10),
            onTimeout: () => throw Exception('Firestore test 저장 시간이 초과됐습니다.'),
          );
      final userName = '$userId님';
      await FirebaseService.instance.upsertUser(
        userId: userId,
        userName: userName,
        insideLibrary: true,
      ).timeout(
        const Duration(seconds: 10),
        onTimeout: () => throw Exception('users 저장 시간이 초과됐습니다.'),
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => HomeScreen(userId: userId, userName: userName),
        ),
      );
    } catch (e) {
      _show('Firebase 저장 실패: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _show(String msg) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32.0),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox(height: 48),
                      Image.asset('assets/images/gnu_logo.png', width: 200),
                      const SizedBox(height: 64),
                      _InputRow(
                        controller: _userIdController,
                        icon: Icons.person_outline,
                        hint: '이용자번호',
                        obscure: false,
                      ),
                      const SizedBox(height: 16),
                      _InputRow(
                        controller: _passwordController,
                        icon: Icons.lock_outline,
                        hint: '비밀번호',
                        obscure: true,
                      ),
                      const SizedBox(height: 32),
                      SizedBox(
                        width: double.infinity,
                        height: 56,
                        child: ElevatedButton(
                          onPressed: _loading ? null : _onConfirm,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _primaryBlue,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: _loading
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : const Text('확인', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        FirebaseService.instance.enabled
                            ? 'Firebase 연결됨 · 저장 성공 시에만 로그인'
                            : 'Firebase 미연결' ,
                        style: TextStyle(color: Colors.grey[600], fontSize: 12),
                      ),
                      const SizedBox(height: 48),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _InputRow extends StatelessWidget {
  const _InputRow({required this.controller, required this.icon, required this.hint, required this.obscure});

  final TextEditingController controller;
  final IconData icon;
  final String hint;
  final bool obscure;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(color: const Color(0xFFEAEAEA), borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, color: Colors.grey[600], size: 26),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: TextField(
            controller: controller,
            obscureText: obscure,
            style: const TextStyle(fontSize: 15, color: Colors.black87),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: const TextStyle(color: Color(0xFFAAAAAA), fontSize: 15),
              filled: true,
              fillColor: const Color(0xFFF2F2F2),
              contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0x805B6FE8)),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
