import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:myapp/screens/custom_drawer.dart';
import 'login_screen.dart'; // Assuming you have a login_screen.dart file
import 'custom_drawer.dart';

class CoursesScreen extends StatefulWidget {
  final String sapId;
  final ValueNotifier<bool> isNavBarVisible;
  const CoursesScreen({super.key, required this.isNavBarVisible, required this.sapId});

  @override
  _CoursesScreenState createState() => _CoursesScreenState();
}

class _CoursesScreenState extends State<CoursesScreen> with SingleTickerProviderStateMixin {
  late Future<List<Course>> courses;
  late Animation<double> _animation;
  late AnimationController _ellipseAnimationController;
  String userName = "User";
  String userEmail = "user@example.com";
  //ValueNotifier<bool> _isNavBarVisible = ValueNotifier<bool>(true);

  // Function to toggle the navbar visibility
  void toggleNavBar(bool isVisible) {
    widget.isNavBarVisible.value = isVisible;
  }

  @override
  void initState() {
    super.initState();
    courses = getCoursesFromFirestore();
    _loadUserDetails();
    _ellipseAnimationController = AnimationController(
      vsync: this,
      duration: Duration(seconds: 2),
    )..repeat(reverse: true);

    _animation = Tween<double>(begin: 0.9, end: 1.1).animate(
      CurvedAnimation(
        parent: _ellipseAnimationController,
        curve: Curves.easeInOut,
      ),
    );
  }

  @override
  void dispose() {
    _ellipseAnimationController.dispose();
    super.dispose();
  }

  Future<String> getTeacherForCourse(String courseName) async {
    final teacherSnapshot = await FirebaseFirestore.instance.collection('teachers').get();

    for (var doc in teacherSnapshot.docs) {
      final data = doc.data();
      final semesters = List<Map<String, dynamic>>.from(data['semesters'] ?? []);

      for (var entry in semesters) {
        if (entry['subject'] == courseName) {
          return doc.id; // teacherName is document ID
        }
      }
    }
    return 'Unknown';
  }


  Future<List<Course>> getCoursesFromFirestore() async {
    FirebaseFirestore firestore = FirebaseFirestore.instance;
    String currentSapId = widget.sapId;

    var snapshot = await firestore.collection('courses').get();
    List<Course> matchedCourses = [];

    for (var doc in snapshot.docs) {
      var data = doc.data();
      List<dynamic> students = data['students'] ?? [];

      // Check if any student in this course has a matching sapId
      bool isStudentEnrolled = students.any((student) =>
      student is Map && student['sapId'] == currentSapId);

      if (isStudentEnrolled) {
        String courseName = doc.id;
        String teacherName = await getTeacherForCourse(courseName);

        matchedCourses.add(Course(
          courseName: courseName,
          courseCode: data['courseCode'] ?? courseName,
          teacher: teacherName,
        ));

      }
    }

    return matchedCourses;
  }

  Future<void> _loadUserDetails() async {
    try {
      DocumentSnapshot userDoc = await FirebaseFirestore.instance
          .collection('students')
          .doc(widget.sapId)
          .get();

      if (userDoc.exists) {
        setState(() {
          userName = userDoc['name'] ?? "User";
          userEmail = userDoc['email'] ?? "user@example.com";
        });
      } else {
        print("User not found for SAP ID: ${widget.sapId}");
      }
    } catch (e) {
      print("Error fetching user details: $e");
    }
  }

  Future<void> logout() async {
    toggleNavBar(false);
    await FirebaseAuth.instance.signOut();

    // Navigate to Login Screen and remove all previous routes
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (context) => LoginScreen()),
          (Route<dynamic> route) => false,
    );
  }
  void _logout() async {
    // First hide navbar
    widget.isNavBarVisible.value = false;

    // Delay just to give UI time to react
    await Future.delayed(Duration(milliseconds: 200));

    if (!mounted) return; // very important check

    await FirebaseAuth.instance.signOut();

    if (!mounted) return; // double check before using context

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (context) => LoginScreen()),
          (route) => false,
    );
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Courses', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
        backgroundColor: Color(0x88BFEDFF),
      ),
      drawer: CustomDrawer(onDrawerOpen: () {
        setState(() {
          widget.isNavBarVisible.value = false; // Hide navbar when drawer opens
        });
      },
          onDrawerClose: () {
            setState(() {
              widget.isNavBarVisible.value = true; // Show navbar when drawer closes
            });
          }, // Show navbar when drawer closes
          onLogout: _logout, sapId: widget.sapId ?? ''),
      body: Stack(
        children: [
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
          ListView(
            physics: BouncingScrollPhysics(),
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 24),
            children: [
              // FutureBuilder for courses
              FutureBuilder<List<Course>>(
                future: courses,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return Center(child: CircularProgressIndicator());
                  } else if (snapshot.hasError) {
                    return Center(child: Text('Error: ${snapshot.error}'));
                  } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
                    return Center(child: Text('No courses available.'));
                  }

                  List<Course> coursesList = snapshot.data!;
                  return Column(
                    children: coursesList.map((course) {
                      return Container(
                        margin: EdgeInsets.only(bottom: 16),
                        padding: EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          gradient: LinearGradient(
                            colors: [Color(0xFFD0E7FF), Color(0xFFF1F8FF)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.grey.withOpacity(0.15),
                              blurRadius: 12,
                              offset: Offset(0, 6),
                            )
                          ],
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.book_rounded, size: 32, color: Colors.blueAccent),
                            SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    course.courseName,
                                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                                  ),
                                  SizedBox(height: 6),
                                  Text(
                                    'Code: ${course.courseCode}',
                                    style: TextStyle(fontSize: 14, color: Colors.grey[800]),
                                  ),
                                  Text(
                                    'Teacher: ${course.teacher}',
                                    style: TextStyle(fontSize: 14, color: Colors.grey[800]),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
            ],
          ),
        ],
      ),

    );
  }
}

class Course {
  final String courseName;
  final String courseCode;
  final String teacher;

  Course({required this.courseName, required this.courseCode, required this.teacher});

  factory Course.fromMap(Map<String, dynamic> data) {
    return Course(
      courseName: data['courseName'],
      courseCode: data['courseCode'],
      teacher: data['teacher'],
    );
  }
}
