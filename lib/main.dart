import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:attendant/services/auth_service.dart';
import 'package:attendant/models/student.dart';
import 'package:attendant/screens/auth_screen.dart';
import 'package:attendant/screens/cr_home_screen.dart';
import 'package:attendant/screens/teacher_home_screen.dart';
import 'package:attendant/screens/cr/enroll_students_screen.dart';
import 'package:attendant/screens/cr/qr_generation_screen.dart';
import 'package:attendant/screens/teacher/qr_scanner_screen.dart';
import 'package:attendant/screens/teacher/attendance_history_screen.dart';
import 'package:attendant/screens/teacher/student_history_screen.dart';
import 'package:attendant/screens/bulk_import_screen.dart';
import 'package:attendant/screens/section_report_screen.dart';
import 'package:attendant/screens/settings_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    ChangeNotifierProvider(
      create: (context) => AuthService(),
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Attendant App',
      theme: ThemeData(
        primarySwatch: Colors.blue,
        visualDensity: VisualDensity.adaptivePlatformDensity,
      ),
      home: Consumer<AuthService>(
        builder: (context, auth, _) {
          return FutureBuilder(
            future: auth.isLoggedIn(),
            builder: (ctx, authSnapshot) {
              if (authSnapshot.connectionState == ConnectionState.waiting) {
                return const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                );
              }
              if (authSnapshot.data == true) {
                return FutureBuilder(
                  future: auth.getRole(),
                  builder: (ctx, roleSnapshot) {
                    if (roleSnapshot.connectionState ==
                        ConnectionState.waiting) {
                      return const Scaffold(
                        body: Center(child: CircularProgressIndicator()),
                      );
                    }
                    if (roleSnapshot.data == 'cr') {
                      return const CRHomeScreen();
                    } else {
                      return const TeacherHomeScreen();
                    }
                  },
                );
              } else {
                return const AuthScreen();
              }
            },
          );
        },
      ),
      routes: {
        AuthScreen.routeName: (ctx) => const AuthScreen(),
        CRHomeScreen.routeName: (ctx) => const CRHomeScreen(),
        TeacherHomeScreen.routeName: (ctx) => const TeacherHomeScreen(),
        EnrollStudentsScreen.routeName: (ctx) => const EnrollStudentsScreen(),
        QRGenerationScreen.routeName: (ctx) => const QRGenerationScreen(),
        QRScannerScreen.routeName: (ctx) => const QRScannerScreen(),
        AttendanceHistoryScreen.routeName: (ctx) =>
            const AttendanceHistoryScreen(),
        BulkImportScreen.routeName: (ctx) => const BulkImportScreen(),
        SectionReportScreen.routeName: (context) => const SectionReportScreen(),
        SettingsScreen.routeName: (context) => const SettingsScreen(),
      },
      onGenerateRoute: (settings) {
        if (settings.name == StudentHistoryScreen.routeName) {
          final student = settings.arguments as Student?;
          if (student != null) {
            return MaterialPageRoute(
              builder: (ctx) => StudentHistoryScreen(student: student),
            );
          }
          return MaterialPageRoute(
            builder: (ctx) => const Scaffold(
              body: Center(child: Text('Error: No student provided.')),
            ),
          );
        }
        return null;
      },
    );
  }
}

class AttendantApp extends StatelessWidget {
  // ...
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      // ...
      routes: {
        // ... existing routes (e.g., '/') ...
        BulkImportScreen.routeName: (context) =>
            const BulkImportScreen(), // <-- REGISTER THE ROUTE
      },
    );
  }
}
