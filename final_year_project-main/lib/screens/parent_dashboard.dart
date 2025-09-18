import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/rendering.dart';
import 'package:persistent_bottom_nav_bar/persistent_bottom_nav_bar.dart';
import 'package:syncfusion_flutter_charts/charts.dart';
import 'parent_courses_screen.dart';
import 'parent_submissions_screen.dart';
import 'parent_custom_drawer.dart';
import 'parent_custom_bottom_nav.dart';
import 'parent_calendar_screen.dart';
import 'login_screen.dart';
import 'parent_notifications_screen.dart';
import 'fcm_utils.dart';

class ParentDashboard extends StatefulWidget {
  @override
  _ParentDashboardState createState() => _ParentDashboardState();
}

class _ParentDashboardState extends State<ParentDashboard> with SingleTickerProviderStateMixin {
  String? sapId;
  String? stuSapId;
  PersistentTabController _controller = PersistentTabController(initialIndex: 0);
  ValueNotifier<bool> _isNavBarVisible = ValueNotifier<bool>(true);
  ScrollController _scrollController = ScrollController();
  bool _isAppBarVisible = true;
  double presentPercentage = 0.0;
  double absentPercentage = 0.0;
  String attendanceMessage = "";
  int unreadCount = 0;
  String selectedMonth = "03"; // Default to March
  late Animation<double> _animation;
  late AnimationController _ellipseAnimationController;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
    _fetchParentData();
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
    saveFCMTokenToFirestore();
  }

  void _handleScroll() {
    if (_scrollController.position.userScrollDirection == ScrollDirection.reverse) {
      if (_isAppBarVisible) setState(() => _isAppBarVisible = false);
    } else if (_scrollController.position.userScrollDirection == ScrollDirection.forward) {
      if (!_isAppBarVisible) setState(() => _isAppBarVisible = true);
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _ellipseAnimationController.dispose();
    super.dispose();
  }

  Future<void> _fetchParentData() async {
    User? user = FirebaseAuth.instance.currentUser;

    if (user != null) {
      try {
        QuerySnapshot query = await FirebaseFirestore.instance
            .collection('parents')
            .where('email', isEqualTo: user.email)
            .limit(1)
            .get();

        if (query.docs.isNotEmpty) {
          var parentData = query.docs.first.data() as Map<String, dynamic>;
          setState(() {
            sapId = parentData['sapId'];
            stuSapId = parentData['stuSapId'];
          });

          if (stuSapId != null && stuSapId!.isNotEmpty) {
            print("✅ stuSapId: $stuSapId");
            await _fetchAttendanceByMonth(); // Fetch attendance after setting stuSapId
          } else {
            print("❌ stuSapId field is empty!");
            setState(() {
              attendanceMessage = "No student data available";
            });
          }
        } else {
          print("❌ No parent record found for ${user.email}");
          setState(() {
            attendanceMessage = "No parent record found";
          });
        }
      } catch (e) {
        print("❌ Error fetching parent data: $e");
        setState(() {
          attendanceMessage = "Error fetching parent data";
        });
      }
    } else {
      print("❌ No parent is logged in.");
      setState(() {
        attendanceMessage = "No parent is logged in";
      });
    }
  }

  Future<void> _fetchAttendanceByMonth() async {
    if (stuSapId == null) {
      setState(() {
        presentPercentage = 0.0;
        absentPercentage = 0.0;
        attendanceMessage = "No student data available";
      });
      return;
    }

    try {
      DocumentSnapshot studentDoc = await FirebaseFirestore.instance
          .collection('attendance')
          .doc(stuSapId)
          .get();

      if (!studentDoc.exists) {
        print("❌ No student record found for SAP ID: $stuSapId");
        if (!mounted) return;
        setState(() {
          presentPercentage = 0.0;
          absentPercentage = 0.0;
          attendanceMessage = "No student record found";
        });
        return;
      }

      Map<String, dynamic>? data = studentDoc.data() as Map<String, dynamic>?;

      if (data == null || !data.containsKey("attendance")) {
        print("❌ No attendance data found for SAP ID: $stuSapId");
        if (!mounted) return;
        setState(() {
          presentPercentage = 0.0;
          absentPercentage = 0.0;
          attendanceMessage = "No attendance data available";
        });
        return;
      }

      Map<String, dynamic> attendance = data["attendance"];
      int presentCount = 0;
      int totalCount = 0;

      String selectedMonthFormatted = "2025-$selectedMonth";

      attendance.forEach((subject, subjectData) {
        if (subjectData is Map<String, dynamic>) {
          subjectData.forEach((date, timeSlots) {
            if (date.startsWith(selectedMonthFormatted)) {
              if (timeSlots is Map<String, dynamic>) {
                timeSlots.forEach((time, status) {
                  totalCount++;
                  if (status == "present") presentCount++;
                });
              }
            }
          });
        }
      });

      if (totalCount == 0) {
        print("❌ No attendance data found for $selectedMonthFormatted");
        if (!mounted) return;
        setState(() {
          presentPercentage = 0.0;
          absentPercentage = 0.0;
          attendanceMessage = "No attendance data for this month";
        });
        return;
      }

      double presentPercentageCalc = (presentCount / totalCount) * 100;
      double absentPercentageCalc = 100 - presentPercentageCalc;

      print("✅ Attendance Data for $selectedMonthFormatted: Present = $presentCount, Total = $totalCount");

      if (!mounted) return;
      setState(() {
        presentPercentage = presentPercentageCalc;
        absentPercentage = absentPercentageCalc;
        attendanceMessage = "";
      });
    } catch (e) {
      print("❌ Error fetching attendance: $e");
      if (!mounted) return;
      setState(() {
        presentPercentage = 0.0;
        absentPercentage = 0.0;
        attendanceMessage = "Error fetching attendance data: $e";
      });
    }
  }



  Future<void> logout() async {
    await FirebaseAuth.instance.signOut();
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (context) => LoginScreen()),
          (Route<dynamic> route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ValueListenableBuilder<bool>(
        valueListenable: _isNavBarVisible,
        builder: (context, isVisible, child) {
          return isVisible
              ? ParentCustomBottomNavBar(
            controller: _controller,
            screens: _buildScreens(),
          )
              : _buildScreens()[_controller.index];
        },
      ),
    );
  }

  List<Widget> _buildScreens() {
    return [
      _buildStudentDashboard(),
      ParentCalendarScreen(isNavBarVisible: _isNavBarVisible, sapId: sapId ?? '', stuSapId: stuSapId ?? '',),
      ParentCoursesScreen(sapId: sapId ?? '', stuSapId: stuSapId ?? ''),
      ParentSubmissionsScreen(sapId: sapId ?? '', stuSapId: stuSapId ?? ''),
    ];
  }

  Widget _buildStudentDashboard() {
    return Scaffold(
      appBar: _isAppBarVisible
          ? AppBar(
        title: Text('Dashboard', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
        backgroundColor: Color(0x88C8BFFF),
        leading: Builder(
          builder: (context) => IconButton(
            icon: Icon(Icons.menu, color: Colors.black),
            onPressed: () {
              Scaffold.of(context).openDrawer();
            },
          ),
        ),
        actions: [
          Stack(
            children: [
              IconButton(
                icon: Icon(Icons.notifications, color: Colors.black),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => ParentNotificationScreen(sapId: sapId ?? ''),
                    ),
                  );
                },
              ),
              if (unreadCount > 0)
                Positioned(
                  right: 12,
                  top: 12,
                  child: Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        ],
      )
          : null,
      drawer: ParentCustomDrawer(
        onDrawerOpen: () {
          _isNavBarVisible.value = false;
        },
        onDrawerClose: () {
          _isNavBarVisible.value = true;
        },
        onLogout: () {
          _isNavBarVisible.value = false;
          Future.delayed(Duration(milliseconds: 200), () {
            if (mounted) {
              logout();
            }
          });
        },
        sapId: sapId ?? '',
        stuSapId: stuSapId ?? '',
      ),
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
          Padding(
            padding: EdgeInsets.all(16.0),
            child: ListView(
              controller: _scrollController,
              physics: BouncingScrollPhysics(),
              children: [
                _buildMonthSelector(),
                _buildAttendanceSummary(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMonthSelector() {
    List<String> monthNames = [
      "January", "February", "March", "April", "May", "June",
      "July", "August", "September", "October", "November", "December"
    ];

    return Padding(
      padding: const EdgeInsets.all(10),
      child: DropdownButton<String>(
        value: selectedMonth,
        dropdownColor: Color(0xFFFFFFFF),
        style: TextStyle(color: Color(0xFF000000), fontSize: 16),
        onChanged: (String? newValue) {
          setState(() {
            selectedMonth = newValue!;
            _fetchAttendanceByMonth();
          });
        },
        items: List.generate(12, (index) {
          return DropdownMenuItem(
            value: (index + 1).toString().padLeft(2, '0'),
            child: Text(monthNames[index]),
          );
        }),
      ),
    );
  }

  Widget _buildAttendanceSummary() {
    return Card(
      color: Color(0xFFFFFFFF),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          children: [
            Text(
              attendanceMessage.isNotEmpty
                  ? attendanceMessage
                  : "Attendance Summary",
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Color(0xFF000000),
              ),
            ),
            SizedBox(height: 16),
            SizedBox(
              height: 300,
              child: SfCircularChart(
                legend: Legend(isVisible: true, position: LegendPosition.bottom),
                tooltipBehavior: TooltipBehavior(enable: true),
                series: <CircularSeries>[
                  DoughnutSeries<ChartData, String>(
                    dataSource: [
                      ChartData('Present', presentPercentage, Colors.teal),
                      ChartData('Absent', absentPercentage, Colors.amber),
                    ],
                    xValueMapper: (ChartData data, _) => data.label,
                    yValueMapper: (ChartData data, _) => data.value,
                    pointColorMapper: (ChartData data, _) => data.color,
                    explode: true,
                    explodeIndex: 0,
                    dataLabelSettings: DataLabelSettings(
                      isVisible: true,
                      textStyle: TextStyle(
                        fontSize: 14,
                        color: Colors.black,
                      ),
                    ),
                    dataLabelMapper: (ChartData data, _) =>
                    "${data.value.toStringAsFixed(2)}%",
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ChartData {
  final String label;
  final double value;
  final Color color;
  ChartData(this.label, this.value, this.color);
}