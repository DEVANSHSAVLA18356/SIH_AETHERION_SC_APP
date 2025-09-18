import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'forgot_password_screen.dart';
import 'onboarding_screen.dart';
import 'home_screen.dart'; // Import your HomeScreen
import 'parent_dashboard.dart';

class LoginScreen extends StatefulWidget {
  @override
  _LoginScreenState createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with TickerProviderStateMixin {
  final TextEditingController sapIdController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  bool isPasswordVisible = false;
  bool isLoading = false;

  late AnimationController _animationController;
  late Animation<Offset> _offsetAnimation;
  late AnimationController _controller;
  late Animation<double> _animation;

  Future<void> login() async {
    String sapId = sapIdController.text.trim();
    String password = passwordController.text.trim();

    if (sapId.isEmpty || password.isEmpty) {
      showErrorDialog("Please enter your SAP ID and password.");
      return;
    }
    setState(() => isLoading = true);

    try {
      QuerySnapshot studentQuery = await FirebaseFirestore.instance
          .collection("students")
          .where("sapId", isEqualTo: sapId)
          .limit(1)
          .get();

      QuerySnapshot parentQuery = await FirebaseFirestore.instance
          .collection("parents")
          .where("sapId", isEqualTo: sapId)
          .limit(1)
          .get();

      if (studentQuery.docs.isNotEmpty) {
        String email = studentQuery.docs.first["email"];

        await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: email,
          password: password,
        );

        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => HomeScreen()), // Load Student Dashboard
        );
      } else if (parentQuery.docs.isNotEmpty) {
        String email = parentQuery.docs.first["email"];

        await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
        //await saveFCMTokenToFirestore();
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => ParentDashboard()), // Load Parent Dashboard
        );
      } else {
        showErrorDialog("No account found with this SAP ID.");
      }
    } catch (e) {
      showErrorDialog("Login failed. Please check your credentials.");
    } finally {
      setState(() => isLoading = false);
    }
  }

  Future<void> saveFCMTokenToFirestore() async {
    final user = FirebaseAuth.instance.currentUser;
    final fcmToken = await FirebaseMessaging.instance.getToken();

    if (user != null && fcmToken != null) {
      final userType = await determineUserRole(user.uid); // students or parents

      await FirebaseFirestore.instance
          .collection(userType)
          .doc(user.uid)
          .update({
        'fcmToken': fcmToken,
      });
    }
  }

  Future<String> determineUserRole(String uid) async {
    final studentDoc =
    await FirebaseFirestore.instance.collection('students').doc(uid).get();
    if (studentDoc.exists) return 'students';

    final parentDoc =
    await FirebaseFirestore.instance.collection('parents').doc(uid).get();
    if (parentDoc.exists) return 'parents';

    throw Exception('User role not found');
  }

  Future<void> signIn(String email, String password, String role) async {
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(email: email, password: password);

      // Store push notification token
      await savePushNotificationToken(FirebaseAuth.instance.currentUser!.uid, role);

      // Navigate based on role
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => role == "student" ? HomeScreen() : ParentDashboard(),
        ),
      );
    } catch (e) {
      showErrorDialog("Incorrect password. Please try again.");
    }
  }

  Future<void> savePushNotificationToken(String uid, String role) async {
    String? token = await FirebaseMessaging.instance.getToken();
    if (token != null) {
      await FirebaseFirestore.instance.collection(role).doc(uid).update({"pushToken": token});
    }
  }

  void showErrorDialog(String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Color(0xFFFFFFFF), // Dutch White background
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        title: Row(
          children: [
            Icon(Icons.error_outline, color: Color(0xFF000000)), // black color
            SizedBox(width: 8),
            Text(
              "Login Failed",
              style: TextStyle(
                color: Color(0xFF000000), // Wine color
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        content: Text(
          message,
          style: TextStyle(color: Color(0xFF4A4A4A)), // Dark gray for readability
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            style: TextButton.styleFrom(
              foregroundColor: Colors.white,
              backgroundColor: Color(0xFF000000), // Wine button
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: Text("OK"),
          ),
        ],
      ),
    );
  }



  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: Duration(seconds: 1),
      vsync: this,
    );
    _offsetAnimation = Tween<Offset>(begin: Offset(0, 1), end: Offset(0, 0))
        .animate(CurvedAnimation(parent: _animationController, curve: Curves.easeInOut));
    _animationController.forward();
    _controller = AnimationController(
      vsync: this,
      duration: Duration(seconds: 2),
    )..repeat(reverse: true);

    _animation = Tween<double>(begin: 0.9, end: 1.1).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color(0xFFFFFFFF), // Dutch White background
      body: Stack(
        children: [
          // Animated Ellipses
          Positioned(
            top: -100,
            left: -150,
            child: ScaleTransition(
              scale: _animation,
              child: Container(
              width: 400,
              height: 400,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0x88BFEDFF).withOpacity(0.5), // Wine with opacity
              ),
            ),
          ),
          ),
          Positioned(
            bottom: -150,
            right: -200,
            child: ScaleTransition(
              scale: _animation,
              child: Container(
              width: 450,
              height: 450,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0xFFFFCCEA).withOpacity(0.6), // Darker Wine
              ),
            ),
          ),
          ),
        SafeArea(
        child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        physics: BouncingScrollPhysics(),
        child: ConstrainedBox(
        constraints: BoxConstraints(
        minHeight: MediaQuery.of(context).size.height,
        ),
        child: IntrinsicHeight(
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
        SizedBox(height: 50),

                // Back button and Login Text
                Row(
                  children: [
                    IconButton(
                      icon: Icon(Icons.arrow_back, size: 24, color: Color(0xFF000000)),
                      onPressed: () {
                        Navigator.pushReplacement(
                          context,
                          MaterialPageRoute(builder: (context) => OnboardingScreen()),
                        );
                      },
                    ),
                    Text(
                      "Login",
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF000000),
                      ),
                    ),
                  ],
                ),

                SizedBox(height: 10),
                Text(
                  "Welcome Back",
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF000000),
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  "Sign In to your account",
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                    color: Color(0xFF000000),
                  ),
                ),
                SizedBox(height: 30),

                // SAP ID Text Field
                SlideTransition(
                  position: _offsetAnimation,
                  child: TextField(
                    controller: sapIdController,
                    decoration: InputDecoration(
                      labelText: "SAP ID",
                      labelStyle: TextStyle(color: Color(0xFF000000)),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(30),
                        borderSide: BorderSide(color: Color(0xFF000000)),
                      ),
                      filled: true,
                      fillColor: Colors.white,
                    ),
                  ),
                ),
                SizedBox(height: 16),

                // Password Text Field
                SlideTransition(
                  position: _offsetAnimation,
                  child: TextField(
                    controller: passwordController,
                    obscureText: !isPasswordVisible,
                    decoration: InputDecoration(
                      labelText: "Password",
                      labelStyle: TextStyle(color: Color(0xFF000000)),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(30),
                        borderSide: BorderSide(color: Color(0xFF000000)),
                      ),
                      filled: true,
                      fillColor: Colors.white,
                      suffixIcon: IconButton(
                        icon: Icon(
                          isPasswordVisible ? Icons.visibility : Icons.visibility_off,
                          color: Color(0xFF000000),
                        ),
                        onPressed: () {
                          setState(() {
                            isPasswordVisible = !isPasswordVisible;
                          });
                        },
                      ),
                    ),
                  ),
                ),
                SizedBox(height: 10),

                // Forgot Password Button
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (context) => ForgotPasswordScreen()),
                      );
                    },
                    child: Text(
                      "Forgot Password?",
                      style: TextStyle(color: Color(0xFF000000)),
                    ),
                  ),
                ),
                SizedBox(height: 30),

                // Login Button
                SlideTransition(
                  position: _offsetAnimation,
                  child: SizedBox(
                    width: double.infinity,
                    height: 55,
                    child: ElevatedButton(
                      onPressed: login,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Color(0xFF000000),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(30),
                        ),
                      ),
                      child: isLoading
                          ? CircularProgressIndicator(color: Colors.white)
                          : Text("Login", style: TextStyle(color: Colors.white)),
                    ),
                  ),
                ),
              ],
            ),
          ),
    )))],
      ),
    );
  }
}
