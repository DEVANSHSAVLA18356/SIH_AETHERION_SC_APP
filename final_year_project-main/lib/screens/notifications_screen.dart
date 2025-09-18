import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationScreen extends StatefulWidget {
  final String sapId; // Added sapId as a required parameter

  const NotificationScreen({Key? key, required this.sapId}) : super(key: key);

  @override
  _NotificationScreenState createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> with SingleTickerProviderStateMixin {
  final User? user = FirebaseAuth.instance.currentUser;
  late AnimationController _controller;
  late Animation<double> _animation;

  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
  FlutterLocalNotificationsPlugin();
  Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
    print("Handling a background message: ${message.messageId}");
  }

  @override
  void initState() {
    super.initState();

    // Initialize animation controller
    _controller = AnimationController(
      duration: Duration(seconds: 2),
      vsync: this,
      lowerBound: 0.5,
      upperBound: 1.0,
    )..repeat(reverse: true);

    _animation = CurvedAnimation(parent: _controller, curve: Curves.easeInOut);
    _setupNotifications();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _setupNotifications() async {
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

    const AndroidInitializationSettings initializationSettingsAndroid =
    AndroidInitializationSettings('@mipmap/ic_launcher');

    const InitializationSettings initializationSettings = InitializationSettings(
      android: initializationSettingsAndroid,
    );

    await flutterLocalNotificationsPlugin.initialize(initializationSettings);

    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      RemoteNotification? notification = message.notification;
      AndroidNotification? android = message.notification?.android;

      if (notification != null && android != null) {
        flutterLocalNotificationsPlugin.show(
          notification.hashCode,
          notification.title,
          notification.body,
          NotificationDetails(
            android: AndroidNotificationDetails(
              'assignment_channel',
              'Assignment Notifications',
              channelDescription: 'Notify on new assignment uploads',
              importance: Importance.max,
              priority: Priority.high,
              color: Colors.blue,
            ),
          ),
        );
      }
    });
  }

  /// Function to check if a date is tomorrow
  bool isDueTomorrow(String? dueDate) {
    if (dueDate == null || dueDate.isEmpty) return false;

    try {
      DateTime assignmentDueDate = DateTime.parse(dueDate);
      DateTime now = DateTime.now();
      DateTime tomorrow = now.add(Duration(days: 1));

      return assignmentDueDate.year == tomorrow.year &&
          assignmentDueDate.month == tomorrow.month &&
          assignmentDueDate.day == tomorrow.day;
    } catch (e) {
      print("Error parsing dueDate: $e");
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text("Notifications"),
        backgroundColor: Color(0x88BFEDFF),
      ),
      body: Stack(
        children: [
          // Background Animations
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
            bottom: -120,
            right: -180,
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

          // Fetch Experiments Due Tomorrow
          StreamBuilder<DocumentSnapshot>(
            stream: FirebaseFirestore.instance
                .collection('experiments')
                .doc(widget.sapId) // Use widget.sapId instead of user?.uid
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return Center(child: CircularProgressIndicator());
              }

              if (snapshot.hasError) {
                return Center(child: Text("Error fetching notifications: ${snapshot.error}"));
              }

              if (!snapshot.hasData || !snapshot.data!.exists) {
                return Center(child: Text("No experiments found"));
              }

              List<Map<String, dynamic>> dueTomorrowExperiments = [];

              var data = snapshot.data!.data() as Map<String, dynamic>?;
              if (data != null && data['experiments'] is Map) {
                Map<String, dynamic> experimentsMap = data['experiments'];
                experimentsMap.forEach((subject, subjectData) {
                  if (subjectData is List) {
                    for (var experiment in subjectData) {
                      if (experiment is Map<String, dynamic> && experiment.containsKey('dueDate')) {
                        if (isDueTomorrow(experiment['dueDate'])) {
                          dueTomorrowExperiments.add({
                            "subject": subject, // Subject name (e.g., "ANA", "CLD")
                            "experimentNo": experiment['name'], // e.g., "EXP_5"
                            "dueDate": experiment['dueDate'],
                          });
                        }
                      }
                    }
                  }
                });
              }

              if (dueTomorrowExperiments.isEmpty) {
                return Center(child: Text("No upcoming due dates"));
              }

              return ListView.builder(
                itemCount: dueTomorrowExperiments.length,
                itemBuilder: (context, index) {
                  var experiment = dueTomorrowExperiments[index];

                  return Card(
                    margin: EdgeInsets.symmetric(horizontal: 15, vertical: 8),
                    color: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: ListTile(
                      title: Text(
                        "Assignment Due Tomorrow!",
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.red),
                      ),
                      subtitle: Text(
                        "${experiment['subject']} - ${experiment['experimentNo']}\nDue Date: ${experiment['dueDate']}",
                      ),
                      trailing: Icon(Icons.warning, color: Colors.orange),
                    ),
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }
}