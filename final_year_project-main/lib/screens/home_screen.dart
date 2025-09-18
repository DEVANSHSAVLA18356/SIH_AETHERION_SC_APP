import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/rendering.dart';
import 'package:persistent_bottom_nav_bar/persistent_bottom_nav_bar.dart';
import 'package:syncfusion_flutter_charts/charts.dart';
import 'courses_screen.dart';
import 'submissions_screen.dart';
import 'custom_drawer.dart';
import 'custom_bottom_nav.dart';
import 'calendar_screen.dart';
import 'login_screen.dart';
import 'notifications_screen.dart';
import 'fcm_utils.dart';

class HomeScreen extends StatefulWidget {
  @override
  _HomeScreenState createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  String? sapId;
  PersistentTabController _controller = PersistentTabController(initialIndex: 0);
  ValueNotifier<bool> _isNavBarVisible = ValueNotifier<bool>(true);
  ScrollController _scrollController = ScrollController();
  bool _isAppBarVisible = true;
  double presentPercentage = 0.0;
  double absentPercentage = 0.0;
  String attendanceMessage = "";
  int unreadCount = 0;
  String selectedMonth = "04"; // Default to April as per the original code
  late Animation<double> _animation;
  late AnimationController _ellipseAnimationController;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
    _fetchUserSapId();
    _ellipseAnimationController = AnimationController(
      vsync: this,
      duration: Duration(seconds: 2),
    )..repeat(reverse: true);
    _animation = Tween<double>(begin: 0.9, end: 1.1).animate(
      CurvedAnimation(parent: _ellipseAnimationController, curve: Curves.easeInOut),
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
    _ellipseAnimationController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _fetchUserSapId() async {
    User? user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      try {
        QuerySnapshot query = await FirebaseFirestore.instance
            .collection('students')
            .where('uid', isEqualTo: user.uid)
            .limit(1)
            .get();

        if (query.docs.isNotEmpty) {
          String fetchedSapId = query.docs.first['sapId'] ?? "";
          if (fetchedSapId.isNotEmpty) {
            setState(() {
              sapId = fetchedSapId;
            });
            print("✅ SAP ID Found: $sapId");
            await fetchAttendance(selectedMonth); // Call the new fetchAttendance
          } else {
            print("❌ SAP ID field is empty in Firestore!");
          }
        } else {
          print("❌ No student record found for UID: ${user.uid}");
        }
      } catch (e) {
        print("❌ Error fetching SAP ID: $e");
      }
    } else {
      print("❌ No user logged in.");
    }
  }

