import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'core/theme/app_theme.dart';
import 'firebase_options.dart';
import 'repositories/auth/auth_repository.dart';
import 'repositories/post/post_repository.dart';
import 'services/firebase_auth_service.dart';
import 'services/post_service.dart';
import 'view/auth/auth_gate.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  final authRepository = AuthRepository(FirebaseAuthService());
  final postRepository = PostRepository(PostService());

  runApp(LocketApp(repository: authRepository, postRepository: postRepository));
}

class LocketApp extends StatelessWidget {
  final AuthRepository repository;
  final PostRepository postRepository;

  const LocketApp({
    super.key,
    required this.repository,
    required this.postRepository,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Locket',
      theme: AppTheme.light,
      home: AuthGate(repository: repository, postRepository: postRepository),
    );
  }
}
