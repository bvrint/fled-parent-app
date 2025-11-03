import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

// Script to add real student data linked to your phone number
void main() async {
  print('🚀 Adding student data to Firestore...');
  
  try {
    // Initialize Firebase with your project
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: 'AIzaSyBvgrlGIAyZwXqK7ErIW5heJjPes-8yVPs',
        appId: '1:788493358840:web:714c48b4f9c7992be4cd0d',
        messagingSenderId: '788493358840',
        projectId: 'fledd-2e273',
        authDomain: 'fledd-2e273.firebaseapp.com',
        storageBucket: 'fledd-2e273.firebasestorage.app',
      ),
    );

    print('✓ Connected to Firebase project: fledd-2e273');

    final firestore = FirebaseFirestore.instance;
    
    // Add your phone number here - replace with the number you're testing with
    String yourPhoneNumber = '+639123456789'; // Change this to your actual number
    String parentName = 'Test Parent'; // Change this to your actual name
    
    print('📱 Adding data for phone: $yourPhoneNumber');
    print('👤 Parent name: $parentName');
    
    // Create student data linked to your phone number
    await addStudentData(firestore, yourPhoneNumber, parentName);
    
    print('✅ Successfully added student data!');
    print('📱 Phone number: $yourPhoneNumber');
    print('👨‍👩‍👧‍👦 Students linked to your number');
    print('🎓 Now you can login and see real data!');
    
    exit(0);
  } catch (e) {
    print('❌ Error: $e');
    exit(1);
  }
}

Future<void> addStudentData(FirebaseFirestore firestore, String parentPhone, String parentName) async {
  print('📝 Creating students for phone: $parentPhone');
  
  // Student 1: Elementary student
  await firestore.collection('students').add({
    'studentId': 'STU001',
    'firstName': 'Juan Carlos',
    'lastName': 'Dela Cruz',
    'grade': 'Grade 4',
    'section': 'Mango',
    'studentNumber': '2024-001',
    'parentPhone': parentPhone,
    'parentName': parentName,
    'parentEmail': 'parent@email.com',
    'schoolYear': '2024-2025',
    'status': 'active',
    'createdAt': FieldValue.serverTimestamp(),
  });
  
  // Student 2: Another child
  await firestore.collection('students').add({
    'studentId': 'STU002', 
    'firstName': 'Maria Isabel',
    'lastName': 'Dela Cruz',
    'grade': 'Grade 2',
    'section': 'Apple',
    'studentNumber': '2024-002',
    'parentPhone': parentPhone,
    'parentName': parentName,
    'parentEmail': 'parent@email.com',
    'schoolYear': '2024-2025',
    'status': 'active',
    'createdAt': FieldValue.serverTimestamp(),
  });
  
  print('✓ Added 2 students linked to $parentPhone');
  
  // Add some sample attendance data
  await addSampleAttendance(firestore);
  
  // Add some sample tasks
  await addSampleTasks(firestore);
  
  print('✓ Added sample attendance and tasks');
}

Future<void> addSampleAttendance(FirebaseFirestore firestore) async {
  final today = DateTime.now();
  
  await firestore.collection('attendance_sessions').add({
    'date': Timestamp.fromDate(today),
    'sessionType': 'morning',
    'status': 'open',
    'grade': 'Grade 4',
    'section': 'Mango',
    'createdAt': FieldValue.serverTimestamp(),
  });
  
  await firestore.collection('attendance').add({
    'studentId': 'STU001',
    'sessionId': 'session_001',
    'status': 'present',
    'timestamp': FieldValue.serverTimestamp(),
    'remarks': '',
  });
}

Future<void> addSampleTasks(FirebaseFirestore firestore) async {
  await firestore.collection('tasks').add({
    'title': 'Math Homework - Addition',
    'description': 'Complete pages 15-17 in your math workbook',
    'subject': 'Mathematics',
    'grade': 'Grade 4',
    'section': 'Mango',
    'dueDate': Timestamp.fromDate(DateTime.now().add(Duration(days: 3))),
    'assignedDate': FieldValue.serverTimestamp(),
    'status': 'active',
    'studentId': 'STU001',
  });
  
  await firestore.collection('tasks').add({
    'title': 'Reading Assignment',
    'description': 'Read Chapter 3 of "Ang Alamat ng Pinya"',
    'subject': 'Filipino',
    'grade': 'Grade 2', 
    'section': 'Apple',
    'dueDate': Timestamp.fromDate(DateTime.now().add(Duration(days: 2))),
    'assignedDate': FieldValue.serverTimestamp(),
    'status': 'active',
    'studentId': 'STU002',
  });
}