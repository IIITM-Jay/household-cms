import 'package:flutter/material.dart';
import 'core/api_client.dart';
import 'core/app_theme.dart';
import 'screens/complaints_screen.dart';
import 'screens/login_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const HouseholdCmsApp());
}

class HouseholdCmsApp extends StatelessWidget {
  const HouseholdCmsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'HomeCare CMS',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: FutureBuilder<String?>(
        future: ApiClient.getToken(),
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Scaffold(body: Center(child: CircularProgressIndicator()));
          }
          return snap.data != null ? const ComplaintsScreen() : const LoginScreen();
        },
      ),
    );
  }
}
