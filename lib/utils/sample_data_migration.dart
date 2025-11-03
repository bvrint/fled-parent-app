import 'package:cloud_firestore/cloud_firestore.dart';

// Sample data migration script for FLED Parent App
// Run this to populate Firebase emulator with test data

class SampleDataMigration {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  static Future<void> migrateAllSampleData() async {
    print('🚀 Starting FLED sample data migration...');
    
    try {
      // 1. Create sample students
      await _createSampleStudents();
      
      // 2. Create sample attendance sessions
      await _createSampleAttendance();
      
      // 3. Create sample tasks/grades
      await _createSampleTasks();
      
      // 4. Create sample messages
      await _createSampleMessages();
      
      // 5. Create sample sections
      await _createSampleSections();
      
      print('✅ Sample data migration completed successfully!');
      print('📱 You can now test the app with real Firestore data');
      print('🌐 Open Firestore Emulator UI: http://localhost:4000');
      
    } catch (e) {
      print('❌ Migration failed: $e');
    }
  }

  static Future<void> _createSampleStudents() async {
    print('👥 Creating sample students...');
    
    final students = [
      {
        'id': 'student_1',
        'name': 'John Santos',
        'grade': 'Grade 3',
        'section': 'section_3a',
        'teacherName': 'Ms. Johnson',
        'parentPhone': '+63912345678',
        'profileImageUrl': '',
        'currentStatus': 'present',
        'enrollmentDate': '2024-06-01',
        'studentNumber': 'STU-2024-001',
        'birthDate': '2017-03-15',
        'address': '123 Main St, Manila',
        'parentName': 'Maria Santos',
        'parentEmail': 'maria.santos@email.com',
        'emergencyContact': '+63987654321',
        'createdAt': FieldValue.serverTimestamp(),
      },
      {
        'id': 'student_2',
        'name': 'Sarah Santos',
        'grade': 'Grade 5',
        'section': 'section_5b',
        'teacherName': 'Mr. Smith',
        'parentPhone': '+63912345678',
        'profileImageUrl': '',
        'currentStatus': 'absent',
        'enrollmentDate': '2022-06-01',
        'studentNumber': 'STU-2022-042',
        'birthDate': '2015-08-20',
        'address': '123 Main St, Manila',
        'parentName': 'Maria Santos',
        'parentEmail': 'maria.santos@email.com',
        'emergencyContact': '+63987654321',
        'createdAt': FieldValue.serverTimestamp(),
      },
    ];

    for (var student in students) {
      await _firestore.collection('students').doc(student['id'] as String).set(student);
    }
    
    print('✅ Created ${students.length} sample students');
  }

  static Future<void> _createSampleAttendance() async {
    print('📅 Creating sample attendance sessions...');
    
    final attendanceSessions = [
      // John's attendance
      {
        'studentId': 'student_1',
        'date': '2024-10-04',
        'status': 'present',
        'timeIn': '07:30',
        'timeOut': '15:00',
        'notes': 'On time arrival',
        'teacherId': 'teacher_johnson',
        'createdAt': FieldValue.serverTimestamp(),
      },
      {
        'studentId': 'student_1',
        'date': '2024-10-03',
        'status': 'late',
        'timeIn': '08:15',
        'timeOut': '15:00',
        'notes': 'Traffic delay',
        'teacherId': 'teacher_johnson',
        'createdAt': FieldValue.serverTimestamp(),
      },
      {
        'studentId': 'student_1',
        'date': '2024-10-02',
        'status': 'present',
        'timeIn': '07:25',
        'timeOut': '15:00',
        'notes': '',
        'teacherId': 'teacher_johnson',
        'createdAt': FieldValue.serverTimestamp(),
      },
      // Sarah's attendance
      {
        'studentId': 'student_2',
        'date': '2024-10-04',
        'status': 'absent',
        'timeIn': '',
        'timeOut': '',
        'notes': 'Sick leave',
        'teacherId': 'teacher_smith',
        'createdAt': FieldValue.serverTimestamp(),
      },
      {
        'studentId': 'student_2',
        'date': '2024-10-03',
        'status': 'present',
        'timeIn': '07:20',
        'timeOut': '15:00',
        'notes': 'Perfect attendance',
        'teacherId': 'teacher_smith',
        'createdAt': FieldValue.serverTimestamp(),
      },
    ];

    for (var attendance in attendanceSessions) {
      await _firestore.collection('attendanceSessions').add(attendance);
    }
    
    print('✅ Created ${attendanceSessions.length} attendance records');
  }

