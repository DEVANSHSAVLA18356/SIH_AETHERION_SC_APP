import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart';
import 'custom_drawer.dart';
import 'login_screen.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class SubmissionsScreen extends StatefulWidget {
  final String sapId;
  final ValueNotifier<bool> isNavBarVisible;

  const SubmissionsScreen({super.key, required this.isNavBarVisible, required this.sapId});
  @override
  _SubmissionsScreenState createState() => _SubmissionsScreenState();
}

class _SubmissionsScreenState extends State<SubmissionsScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;
  //ValueNotifier<bool> _isNavBarVisible = ValueNotifier<bool>(true);
  List<Map<String, dynamic>> _allExperiments = [];
  List<Map<String, dynamic>> _previousExperiments = []; // 4To track new experiments
  StreamSubscription? _experimentSubscription; // For real-time listening

  // Initialize FlutterLocalNotificationsPlugin
  late FlutterLocalNotificationsPlugin _flutterLocalNotificationsPlugin;

  // Function to toggle the navbar visibility
  Future<void> logout() async {
    await FirebaseAuth.instance.signOut();
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (context) => LoginScreen()),
          (Route<dynamic> route) => false,
    );
  }

  void toggleNavBar(bool isVisible) {
    widget.isNavBarVisible.value = isVisible;
  }

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: Duration(seconds: 2),
    )..repeat(reverse: true);

    _animation = Tween<double>(begin: 0.9, end: 1.1).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );

    // Initialize local notifications
    _initializeNotifications();

    // Fetch initial experiments and set up real-time listener
    _setupExperimentListener();
  }

  // Initialize the local notifications plugin
  Future<void> _initializeNotifications() async {
    _flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();

    // Android initialization settings
    const AndroidInitializationSettings androidInitializationSettings =
    AndroidInitializationSettings('@mipmap/ic_launcher'); // Use your app icon

    // iOS initialization settings
    const DarwinInitializationSettings iosInitializationSettings =
    DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    // Combine settings for both platforms
    const InitializationSettings initializationSettings = InitializationSettings(
      android: androidInitializationSettings,
      iOS: iosInitializationSettings,
    );

    // Initialize the plugin
    await _flutterLocalNotificationsPlugin.initialize(initializationSettings);

    // Request permissions for iOS
    await _flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(
      alert: true,
      badge: true,
      sound: true,
    );

    // For Android 13+, request notification permission if needed
    if (Theme.of(context).platform == TargetPlatform.android) {
      await _flutterLocalNotificationsPlugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
    }
  }

  // Helper method to show a local notification
  Future<void> _showLocalNotification(String title, String body) async {
    const AndroidNotificationDetails androidNotificationDetails = AndroidNotificationDetails(
      'experiment_channel_id', // Channel ID
      'Experiment Uploads', // Channel name
      channelDescription: 'Notifications for experiment uploads',
      importance: Importance.max,
      priority: Priority.high,
      showWhen: true,
    );

    const DarwinNotificationDetails iosNotificationDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    const NotificationDetails notificationDetails = NotificationDetails(
      android: androidNotificationDetails,
      iOS: iosNotificationDetails,
    );

    await _flutterLocalNotificationsPlugin.show(
      0, // Notification ID (can be incremented for multiple notifications)
      title,
      body,
      notificationDetails,
    );
  }

  // Set up real-time listener for experiments
  void _setupExperimentListener() {
    _experimentSubscription = FirebaseFirestore.instance
        .collection('experiments')
        .doc(widget.sapId)
        .snapshots()
        .listen((DocumentSnapshot snapshot) {
      if (snapshot.exists) {
        Map<String, dynamic>? data = snapshot.data() as Map<String, dynamic>?;
        if (data != null && data['experiments'] is Map) {
          Map<String, dynamic> experimentsMap = data['experiments'];
          List<Map<String, dynamic>> currentExperiments = [];

          experimentsMap.forEach((subject, subjectData) {
            if (subjectData is List) {
              for (var experiment in subjectData) {
                if (experiment is Map<String, dynamic>) {
                  currentExperiments.add({
                    'subject': subject,
                    'created': experiment['created'] ?? '',
                    'description': experiment['description'] ?? 'No Description',
                    'dueDate': experiment['dueDate'] ?? 'N/A',
                    'fileURL': experiment['fileURL'] ?? '',
                    'name': experiment['name'] ?? 'Unnamed Experiment',
                    'uploaded': experiment['uploaded'] ?? false,
                  });
                }
              }
            }
          });

          // Detect new experiments by comparing with the previous list
          List<Map<String, dynamic>> newExperiments = currentExperiments
              .where((current) =>
          !_previousExperiments.any((prev) =>
          prev['name'] == current['name'] &&
              prev['subject'] == current['subject']))
              .toList();

          if (newExperiments.isNotEmpty) {
            for (var newExp in newExperiments) {
              _showLocalNotification(
                'New Experiment Available',
                'A new experiment "${newExp['name']}" for ${newExp['subject']} has been uploaded!',
              );
            }
          }

          // Update the previous experiments list and UI
          setState(() {
            _allExperiments = currentExperiments;
            _previousExperiments = List.from(currentExperiments);
          });
        }
      }
    }, onError: (error) {
      print("❌ Error listening to experiments: $error");
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _experimentSubscription?.cancel(); // Cancel the subscription to avoid memory leaks
    super.dispose();
  }

  Future<List<Map<String, dynamic>>> fetchExperiments() async {
    List<Map<String, dynamic>> experiments = [];

    try {
      DocumentSnapshot experimentDoc = await FirebaseFirestore.instance
          .collection('experiments')
          .doc(widget.sapId)
          .get();

      if (experimentDoc.exists) {
        Map<String, dynamic>? data = experimentDoc.data() as Map<String, dynamic>?;

        if (data != null && data['experiments'] is Map) {
          Map<String, dynamic> experimentsMap = data['experiments'];
          experimentsMap.forEach((subject, subjectData) {
            if (subjectData is List) {
              for (var experiment in subjectData) {
                if (experiment is Map<String, dynamic>) {
                  experiments.add({
                    'subject': subject,
                    'created': experiment['created'] ?? '',
                    'description': experiment['description'] ?? 'No Description',
                    'dueDate': experiment['dueDate'] ?? 'N/A',
                    'fileURL': experiment['fileURL'] ?? '',
                    'name': experiment['name'] ?? 'Unnamed Experiment',
                    'uploaded': experiment['uploaded'] ?? false,
                  });
                }
              }
            }
          });
        } else {
          print("❌ No 'experiments' map found for SAP ID: ${widget.sapId}");
        }
      } else {
        print("❌ No experiments document found for SAP ID: ${widget.sapId}");
      }
    } catch (e) {
      print("❌ Error fetching experiments: $e");
    }

    return experiments;
  }

  Future<void> _submitExperimentForm() async {
    String? selectedExperimentName;
    String? selectedSubject;
    PlatformFile? pickedFile;

    await showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(builder: (context, setState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Text("Submit Experiment"),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<Map<String, dynamic>>(
                  hint: Text("Select Experiment"),
                  items: _allExperiments.map((experiment) {
                    return DropdownMenuItem<Map<String, dynamic>>(
                      value: experiment,
                      child: Text("${experiment['subject']} - ${experiment['name']}"),
                    );
                  }).toList(),
                  onChanged: (value) {
                    setState(() {
                      selectedExperimentName = value?['name'];
                      selectedSubject = value?['subject'];
                    });
                  },
                ),
                SizedBox(height: 10),
                ElevatedButton(
                  onPressed: () async {
                    FilePickerResult? result = await FilePicker.platform.pickFiles();
                    if (result != null) {
                      setState(() {
                        pickedFile = result.files.first;
                      });
                    }
                  },
                  child: Text(pickedFile != null
                      ? "File Selected: ${pickedFile!.name}"
                      : "Choose File"),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text("Cancel"),
              ),
              ElevatedButton(
                onPressed: () async {
                  if (selectedExperimentName != null && selectedSubject != null && pickedFile != null) {
                    DocumentReference docRef = FirebaseFirestore.instance
                        .collection('experiments')
                        .doc(widget.sapId);

                    DocumentSnapshot doc = await docRef.get();
                    Map<String, dynamic> experimentData = doc.data() as Map<String, dynamic> ?? {};
                    if (experimentData['experiments'] is Map &&
                        experimentData['experiments'][selectedSubject] is List) {
                      List<dynamic> experimentList = experimentData['experiments'][selectedSubject];
                      for (var experiment in experimentList) {
                        if (experiment is Map<String, dynamic> && experiment['name'] == selectedExperimentName) {
                          experiment['uploaded'] = true;
                          experiment['fileURL'] = ''; // Placeholder; replace with actual file URL logic
                          await docRef.update({
                            'experiments': {
                              ...experimentData['experiments'],
                              selectedSubject: experimentList
                            }
                          });
                          break;
                        }
                      }
                    }

                    Navigator.of(context).pop();
                    setState(() {});
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text("Experiment submitted successfully.")),
                    );
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text("Please select an experiment and choose a file")),
                    );
                  }
                },
                child: Text("Submit"),
              ),
            ],
          );
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("Submissions", style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
        backgroundColor: Color(0x88BFEDFF),
        leading: Builder(
          builder: (context) => IconButton(
            icon: Icon(Icons.menu, color: Colors.black),
            onPressed: () => Scaffold.of(context).openDrawer(),
          ),
        ),
      ),
      drawer: CustomDrawer(
        onDrawerOpen: () => setState(() => widget.isNavBarVisible.value = false),
        onDrawerClose: () => setState(() => widget.isNavBarVisible.value = true),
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
        sapId: widget.sapId ?? '',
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
          Positioned.fill(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: fetchExperiments(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(child: Text("Error loading experiments: ${snapshot.error}"));
                }
                if (!snapshot.hasData || snapshot.data!.isEmpty) {
                  return Center(child: Text("No experiments available"));
                }

                List<Map<String, dynamic>> experiments = snapshot.data!;
                _allExperiments = snapshot.data!;
                return ListView.builder(
                  padding: EdgeInsets.symmetric(horizontal: 20, vertical: 20),
                  itemCount: experiments.length,
                  itemBuilder: (context, index) {
                    var experiment = experiments[index];
                    return Card(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                      elevation: 5,
                      margin: EdgeInsets.only(bottom: 20),
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Colors.blueAccent, Colors.lightBlueAccent],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                experiment['subject'] ?? 'No Subject',
                                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                              ),
                              SizedBox(height: 5),
                              Text(
                                experiment['description'] ?? 'No Description',
                                style: TextStyle(color: Colors.white70),
                              ),
                              SizedBox(height: 5),
                              Text(
                                "Due: ${experiment['dueDate'] ?? 'N/A'}",
                                style: TextStyle(fontSize: 14, color: Colors.yellowAccent),
                              ),
                              SizedBox(height: 10),
                              GestureDetector(
                                onTap: () async {
                                  String? url = experiment['fileURL'];
                                  if (url == null || url.isEmpty) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text("File URL is missing")),
                                    );
                                    return;
                                  }

                                  final uri = Uri.parse(url);
                                  if (!await canLaunchUrl(uri)) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text("Invalid or expired URL. Please contact support.")),
                                    );
                                    print("Failed to launch URL: $url");
                                    return;
                                  }

                                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                                },
                                child: Container(
                                  padding: EdgeInsets.symmetric(vertical: 10),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.2),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    "Download File",
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      decoration: TextDecoration.underline,
                                    ),
                                  ),
                                ),
                              ),
                              if (experiment['uploaded'] == true)
                                Padding(
                                  padding: const EdgeInsets.only(top: 10),
                                  child: Text(
                                    "Submitted",
                                    style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: ValueListenableBuilder<bool>(
        valueListenable: widget.isNavBarVisible,
        builder: (context, isVisible, child) {
          return isVisible
              ? FloatingActionButton(
            onPressed: _submitExperimentForm,
            backgroundColor: Colors.white,
            shape: CircleBorder(),
            child: Icon(Icons.add, size: 34, weight: 800),
          )
              : SizedBox.shrink();
        },
      ),
    );
  }
}