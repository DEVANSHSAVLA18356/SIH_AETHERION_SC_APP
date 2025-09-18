import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'login_screen.dart';
import 'custom_drawer.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class CalendarScreen extends StatefulWidget {
  final ValueNotifier<bool> isNavBarVisible; // Notifier to control bottom nav visibility
  final String sapId;
  CalendarScreen({required this.isNavBarVisible, required this.sapId});

  @override
  _CalendarScreenState createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen>
    with SingleTickerProviderStateMixin {
  CalendarFormat _calendarFormat = CalendarFormat.week;
  DateTime _focusedDay = DateTime.now();
  DateTime? _selectedDay;
  Map<DateTime, List<Map<String, String>>> _events = {};
  late Animation<double> _animation;
  late AnimationController _ellipseAnimationController;
  Set<String> _enrolledSubjects = {}; // Store enrolled subjects for the student
  String? _semester;
  String? _dept;
  String? _className; // Store the student's semester, dept, and class

  @override
  void initState() {
    super.initState();
    _selectedDay = _focusedDay;

    // Normalize the current day to use as key
    DateTime today = _normalizeDate(DateTime.now());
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

    // Fetch student data and then enrolled subjects when the screen initializes
    _fetchStudentData().then((_) => _fetchEnrolledSubjects());
  }

  /// Helper function to normalize a DateTime object (set time to midnight)
  DateTime _normalizeDate(DateTime date) {
    return DateTime(date.year, date.month, date.day);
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

  /// Fetch student's semester, dept, and class from the students collection
  Future<void> _fetchStudentData() async {
    try {
      final firestore = FirebaseFirestore.instance;
      final docSnapshot = await firestore
          .collection('students')
          .doc(widget.sapId)
          .get();

      if (docSnapshot.exists) {
        final data = docSnapshot.data() as Map<String, dynamic>?;
        if (data != null) {
          setState(() {
            _semester = data['semester'] as String?;
            _dept = data['dept'] as String?;
            _className = data['class'] as String?;
          });
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Student data not found for SAP ID: ${widget.sapId}')),
          );
        }
      }
    } catch (e) {
      print('Error fetching student data: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to load student data.')),
        );
      }
    }
  }

  /// Fetch subjects the student is enrolled in from the courses collection
  Future<void> _fetchEnrolledSubjects() async {
    try {
      final firestore = FirebaseFirestore.instance;
      final QuerySnapshot coursesSnapshot = await firestore.collection('courses').get();

      for (var doc in coursesSnapshot.docs) {
        final subject = doc.id; // e.g., "ANA", "CLD"
        final data = doc.data() as Map<String, dynamic>?;
        if (data != null && data['students'] is List) {
          final students = data['students'] as List<dynamic>;
          for (var student in students) {
            if (student is Map<String, dynamic> &&
                student['sapId'] == widget.sapId) {
              _enrolledSubjects.add(subject);
              break; // No need to check further once found
            }
          }
        }
      }
    } catch (e) {
      print('Error fetching enrolled subjects: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to load enrolled subjects.')),
        );
      }
    }
  }

  Future<void> fetchTimetableEvents(String docId) async {
    try {
      final FirebaseFirestore firestore = FirebaseFirestore.instance;
      final String weekday = _getWeekdayName(_selectedDay ?? DateTime.now());
      final DateTime selectedDate = _normalizeDate(_selectedDay ?? DateTime.now());

      // Fetch the timetable document (e.g., "6_CSE_B")
      final docSnapshot = await firestore
          .collection('timetable')
          .doc(docId)
          .get();

      if (!docSnapshot.exists) {
        if (!mounted) return;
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
        final slotTime = blockData['time'] as String?; // e.g., "09:00-10:00"
        final lectures = blockData['lectures'] as List<dynamic>?;

        if (slotTime == null || lectures == null || lectures.isEmpty) {
          continue; // Skip invalid or empty blocks
        }

        // Iterate through each lecture in the block
        for (var lecture in lectures) {
          final lectureData = lecture as Map<String, dynamic>;
          final subject = lectureData['Subject'] as String?;

          if (subject != null) {
            // Include "recess" and "library" regardless of enrollment
            if (subject == "Recess" || subject == "Library" ||
                _enrolledSubjects.contains(subject)) {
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
        // Merge new events with existing ones
        _events = {..._events, ...tempEvents};
      });

      // Show a message if no events were found
      if (tempEvents.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No enrolled or common classes found for $weekday.')),
        );
      }
    } catch (e) {
      print('Error fetching timetable: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to load timetable. Please try again.')),
      );
    }
  }

  String _getWeekdayName(DateTime date) {
    return [
      'Sunday', 'Monday', 'Tuesday', 'Wednesday',
      'Thursday', 'Friday', 'Saturday'
    ][date.weekday % 7]; // 1 = Monday
  }

  String _getTimetableDocId() {
    if (_semester == null || _dept == null || _className == null) {
      return "6_CSE_B"; // Fallback to a default value if data is not yet fetched
    }
    return '${_semester}_${_dept}_${_className}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Calendar',
          style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Color(0x88BFEDFF),
        iconTheme: IconThemeData(color: Colors.black),
        elevation: 0,
      ),
      drawer: CustomDrawer(
        onDrawerOpen: () => widget.isNavBarVisible.value = false, // Hide Bottom NavBar
        onDrawerClose: () => widget.isNavBarVisible.value = true, // Show Bottom NavBar
        onLogout: () {
          Navigator.of(context).pop(); // Close the drawer
          widget.isNavBarVisible.value = false;
          _logout();
        },
        sapId: widget.sapId,
      ),
      body: Stack(
        children: [
          // Animated Ellipse Backgrounds similar to HomeScreen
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
          Container(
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
          // Header with title and toggle button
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
                // Use dynamically constructed docId
                final String docId = _getTimetableDocId();
                await fetchTimetableEvents(docId);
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