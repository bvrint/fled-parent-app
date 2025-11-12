import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:async';
import '../models/models.dart';

class FirestoreService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Get students for a specific parent using phone number
  Future<List<Map<String, dynamic>>> getStudentsForParent(String parentPhone) async {
    try {
      print('🔍 Searching for students with parentPhone: $parentPhone');
      
      final querySnapshot = await _firestore
          .collection('students')
          .where('parentPhone', isEqualTo: parentPhone)
          .get();

      List<Map<String, dynamic>> students = [];
      for (var doc in querySnapshot.docs) {
        var data = doc.data();
        data['documentId'] = doc.id; // Add document ID
        
        // Get section information
        String sectionId = data['sectionId'] ?? '';
        if (sectionId.isNotEmpty) {
          var sectionInfo = await getSectionInfo(sectionId);
          if (sectionInfo != null) {
            data['sectionName'] = sectionInfo['name'] ?? 'N/A';
            data['grade'] = sectionInfo['grade'] ?? data['grade'] ?? 'N/A';
            
            // Get teacher information
            String teacherId = sectionInfo['teacherId'] ?? '';
            if (teacherId.isNotEmpty) {
              var teacherInfo = await getTeacherInfo(teacherId);
              if (teacherInfo != null) {
                data['teacherName'] = teacherInfo['name'] ?? 'N/A';
              }
            }
          }
        }
        
        students.add(data);
        print('🔍 Found student: ${data['name']} (${data['studentId']}) in section: ${data['sectionName']} with teacher: ${data['teacherName']}');
      }

      return students;
    } catch (e) {
      print('Error fetching students: $e');
      return [];
    }
  }

  // Get teacher information from users collection
  Future<Map<String, dynamic>?> getTeacherInfo(String teacherId) async {
    try {
      print('👨‍🏫 Fetching teacher document from users collection: $teacherId');
      final teacherDoc = await _firestore
          .collection('users')
          .doc(teacherId)
          .get();
      
      if (teacherDoc.exists) {
        var teacherData = teacherDoc.data()!;
        print('👤 Teacher data: $teacherData');
        return teacherData;
      } else {
        print('⚠️ Teacher document $teacherId does not exist in users collection');
      }
      return null;
    } catch (e) {
      print('❌ Error fetching teacher info: $e');
      return null;
    }
  }

  // Get attendance data for a specific student using document ID
  Future<List<Attendance>> getAttendanceForStudent(String studentDocumentId, String sectionId) async {
    try {
      print('🔍 Fetching attendance for student document ID: $studentDocumentId in section: $sectionId');
      
      List<Attendance> attendanceList = [];
      QuerySnapshot sessionsSnapshot;
      
      try {
        // Try to query with index first
        sessionsSnapshot = await _firestore
            .collection('attendanceSessions')
            .where('sectionId', isEqualTo: sectionId)
            .orderBy('date', descending: true)
            .limit(30) // Get last 30 attendance sessions
            .get();
        print('✅ Successfully queried attendance with index');
      } catch (indexError) {
        print('⚠️ Index not available, fetching all sessions for section: $indexError');
        // Fallback: Get all sessions for the section without ordering
        sessionsSnapshot = await _firestore
            .collection('attendanceSessions')
            .where('sectionId', isEqualTo: sectionId)
            .limit(50)
            .get();
      }
      
      print('🔍 Found ${sessionsSnapshot.docs.length} attendance sessions for section $sectionId');
      
      for (var sessionDoc in sessionsSnapshot.docs) {
        var sessionData = sessionDoc.data() as Map<String, dynamic>;
        
        // Debug: Show structure of first session
        if (attendanceList.isEmpty) {
          print('🔍 Sample attendance session structure: ${sessionData.keys}');
          var studentAttendance = sessionData['studentAttendance'] as Map<String, dynamic>?;
          if (studentAttendance != null) {
            print('🔍 Available students in attendance: ${studentAttendance.keys}');
            print('🔍 Looking for student document ID: $studentDocumentId');
          }
        }
        
        // Check if this student has attendance recorded in this session using document ID
        var studentAttendance = sessionData['studentAttendance'] as Map<String, dynamic>?;
        
        if (studentAttendance != null && studentAttendance.containsKey(studentDocumentId)) {
          var studentData = studentAttendance[studentDocumentId] as Map<String, dynamic>;
          
          // Convert date string to readable format
          String date = sessionData['date'] ?? '';
          String status = studentData['finalStatus'] ?? studentData['status'] ?? 'unknown';
          String timeIn = studentData['timeInStatus'] ?? studentData['timeIn'] ?? '';
          String timeOut = studentData['timeOutStatus'] ?? studentData['timeOut'] ?? '';
          
          // Create proper status display
          if (status.toLowerCase() == 'present' && timeIn.isNotEmpty) {
            if (timeIn.contains('Late') || timeIn.contains('late')) {
              status = 'Late';
            }
          }
          
          attendanceList.add(Attendance(
            id: sessionDoc.id,
            childId: studentDocumentId,
            date: date,
            status: status,
            timeIn: timeIn,
            timeOut: timeOut,
            remarks: studentData['remarks'] ?? '',
          ));
          
          print('✅ Found attendance: $date - $status - $timeIn');
        }
      }
      
      // Sort manually by date if we couldn't use orderBy
      attendanceList.sort((a, b) => b.date.compareTo(a.date));
      
      print('🔍 Found ${attendanceList.length} attendance records for student $studentDocumentId');
      return attendanceList;
    } catch (e) {
      print('❌ Error fetching attendance for student $studentDocumentId: $e');
      return [];
    }
  }

  // Get tasks for a specific student's section using document ID
  Future<List<Task>> getTasksForStudent(String studentDocumentId, String sectionId) async {
    try {
      print('🔍 Fetching tasks for student document ID: $studentDocumentId in section: $sectionId');
      
      // First try without orderBy to test if the basic query works
      final tasksSnapshot = await _firestore
          .collection('tasks')
          .where('sectionId', isEqualTo: sectionId)
          .get();
          
      print('🔍 Raw tasks query found ${tasksSnapshot.docs.length} documents');
      
      // Let's debug each task document found
      for (var taskDoc in tasksSnapshot.docs) {
        var taskData = taskDoc.data();
        print('🔍 Task document ${taskDoc.id}: ${taskData.keys}');
        print('🔍 Task title: ${taskData['title']}');
        print('🔍 Task sectionId: ${taskData['sectionId']}');
        print('🔍 Task scores: ${taskData['scores']}');
      }

      List<Task> tasksList = [];
      
      for (var taskDoc in tasksSnapshot.docs) {
        var taskData = taskDoc.data();
        
        // Get task scores from taskScores collection
        String score = '0';
        double maxScore = (taskData['perfectScore']?.toDouble()) ?? 100.0;
        
        try {
          // Check taskScores collection: taskScores/{taskId} contains student scores as fields
          final taskScoreDoc = await _firestore
              .collection('taskScores')
              .doc(taskDoc.id)
              .get();
              
          if (taskScoreDoc.exists) {
            var scoreData = taskScoreDoc.data();
            print('🔍 TaskScores document data for ${taskDoc.id}: $scoreData');
            
            if (scoreData != null && scoreData.containsKey('scores')) {
              var scores = scoreData['scores'] as Map<String, dynamic>?;
              if (scores != null && scores.containsKey(studentDocumentId)) {
                score = scores[studentDocumentId].toString();
                print('✅ Found score for task ${taskData['title']}: $score for student $studentDocumentId from taskScores collection');
              } else {
                print('❌ Student $studentDocumentId not found in scores. Available student IDs: ${scores?.keys}');
              }
            } else {
              print('❌ No scores field found in taskScores document for ${taskDoc.id}');
            }
          } else {
            print('❌ No taskScores document found for task ${taskDoc.id}');
          }
        } catch (e) {
          print('❌ Error fetching score for task ${taskData['title']}: $e');
        }
        
        // Convert Firestore Timestamp to readable date
        String date = '';
        if (taskData['updatedAt'] is Timestamp) {
          DateTime dateTime = (taskData['updatedAt'] as Timestamp).toDate();
          date = dateTime.toString().split(' ')[0];
        } else if (taskData['createdAt'] is Timestamp) {
          DateTime dateTime = (taskData['createdAt'] as Timestamp).toDate();
          date = dateTime.toString().split(' ')[0];
        } else if (taskData['date'] != null) {
          date = taskData['date'].toString();
        }

        String taskType = taskData['category'] ?? taskData['type'] ?? 'assignment';
        String subject = taskData['category'] ?? taskData['type'] ?? 'Unknown';

        tasksList.add(Task(
          id: taskDoc.id,
          childId: studentDocumentId,
          subject: subject,
          title: taskData['title'] ?? 'Untitled Task',
          score: score,
          date: date,
          type: taskType.toLowerCase(),
          maxScore: maxScore,
          teacherName: taskData['teacherName'] ?? 'Teacher',
          remarks: taskData['description'] ?? '',
        ));
        
        print('🔍 Task: ${taskData['title']} - $subject - Score: $score/$maxScore');
      }
      
      print('🔍 Found ${tasksList.length} tasks for student $studentDocumentId');
      return tasksList;
    } catch (e) {
      print('❌ Error fetching tasks for student $studentDocumentId: $e');
      return [];
    }
  }

  // Get messages for a specific student's section
  Future<List<Message>> getMessagesForStudent(String studentId, String sectionId) async {
    try {
      print('🔍 Fetching messages for student: $studentId in section: $sectionId');
      
      final messagesSnapshot = await _firestore
          .collection('messages')
          .where('sectionId', isEqualTo: sectionId)
          .orderBy('createdAt', descending: true)
          .get();

      List<Message> messagesList = [];
      
      for (var messageDoc in messagesSnapshot.docs) {
        var messageData = messageDoc.data();
        
        // Convert Firestore Timestamp to readable date and time
        String date = '';
        String time = '';
        if (messageData['createdAt'] is Timestamp) {
          DateTime dateTime = (messageData['createdAt'] as Timestamp).toDate();
          date = dateTime.toString().split(' ')[0];
          time = '${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
        }
        
        messagesList.add(Message(
          id: messageDoc.id,
          childId: studentId,
          senderName: messageData['senderName'] ?? 'Teacher',
          senderRole: messageData['senderRole'] ?? 'teacher',
          content: messageData['message'] ?? '',
          date: date,
          time: time.isNotEmpty ? time : (messageData['time'] ?? ''),
          isRead: false, // Default to unread since this structure doesn't track per-parent read status
          attachment: messageData['attachment'],
        ));
      }
      
      print('🔍 Found ${messagesList.length} messages for student $studentId');
      return messagesList;
    } catch (e) {
      print('❌ Error fetching messages for student $studentId: $e');
      return [];
    }
  }

  // Get section information
  Future<Map<String, dynamic>?> getSectionInfo(String sectionId) async {
    try {
      print('📚 Fetching section document: $sectionId');
      final sectionDoc = await _firestore
          .collection('sections')
          .doc(sectionId)
          .get();

      if (sectionDoc.exists) {
        var sectionData = sectionDoc.data()!;
        sectionData['id'] = sectionDoc.id;
        print('📋 Section fields: ${sectionData.keys.toList()}');
        print('📋 Section data: $sectionData');
        return sectionData;
      } else {
        print('⚠️ Section document $sectionId does not exist');
      }
      
      return null;
    } catch (e) {
      print('❌ Error fetching section info: $e');
      return null;
    }
  }

  // Real-time stream methods for live updates
  Stream<List<Attendance>> getAttendanceStreamForStudent(String studentDocumentId, String sectionId) {
    return _firestore
        .collection('attendanceSessions')
        .where('sectionId', isEqualTo: sectionId)
        .orderBy('date', descending: true)
        .limit(30)
        .snapshots()
        .map((snapshot) {
      List<Attendance> attendanceList = [];
      
      for (var sessionDoc in snapshot.docs) {
        var sessionData = sessionDoc.data();
        
        // Check if this student has attendance recorded in this session using document ID
        var studentAttendance = sessionData['studentAttendance'] as Map<String, dynamic>?;
        
        if (studentAttendance != null && studentAttendance.containsKey(studentDocumentId)) {
          var studentData = studentAttendance[studentDocumentId] as Map<String, dynamic>;
          
          // Convert date string to readable format
          String date = sessionData['date'] ?? '';
          String status = studentData['finalStatus'] ?? studentData['status'] ?? 'unknown';
          String timeIn = studentData['timeInStatus'] ?? studentData['timeIn'] ?? '';
          String timeOut = studentData['timeOutStatus'] ?? studentData['timeOut'] ?? '';
          
          // Create proper status display
          if (status.toLowerCase() == 'present' && timeIn.isNotEmpty) {
            if (timeIn.contains('Late') || timeIn.contains('late')) {
              status = 'Late';
            }
          }
          
          attendanceList.add(Attendance(
            id: sessionDoc.id,
            childId: studentDocumentId,
            date: date,
            status: status,
            timeIn: timeIn,
            timeOut: timeOut,
            remarks: studentData['remarks'] ?? '',
          ));
        }
      }
      
      print('🔍 Stream: Found ${attendanceList.length} attendance records for student $studentDocumentId');
      return attendanceList;
    });
  }

  Stream<List<Task>> getTasksStreamForStudent(String studentDocumentId, String sectionId) {
    // Create a stream controller to manually manage the combined stream
    late StreamController<List<Task>> controller;
    Map<String, StreamSubscription> scoreSubscriptions = {};
    StreamSubscription? tasksSubscription;
    Map<String, Task> currentTasks = {};
    
    void emitTasks() {
      if (!controller.isClosed) {
        var tasksList = currentTasks.values.toList();
        // Sort by date (newest first)
        tasksList.sort((a, b) => b.date.compareTo(a.date));
        controller.add(tasksList);
        print('🔍 Stream: Emitting ${tasksList.length} tasks for student $studentDocumentId');
      }
    }
    
    controller = StreamController<List<Task>>(
      onListen: () {
        // Listen to tasks collection
        tasksSubscription = _firestore
            .collection('tasks')
            .where('sectionId', isEqualTo: sectionId)
            .snapshots()
            .listen((taskSnapshot) {
          print('🔍 Stream: Found ${taskSnapshot.docs.length} task documents for section $sectionId');
          
          // Cancel subscriptions for tasks that no longer exist
          Set<String> currentTaskIds = taskSnapshot.docs.map((doc) => doc.id).toSet();
          Set<String> subscribedTaskIds = scoreSubscriptions.keys.toSet();
          Set<String> toRemove = subscribedTaskIds.difference(currentTaskIds);
          
          for (var taskId in toRemove) {
            scoreSubscriptions[taskId]?.cancel();
            scoreSubscriptions.remove(taskId);
            currentTasks.remove(taskId);
          }
          
          // Set up score listeners for each task
          for (var taskDoc in taskSnapshot.docs) {
            var taskData = taskDoc.data();
            String taskId = taskDoc.id;
            
            // If we're not already listening to this task's scores, set it up
            if (!scoreSubscriptions.containsKey(taskId)) {
              print('🔍 Stream: Setting up score listener for task $taskId: ${taskData['title']}');
              
              scoreSubscriptions[taskId] = _firestore
                  .collection('taskScores')
                  .doc(taskId)
                  .snapshots()
                  .listen((scoreDoc) {
                print('🔍 Stream: Score update for task $taskId');
                
                // Get task score from taskScores document
                String score = '0';
                double maxScore = (taskData['perfectScore']?.toDouble()) ?? 100.0;
                
                if (scoreDoc.exists) {
                  var scoreData = scoreDoc.data();
                  
                  if (scoreData != null && scoreData.containsKey('scores')) {
                    var scores = scoreData['scores'] as Map<String, dynamic>?;
                    if (scores != null && scores.containsKey(studentDocumentId)) {
                      score = scores[studentDocumentId].toString();
                      print('✅ Stream: Found score for task ${taskData['title']}: $score for student $studentDocumentId');
                    } else {
                      print('⚠️ Stream: Student $studentDocumentId not found in scores for task $taskId');
                    }
                  }
                } else {
                  print('⚠️ Stream: No taskScores document found for task $taskId yet');
                }
                
                // Convert Firestore Timestamp to readable date
                String date = '';
                if (taskData['createdAt'] is Timestamp) {
                  DateTime dateTime = (taskData['createdAt'] as Timestamp).toDate();
                  date = dateTime.toString().split(' ')[0];
                } else if (taskData['updatedAt'] is Timestamp) {
                  DateTime dateTime = (taskData['updatedAt'] as Timestamp).toDate();
                  date = dateTime.toString().split(' ')[0];
                }

                currentTasks[taskId] = Task(
                  id: taskId,
                  childId: studentDocumentId,
                  subject: taskData['type'] ?? 'Unknown',
                  title: taskData['title'] ?? 'Untitled Task',
                  score: score,
                  date: date,
                  type: taskData['type'] ?? 'assignment',
                  maxScore: maxScore,
                  teacherName: taskData['teacherName'] ?? 'Teacher',
                  remarks: taskData['description'] ?? '',
                );
                
                emitTasks();
              });
            }
          }
        });
      },
      onCancel: () {
        // Clean up all subscriptions
        tasksSubscription?.cancel();
        for (var subscription in scoreSubscriptions.values) {
          subscription.cancel();
        }
        scoreSubscriptions.clear();
      },
    );
    
    return controller.stream;
  }


  Stream<List<Message>> getMessagesStreamForStudent(String studentDocumentId, String sectionId, {String? parentEmail}) {
    return _firestore
        .collection('messages')
        .where('sectionId', isEqualTo: sectionId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {
      List<Message> messagesList = [];
      
      for (var messageDoc in snapshot.docs) {
        var messageData = messageDoc.data();
        
        // Convert Firestore Timestamp to readable date and time
        String date = '';
        String time = '';
        if (messageData['createdAt'] is Timestamp) {
          DateTime dateTime = (messageData['createdAt'] as Timestamp).toDate();
          date = dateTime.toString().split(' ')[0];
          time = '${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
        }
        
        // Parse replies
        List<MessageReply> replies = [];
        if (messageData['replies'] != null && messageData['replies'] is List) {
          replies = (messageData['replies'] as List)
              .map((replyData) => MessageReply.fromMap(replyData as Map<String, dynamic>))
              .toList();
        }
        
        // Check if this parent has read the message
        bool isRead = false;
        if (parentEmail != null && messageData['readBy'] != null && messageData['readBy'] is List) {
          isRead = (messageData['readBy'] as List).contains(parentEmail);
        }
        
        messagesList.add(Message(
          id: messageDoc.id,
          childId: studentDocumentId,
          senderName: messageData['senderName'] ?? 'Teacher',
          senderRole: messageData['senderRole'] ?? 'teacher',
          content: messageData['message'] ?? '',
          date: date,
          time: time.isNotEmpty ? time : (messageData['time'] ?? ''),
          isRead: isRead,
          attachment: messageData['attachment'],
          subject: messageData['subject'],
          ownerUid: messageData['ownerUid'],
          sectionId: messageData['sectionId'],
          replies: replies,
        ));
      }
      
      print('🔍 Stream: Found ${messagesList.length} messages for student $studentDocumentId');
      return messagesList;
    });
  }

  // Legacy methods for compatibility
  Stream<QuerySnapshot> getAttendanceSessionsForStudent(String studentId) {
    return _firestore
        .collection('attendanceSessions')
        .orderBy('date', descending: true)
        .snapshots();
  }

  Stream<QuerySnapshot> getTasksForSection(String sectionId) {
    return _firestore
        .collection('tasks')
        .where('sectionId', isEqualTo: sectionId)
        .snapshots();
  }

  Stream<QuerySnapshot> getMessagesForSection(String sectionId) {
    return _firestore
        .collection('messages')
        .where('sectionId', isEqualTo: sectionId)
        .snapshots();
  }

  // Mark a message as read (Note: Your structure doesn't support per-parent read status)
  /// Mark a message as read by a specific parent
  Future<void> markMessageAsRead(String messageId, String parentEmail) async {
    try {
      final messageRef = _firestore.collection('messages').doc(messageId);
      
      // Use FieldValue.arrayUnion to add the parent email to readBy array
      // This ensures no duplicates and creates the array if it doesn't exist
      await messageRef.update({
        'readBy': FieldValue.arrayUnion([parentEmail]),
      });
      
      print('✅ Message $messageId marked as read by $parentEmail');
    } catch (e) {
      print('❌ Error marking message as read: $e');
      // Don't rethrow - marking as read is not critical functionality
    }
  }

  // Reply to a message
  Future<void> replyToMessage({
    required String messageId,
    required String content,
    required String senderName,
    required String senderUid,
    String role = 'parent',
  }) async {
    try {
      final messageRef = _firestore.collection('messages').doc(messageId);
      
      // Get current message to retrieve existing replies
      final messageDoc = await messageRef.get();
      if (!messageDoc.exists) {
        throw Exception('Message not found');
      }
      
      final messageData = messageDoc.data() as Map<String, dynamic>;
      final existingReplies = List<Map<String, dynamic>>.from(messageData['replies'] ?? []);
      
      // Create new reply with current timestamp
      final reply = {
        'content': content,
        'role': role,
        'senderName': senderName,
        'senderUid': senderUid,
        'timestamp': Timestamp.now(),
      };
      
      // Add new reply to existing replies
      existingReplies.add(reply);
      
      // Update the entire replies array
      await messageRef.update({
        'replies': existingReplies,
      });
      
      print('✅ Reply added to message $messageId');
    } catch (e) {
      print('❌ Error adding reply: $e');
      rethrow;
    }
  }
}
