import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'login_screen.dart';
import 'parent_custom_drawer.dart';

class ParentCalendarScreen extends StatefulWidget {
  final ValueNotifier<bool> isNavBarVisible;
  final String sapId;
  final String stuSapId;
  ParentCalendarScreen({required this.isNavBarVisible, required this.sapId, required this.stuSapId});

  @override
  _ParentCalendarScreenState createState() => _ParentCalendarScreenState();
}

class _ParentCalendarScreenState extends State<ParentCalendarScreen> with SingleTickerProviderStateMixin {
  CalendarFormat _calendarFormat = CalendarFormat.week;
  DateTime _focusedDay = DateTime.now();
  DateTime? _selectedDay;
  Map<DateTime, List<Map<String, String>>> _events = {};
  late Animation<double> _animation;
  late AnimationController _ellipseAnimationController;
  Set<String> _enrolledSubjects = {};
  String? timetableDocId;
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _selectedDay = _focusedDay;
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

    fetchStudentClass().then((_) {
      if (timetableDocId != null) {
        fetchEnrolledSubjects().then((_) {
          fetchTimetableEvents(timetableDocId!);
        });
      }
    });
  }

  /// Helper function to normalize a DateTime object (set time to midnight)
  DateTime _normalizeDate(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  /// Fetch the student's class (semester, branch, section) to construct timetableDocId
  Future<void> fetchStudentClass() async {
    try {
      DocumentSnapshot studentDoc = await FirebaseFirestore.instance
          .collection('students')
          .doc(widget.stuSapId)
          .get();

      if (!studentDoc.exists) {
        print("❌ No student record found for stuSapId: ${widget.stuSapId}");
        setState(() {
          isLoading = false;
        });
        return;
      }

      Map<String, dynamic>? data = studentDoc.data() as Map<String, dynamic>?;
      if (data == null) {
        print("❌ No data found for stuSapId: ${widget.stuSapId}");
        setState(() {
          isLoading = false;
        });
        return;
      }

      String docId= '6_CSE_B';



      setState(() {
        timetableDocId = docId; // e.g., "6_CSE_B"
      });
      print("✅ Timetable document ID: $timetableDocId");
    } catch (e) {
      print("❌ Error fetching student class: $e");
      setState(() {
        isLoading = false;
      });
    }
  }

  /// Fetch subjects the student is enrolled in from the courses collection
  Future<void> fetchEnrolledSubjects() async {
    try {
      final firestore = FirebaseFirestore.instance;
      final QuerySnapshot coursesSnapshot = await firestore.collection('courses').get();

      for (var doc in coursesSnapshot.docs) {
        final subject = doc.id; // e.g., "ANA", "CLD"
        final data = doc.data() as Map<String, dynamic>?;
        if (data != null && data['students'] is List) {
          final students = data['students'] as List<dynamic>;
          for (var student in students) {
            if (student is Map<String, dynamic> && student['sapId'] == widget.stuSapId) {
              _enrolledSubjects.add(subject);
              break;
            }
          }
        }
      }
      print("✅ Enrolled subjects: $_enrolledSubjects");
    } catch (e) {
      print('❌ Error fetching enrolled subjects: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to load enrolled subjects.')),
        );
      }
    }
  }

  /// Fetch timetable events for the selected day
  Future<void> fetchTimetableEvents(String docId) async {
    setState(() {
      isLoading = true;
    });

    try {
      final firestore = FirebaseFirestore.instance;
      final String weekday = _getWeekdayName(_selectedDay ?? DateTime.now());
      final DateTime selectedDate = _normalizeDate(_selectedDay ?? DateTime.now());

      // Fetch the timetable document (e.g., "6_CSE_B")
      final docSnapshot = await firestore.collection('timetable').doc(docId).get();

      if (!docSnapshot.exists) {
        if (!mounted) return;
        setState(() {
          isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Timetable for $docId not found.')),
        );
        return;
      }

      // Get the data from the document
      final data = docSnapshot.data() as Map<String, dynamic>;

      // Check if the weekday field exists and is not null
      if (!data.containsKey(weekday) || data[weekday] == null) {
        if (!mounted) return;
        setState(() {
          isLoading = false;
          _events.remove(selectedDate); // Clear events for this day
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No classes found for $weekday.')),
        );
        return;
      }

      // Get the array of time blocks for the weekday
      final timeBlocks = data[weekday] as List<dynamic>;

      // Temporary map to store events for the selected date
      Map<DateTime, List<Map<String, String>>> tempEvents = {};

      // Iterate through each time block
      for (var block in timeBlocks) {
        final blockData = block as Map<String, dynamic>;
        final slotTime = blockData['time'] as String?;
        final lectures = blockData['lectures'] as List<dynamic>?;

        if (slotTime == null || lectures == null || lectures.isEmpty) {
          continue;
        }

        // Iterate through each lecture in the block
        for (var lecture in lectures) {
          final lectureData = lecture as Map<String, dynamic>;
          final subject = lectureData['Subject'] as String?;

          if (subject != null) {
            // Include "Recess" and "Library" regardless of enrollment
            if (subject == "Recess" || subject == "Library" || _enrolledSubjects.contains(subject)) {
              tempEvents.putIfAbsent(selectedDate, () => []).add({
                'title': '${subject} (${lectureData['Type'] ?? 'N/A'})',
                'time': slotTime,
                'teacher': lectureData['Teacher'] ?? 'N/A',
                'room': lectureData['Classroom'] ?? 'N/A',
                'batch': lectureData['Batch'] ?? 'N/A',
              });
            }
          }
        }
      }

      if (!mounted) return;
      setState(() {
        _events = {..._events, ...tempEvents};
        isLoading = false;
      });

      // Show a message if no events were found
      if (tempEvents.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No enrolled or common classes found for $weekday.')),
        );
      }
    } catch (e) {
      print('❌ Error fetching timetable: $e');
      if (!mounted) return;
      setState(() {
        isLoading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to load timetable. Please try again.')),
      );
    }
  }

  String _getWeekdayName(DateTime date) {
    return [
      'Sunday', 'Monday', 'Tuesday', 'Wednesday',
      'Thursday', 'Friday', 'Saturday'
    ][date.weekday % 7];
  }

  /// Returns events for a given day by normalizing the date
  List<Map<String, String>> _getEventsForDay(DateTime day) {
    return _events[_normalizeDate(day)] ?? [];
  }

  Future<void> _logout() async {
    await FirebaseAuth.instance.signOut();
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (context) => LoginScreen()),
          (Route<dynamic> route) => false,
    );
  }

  @override
  void dispose() {
    _ellipseAnimationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Calendar',
          style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Color(0x88C8BFFF),
        iconTheme: IconThemeData(color: Colors.black),
        elevation: 0,
      ),
      drawer: ParentCustomDrawer(
        onDrawerOpen: () => widget.isNavBarVisible.value = false,
        onDrawerClose: () => widget.isNavBarVisible.value = true,
        onLogout: () {
          Navigator.of(context).pop();
          widget.isNavBarVisible.value = false;
          _logout();
        },
        sapId: widget.sapId,
        stuSapId: widget.stuSapId,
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
          isLoading
              ? Center(child: CircularProgressIndicator())
              : Container(
            child: Column(
              children: [
                _buildCalendar(),
                SizedBox(height: 10),
                Expanded(child: _buildEventList()),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCalendar() {
    return Padding(
      padding: const EdgeInsets.all(12.0),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "Calendar View",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black),
              ),
              IconButton(
                icon: Icon(Icons.swap_horiz, color: Colors.black),
                onPressed: () {
                  if (!mounted) return;
                  setState(() {
                    _calendarFormat = _calendarFormat == CalendarFormat.week
                        ? CalendarFormat.month
                        : CalendarFormat.week;
                  });
                },
              ),
            ],
          ),
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            elevation: 5,
            child: TableCalendar(
              firstDay: DateTime.utc(2023, 1, 1),
              lastDay: DateTime.utc(2030, 12, 31),
              focusedDay: _focusedDay,
              calendarFormat: _calendarFormat,
              selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
              onDaySelected: (selectedDay, focusedDay) async {
                if (!mounted) return;
                setState(() {
                  _selectedDay = selectedDay;
                  _focusedDay = focusedDay;
                });
                if (timetableDocId != null) {
                  await fetchTimetableEvents(timetableDocId!);
                }
              },
              calendarStyle: CalendarStyle(
                selectedDecoration: BoxDecoration(color: Colors.black, shape: BoxShape.circle),
                todayDecoration: BoxDecoration(color: Colors.orange, shape: BoxShape.circle),
                outsideTextStyle: TextStyle(color: Colors.grey),
                weekendTextStyle: TextStyle(color: Colors.redAccent),
              ),
              headerStyle: HeaderStyle(
                titleCentered: true,
                formatButtonVisible: false,
                titleTextStyle: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEventList() {
    final events = _getEventsForDay(_selectedDay ?? DateTime.now());

    if (events.isEmpty) {
      return Center(
        child: Text(
          'No classes scheduled for this day.',
          style: TextStyle(fontSize: 16, color: Colors.grey),
        ),
      );
    }

    return ListView.builder(
      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemCount: events.length,
      itemBuilder: (context, index) {
        final event = events[index];
        final timeLabel = event['time'] ?? 'N/A';

        return Container(
          padding: EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: Colors.grey[300]!)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 80,
                child: Text(
                  timeLabel,
                  style: TextStyle(color: Colors.grey, fontSize: 14),
                ),
              ),
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    showDialog(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: Text(event['title']!),
                        content: Text(
                          'Time: $timeLabel\n'
                              'Teacher: ${event['teacher']}\n'
                              'Room: ${event['room']}\n'
                              'Batch: ${event['batch']}',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.of(context).pop(),
                            child: Text('Close'),
                          ),
                        ],
                      ),
                    );
                  },
                  child: Container(
                    margin: EdgeInsets.only(left: 10),
                    padding: EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.blueAccent.withOpacity(0.3),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${event['title']!} @ ${event['room'] ?? 'N/A'}',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}