import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Admin screen to help set up test data for Google OAuth
class AdminDataSetupScreen extends StatefulWidget {
  const AdminDataSetupScreen({super.key});

  @override
  State<AdminDataSetupScreen> createState() => _AdminDataSetupScreenState();
}

class _AdminDataSetupScreenState extends State<AdminDataSetupScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  
  String? _userEmail;
  List<Map<String, dynamic>> _students = [];
  bool _loading = true;
  String _statusMessage = '';

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _statusMessage = '';
    });

    try {
      final user = _auth.currentUser;
      if (user != null) {
        _userEmail = user.email;
        
        // Load all students from Firestore
        final snapshot = await _firestore.collection('students').get();
        _students = snapshot.docs.map((doc) {
          return {
            'id': doc.id,
            'data': doc.data(),
          };
        }).toList();
      }
    } catch (e) {
      setState(() {
        _statusMessage = 'Error loading data: $e';
      });
    } finally {
      setState(() {
        _loading = false;
      });
    }
  }

  Future<void> _addParentEmailToStudent(String studentId) async {
    if (_userEmail == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No user email found')),
      );
      return;
    }

    try {
      await _firestore.collection('students').doc(studentId).update({
        'parentEmail': _userEmail,
      });

      setState(() {
        _statusMessage = 'Added parentEmail to student $studentId';
      });
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Successfully added your email to student')),
      );

      // Reload data
      await _loadData();
    } catch (e) {
      setState(() {
        _statusMessage = 'Error: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Data Setup Helper'),
        backgroundColor: Colors.blue,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // User Email Card
                  Card(
                    color: Colors.blue.shade50,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Your Google Account Email:',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: SelectableText(
                                  _userEmail ?? 'Not signed in',
                                  style: const TextStyle(
                                    fontSize: 18,
                                    color: Colors.blue,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.copy),
                                onPressed: () {
                                  if (_userEmail != null) {
                                    Clipboard.setData(
                                        ClipboardData(text: _userEmail!));
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                          content: Text('Email copied!')),
                                    );
                                  }
                                },
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Instructions
                  const Text(
                    'Instructions:',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    '1. Find a student below that you want to link to your account\n'
                    '2. Tap "Add My Email" to link that student to your Google account\n'
                    '3. Go back to the app and you should see the student data',
                    style: TextStyle(fontSize: 14),
                  ),
                  const SizedBox(height: 24),

                  // Status Message
                  if (_statusMessage.isNotEmpty)
                    Card(
                      color: Colors.green.shade50,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(_statusMessage),
                      ),
                    ),
                  const SizedBox(height: 16),

                  // Students List
                  const Text(
                    'Students in Database:',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                  const SizedBox(height: 12),

                  if (_students.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          'No students found in database.\nPlease add students in Firebase Console first.',
                          style: TextStyle(color: Colors.red),
                        ),
                      ),
                    )
                  else
                    ..._students.map((student) {
                      final data = student['data'] as Map<String, dynamic>;
                      final id = student['id'] as String;
                      final hasParentEmail = data.containsKey('parentEmail');
                      final parentEmail = data['parentEmail'] as String?;
                      final isLinkedToMe = parentEmail == _userEmail;

                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Student ID: $id',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text('Name: ${data['name'] ?? 'N/A'}'),
                                        Text(
                                            'Grade: ${data['grade'] ?? 'N/A'}'),
                                        Text(
                                            'Section: ${data['section'] ?? 'N/A'}'),
                                        if (hasParentEmail)
                                          Padding(
                                            padding:
                                                const EdgeInsets.only(top: 4),
                                            child: Text(
                                              'Parent Email: $parentEmail',
                                              style: TextStyle(
                                                color: isLinkedToMe
                                                    ? Colors.green
                                                    : Colors.orange,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  if (isLinkedToMe)
                                    const Chip(
                                      label: Text('Linked'),
                                      backgroundColor: Colors.green,
                                      labelStyle: TextStyle(color: Colors.white),
                                    )
                                  else
                                    ElevatedButton(
                                      onPressed: () =>
                                          _addParentEmailToStudent(id),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.blue,
                                      ),
                                      child: const Text(
                                        'Add My Email',
                                        style: TextStyle(color: Colors.white),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),

                  const SizedBox(height: 24),

                  // Refresh Button
                  Center(
                    child: ElevatedButton.icon(
                      onPressed: _loadData,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Refresh Data'),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 12,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
