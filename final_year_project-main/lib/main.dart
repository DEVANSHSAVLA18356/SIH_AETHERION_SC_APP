import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:myapp/screens/home_screen.dart';
import 'package:myapp/screens/login_screen.dart';
import 'package:myapp/screens/onboarding_screen.dart';
import 'package:myapp/screens/parent_dashboard.dart';
import 'firebase_options.dart';

Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  print("Background Notification: ${message.notification?.title}");
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Set up background notification handling
  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: "Attendance App",
      theme: ThemeData(
        primarySwatch: Colors.blue,
      ),
      home: AuthWrapper(), // Updated to handle role-based navigation
    );
  }
}

class AuthWrapper extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasData) {
          return FutureBuilder<String>(
            future: getUserRole(snapshot.data!.uid),
            builder: (context, roleSnapshot) {
              if (!roleSnapshot.hasData) {
                return Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                );
              }
              return roleSnapshot.data == "parent" ? ParentDashboard() : HomeScreen();
            },
          );
        } else {
          return OnboardingScreen();
        }
      },
    );
  }

  Future<String> getUserRole(String uid) async {
    // Get current user's email
    User? user = FirebaseAuth.instance.currentUser;
    final userEmail = user?.email;

    if (userEmail == null) return "unknown";

    // Check if a parent document has this email
    final parentQuery = await FirebaseFirestore.instance
        .collection('parents')
        .where('email', isEqualTo: userEmail)
        .limit(1)
        .get();

    if (parentQuery.docs.isNotEmpty) return "parent";

    // Check if student document uses UID as ID
    final studentDoc = await FirebaseFirestore.instance.collection('students').doc(uid).get();

    if (studentDoc.exists) return "student";

    return "unknown";
  }

}
