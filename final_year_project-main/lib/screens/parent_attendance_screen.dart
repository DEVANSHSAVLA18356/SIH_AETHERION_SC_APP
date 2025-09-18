import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class ParentAttendanceScreen extends StatefulWidget {
  final String sapId; // Parent's SAP ID
  const ParentAttendanceScreen({Key? key, required this.sapId}) : super(key: key);

  @override
  _ParentAttendanceScreenState createState() => _ParentAttendanceScreenState();
}

class _ParentAttendanceScreenState extends State<ParentAttendanceScreen> with SingleTickerProviderStateMixin {
  String selectedMonth = "March"; // Default month
  Map<String, Map<String, dynamic>> attendanceData = {};
  late AnimationController _controller;
  late Animation<double> _animation;
  String? stuSapId; // To store the student's SAP ID
  bool isLoading = true; // To handle loading state

  @override
  void initState() {
    super.initState();
    fetchStuSapId().then((_) {
      fetchAttendance(selectedMonth);
    });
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
    _controller.dispose();
    super.dispose();
  }

  Future<void> fetchStuSapId() async {
    try {
      DocumentSnapshot parentDoc = await FirebaseFirestore.instance
          .collection('parents')
          .doc(widget.sapId)
          .get();

      if (parentDoc.exists) {
        Map<String, dynamic>? data = parentDoc.data() as Map<String, dynamic>?;
        setState(() {
          stuSapId = data?['stuSapId'] as String?;
          isLoading = false;
        });

        if (stuSapId == null) {
          print("❌ No stuSapId found for parent SAP ID: ${widget.sapId}");
          setState(() {
            attendanceData = {};
            isLoading = false;
          });
        }
      } else {
        print("❌ No parent document found for SAP ID: ${widget.sapId}");
        setState(() {
          attendanceData = {};
          isLoading = false;
        });
      }
    } catch (e) {
      print("❌ Error fetching stuSapId: $e");
      setState(() {
        attendanceData = {};
        isLoading = false;
      });
    }
  }

  Future<void> fetchAttendance(String selectedMonthName) async {
    if (stuSapId == null) {
      setState(() {
        attendanceData = {};
      });
      return;
    }

    try {
      // Convert month name to "YYYY-MM" format
      Map<String, String> monthMap = {
        "January": "01", "February": "02", "March": "03", "April": "04",
        "May": "05", "June": "06", "July": "07", "August": "08",
        "September": "09", "October": "10", "November": "11", "December": "12"
      };

      String monthNumber = monthMap[selectedMonthName] ?? "01";
      String currentYear = DateTime.now().year.toString();
      String selectedMonth = "$currentYear-$monthNumber";

      // Fetch student document by stuSapId
      DocumentSnapshot studentDoc = await FirebaseFirestore.instance
          .collection('attendance')
          .doc(stuSapId)
          .get();

      if (!studentDoc.exists) {
        print("❌ No student record found for SAP ID: $stuSapId");
        setState(() {
          attendanceData = {};
        });
        return;
      }

      Map<String, dynamic>? data = studentDoc.data() as Map<String, dynamic>?;

      if (data == null || !data.containsKey("attendance")) {
        print("❌ No attendance data found for SAP ID: $stuSapId");
        setState(() {
          attendanceData = {};
        });
        return;
      }

      Map<String, dynamic> attendance = data["attendance"];
      Map<String, Map<String, dynamic>> filteredAttendance = {};

      // Filter attendance for the selected month
      attendance.forEach((subject, dateEntries) {
        if (dateEntries is Map<String, dynamic>) {
          dateEntries.forEach((date, timeSlots) {
            if (date.startsWith(selectedMonth)) {
              if (timeSlots is Map<String, dynamic>) {
                int presentCount = 0;
                int totalCount = 0;

                timeSlots.forEach((time, status) {
                  totalCount++;
                  if (status == "present") presentCount++;
                });

                if (!filteredAttendance.containsKey(subject)) {
                  filteredAttendance[subject] = {"present": 0, "total": 0};
                }
                filteredAttendance[subject]!["present"] += presentCount;
                filteredAttendance[subject]!["total"] += totalCount;
              }
            }
          });
        }
      });

      setState(() {
        attendanceData = filteredAttendance;
      });

      print("✅ Attendance Data for $selectedMonthName ($selectedMonth): $filteredAttendance");
    } catch (e) {
      print("❌ Error fetching attendance: $e");
      setState(() {
        attendanceData = {};
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Color(0x88C8BFFF),
        title: Text("Attendance"),
        leading: IconButton(
          icon: Icon(Icons.arrow_back),
          onPressed: () {
            Navigator.pop(context);
          },
        ),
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
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
                child: DropdownButton<String>(
                  value: selectedMonth,
                  dropdownColor: Colors.white,
                  style: TextStyle(color: Colors.black, fontSize: 16),
                  onChanged: (String? newValue) {
                    if (newValue != null) {
                      setState(() {
                        selectedMonth = newValue;
                        fetchAttendance(selectedMonth);
                      });
                    }
                  },
                  items: [
                    "January",
                    "February",
                    "March",
                    "April",
                    "May",
                    "June",
                    "July",
                    "August",
                    "September",
                    "October",
                    "November",
                    "December"
                  ].map((String month) {
                    return DropdownMenuItem(
                      value: month,
                      child: Text(month),
                    );
                  }).toList(),
                ),
              ),
              Expanded(
                child: isLoading
                    ? Center(child: CircularProgressIndicator())
                    : attendanceData.isEmpty
                    ? Center(child: Text("No attendance records found"))
                    : ListView.builder(
                  itemCount: attendanceData.length,
                  itemBuilder: (context, index) {
                    String subject = attendanceData.keys.elementAt(index);
                    int present = attendanceData[subject]!['present']!;
                    int total = attendanceData[subject]!['total']!;
                    double percentage = (total == 0) ? 0 : (present / total) * 100;

                    return Card(
                      margin: EdgeInsets.symmetric(horizontal: 15, vertical: 8),
                      color: Colors.white,
                      child: ListTile(
                        title: Text(subject,
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        subtitle: Text(
                            "Attendance: $present / $total (${percentage.toStringAsFixed(1)}%)"),
                        leading: Icon(Icons.check_circle,
                            color: percentage >= 75 ? Colors.green : Colors.red),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}