import 'package:flutter/material.dart';
import 'screens/chat_screen.dart';
import 'services/local_ai_service.dart';

final localAi = LocalAiService();

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  // Khởi động load AI Local ngầm, không chặn app
  localAi.initModelFromAssets().then((_) {
    print('Background AI Local Init Done');
  });

  runApp(const AlphaApp());
}

class AlphaApp extends StatelessWidget {
  const AlphaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Alpha_AI',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.deepPurple,
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: const ChatScreen(),
    );
  }
}
