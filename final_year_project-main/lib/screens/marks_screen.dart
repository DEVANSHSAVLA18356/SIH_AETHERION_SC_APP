import 'dart:core';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:syncfusion_flutter_charts/charts.dart';

class MarksChartScreen extends StatefulWidget {
  final String sapId;

  const MarksChartScreen({super.key, required this.sapId});

  @override
  _MarksChartScreenState createState() => _MarksChartScreenState();
}

class _MarksChartScreenState extends State<MarksChartScreen> with SingleTickerProviderStateMixin {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  List<MarksData> ptMarksList = [];
  List<MarksData> taMarksList = [];
  bool isLoading = true;
  late Animation<double> _animation;
  late AnimationController _ellipseAnimationController;
  String? semester;
  String? div;
  List<String> subjects = [];
  final List<String> courseOutcomes = ['CO1', 'CO2', 'CO3', 'CO4', 'CO5'];

  @override
  void initState() {
    super.initState();
    fetchSemesterAndSubjects().then((_) => fetchAllMarks());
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

  Future<void> fetchSemesterAndSubjects() async {
    try {
      DocumentSnapshot studentDoc = await _firestore
          .collection('students')
          .doc(widget.sapId)
          .get();

      if (studentDoc.exists) {
        Map<String, dynamic>? data = studentDoc.data() as Map<String, dynamic>?;
        semester = data?['semester'] as String?;
        div = data?['class'] as String?;

        if (semester == null) {
          print("❌ No semester found for SAP ID: ${widget.sapId}");
          return;
        }

        QuerySnapshot coursesSnapshot = await _firestore
            .collection('courses')
            .get();

        for (var doc in coursesSnapshot.docs) {
          String subjectName = doc.id;
          Map<String, dynamic>? courseData = doc.data() as Map<String, dynamic>?;
          if (courseData != null && courseData['students'] is List) {
            List<dynamic> students = courseData['students'];
            for (var student in students) {
              if (student is Map<String, dynamic> && student['sapId'] == widget.sapId) {
                subjects.add(subjectName);
                break;
              }
            }
          }
        }

        if (subjects.isEmpty) {
          print("❌ No subjects found for SAP ID: ${widget.sapId}");
        }
      } else {
        print("❌ No student document found for SAP ID: ${widget.sapId}");
      }
    } catch (e) {
      print("❌ Error fetching semester or subjects: $e");
    }
  }

  Future<void> fetchAllMarks() async {
    if (semester == null || subjects.isEmpty) {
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
        String semesterSubject = '$semester' + '_' + subject + '_' + div!;
        print(semesterSubject);
        DocumentSnapshot marksDoc = await _firestore
            .collection('marks')
            .doc(semesterSubject)
            .get();

        if (marksDoc.exists) {
          Map<String, dynamic> data = marksDoc.data() as Map<String, dynamic>;
          if (data.containsKey(widget.sapId)) {
            Map<String, dynamic> studentMarks = data[widget.sapId];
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

  Future<void> _showUploadMarksForm() async {
    String? selectedSubject;
    String? selectedPT;
    Map<String, String?> q1Selections = {'a': null, 'b': null, 'c': null};
    Map<String, String?> q2Selections = {'a': null, 'b': null, 'c': null};
    Map<String, String?> q3Selections = {'a': null, 'b': null};
    Map<String, bool> extraAttempts = {
      'q1a': false, 'q1b': false, 'q1c': false,
      'q2a': false, 'q2b': false, 'q2c': false,
      'q3a': false, 'q3b': false,
    };
    Map<String, int?> q1Marks = {'a': 0, 'b': 0, 'c': 0};
    Map<String, int?> q2Marks = {'a': 0, 'b': 0, 'c': 0};
    Map<String, int?> q3Marks = {'a': 0, 'b': 0};

    await showDialog(
      context: context,
      builder: (context) {
        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          elevation: 8,
          child: Builder( // Wrap with Builder to get the dialog's context
            builder: (dialogContext) {
              return Container(
                padding: EdgeInsets.all(8),
                constraints: BoxConstraints(maxWidth: 400, maxHeight: 600),
                child: StatefulBuilder(
                  builder: (dialogContext, setState) {
                    int countExtra(Map<String, bool> extra, String prefix) {
                      return extra.entries
                          .where((e) => e.key.startsWith(prefix) && e.value)
                          .length;
                    }

                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Bitwise Marks',
                              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.blue[700]),
                            ),
                            IconButton(
                              icon: Icon(Icons.close, color: Colors.red[700], size: 20),
                              onPressed: () => Navigator.of(dialogContext).pop(),
                            ),
                          ],
                        ),
                        Divider(color: Colors.grey[300], thickness: 0.5),
                        SizedBox(height: 8),
                        Text(
                          'Select Periodical Test',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.black87),
                        ),
                        DropdownButtonFormField<String>(
                          value: selectedPT,
                          hint: Text('Choose PT', style: TextStyle(color: Colors.grey[600], fontSize: 12)),
                          decoration: InputDecoration(
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                            filled: true,
                            fillColor: Colors.grey[100],
                            contentPadding: EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                          ),
                          items: ['PT1', 'PT2'].map((pt) {
                            return DropdownMenuItem<String>(
                              value: pt,
                              child: Text(pt, style: TextStyle(fontSize: 14)),
                            );
                          }).toList(),
                          onChanged: (value) {
                            setState(() {
                              selectedPT = value;
                            });
                          },
                          validator: (value) => value == null ? 'Please select a periodical test' : null,
                        ),
                        SizedBox(height: 8),
                        Text(
                          'Select Subject',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.black87),
                        ),
                        DropdownButtonFormField<String>(
                          value: selectedSubject,
                          hint: Text('Choose a subject', style: TextStyle(color: Colors.grey[600], fontSize: 12)),
                          decoration: InputDecoration(
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                            filled: true,
                            fillColor: Colors.grey[100],
                            contentPadding: EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                          ),
                          items: subjects.map((subject) {
                            return DropdownMenuItem<String>(
                              value: subject,
                              child: Text(subject, style: TextStyle(fontSize: 14)),
                            );
                          }).toList(),
                          onChanged: (value) {
                            setState(() {
                              selectedSubject = value;
                            });
                          },
                          validator: (value) => value == null ? 'Please select a subject' : null,
                        ),
                        SizedBox(height: 8),
                        Expanded(
                          child: SingleChildScrollView(
                            child: Column(
                              children: [
                                ExpansionTile(
                                  title: Text('Q1', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                                  children: [
                                    ...q1Selections.keys.map((key) {
                                      return Padding(
                                        padding: EdgeInsets.symmetric(vertical: 2, horizontal: 8),
                                        child: Row(
                                          children: [
                                            Checkbox(
                                              value: q1Selections[key] != null,
                                              onChanged: (value) {
                                                setState(() {
                                                  int extraCount = countExtra(extraAttempts, 'q1');
                                                  int selectedCount = q1Selections.values.where((v) => v != null).length;

                                                  if (value == true) {
                                                    if (extraCount == 1 || selectedCount < 2) {
                                                      q1Selections[key] = courseOutcomes[0];
                                                    } else {
                                                      ScaffoldMessenger.of(dialogContext).showSnackBar(
                                                        SnackBar(
                                                          content: Text(
                                                              'Mark exactly one sub-question as Extra to select all 3, or select up to 2.'),
                                                        ),
                                                      );
                                                    }
                                                  } else {
                                                    q1Selections[key] = null;
                                                    q1Marks[key] = 0;
                                                  }
                                                });
                                              },
                                              activeColor: Colors.blue,
                                            ),
                                            SizedBox(width: 2),
                                            Text('$key', style: TextStyle(fontSize: 12)),
                                            if (q1Selections[key] != null) ...[
                                              SizedBox(width: 2),
                                              Expanded(
                                                child: DropdownButton<String>(
                                                  value: q1Selections[key],
                                                  items: courseOutcomes.map((co) {
                                                    return DropdownMenuItem<String>(
                                                      value: co,
                                                      child: Text(co, style: TextStyle(fontSize: 10)),
                                                    );
                                                  }).toList(),
                                                  onChanged: (value) {
                                                    setState(() {
                                                      q1Selections[key] = value;
                                                    });
                                                  },
                                                  underline: Container(),
                                                  style: TextStyle(color: Colors.black87, fontSize: 10),
                                                  dropdownColor: Colors.white,
                                                  isExpanded: true,
                                                ),
                                              ),
                                              SizedBox(width: 2),
                                              DropdownButton<int>(
                                                value: q1Marks[key],
                                                items: List.generate(4, (index) => index).map((mark) {
                                                  return DropdownMenuItem<int>(
                                                    value: mark,
                                                    child: Text('$mark', style: TextStyle(fontSize: 10)),
                                                  );
                                                }).toList(),
                                                onChanged: (value) {
                                                  setState(() {
                                                    q1Marks[key] = value;
                                                  });
                                                },
                                                underline: Container(),
                                                style: TextStyle(color: Colors.black87, fontSize: 10),
                                                dropdownColor: Colors.white,
                                              ),
                                              SizedBox(width: 2),
                                              Checkbox(
                                                value: extraAttempts['q1$key']!,
                                                onChanged: (value) {
                                                  setState(() {
                                                    extraAttempts['q1$key'] = value ?? false;
                                                    int extraCount = countExtra(extraAttempts, 'q1');
                                                    if (extraCount > 1) {
                                                      extraAttempts.forEach((k, v) {
                                                        if (k.startsWith('q1') && k != 'q1$key') {
                                                          extraAttempts[k] = false;
                                                        }
                                                      });
                                                      ScaffoldMessenger.of(dialogContext).showSnackBar(
                                                        SnackBar(
                                                          content: Text('Only one sub-question can be marked as Extra.'),
                                                        ),
                                                      );
                                                    }
                                                  });
                                                },
                                                activeColor: Colors.blue,
                                              ),
                                              Flexible(
                                                child: Text('Extra', style: TextStyle(fontSize: 10)),
                                              ),
                                            ],
                                          ],
                                        ),
                                      );
                                    }).toList(),
                                  ],
                                ),
                                SizedBox(height: 4),
                                ExpansionTile(
                                  title: Text('Q2', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                                  children: [
                                    ...q2Selections.keys.map((key) {
                                      return Padding(
                                        padding: EdgeInsets.symmetric(vertical: 2, horizontal: 8),
                                        child: Row(
                                          children: [
                                            Checkbox(
                                              value: q2Selections[key] != null,
                                              onChanged: (value) {
                                                setState(() {
                                                  int extraCount = countExtra(extraAttempts, 'q2');
                                                  int selectedCount = q2Selections.values.where((v) => v != null).length;

                                                  if (value == true) {
                                                    if (extraCount == 1 || selectedCount < 2) {
                                                      q2Selections[key] = courseOutcomes[0];
                                                    } else {
                                                      ScaffoldMessenger.of(dialogContext).showSnackBar(
                                                        SnackBar(
                                                          content: Text(
                                                              'Mark exactly one sub-question as Extra to select all 3, or select up to 2.'),
                                                        ),
                                                      );
                                                    }
                                                  } else {
                                                    q2Selections[key] = null;
                                                    q2Marks[key] = 0;
                                                  }
                                                });
                                              },
                                              activeColor: Colors.blue,
                                            ),
                                            SizedBox(width: 2),
                                            Text('$key', style: TextStyle(fontSize: 12)),
                                            if (q2Selections[key] != null) ...[
                                              SizedBox(width: 2),
                                              Expanded(
                                                child: DropdownButton<String>(
                                                  value: q2Selections[key],
                                                  items: courseOutcomes.map((co) {
                                                    return DropdownMenuItem<String>(
                                                      value: co,
                                                      child: Text(co, style: TextStyle(fontSize: 10)),
                                                    );
                                                  }).toList(),
                                                  onChanged: (value) {
                                                    setState(() {
                                                      q2Selections[key] = value;
                                                    });
                                                  },
                                                  underline: Container(),
                                                  style: TextStyle(color: Colors.black87, fontSize: 10),
                                                  dropdownColor: Colors.white,
                                                  isExpanded: true,
                                                ),
                                              ),
                                              SizedBox(width: 2),
                                              DropdownButton<int>(
                                                value: q2Marks[key],
                                                items: List.generate(5, (index) => index).map((mark) {
                                                  return DropdownMenuItem<int>(
                                                    value: mark,
                                                    child: Text('$mark', style: TextStyle(fontSize: 10)),
                                                  );
                                                }).toList(),
                                                onChanged: (value) {
                                                  setState(() {
                                                    q2Marks[key] = value;
                                                  });
                                                },
                                                underline: Container(),
                                                style: TextStyle(color: Colors.black87, fontSize: 10),
                                                dropdownColor: Colors.white,
                                              ),
                                              SizedBox(width: 2),
                                              Checkbox(
                                                value: extraAttempts['q2$key']!,
                                                onChanged: (value) {
                                                  setState(() {
                                                    extraAttempts['q2$key'] = value ?? false;
                                                    int extraCount = countExtra(extraAttempts, 'q2');
                                                    if (extraCount > 1) {
                                                      extraAttempts.forEach((k, v) {
                                                        if (k.startsWith('q2') && k != 'q2$key') {
                                                          extraAttempts[k] = false;
                                                        }
                                                      });
                                                      ScaffoldMessenger.of(dialogContext).showSnackBar(
                                                        SnackBar(
                                                          content: Text('Only one sub-question can be marked as Extra.'),
                                                        ),
                                                      );
                                                    }
                                                  });
                                                },
                                                activeColor: Colors.blue,
                                              ),
                                              Flexible(
                                                child: Text('Extra', style: TextStyle(fontSize: 10)),
                                              ),
                                            ],
                                          ],
                                        ),
                                      );
                                    }).toList(),
                                  ],
                                ),
                                SizedBox(height: 4),
                                ExpansionTile(
                                  title: Text(
                                    'Q3',
                                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.normal),
                                  ),
                                  children: [
                                    ...q3Selections.keys.map((key) {
                                      return Padding(
                                        padding: EdgeInsets.symmetric(vertical: 2, horizontal: 8),
                                        child: Row(
                                          children: [
                                            Checkbox(
                                              value: q3Selections[key] != null,
                                              onChanged: (value) {
                                                setState(() {
                                                  int selectedCount = q3Selections.values.where((v) => v != null).length;
                                                  if (value == true && selectedCount < 2) {
                                                    q3Selections[key] = courseOutcomes[0];
                                                  } else if (value == false) {
                                                    q3Selections[key] = null;
                                                    q3Marks[key] = 0;
                                                  }
                                                });
                                              },
                                              activeColor: Colors.blue,
                                            ),
                                            SizedBox(width: 2),
                                            Text('$key', style: TextStyle(fontSize: 12)),
                                            if (q3Selections[key] != null) ...[
                                              SizedBox(width: 2),
                                              Expanded(
                                                child: DropdownButton<String>(
                                                  value: q3Selections[key],
                                                  items: courseOutcomes.map((co) {
                                                    return DropdownMenuItem<String>(
                                                      value: co,
                                                      child: Text(co, style: TextStyle(fontSize: 10)),
                                                    );
                                                  }).toList(),
                                                  onChanged: (value) {
                                                    setState(() {
                                                      q3Selections[key] = value;
                                                    });
                                                  },
                                                  underline: Container(),
                                                  style: TextStyle(color: Colors.black87, fontSize: 10),
                                                  dropdownColor: Colors.white,
                                                  isExpanded: true,
                                                ),
                                              ),
                                              SizedBox(width: 2),
                                              DropdownButton<int>(
                                                value: q3Marks[key],
                                                items: List.generate(7, (index) => index).map((mark) {
                                                  return DropdownMenuItem<int>(
                                                    value: mark,
                                                    child: Text('$mark', style: TextStyle(fontSize: 10)),
                                                  );
                                                }).toList(),
                                                onChanged: (value) {
                                                  setState(() {
                                                    q3Marks[key] = value;
                                                  });
                                                },
                                                underline: Container(),
                                                style: TextStyle(color: Colors.black87, fontSize: 10),
                                                dropdownColor: Colors.white,
                                              ),
                                              SizedBox(width: 2),
                                              Checkbox(
                                                value: extraAttempts['q3$key']!,
                                                onChanged: (value) {
                                                  setState(() {
                                                    extraAttempts['q3$key'] = value ?? false;
                                                    int extraCount = countExtra(extraAttempts, 'q3');
                                                    if (extraCount > 1) {
                                                      extraAttempts.forEach((k, v) {
                                                        if (k.startsWith('q3') && k != 'q3$key') {
                                                          extraAttempts[k] = false;
                                                        }
                                                      });
                                                      ScaffoldMessenger.of(dialogContext).showSnackBar(
                                                        SnackBar(
                                                          content: Text('Exactly one sub-question must be marked as Extra.'),
                                                        ),
                                                      );
                                                    }
                                                  });
                                                },
                                                activeColor: Colors.blue,
                                              ),
                                              Flexible(
                                                child: Text('Extra', style: TextStyle(fontSize: 10)),
                                              ),
                                            ],
                                          ],
                                        ),
                                      );
                                    }).toList(),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton(
                              onPressed: () => Navigator.of(dialogContext).pop(),
                              style: TextButton.styleFrom(backgroundColor: Colors.grey[300]),
                              child: Text('Cancel', style: TextStyle(color: Colors.black87, fontSize: 12)),
                            ),
                            SizedBox(width: 4),
                            ElevatedButton(
                              onPressed: () async {
                                if (selectedPT == null) {
                                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                                    SnackBar(content: Text('Please select a periodical test')),
                                  );
                                  return;
                                }
                                if (selectedSubject == null) {
                                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                                    SnackBar(content: Text('Please select a subject')),
                                  );
                                  return;
                                }
                                // Validate Q3: Exactly one sub-question must be marked as Extra if both are selected
                                int q3SelectedCount = q3Selections.values.where((v) => v != null).length;
                                int q3ExtraCount = countExtra(extraAttempts, 'q3');
                                if (q3SelectedCount == 2 && q3ExtraCount != 1) {
                                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                                    SnackBar(
                                      content: Text('In Q3, exactly one sub-question must be marked as Extra when both are selected.'),
                                    ),
                                  );
                                  return;
                                }

                                // Calculate total marks excluding Extra attempts
                                int totalMarks = calculateTotalMarks(
                                    q1Selections, q2Selections, q3Selections, extraAttempts, q1Marks, q2Marks, q3Marks);

                                // Verify total with pt1Marks or pt2Marks
                                bool isValid = await verifyTotalWithFirestore(
                                    selectedSubject!, totalMarks, selectedPT!);

                                if (!isValid) {
                                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                                    SnackBar(
                                      content: Text('Total marks do not match the teacher-assigned $selectedPT marks.'),
                                    ),
                                  );
                                  return;
                                }

                                // Collect CO mappings and sub-question marks
                                Map<String, String> subQuestionCOs = {};
                                Map<String, Map<String, dynamic>> subQuestionMarks = {};

                                q1Selections.forEach((key, value) {
                                  if (value != null) {
                                    subQuestionCOs['q1$key'] = value;
                                    subQuestionMarks['q1$key'] = {
                                      'marks': q1Marks[key] ?? 0,
                                      'extra': extraAttempts['q1$key'] ?? false,
                                    };
                                  }
                                });
                                q2Selections.forEach((key, value) {
                                  if (value != null) {
                                    subQuestionCOs['q2$key'] = value;
                                    subQuestionMarks['q2$key'] = {
                                      'marks': q2Marks[key] ?? 0,
                                      'extra': extraAttempts['q2$key'] ?? false,
                                    };
                                  }
                                });
                                q3Selections.forEach((key, value) {
                                  if (value != null) {
                                    subQuestionCOs['q3$key'] = value;
                                    subQuestionMarks['q3$key'] = {
                                      'marks': q3Marks[key] ?? 0,
                                      'extra': extraAttempts['q3$key'] ?? false,
                                    };
                                  }
                                });

                                await _updateMarksInFirestore(selectedSubject!, subQuestionCOs, subQuestionMarks, selectedPT!);
                                Navigator.of(dialogContext).pop();
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.blue[700],
                                foregroundColor: Colors.white,
                                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              ),
                              child: Text('Submit', style: TextStyle(fontSize: 12)),
                            ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              );
            },
          ),
        );
      },
    );
  }

  int calculateTotalMarks(
      Map<String, String?> q1,
      Map<String, String?> q2,
      Map<String, String?> q3,
      Map<String, bool> extra,
      Map<String, int?> q1Marks,
      Map<String, int?> q2Marks,
      Map<String, int?> q3Marks) {
    int q1TotalMarks = 0, q2TotalMarks = 0, q3TotalMarks = 0;

    int countExtra(Map<String, bool> extra, String prefix) {
      return extra.entries.where((e) => e.key.startsWith(prefix) && e.value).length;
    }

    // Q1: Allow all 3 sub-questions if exactly one is Extra, otherwise limit to 2
    int q1ExtraCount = countExtra(extra, 'q1');
    var q1Selected = q1.entries.where((e) => e.value != null && !extra['q1${e.key}']!).toList();
    if (q1ExtraCount == 1) {
      q1TotalMarks = q1.entries
          .where((e) => e.value != null && !extra['q1${e.key}']!)
          .fold(0, (sum, e) => sum + (q1Marks[e.key] ?? 0));
    } else {
      if (q1Selected.length > 2) q1Selected = q1Selected.sublist(0, 2);
      q1TotalMarks = q1Selected.fold(0, (sum, e) => sum + (q1Marks[e.key] ?? 0));
    }

    // Q2: Same logic as Q1
    int q2ExtraCount = countExtra(extra, 'q2');
    var q2Selected = q2.entries.where((e) => e.value != null && !extra['q2${e.key}']!).toList();
    if (q2ExtraCount == 1) {
      q2TotalMarks = q2.entries
          .where((e) => e.value != null && !extra['q2${e.key}']!)
          .fold(0, (sum, e) => sum + (q2Marks[e.key] ?? 0));
    } else {
      if (q2Selected.length > 2) q2Selected = q2Selected.sublist(0, 2);
      q2TotalMarks = q2Selected.fold(0, (sum, e) => sum + (q2Marks[e.key] ?? 0));
    }

    // Q3: Include non-Extra sub-questions
    var q3Selected = q3.entries.where((e) => e.value != null && !extra['q3${e.key}']!).toList();
    q3TotalMarks = q3.entries
        .where((e) => e.value != null && !extra['q3${e.key}']!)
        .fold(0, (sum, e) => sum + (q3Marks[e.key] ?? 0));

    int total = q1TotalMarks + q2TotalMarks + q3TotalMarks;
    return total > 20 ? 20 : total;
  }

  Future<bool> verifyTotalWithFirestore(String subject, int calculatedTotal, String ptType) async {
    if (semester == null) return false;

    String semesterSubject = '$semester' + '_' + subject+'_'+div!;
    try {
      DocumentSnapshot doc = await _firestore.collection('marks').doc(semesterSubject).get();
      if (!doc.exists || !(doc.data() as Map<String, dynamic>).containsKey(widget.sapId)) {
        print("❌ No marks data found for $semesterSubject / ${widget.sapId}");
        return false;
      }

      Map<String, dynamic> studentData = (doc.data() as Map<String, dynamic>)[widget.sapId];
      int? firestoreMarks;

      if (ptType == 'PT1') {
        firestoreMarks = studentData['pt1Marks'] as int?;
      } else if (ptType == 'PT2') {
        firestoreMarks = studentData['pt2Marks'] as int?;
      }

      if (firestoreMarks == null) {
        print("❌ No $ptType marks found for $semesterSubject / ${widget.sapId}");
        return false;
      }

      return calculatedTotal == firestoreMarks;
    } catch (e) {
      print("❌ Error verifying marks: $e");
      return false;
    }
  }

  Future<void> _updateMarksInFirestore(String subject, Map<String, String> subQuestionCOs, Map<String, Map<String, dynamic>> subQuestionMarks, String ptType) async {
    if (semester == null) return;

    String semesterSubject = '$semester' + '_' + subject+'_'+div!;
    try {
      DocumentReference docRef = _firestore.collection('marks').doc(semesterSubject);
      DocumentSnapshot doc = await docRef.get();

      // Update subQuestionCOs
      Map<String, dynamic> existingSubQuestionCOs = doc.exists && doc.data() != null
          ? (doc.data() as Map<String, dynamic>)['subQuestionCOs'] ?? {}
          : {};

      if (existingSubQuestionCOs.isNotEmpty && !existingSubQuestionCOs.containsKey('PT1') && !existingSubQuestionCOs.containsKey('PT2')) {
        existingSubQuestionCOs = {'PT1': existingSubQuestionCOs, 'PT2': {}};
      }

      Map<String, dynamic> currentPTCOs = existingSubQuestionCOs[ptType] ?? {};
      Map<String, String> updatedPTCOs = Map<String, String>.from(currentPTCOs);

      subQuestionCOs.forEach((subQuestion, co) {
        if (!currentPTCOs.containsKey(subQuestion) || currentPTCOs[subQuestion] == null) {
          updatedPTCOs[subQuestion] = co;
        }
      });

      Map<String, dynamic> updatedSubQuestionCOs = Map<String, dynamic>.from(existingSubQuestionCOs);
      updatedSubQuestionCOs[ptType] = updatedPTCOs;

      // Update subQuestionMarks inside sapId
      Map<String, dynamic> existingData = doc.exists && doc.data() != null ? (doc.data() as Map<String, dynamic>) : {};
      Map<String, dynamic> studentData = existingData[widget.sapId] ?? {};
      Map<String, dynamic> existingSubQuestionMarks = studentData['subQuestionMarks'] ?? {};

      if (existingSubQuestionMarks.isNotEmpty && !existingSubQuestionMarks.containsKey('PT1') && !existingSubQuestionMarks.containsKey('PT2')) {
        existingSubQuestionMarks = {'PT1': existingSubQuestionMarks, 'PT2': {}};
      }

      Map<String, dynamic> currentPTMarks = existingSubQuestionMarks[ptType] ?? {};
      Map<String, Map<String, dynamic>> updatedPTMarks = Map<String, Map<String, dynamic>>.from(currentPTMarks);

      subQuestionMarks.forEach((subQuestion, marksData) {
        updatedPTMarks[subQuestion] = marksData;
      });

      Map<String, dynamic> updatedSubQuestionMarks = Map<String, dynamic>.from(existingSubQuestionMarks);
      updatedSubQuestionMarks[ptType] = updatedPTMarks;

      // Merge with existing student data
      Map<String, dynamic> updatedStudentData = Map<String, dynamic>.from(studentData);
      updatedStudentData['subQuestionMarks'] = updatedSubQuestionMarks;

      // Prepare the final update data
      Map<String, dynamic> updateData = {
        'subQuestionCOs': updatedSubQuestionCOs,
        widget.sapId: updatedStudentData,
      };

      await docRef.set(updateData, SetOptions(merge: true));
      print("✅ Updated sub-question data for $semesterSubject / ${widget.sapId}: $updateData");
    } catch (e) {
      print("❌ Error updating sub-question data: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to update sub-question data')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Marks Chart'), backgroundColor: Color(0x88BFEDFF)),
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
      floatingActionButton: FloatingActionButton(
        onPressed: _showUploadMarksForm,
        child: Icon(Icons.add),
        backgroundColor: Colors.white,
      ),
    );
  }
}

class MarksData {
  final String question;
  final int marks;

  MarksData(this.question, this.marks);
}