  // Updated fetchAttendance function to match AttendanceScreen
  Future<void> fetchAttendance(String selectedMonthNumber) async {
    if (sapId == null) {
      setState(() {
        presentPercentage = 0;
        absentPercentage = 0;
        attendanceMessage = "SAP ID is missing";
      });
      print("❌ Error: SAP ID is empty!");
      return;
    }

    try {
      // Convert month number to "YYYY-MM" format
      Map<String, String> monthMap = {
        "01": "January", "02": "February", "03": "March", "04": "April",
        "05": "May", "06": "June", "07": "July", "08": "August",
        "09": "September", "10": "October", "11": "November", "12": "December"
      };
      String monthName = monthMap[selectedMonthNumber] ?? "January";
      String currentYear = DateTime.now().year.toString();
      String selectedMonthFormatted = "$currentYear-$selectedMonthNumber"; // e.g., "2025-04"

      // Fetch student document from the 'students' collection
      DocumentSnapshot studentDoc = await FirebaseFirestore.instance
          .collection('attendance') // Changed from 'attendance' to 'students'
          .doc(sapId)
          .get();

      if (!studentDoc.exists) {
        print("❌ No student record found for SAP ID: $sapId");
        setState(() {
          presentPercentage = 0;
          absentPercentage = 0;
          attendanceMessage = "No attendance data available";
        });
        return;
      }

      Map<String, dynamic>? data = studentDoc.data() as Map<String, dynamic>?;

      if (data == null || !data.containsKey("attendance")) {
        print("❌ No attendance data found for SAP ID: $sapId");
        setState(() {
          presentPercentage = 0;
          absentPercentage = 0;
          attendanceMessage = "No attendance data available";
        });
        return;
      }

      Map<String, dynamic> attendance = data["attendance"];
      int presentCount = 0;
      int totalCount = 0;

      // Filter attendance for the selected month
      attendance.forEach((subject, dateEntries) {
        if (dateEntries is Map<String, dynamic>) {
          dateEntries.forEach((date, timeSlots) {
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
        setState(() {
          presentPercentage = 0;
          absentPercentage = 0;
          attendanceMessage = "No attendance data available for this month";
        });
        return;
      }

      double presentPercentageCalc = (presentCount / totalCount) * 100;
      double absentPercentageCalc = 100 - presentPercentageCalc;

      print("✅ Attendance Data for $monthName ($selectedMonthFormatted): Present = $presentCount, Total = $totalCount");

      if (mounted) {
        setState(() {
          presentPercentage = presentPercentageCalc;
          absentPercentage = absentPercentageCalc;
          attendanceMessage = "";
        });
      }
    } catch (e) {
      print("❌ Error fetching attendance: $e");
      if (mounted) {
        setState(() {
          presentPercentage = 0;
          absentPercentage = 0;
          attendanceMessage = "Error fetching attendance data";
        });
      }
    }
  }

  Future<void> logout() async {
    await FirebaseAuth.instance.signOut();
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (context) => LoginScreen()),
          (Route<dynamic> route) => false,
    );
  }

  void toggleNavBar(bool isVisible) {
    _isNavBarVisible.value = isVisible;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ValueListenableBuilder<bool>(
        valueListenable: _isNavBarVisible,
        builder: (context, isVisible, child) {
          return isVisible
              ? CustomBottomNavBar(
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
      CalendarScreen(isNavBarVisible: _isNavBarVisible, sapId: sapId ?? ''),
      CoursesScreen(isNavBarVisible: _isNavBarVisible, sapId: sapId ?? ''),
      SubmissionsScreen(isNavBarVisible: _isNavBarVisible, sapId: sapId ?? ''),
    ];
  }

  Widget _buildStudentDashboard() {
    return Scaffold(
      appBar: _isAppBarVisible
          ? AppBar(
        title: const Text('Dashboard', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
        backgroundColor: const Color(0x88BFEDFF),
        leading: Builder(
          builder: (context) => IconButton(
            icon: const Icon(Icons.menu, color: Colors.black),
            onPressed: () => Scaffold.of(context).openDrawer(),
          ),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          Stack(
            children: [
              IconButton(
                icon: const Icon(Icons.notifications, color: Colors.black),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (context) => NotificationScreen(sapId: sapId ?? '')),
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
                    decoration: const BoxDecoration(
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
      drawer: CustomDrawer(
        onDrawerOpen: () => setState(() => _isNavBarVisible.value = false),
        onDrawerClose: () => setState(() => _isNavBarVisible.value = true),
        onLogout: () {
          toggleNavBar(false);
          Future.delayed(const Duration(milliseconds: 200), () {
            if (mounted) {
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (context) => LoginScreen()),
                    (Route<dynamic> route) => false,
              );
            }
          });
        },
        sapId: sapId ?? '',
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
                  color: const Color(0x88BFEDFF).withOpacity(0.5),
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
                  color: const Color(0xFFFFCCEA).withOpacity(0.6),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: ListView(
              controller: _scrollController,
              physics: const BouncingScrollPhysics(),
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
        dropdownColor: const Color(0xFFFFFFFF),
        style: const TextStyle(color: Color(0xFF000000), fontSize: 16),
        onChanged: (String? newValue) {
          if (newValue != null) {
            setState(() {
              selectedMonth = newValue;
              fetchAttendance(selectedMonth);
            });
          }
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
      color: const Color(0xFFFFFFFF),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(
              attendanceMessage.isNotEmpty ? attendanceMessage : "Attendance Summary",
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Color(0xFF000000),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 300,
              child: SfCircularChart(
                legend: const Legend(isVisible: true, position: LegendPosition.bottom),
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
                    dataLabelSettings: const DataLabelSettings(
                      isVisible: true,
                      textStyle: TextStyle(fontSize: 14, color: Colors.black),
                      labelPosition: ChartDataLabelPosition.outside,
                    ),
                    dataLabelMapper: (ChartData data, _) => "${data.value.toStringAsFixed(2)}%",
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