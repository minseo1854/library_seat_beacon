import 'package:flutter/material.dart';
import 'screens/login_screen.dart';
import 'services/firebase_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  Object? initError;
  try {
    await FirebaseService.instance.initialize();
  } catch (e) {
    initError = e;
  }

  runApp(LibraryApp(initError: initError));
}

class LibraryApp extends StatelessWidget {
  const LibraryApp({super.key, this.initError});

  final Object? initError;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GNU 도서관',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF5B6FE8)),
        useMaterial3: true,
      ),
      home: initError == null
          ? const LoginScreen()
          : FirebaseInitErrorScreen(error: initError.toString()),
    );
  }
}

class FirebaseInitErrorScreen extends StatelessWidget {
  const FirebaseInitErrorScreen({super.key, required this.error});

  final String error;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Card(
            margin: const EdgeInsets.all(24),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Firebase 초기화 실패',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'firebase_options.dart, pubspec.yaml 패키지, Firestore 설정을 확인해야 해.',
                  ),
                  const SizedBox(height: 16),
                  SelectableText(
                    error,
                    style: const TextStyle(color: Colors.redAccent),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
