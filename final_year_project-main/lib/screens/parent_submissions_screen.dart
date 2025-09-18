import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:myapp/screens/parent_custom_drawer.dart';
import 'login_screen.dart';

class ParentSubmissionsScreen extends StatefulWidget {
  final String sapId;
  final String stuSapId; // Ignored since we're fetching from Firestore
  const ParentSubmissionsScreen({super.key, required this.sapId, required this.stuSapId});

  @override
  _ParentSubmissionsScreenState createState() => _ParentSubmissionsScreenState();
}

class _ParentSubmissionsScreenState extends State<ParentSubmissionsScreen> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;
  ValueNotifier<bool> _isNavBarVisible = ValueNotifier<bool>(true);
  String? fetchedStuSapId;

  void toggleNavBar(bool isVisible) {
    _isNavBarVisible.value = isVisible;
  }

  Future<void> fetchStuSapId() async {
    try {
      DocumentSnapshot parentDoc = await FirebaseFirestore.instance
          .collection('parents')
          .doc(widget.sapId)
          .get();

      if (!parentDoc.exists) {
        print("❌ No parent record found for sapId: ${widget.sapId}");
        return;
      }

      Map<String, dynamic>? data = parentDoc.data() as Map<String, dynamic>?;
      if (data == null || !data.containsKey('stuSapId')) {
        print("❌ No stuSapId found for parent sapId: ${widget.sapId}");
        return;
      }

      fetchedStuSapId = data['stuSapId'] as String?;
      print("✅ Fetched stuSapId: $fetchedStuSapId");
    } catch (e) {
      print("❌ Error fetching stuSapId: $e");
    }
  }

  Future<List<Map<String, dynamic>>> fetchExperiments() async {
    List<Map<String, dynamic>> experiments = [];

    if (fetchedStuSapId == null) {
      print("❌ Cannot fetch experiments: stuSapId is null");
      return experiments;
    }

    DocumentSnapshot docSnapshot = await FirebaseFirestore.instance
        .collection('experiments')
        .doc(fetchedStuSapId)
        .get();

    if (!docSnapshot.exists) {
      print("❌ No experiments found for stuSapId: $fetchedStuSapId");
      return experiments;
    }

    Map<String, dynamic>? data = docSnapshot.data() as Map<String, dynamic>?;
    if (data == null || !data.containsKey('experiments')) {
      print("❌ No experiments map found for stuSapId: $fetchedStuSapId");
      return experiments;
    }

    // Access the nested 'experiments' map
    Map<String, dynamic> experimentsMap = data['experiments'] as Map<String, dynamic>;

    experimentsMap.forEach((subject, experimentList) {
      if (experimentList is List<dynamic>) {
        for (var exp in experimentList) {
          if (exp is Map<String, dynamic>) {
            experiments.add({
              'type': 'Experiment',
              'subject': subject,
              'name': exp['name'] ?? 'Unnamed Experiment',
              'description': exp['description'] ?? 'No description',
              'dueDate': exp['dueDate'] ?? 'N/A',
              'uploaded': exp['uploaded'] == true,
              'created': exp['created'] is Timestamp ? (exp['created'] as Timestamp).toDate() : null,
              'fileURL': exp['fileURL'] ?? '',
            });
          }
        }
      }
    });

    experiments.sort((a, b) {
      String dueDateA = a['dueDate'] ?? '9999-12-31';
      String dueDateB = b['dueDate'] ?? '9999-12-31';
      return dueDateA.compareTo(dueDateB);
    });

    return experiments;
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

    fetchStuSapId();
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
        title: Text("Submissions", style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
        backgroundColor: Color(0x88C8BFFF),
        iconTheme: IconThemeData(color: Colors.black),
      ),
      drawer: ParentCustomDrawer(
        onDrawerOpen: () {
          setState(() {
            _isNavBarVisible.value = false;
          });
        },
        onDrawerClose: () {
          setState(() {
            _isNavBarVisible.value = true;
          });
        },
        onLogout: () {
          toggleNavBar(false);
          Future.delayed(Duration(milliseconds: 200), () {
            Navigator.of(context).pushAndRemoveUntil(
              MaterialPageRoute(builder: (context) => LoginScreen()),
                  (Route<dynamic> route) => false,
            );
          });
        },
        sapId: widget.sapId ?? '',
        stuSapId: fetchedStuSapId ?? '',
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
          FutureBuilder<List<Map<String, dynamic>>>(
            future: fetchStuSapId().then((_) => fetchExperiments()),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return Center(child: CircularProgressIndicator());
              }

              if (snapshot.hasError) {
                return Center(child: Text("Error loading experiments"));
              }

              var experiments = snapshot.data ?? [];

              if (experiments.isEmpty) {
                return Center(child: Text("No experiments found."));
              }

              return ListView.builder(
                padding: EdgeInsets.all(20),
                itemCount: experiments.length,
                itemBuilder: (context, index) {
                  var item = experiments[index];
                  return Card(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                    elevation: 5,
                    margin: EdgeInsets.only(bottom: 20),
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: item['uploaded']
                              ? [Colors.green, Colors.lightGreen]
                              : [Colors.redAccent, Colors.red],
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
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  item['subject'] ?? 'No Subject',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                                Container(
                                  padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.2),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    item['type'] ?? 'Unknown',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: 6),
                            Text(
                              item['name'] ?? 'Unnamed Experiment',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                            SizedBox(height: 6),
                            Text(
                              item['description'] ?? 'No Description',
                              style: TextStyle(color: Colors.white70),
                            ),
                            SizedBox(height: 6),
                            Text(
                              "Due Date: ${item['dueDate']}",
                              style: TextStyle(color: Colors.white, fontSize: 14),
                            ),
                            if (item['created'] != null) ...[
                              SizedBox(height: 6),
                              Text(
                                "Created: ${item['created'].toString()}",
                                style: TextStyle(color: Colors.white, fontSize: 14),
                              ),
                            ],

                            SizedBox(height: 10),
                            Row(
                              children: [
                                Icon(
                                  item['uploaded'] ? Icons.check_circle : Icons.cancel,
                                  color: Colors.white,
                                ),
                                SizedBox(width: 8),
                                Text(
                                  item['uploaded'] ? "Uploaded" : "Not Uploaded",
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                              ],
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
        ],
      ),
    );
  }
}