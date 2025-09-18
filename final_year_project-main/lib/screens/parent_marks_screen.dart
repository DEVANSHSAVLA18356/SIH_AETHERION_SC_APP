import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:syncfusion_flutter_charts/charts.dart';

class ParentMarksChartScreen extends StatefulWidget {
  final String sapId; // Parent's SAP ID

  const ParentMarksChartScreen({super.key, required this.sapId});

  @override
  _ParentMarksChartScreenState createState() => _ParentMarksChartScreenState();
}

class _ParentMarksChartScreenState extends State<ParentMarksChartScreen> with SingleTickerProviderStateMixin {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  List<MarksData> ptMarksList = [];
  List<MarksData> taMarksList = [];
  bool isLoading = true;
  late Animation<double> _animation;
  late AnimationController _ellipseAnimationController;
  String? semester;
  List<String> subjects = [];
  String? stuSapId; // To store the student's SAP ID

  @override
  void initState() {
    super.initState();
    fetchStuSapId().then((_) => fetchSemesterAndSubjects()).then((_) => fetchAllMarks());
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

  Future<void> fetchStuSapId() async {
    try {
      // Fetch stuSapId from parents/<parentSapId>
      DocumentSnapshot parentDoc = await _firestore
          .collection('parents')
          .doc(widget.sapId)
          .get();

      if (parentDoc.exists) {
        Map<String, dynamic>? data = parentDoc.data() as Map<String, dynamic>?;
        stuSapId = data?['stuSapId'] as String?;

        if (stuSapId == null) {
          print("❌ No stuSapId found for parent SAP ID: ${widget.sapId}");
        }
      } else {
        print("❌ No parent document found for SAP ID: ${widget.sapId}");
      }
    } catch (e) {
      print("❌ Error fetching stuSapId: $e");
    }
  }

  Future<void> fetchSemesterAndSubjects() async {
    if (stuSapId == null) {
      setState(() {
        isLoading = false;
        ptMarksList = [];
        taMarksList = [];
      });
      return;
    }

    try {
      // Fetch semester from students/<stuSapId>
      DocumentSnapshot studentDoc = await _firestore
          .collection('students')
          .doc(stuSapId)
          .get();

      if (studentDoc.exists) {
        Map<String, dynamic>? data = studentDoc.data() as Map<String, dynamic>?;
        semester = data?['semester'] as String?;

        if (semester == null) {
          print("❌ No semester found for student SAP ID: $stuSapId");
          return;
        }

        // Fetch all subjects where stuSapId is enrolled
        QuerySnapshot coursesSnapshot = await _firestore
            .collection('courses')
            .get();

        for (var doc in coursesSnapshot.docs) {
          String subjectName = doc.id;
          Map<String, dynamic>? courseData = doc.data() as Map<String, dynamic>?;
          if (courseData != null && courseData['students'] is List) {
            List<dynamic> students = courseData['students'];
            for (var student in students) {
              if (student is Map<String, dynamic> && student['sapId'] == stuSapId) {
                subjects.add(subjectName);
                break; // Add each subject once
              }
            }
          }
        }

        if (subjects.isEmpty) {
          print("❌ No subjects found for student SAP ID: $stuSapId");
        }
      } else {
        print("❌ No student document found for SAP ID: $stuSapId");
      }
    } catch (e) {
      print("❌ Error fetching semester or subjects: $e");
    }
  }

  Future<void> fetchAllMarks() async {
    if (semester == null || subjects.isEmpty || stuSapId == null) {
      setState(() {
        isLoading = false;
        ptMarksList = [];
        taMarksList = [];
      });
      return;
    }

    try {
      List<MarksData> tempPtMarks = [];
      List<MarksData> tempTaMarks = [];
      for (String subject in subjects) {
        String semesterSubject = semester!+'_'+subject;
        DocumentSnapshot marksDoc = await _firestore
            .collection('marks')
            .doc(semesterSubject)
            .get();

        if (marksDoc.exists) {
          Map<String, dynamic> data = marksDoc.data() as Map<String, dynamic>;
          if (data.containsKey(stuSapId)) {
            Map<String, dynamic> studentMarks = data[stuSapId];
            if (studentMarks.containsKey('ptMarks')) {
              tempPtMarks.add(MarksData(subject, studentMarks['ptMarks'] as int));
            }
            if (studentMarks.containsKey('taMarks')) {
              tempTaMarks.add(MarksData(subject, studentMarks['taMarks'] as int));
            }
          }
        }
      }

      setState(() {
        ptMarksList = tempPtMarks;
        taMarksList = tempTaMarks;
        isLoading = false;
      });
    } catch (e) {
      setState(() {
        isLoading = false;
      });
      print("❌ Error fetching marks: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Marks Chart'),
        backgroundColor: Color(0x88C8BFFF),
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
            padding: EdgeInsets.all(16),
            child: Card(
              color: Color(0xFFFFFFFF),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Column(
                  children: [
                    Text(
                      "Marks Summary - All Subjects",
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF000000),
                      ),
                    ),
                    SizedBox(height: 16),
                    SizedBox(
                      height: 300,
                      child: isLoading
                          ? Center(child: CircularProgressIndicator())
                          : SfCartesianChart(
                        primaryXAxis: CategoryAxis(
                          title: AxisTitle(text: 'Subjects'),
                          labelRotation: 0,
                        ),
                        primaryYAxis: NumericAxis(
                          title: AxisTitle(text: 'Marks'),
                          minimum: 0,
                          maximum: 20,
                        ),
                        legend: Legend(isVisible: true, position: LegendPosition.bottom),
                        tooltipBehavior: TooltipBehavior(enable: true),
                        series: <CartesianSeries<MarksData, String>>[
                          ColumnSeries<MarksData, String>(
                            dataSource: ptMarksList,
                            xValueMapper: (MarksData marks, _) => marks.question,
                            yValueMapper: (MarksData marks, _) => marks.marks,
                            dataLabelSettings: DataLabelSettings(
                              isVisible: true,
                              textStyle: TextStyle(
                                fontSize: 12,
                                color: Colors.black,
                              ),
                            ),
                            color: Colors.blue,
                            name: 'PT Marks',
                          ),
                          ColumnSeries<MarksData, String>(
                            dataSource: taMarksList,
                            xValueMapper: (MarksData marks, _) => marks.question,
                            yValueMapper: (MarksData marks, _) => marks.marks,
                            dataLabelSettings: DataLabelSettings(
                              isVisible: true,
                              textStyle: TextStyle(
                                fontSize: 12,
                                color: Colors.black,
                              ),
                            ),
                            color: Colors.green,
                            name: 'TA Marks',
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class MarksData {
  final String question;
  final int marks;

  MarksData(this.question, this.marks);
}