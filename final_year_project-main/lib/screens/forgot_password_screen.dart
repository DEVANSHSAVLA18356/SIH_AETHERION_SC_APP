import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class ForgotPasswordScreen extends StatefulWidget {
  @override
  _ForgotPasswordScreenState createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> with TickerProviderStateMixin {
  final TextEditingController sapIdController = TextEditingController();
  late AnimationController _animationController;
  late Animation<Offset> _offsetAnimation;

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
  }

  Future<void> resetPassword() async {
    String sapId = sapIdController.text.trim();
    if (sapId.isEmpty) {
      showErrorDialog("Please enter your SAP ID.");
      return;
    }

    try {
      var snapshot = await FirebaseFirestore.instance.collection("users").doc(sapId).get();

      if (snapshot.exists) {
        String email = snapshot["email"];
        await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
        showSuccessDialog("Password reset link sent to your registered email.");
      } else {
        showErrorDialog("SAP ID not found. Please check and try again.");
      }
    } catch (e) {
      showErrorDialog("An error occurred. Please try again.");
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
            "Error",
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

  void showSuccessDialog(String message) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: Color(0xFFFFFFFF), // Dutch White
          title: Text("Success", style: TextStyle(color: Color(0xFF000000))),
          content: Text(message, style: TextStyle(color: Color(0xFF000000))),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text("OK", style: TextStyle(color: Color(0xFF000000))),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color(0xFFFFFFFF), // Dutch White background
      body: Stack(
        children: [
          Positioned(
            top: -100,
            left: -150,
            child: AnimatedContainer(
              duration: Duration(seconds: 2),
              width: 400,
              height: 400,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0x88BFEDFF).withOpacity(0.5), // Wine with opacity
              ),
            ),
          ),
          Positioned(
            bottom: -150,
            right: -200,
            child: AnimatedContainer(
              duration: Duration(seconds: 2),
              width: 450,
              height: 450,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0xFFFFCCEA).withOpacity(0.6), // Darker Wine
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(height: 50),
                Row(
                  children: [
                    IconButton(
                      icon: Icon(Icons.arrow_back, size: 24, color: Color(0xFF000000)),
                      onPressed: () {
                        Navigator.pop(context);
                      },
                    ),
                    Text(
                      "Reset Password",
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
                  "Forgot Password",
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF000000),
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  "Enter your SAP ID to reset your password.",
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                    color: Color(0xFF000000),
                  ),
                ),
                SizedBox(height: 30),
                SlideTransition(
                  position: _offsetAnimation,
                  child: TextField(
                    controller: sapIdController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: "SAP ID",
                      labelStyle: TextStyle(color: Color(0xFF000000)),
                      floatingLabelBehavior: FloatingLabelBehavior.auto,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(30),
                        borderSide: BorderSide(color: Color(0xFF000000)),
                      ),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 18),
                    ),
                  ),
                ),
                SizedBox(height: 20),
                SlideTransition(
                  position: _offsetAnimation,
                  child: SizedBox(
                    width: double.infinity,
                    height: 55,
                    child: ElevatedButton(
                      onPressed: resetPassword,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Color(0xFF000000),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(30),
                        ),
                      ),
                      child: Text(
                        "Send Reset Link",
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
