import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'login_screen.dart';
import 'package:url_launcher/url_launcher.dart';

class ParentSettingsScreen extends StatefulWidget {
  final String sapId;
  final String stuSapId;
  const ParentSettingsScreen({super.key, required this.sapId, required this.stuSapId});

  @override
  _ParentSettingsScreenState createState() => _ParentSettingsScreenState();
}

class _ParentSettingsScreenState extends State<ParentSettingsScreen>
    with SingleTickerProviderStateMixin {
  String userName = "User";
  String userEmail = "user@example.com";
  String rollNo = "Not available";
  String year = "Not available";
  String dept = "Not available";
  String classCoordinator = "Not available";
  String parentEmail = "parent@example.com";
  late Animation<double> _animation;
  late AnimationController _ellipseAnimationController;

  @override
  void initState() {
    super.initState();
    _loadUserDetails();

    _ellipseAnimationController = AnimationController(
      vsync: this,
      duration: Duration(seconds: 2),
    )..repeat(reverse: true);

    _animation = Tween<double>(begin: 0.9, end: 1.1).animate(_ellipseAnimationController);
  }

  @override
  void dispose() {
    _ellipseAnimationController.dispose();
    super.dispose();
  }

  Future<void> _loadUserDetails() async {
    try {
      // Fetch student details
      DocumentSnapshot studentDoc = await FirebaseFirestore.instance
          .collection('students')
          .doc(widget.stuSapId)
          .get();

      if (studentDoc.exists) {
        setState(() {
          userName = studentDoc['name'] ?? "Student";
          userEmail = studentDoc['email'] ?? "student@example.com";
          rollNo = studentDoc['rollNo'] ?? "Not available";
          //year = studentDoc['year'] ?? "Not available";
          dept = studentDoc['dept'] ?? "Not available";
          //classCoordinator = studentDoc['classCoordinator'] ?? "Not available";
        });
      }

      // Fetch parent details (assuming document ID is same as currently logged-in user's UID)
      DocumentSnapshot parentDoc = await FirebaseFirestore.instance
          .collection('parents')
          .doc(widget.sapId)
          .get();

      if (parentDoc.exists) {
        setState(() {
          parentEmail = parentDoc['email'] ?? "Parent@gmail.com";
        });
      }
    } catch (e) {
      print("Error fetching details: $e");
    }
  }

  void _logout() async {
    await FirebaseAuth.instance.signOut();
    Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
      MaterialPageRoute(builder: (context) => LoginScreen()),
          (route) => false,
    );
  }

  void _launchCollegeWebsite() async {
    final Uri url = Uri.parse('https://www.sbmp.ac.in');
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Could not open the website")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("Settings",
            style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
        backgroundColor: Color(0x88C8BFFF),
        iconTheme: IconThemeData(color: Colors.black),
        elevation: 0,
      ),
      body: Stack(
        children: [
          // Background Ellipses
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
                  color: Color(0x88C8BFFF).withOpacity(0.5),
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
                  color: Color(0xFFCCFFE0).withOpacity(0.6),
                ),
              ),
            ),
          ),

          // Main content
          ListView(
            padding: EdgeInsets.all(20),
            physics: BouncingScrollPhysics(),
            children: [
              // Profile Card
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withOpacity(0.2),
                      blurRadius: 10,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
                child:ListTile(
                  leading: CircleAvatar(
                    radius: 30,
                    backgroundColor: Colors.blueGrey,
                    child: Icon(Icons.person, color: Colors.white, size: 30),
                  ),
                  title: Text(
                    widget.sapId,
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(height: 4),
                      Text(parentEmail),
                    ],
                  ),
                ),

              ),
              SizedBox(height: 25),
              Container(decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.grey.withOpacity(0.2),
                    blurRadius: 10,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
                child: ListTile(
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(height: 4),
                    Text("SAP ID: ${widget.stuSapId}"),
                    Text("Roll No: $rollNo"),
                    Text("Year: $year"),
                    Text("Department: $dept"),
                    Text("Class Coordinator: $classCoordinator"),
                  ],
                ),
              ),),
              SizedBox(height: 25),
              // Options Card
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withOpacity(0.2),
                      blurRadius: 10,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    ListTile(
                      leading: Icon(Icons.public, color: Colors.black87),
                      title: Text("Visit College Website"),
                      onTap: _launchCollegeWebsite,
                    ),
                    Divider(),
                    ListTile(
                      leading: Icon(Icons.lock, color: Colors.black87),
                      title: Text("Change Password"),
                      onTap: () async {
                        try {
                          await FirebaseAuth.instance.sendPasswordResetEmail(email: parentEmail);

                          showDialog(
                            context: context,
                            builder: (context) => AlertDialog(
                              title: Text("Password Reset Link Sent"),
                              content: Text("A password reset link has been sent to $parentEmail. Please check your inbox."),
                              actions: [
                                TextButton(
                                  child: Text("OK"),
                                  onPressed: () => Navigator.of(context).pop(),
                                ),
                              ],
                            ),
                          );
                        } catch (e) {
                          print("Error sending password reset email: $e");

                          showDialog(
                            context: context,
                            builder: (context) => AlertDialog(
                              title: Text("Error"),
                              content: Text("Could not send reset email. Please try again later."),
                              actions: [
                                TextButton(
                                  child: Text("OK"),
                                  onPressed: () => Navigator.of(context).pop(),
                                ),
                              ],
                            ),
                          );
                        }
                      },
                    ),
                    Divider(),
                    ListTile(
                      leading: Icon(Icons.logout, color: Colors.red),
                      title: Text("Logout", style: TextStyle(color: Colors.red)),
                      onTap: _logout,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