  static Future<void> _createSampleTasks() async {
    print('📝 Creating sample tasks and grades...');
    
    final tasks = [
      // John's tasks (Grade 3)
      {
        'studentId': 'student_1',
        'subject': 'Mathematics',
        'title': 'Addition and Subtraction Quiz',
        'score': 85,
        'maxScore': 100,
        'type': 'quiz',
        'date': '2024-10-01',
        'quarter': 'Q1',
        'teacherName': 'Ms. Johnson',
        'teacherId': 'teacher_johnson',
        'remarks': 'Good job! Keep practicing.',
        'gradeLevel': 'Grade 3',
        'createdAt': FieldValue.serverTimestamp(),
      },
      {
        'studentId': 'student_1',
        'subject': 'English',
        'title': 'Reading Comprehension',
        'score': 92,
        'maxScore': 100,
        'type': 'assignment',
        'date': '2024-10-02',
        'quarter': 'Q1',
        'teacherName': 'Ms. Johnson',
        'teacherId': 'teacher_johnson',
        'remarks': 'Excellent work!',
        'gradeLevel': 'Grade 3',
        'createdAt': FieldValue.serverTimestamp(),
      },
      {
        'studentId': 'student_1',
        'subject': 'Science',
        'title': 'Plants and Animals',
        'score': 88,
        'maxScore': 100,
        'type': 'assignment',
        'date': '2024-09-28',
        'quarter': 'Q1',
        'teacherName': 'Ms. Johnson',
        'teacherId': 'teacher_johnson',
        'remarks': 'Shows good understanding',
        'gradeLevel': 'Grade 3',
        'createdAt': FieldValue.serverTimestamp(),
      },
      // Sarah's tasks (Grade 5)
      {
        'studentId': 'student_2',
        'subject': 'Mathematics',
        'title': 'Fractions and Decimals Quiz',
        'score': 95,
        'maxScore': 100,
        'type': 'quiz',
        'date': '2024-10-02',
        'quarter': 'Q1',
        'teacherName': 'Mr. Smith',
        'teacherId': 'teacher_smith',
        'remarks': 'Outstanding performance!',
        'gradeLevel': 'Grade 5',
        'createdAt': FieldValue.serverTimestamp(),
      },
      {
        'studentId': 'student_2',
        'subject': 'Science',
        'title': 'Solar System Project',
        'score': 88,
        'maxScore': 100,
        'type': 'project',
        'date': '2024-09-30',
        'quarter': 'Q1',
        'teacherName': 'Mr. Smith',
        'teacherId': 'teacher_smith',
        'remarks': 'Creative presentation',
        'gradeLevel': 'Grade 5',
        'createdAt': FieldValue.serverTimestamp(),
      },
      {
        'studentId': 'student_2',
        'subject': 'Filipino',
        'title': 'Tula Writing',
        'score': 90,
        'maxScore': 100,
        'type': 'assignment',
        'date': '2024-09-27',
        'quarter': 'Q1',
        'teacherName': 'Mr. Smith',
        'teacherId': 'teacher_smith',
        'remarks': 'Beautiful poetry',
        'gradeLevel': 'Grade 5',
        'createdAt': FieldValue.serverTimestamp(),
      },
    ];

    for (var task in tasks) {
      await _firestore.collection('tasks').add(task);
    }
    
    print('✅ Created ${tasks.length} tasks and grades');
  }

