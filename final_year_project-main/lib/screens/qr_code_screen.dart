import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:screenshot/screenshot.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';


class QRCodeScreen extends StatefulWidget {
  final String sapId;
  QRCodeScreen({required this.sapId});// Receive SAP ID from previous screen
  @override
  _QRCodeScreenState createState() => _QRCodeScreenState();
}

class _QRCodeScreenState extends State<QRCodeScreen> with SingleTickerProviderStateMixin{
  String studentName = "Fetching...";
  String qrData  = "";
  ScreenshotController screenshotController = ScreenshotController();
  late AnimationController _animationController;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    fetchStudentData();

    // Animation setup
    _animationController = AnimationController(
      vsync: this,
      duration: Duration(seconds: 3),
    )..repeat(reverse: true);

    _animation = Tween<double>(begin: 0.9, end: 1.1).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }


  /// Fetch SAP ID & Name from Firestore
  Future<void> fetchStudentData() async {
    try {
      User? user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        QuerySnapshot querySnapshot = await FirebaseFirestore.instance
            .collection('students')
            .where('sapId', isEqualTo: widget.sapId) // 🔥 Query by sapId
            .limit(1)
            .get();

        if (querySnapshot.docs.isNotEmpty) {
          var student = querySnapshot.docs.first;
          setState(() {
            studentName = student['name']; // Fetch student name
            qrData = "SAP ID: ${widget.sapId}, Name: $studentName"; // Store QR data
          });
        } else {
          setState(() {
            studentName = "Not Found";
            qrData = "No data available";
          });
        }
      }} catch (e) {
      print("Error fetching student details: $e");
      setState(() {
        studentName = "Error";
        qrData = "Failed to fetch data";
      });
    }
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text("QR Code"), backgroundColor: Color(0x88BFEDFF)),
      body: Stack(
        children: [
          // Animated Background Ellipses
          Positioned(
            top: -100,
            left: -150,
            child: ScaleTransition(
              scale: _animation,
              child: Container(
                width: 375,
                height: 375,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(0x88BFEDFF).withOpacity(0.5),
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
                width: 425,
                height: 425,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(0xFFFFCCEA).withOpacity(0.6),
                ),
              ),
            ),
          ),

          // Center Content with QR Code
          Center(
            child: qrData.isEmpty
                ? CircularProgressIndicator()
                : Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  "Student: $studentName",
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                SizedBox(height: 20),

                // QR Code inside a Card
                Card(
                  elevation: 8,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: QrImageView(
                      data: qrData,
                      version: QrVersions.auto,
                      size: 200.0,
                    ),
                  ),
                ),
                SizedBox(height: 20),
                Text(
                  "SAP ID: ${widget.sapId}",
                  style: TextStyle(fontSize: 16, color: Colors.grey),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}