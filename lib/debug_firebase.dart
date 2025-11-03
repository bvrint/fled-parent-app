import 'package:cloud_firestore/cloud_firestore.dart';

class DebugFirebase {
  static Future<void> testFirebaseConnection() async {
    try {
      print('🔍 Testing Firebase connection...');
      
      final db = FirebaseFirestore.instance;
      
      // Test 1: Check if we can connect to Firestore
      print('🔍 Test 1: Basic Firestore connection');
      await db.collection('test').doc('connection').get();
      print('✅ Firestore connection successful');
      
      // Test 2: Check students collection
      print('🔍 Test 2: Checking students collection');
      var studentsSnapshot = await db.collection('students').limit(5).get();
      print('✅ Found ${studentsSnapshot.docs.length} documents in students collection');
      
      for (var doc in studentsSnapshot.docs) {
        var data = doc.data();
        print('🔍 Student: ${data['name']} - Phone: ${data['parentPhone']} - ID: ${doc.id}');
      }
      
      // Test 3: Look for specific phone number
      print('🔍 Test 3: Looking for phone +639480377899');
      var phoneQuery = await db
          .collection('students')
          .where('parentPhone', isEqualTo: '+639480377899')
          .get();
      print('✅ Found ${phoneQuery.docs.length} students with that phone number');
      
      for (var doc in phoneQuery.docs) {
        var data = doc.data();
        print('🔍 Found student: ${data['name']} in section: ${data['sectionId']}');
      }
      
      // Test 4: Check attendance sessions (this might fail due to index)
      print('🔍 Test 4: Testing attendance sessions (may fail due to missing index)');
      try {
        var attendanceQuery = await db
            .collection('attendanceSessions')
            .limit(1)
            .get();
        print('✅ Attendance query successful: ${attendanceQuery.docs.length} docs');
      } catch (e) {
        print('❌ Attendance query failed: $e');
      }
      
      // Test 5: Check if sections collection exists
      print('🔍 Test 5: Checking sections collection');
      var sectionsSnapshot = await db.collection('sections').limit(5).get();
      print('✅ Found ${sectionsSnapshot.docs.length} documents in sections collection');
      
    } catch (e) {
      print('❌ Firebase test failed: $e');
      print('❌ Error type: ${e.runtimeType}');
    }
  }
}