  static Future<void> _createSampleMessages() async {
    print('💬 Creating sample messages...');
    
    final messages = [
      {
        'studentId': 'student_1',
        'senderName': 'Ms. Johnson',
        'senderRole': 'teacher',
        'senderId': 'teacher_johnson',
        'content': 'John did excellent work on his math quiz today. He shows great improvement in problem-solving skills.',
        'subject': 'Math Quiz Performance',
        'date': '2024-10-03',
        'time': '14:30',
        'timestamp': FieldValue.serverTimestamp(),
        'isRead': false,
        'readBy': [],
        'priority': 'normal',
        'messageType': 'academic',
        'attachment': null,
      },
      {
        'studentId': 'student_1',
        'senderName': 'Ms. Johnson',
        'senderRole': 'teacher',
        'senderId': 'teacher_johnson',
        'content': 'Please remind John to bring his science textbook tomorrow for our plant lesson.',
        'subject': 'Science Textbook Reminder',
        'date': '2024-10-02',
        'time': '15:15',
        'timestamp': FieldValue.serverTimestamp(),
        'isRead': true,
        'readBy': ['+63912345678'],
        'priority': 'normal',
        'messageType': 'reminder',
        'attachment': null,
      },
      {
        'studentId': 'student_1',
        'senderName': 'School Admin',
        'senderRole': 'admin',
        'senderId': 'admin_001',
        'content': 'Parent-Teacher Conference is scheduled for October 15, 2024. Please confirm your attendance.',
        'subject': 'Parent-Teacher Conference',
        'date': '2024-10-01',
        'time': '10:00',
        'timestamp': FieldValue.serverTimestamp(),
        'isRead': false,
        'readBy': [],
        'priority': 'high',
        'messageType': 'announcement',
        'attachment': null,
      },
      {
        'studentId': 'student_2',
        'senderName': 'Mr. Smith',
        'senderRole': 'teacher',
        'senderId': 'teacher_smith',
        'content': 'Sarah\'s solar system project was fantastic! She demonstrated excellent research skills.',
        'subject': 'Project Commendation',
        'date': '2024-10-01',
        'time': '16:00',
        'timestamp': FieldValue.serverTimestamp(),
        'isRead': true,
        'readBy': ['+63912345678'],
        'priority': 'normal',
        'messageType': 'academic',
        'attachment': null,
      },
      {
        'studentId': 'student_2',
        'senderName': 'Mr. Smith',
        'senderRole': 'teacher',
        'senderId': 'teacher_smith',
        'content': 'Sarah will need to catch up on today\'s math lesson. I\'ve prepared some materials for her.',
        'subject': 'Makeup Work Available',
        'date': '2024-10-04',
        'time': '15:30',
        'timestamp': FieldValue.serverTimestamp(),
        'isRead': false,
        'readBy': [],
        'priority': 'normal',
        'messageType': 'academic',
        'attachment': null,
      },
    ];

    for (var message in messages) {
      await _firestore.collection('messages').add(message);
    }
    
    print('✅ Created ${messages.length} messages');
  }

  static Future<void> _createSampleSections() async {
    print('🏫 Creating sample sections...');
    
    final sections = [
      {
        'id': 'section_3a',
        'name': 'Section A',
        'gradeLevel': 'Grade 3',
        'teacherId': 'teacher_johnson',
        'teacherName': 'Ms. Johnson',
        'room': '101',
        'capacity': 30,
        'currentEnrollment': 25,
        'schedule': {
          'monday': '07:30-15:00',
          'tuesday': '07:30-15:00',
          'wednesday': '07:30-15:00',
          'thursday': '07:30-15:00',
          'friday': '07:30-15:00',
        },
        'subjects': ['Mathematics', 'English', 'Science', 'Filipino', 'ESP', 'MAPEH'],
        'academicYear': '2024-2025',
        'createdAt': FieldValue.serverTimestamp(),
      },
      {
        'id': 'section_5b',
        'name': 'Section B',
        'gradeLevel': 'Grade 5',
        'teacherId': 'teacher_smith',
        'teacherName': 'Mr. Smith',
        'room': '205',
        'capacity': 28,
        'currentEnrollment': 24,
        'schedule': {
          'monday': '07:30-15:00',
          'tuesday': '07:30-15:00',
          'wednesday': '07:30-15:00',
          'thursday': '07:30-15:00',
          'friday': '07:30-15:00',
        },
        'subjects': ['Mathematics', 'English', 'Science', 'Filipino', 'AP', 'MAPEH'],
        'academicYear': '2024-2025',
        'createdAt': FieldValue.serverTimestamp(),
      },
    ];

    for (var section in sections) {
      await _firestore.collection('sections').doc(section['id'] as String).set(section);
    }
    
    print('✅ Created ${sections.length} sections');
  }
}

// Helper function to run migration
Future<void> runMigration() async {
  await SampleDataMigration.migrateAllSampleData();
}