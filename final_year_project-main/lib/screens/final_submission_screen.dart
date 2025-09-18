import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class FinalSubmissionScreen extends StatefulWidget {
  final String sapId;

  FinalSubmissionScreen({required this.sapId});

  @override
  _FinalSubmissionScreenState createState() => _FinalSubmissionScreenState();
}

class _FinalSubmissionScreenState extends State<FinalSubmissionScreen>
    with SingleTickerProviderStateMixin {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  late AnimationController _controller;
  late Animation<double> _animation;

  // List of file names (course names) fetched dynamically
  List<String> _fileNames = [];
  Map<String, bool> _submittedFiles = {};
  bool _verificationRequested = false;
  bool _verifiedByAdmin = false;
  bool _readyForCollection = false;
  bool _collectedByStudent = false;
  Map<String, bool> _collectionAcknowledgment = {};
  Map<String, bool> _collectedVerification = {};

  // Variables to store fetched student data
  String? _semester;
  String? _dept;
  String? _className;
  bool _isLoading = true; // Track loading state

  // Construct the document ID (e.g., "6_CSE_B")
  String get _docId {
    if (_semester == null || _dept == null || _className == null) {
      return "default_doc_id"; // Fallback ID if data is not yet fetched
    }
    return '${_semester}_${_dept}_${_className}';
  }

  Future<void> _fetchFileNamesFromCourses() async {
    try {
      final querySnapshot = await _firestore.collection('courses').get();
      final List<String> fetchedFiles = [];

      for (var doc in querySnapshot.docs) {
        final courseData = doc.data();
        final students = courseData['students'] as List<dynamic>?;

        if (students != null) {
          bool isEnrolled = students.any((entry) {
            if (entry is Map) {
              return entry.containsValue(widget.sapId);
            }
            return false;
          });

          if (isEnrolled) {
            fetchedFiles.add(doc.id); // courseName is the document ID
          }
        }
      }

      setState(() {
        _fileNames = fetchedFiles;
        for (var file in _fileNames) {
          _submittedFiles.putIfAbsent(file, () => false);
          _collectionAcknowledgment.putIfAbsent(file, () => false);
          _collectedVerification.putIfAbsent(file, () => false);
        }
      });
    } catch (e) {
      print('Error fetching file names from courses: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to load course-based file names.')),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    _fetchStudentData().then((_) async {
      await _fetchFileNamesFromCourses(); // fetch file names dynamically
      _loadSubmissionData();              // then load any existing status
    });
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    _animation = Tween<double>(begin: 0.9, end: 1.1).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  Future<void> _fetchStudentData() async {
    try {
      final docSnapshot = await _firestore
          .collection('students')
          .doc(widget.sapId)
          .get();

      if (docSnapshot.exists) {
        final data = docSnapshot.data();
        if (data != null) {
          setState(() {
            _semester = data['semester'] as String?;
            _dept = data['dept'] as String?;
            _className = data['class'] as String?;
            _isLoading = false; // Data fetched, stop loading
          });
        } else {
          throw Exception('Student data is null');
        }
      } else {
        throw Exception('Student document does not exist');
      }
    } catch (e) {
      print('Error fetching student data: $e');
      setState(() {
        _isLoading = false; // Stop loading even if there's an error
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to load student data.')),
      );
    }
  }

  Future<void> _loadSubmissionData() async {
    if (_semester == null || _dept == null || _className == null) {
      // Skip loading if student data isn't available
      return;
    }

    try {
      DocumentSnapshot doc = await _firestore
          .collection('final_submission')
          .doc(_docId)
          .get();

      if (doc.exists) {
        Map<String, dynamic>? data = doc.data() as Map<String, dynamic>?;
        if (data != null && data['students'] != null) {
          Map<String, dynamic>? studentData = data['students'][widget.sapId] as Map<String, dynamic>?;
          if (studentData != null) {
            setState(() {
              _submittedFiles = (studentData['submittedFiles'] as Map<String, dynamic>? ?? {})
                  .map((key, value) => MapEntry(key, value as bool));
              _verificationRequested = studentData['verificationRequested'] ?? false;
              _verifiedByAdmin = studentData['verifiedByAdmin'] ?? false;
              _readyForCollection = studentData['readyForCollection'] ?? false;
              _collectedByStudent = studentData['collectedByStudent'] ?? false;
              _collectionAcknowledgment = (studentData['collectionAcknowledgment'] as Map<String, dynamic>? ?? {})
                  .map((key, value) => MapEntry(key, value as bool));
              _collectedVerification = (studentData['collectedVerification'] as Map<String, dynamic>? ?? {})
                  .map((key, value) => MapEntry(key, value as bool));
            });
          }
        }
      }
    } catch (e) {
      print('Error loading submission data: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to load submission data.')),
      );
    }
  }

  Future<void> _saveSubmissionData() async {
    if (_semester == null || _dept == null || _className == null) {
      // Skip saving if student data isn't available
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Cannot save data: Student details not loaded.')),
      );
      return;
    }

    try {
      await _firestore.collection('final_submission').doc(_docId).set({
        'students': {
          widget.sapId: {
            'submittedFiles': _submittedFiles,
            'verificationRequested': _verificationRequested,
            'verifiedByAdmin': _verifiedByAdmin,
            'readyForCollection': _readyForCollection,
            'collectedByStudent': _collectedByStudent,
            'collectionAcknowledgment': _collectionAcknowledgment,
            'collectedVerification': _collectedVerification,
          },
        },
      }, SetOptions(merge: true));
    } catch (e) {
      print('Error saving submission data: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to save submission data.')),
      );
    }
  }

  void _requestVerification() {
    setState(() {
      _verificationRequested = true;
    });
    _saveSubmissionData();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Verification requested. Waiting for admin response.')),
    );
  }

  void _verifyCollection() {
    if (_readyForCollection) {
      setState(() {
        _collectedByStudent = _collectedVerification.values.every((v) => v);
      });
      _saveSubmissionData();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Collection verified. Admin notified.')),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Final Submission'),
        backgroundColor: Color(0x88BFEDFF),
      ),
      body: Stack(
        children: [
          // Top Left Ellipse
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
          // Bottom Right Ellipse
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
          // Main Scrollable Content
          SafeArea(
            child: _isLoading
                ? Center(child: CircularProgressIndicator())
                : SingleChildScrollView(
              padding: EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Submitted Files',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  ..._fileNames.map((file) {
                    return CheckboxListTile(
                      title: Text(file),
                      value: _submittedFiles[file] ?? false,
                      onChanged: (value) {
                        setState(() {
                          _submittedFiles[file] = value ?? false;
                        });
                        _saveSubmissionData();
                      },
                    );
                  }).toList(),
                  SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: _verificationRequested ||
                        _submittedFiles.values.any((v) => !v)
                        ? null
                        : _requestVerification,
                    child: Text('Request Verification'),
                  ),
                  SizedBox(height: 10),
                  Text(
                    'Status Updates',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  ListTile(
                    title: Text('Verification Requested'),
                    trailing: _verificationRequested
                        ? Icon(Icons.check_circle, color: Colors.green)
                        : Icon(Icons.cancel, color: Colors.red),
                  ),
                  ListTile(
                    title: Text('Verified by Admin'),
                    trailing: _verifiedByAdmin
                        ? Icon(Icons.check_circle, color: Colors.green)
                        : Icon(Icons.cancel, color: Colors.red),
                  ),
                  ListTile(
                    title: Text('Ready for Collection'),
                    trailing: _readyForCollection
                        ? Icon(Icons.check_circle, color: Colors.green)
                        : Icon(Icons.cancel, color: Colors.red),
                  ),
                  ListTile(
                    title: Text('Collected by Student'),
                    trailing: _collectedByStudent
                        ? Icon(Icons.check_circle, color: Colors.green)
                        : Icon(Icons.cancel, color: Colors.red),
                  ),
                  if (_readyForCollection && !_collectedByStudent)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(height: 20),
                        Text(
                          'Verify Collected Files',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        ..._fileNames.map((file) {
                          return CheckboxListTile(
                            title: Text(file),
                            value: _collectedVerification[file] ?? false,
                            onChanged: (value) {
                              setState(() {
                                _collectedVerification[file] = value ?? false;
                              });
                            },
                          );
                        }).toList(),
                        SizedBox(height: 20),
                        ElevatedButton(
                          onPressed: _collectedVerification.values.any((v) => !v)
                              ? null
                              : _verifyCollection,
                          child: Text('Verify Collection'),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}