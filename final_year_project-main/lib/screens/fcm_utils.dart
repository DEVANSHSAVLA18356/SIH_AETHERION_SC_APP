import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

Future<void> saveFCMTokenToFirestore() async {
  try {
    final user = FirebaseAuth.instance.currentUser;
    final fcmToken = await FirebaseMessaging.instance.getToken();

    if (user == null) {
      print('No authenticated user found');
      return;
    }

    if (fcmToken == null) {
      print('Failed to retrieve FCM token');
      return;
    }

    // Step 1: Get the user's sapId and role
    final userInfo = await getUserSapIdAndRole(user);
    final sapId = userInfo['sapId'];
    final role = userInfo['role'];
    final docId = userInfo['docId'];

    print('Retrieved sapId: $sapId, role: $role, docId: $docId');

    // Step 2: Reference the user's document
    final userDocRef = FirebaseFirestore.instance.collection(role!).doc(docId);

    final userDoc = await userDocRef.get();

    // Step 3: Create or update the document
    if (!userDoc.exists) {
      await userDocRef.set({
        'sapId': sapId,
        'fcmToken': fcmToken,
        'createdAt': FieldValue.serverTimestamp(),
        if (role == 'parents') 'email': user.email, // Include email for parents
        if (role == 'students') 'uid': user.uid, // Include uid for students
      });
      print('Created new document for user in $role collection');
    } else {
      await userDocRef.update({
        'fcmToken': fcmToken,
      });
      print('Updated FCM token for user in $role collection');
    }
  } catch (e) {
    print('Error saving FCM token: $e');
  }
}

// Fetch sapId and role for the current user (student or parent)
Future<Map<String, String>> getUserSapIdAndRole(User user) async {
  // Check if the user is a student (query by uid)
  final studentQuery = await FirebaseFirestore.instance
      .collection('students')
      .where('uid', isEqualTo: user.uid)
      .limit(1)
      .get();

  if (studentQuery.docs.isNotEmpty) {
    final doc = studentQuery.docs.first;
    final sapId = doc['sapId'] as String? ?? '';
    if (sapId.isNotEmpty) {
      print('Found student with sapId: $sapId');
      return {
        'sapId': sapId,
        'role': 'students',
        'docId': doc.id,
      };
    }
    throw Exception('sapId field is empty for student');
  }

  // Check if the user is a parent (query by email)
  final parentQuery = await FirebaseFirestore.instance
      .collection('parents')
      .where('email', isEqualTo: user.email)
      .limit(1)
      .get();

  if (parentQuery.docs.isNotEmpty) {
    final doc = parentQuery.docs.first;
    final sapId = doc['sapId'] as String? ?? '';
    if (sapId.isNotEmpty) {
      print('Found parent with sapId: $sapId');
      return {
        'sapId': sapId,
        'role': 'parents',
        'docId': doc.id,
      };
    }
    throw Exception('sapId field is empty for parent');
  }

  throw Exception('User role not found for UID: ${user.uid}, Email: ${user.email}');
}
