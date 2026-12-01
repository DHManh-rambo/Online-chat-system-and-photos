import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'core/theme/app_theme.dart';
import 'di/injection_container.dart';
import 'features/auth/presentation/screens/auth_gate.dart';
import 'firebase_options.dart';
import 'features/auth/domain/repositories/auth_repository.dart';
import 'features/post/domain/repositories/post_repository.dart';
import 'routing/app_router.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // Khởi tạo DI (datasources → repositories).
  await InjectionContainer.instance.init();

  runApp(
    LocketApp(
      authRepository: InjectionContainer.instance.authRepository,
      postRepository: InjectionContainer.instance.postRepository,
    ),
  );
}

class LocketApp extends StatelessWidget {
  final AuthRepository authRepository;
  final PostRepository postRepository;

  const LocketApp({
    super.key,
    required this.authRepository,
    required this.postRepository,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Locket',
      theme: AppTheme.light,
      onGenerateRoute: AppRouter.onGenerateRoute,
      home: AuthGate(
        repository: authRepository,
        postRepository: postRepository,
      ),
    );
  }
}
