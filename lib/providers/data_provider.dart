import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:async';
import 'dart:convert';
import '../models/models.dart';
import '../services/firestore_service.dart';
import '../services/fcm_service.dart';
import '../services/notification_tracking_service.dart';
import '../screens/notifications_screen.dart'; // Import notification models

class DataProvider extends ChangeNotifier {
  FirestoreService? _firestoreService;
  final FirebaseAuth? _auth;
  final NotificationTrackingService _notificationTracking = NotificationTrackingService();

  // State variables
  bool _isLoading = false;
  String? _error;
  bool _isOffline = false;
  bool _isInitialized = false;
  String? _parentEmail; // Store parent's email for read status tracking

  // Data caches
  List<Child> _children = [];
  Map<String, List<Attendance>> _attendanceCache = {};
  Map<String, List<Task>> _tasksCache = {};
  Map<String, List<Message>> _messagesCache = {};
  Map<String, List<QuarterGrade>> _quarterGradesCache = {};
  Map<String, String> _childSectionMap = {}; // Maps studentId to sectionId
  Map<String, String> _studentIdMapping = {}; // Maps students collection ID to actual ID used in attendance/tasks

  // Stream subscriptions
  StreamSubscription? _childrenSubscription;
  final Map<String, StreamSubscription> _attendanceSubscriptions = {};
  final Map<String, StreamSubscription> _taskSubscriptions = {};
  final Map<String, StreamSubscription> _messageSubscriptions = {};

  // Track previous counts for change detection
  final Map<String, int> _previousAttendanceCount = {};
  final Map<String, int> _previousTasksCount = {};
  final Map<String, int> _previousMessagesCount = {};
  
  // Track individual task scores for change detection
  final Map<String, Map<String, String>> _previousTaskScores = {}; // childId -> {taskId: score}
  
  // Track initial load state per child to avoid notifications on login
  final Map<String, bool> _isTasksInitialLoad = {}; // childId -> isFirstLoad
  final Map<String, bool> _isAttendanceInitialLoad = {}; // childId -> isFirstLoad
  final Map<String, bool> _isMessagesInitialLoad = {}; // childId -> isFirstLoad
  bool _isStudentsInitialLoad = true; // Track if this is the first student list load

  // Notification history
  final List<NotificationItem> _notificationHistory = [];
  int _unreadNotificationCount = 0;

  // Cache timer
  Timer? _cacheTimer;
  static const Duration _cacheTimeout = Duration(minutes: 5);

  // Constructor - lazy initialize Firebase services
  DataProvider() : _auth = null;

  // Initialize Firebase services when needed
  void _initializeFirebaseServices() {
    if (_firestoreService == null) {
      try {
        _firestoreService = FirestoreService();
      } catch (e) {
        print('Firebase not initialized, using mock data only: $e');
      }
    }
  }

  // Getters
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get isOffline => _isOffline;
  bool get isInitialized => _isInitialized;
  List<Child> get children => _children;
  List<NotificationItem> get notificationHistory => _notificationHistory;
  int get unreadNotificationCount => _unreadNotificationCount;

  // Clear all data (for logout)
  Future<void> clearData() async {
    // Cancel all subscriptions
    await _childrenSubscription?.cancel();
    _childrenSubscription = null;
    
    for (var subscription in _attendanceSubscriptions.values) {
      await subscription.cancel();
    }
    _attendanceSubscriptions.clear();
    
    for (var subscription in _taskSubscriptions.values) {
      await subscription.cancel();
    }
    _taskSubscriptions.clear();
    
    for (var subscription in _messageSubscriptions.values) {
      await subscription.cancel();
    }
    _messageSubscriptions.clear();
    
    // Cancel cache timer
    _cacheTimer?.cancel();
    _cacheTimer = null;
    
    // Clear all data
    _children.clear();
    _attendanceCache.clear();
    _tasksCache.clear();
    _messagesCache.clear();
    _quarterGradesCache.clear();
    _childSectionMap.clear(); // Clear section mapping
    _studentIdMapping.clear(); // Clear student ID mapping
    
    // Reset initial load flags to prevent notification spam on re-login
    _isTasksInitialLoad.clear();
    _isAttendanceInitialLoad.clear();
    _isMessagesInitialLoad.clear();
    _isStudentsInitialLoad = true; // Reset student list initial load flag
    
    // Clear previous counts and scores tracking
    _previousTasksCount.clear();
    _previousAttendanceCount.clear();
    _previousMessagesCount.clear();
    _previousTaskScores.clear();
    
    // Mark all notifications as read (but keep history)
    // This prevents old notifications from showing unread badge on next login
    for (int i = 0; i < _notificationHistory.length; i++) {
      if (!_notificationHistory[i].isRead) {
        _notificationHistory[i] = _notificationHistory[i].copyWith(isRead: true);
      }
    }
    _unreadNotificationCount = 0;
    
    // Save the updated notification history with all marked as read
    await _saveNotificationsToStorage();
    
    // Clear notification tracking data to prevent re-delivery on next login
    await _notificationTracking.clearAll();
    
    // Reset state
    _isInitialized = false;
    _isLoading = false;
    _error = null;
    _isOffline = false;
    
    // Clear cached data from SharedPreferences
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('fled_children_cache');
      await prefs.remove('fled_cache_timestamp');
      // Note: Keep 'fled_notifications' so history persists across sessions
    } catch (e) {
      print('Error clearing cached data: $e');
    }
    
    notifyListeners();
  }

  // Debug method to check data state
  void debugDataState() {
    print('🔍 ======================');
    print('🔍 DEBUG DATA STATE');
    print('🔍 ======================');
    print('🔍 Children count: ${_children.length}');
    for (var child in _children) {
      print('🔍 Child: ${child.name} (${child.id}) - ${child.section}');
      print('🔍   Attendance: ${_attendanceCache[child.id]?.length ?? 0} records');
      print('🔍   Tasks: ${_tasksCache[child.id]?.length ?? 0} records');
      print('🔍   Messages: ${_messagesCache[child.id]?.length ?? 0} records');
      print('🔍   Section ID: ${_childSectionMap[child.id]}');
      print('🔍   Mapped ID: ${_studentIdMapping[child.id]}');
    }
    print('🔍 ======================');
  }

  // Debug method to check data state

  // Current parent info from Firebase Auth
  Parent get currentParent {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      // Get parent name from Firebase user's display name or email
      String parentName = user.displayName ?? 'Parent';
      
      // If displayName is null or empty, try to extract name from email
      if (parentName == 'Parent' && user.email != null) {
        // Extract first part of email before @ and capitalize it
        final emailUsername = user.email!.split('@')[0];
        // Capitalize first letter and replace dots/underscores with spaces
        parentName = emailUsername
            .split(RegExp(r'[._]'))
            .map((word) => word.isNotEmpty 
                ? '${word[0].toUpperCase()}${word.substring(1).toLowerCase()}'
                : '')
            .join(' ');
      }
      
      return Parent(
        id: user.uid,
        name: parentName,
        phoneNumber: user.phoneNumber ?? 'Unknown',
        email: user.email ?? '',
        childrenIds: _children.map((c) => c.id).toList(),
      );
    } else {
      // Fallback for when not authenticated
      return Parent(
        id: '1',
        name: 'Parent',
        phoneNumber: '+63912345678',
        email: 'parent@email.com',
        childrenIds: _children.map((c) => c.id).toList(),
      );
    }
  }

  // Initialize with authenticated parent's phone
  Future<void> initialize(String phoneNumber) async {
    if (_isInitialized) return;

    _setLoading(true);
    _error = null;

    try {
      // Initialize Firebase services
      _initializeFirebaseServices();
      
      if (_firestoreService != null) {
        print('🔍 Fetching students for phone: $phoneNumber');
        
        // Get students for parent using phone number
        List<Map<String, dynamic>> studentsData = 
            await _firestoreService!.getStudentsForParent(phoneNumber);

        print('🔍 Found ${studentsData.length} students in Firebase');
        for (var data in studentsData) {
          print('🔍 Student data: ${data.toString()}');
        }

        // Convert to Child objects and store sectionId for each child
        _children = [];
        for (var data in studentsData) {
          // Use documentId as the primary ID for Firebase queries
          String documentId = data['documentId'] ?? data['id'] ?? '';
          String studentName = data['name'] ?? '';
          String sectionId = data['sectionId'] ?? '';
          String grade = data['grade'] ?? '';
          String sectionName = data['sectionName'] ?? 'N/A';
          String teacherName = data['teacherName'] ?? 'N/A';
          
          // Store sectionId mapping for later use with documentId as key
          if (sectionId.isNotEmpty && documentId.isNotEmpty) {
            _childSectionMap[documentId] = sectionId;
            
            _children.add(Child(
              id: documentId, // Use documentId for Firebase queries
              name: studentName,
              grade: grade,
              section: sectionName,
              teacher: teacherName,
              status: 'present', // Default status
              profileImageUrl: data['profileImageUrl'] ?? '',
            ));
          }
        }

        print('🔍 Total children loaded: ${_children.length}');
        for (var child in _children) {
          print('🔍 Child: ${child.name} (ID: ${child.id}) in ${child.section}');
        }

        // Initialize data for each child using new methods
        for (Child child in _children) {
          await _initializeChildData(child.id);
        }

        // Debug data state after initialization
        debugDataState();
        
        // Do NOT add sample data - use only real Firebase data
      } else {
        print('❌ Firestore service not available - no fallback data');
        return;
      }

      _isInitialized = true;
      _startCacheTimer();
      
    } catch (e) {
      await _handleError(e);
    } finally {
      _setLoading(false);
    }
  }

  // Initialize with student document snapshots (for Google OAuth) - ONE-TIME LOAD
  Future<void> initializeWithStudentDocs(List<DocumentSnapshot> studentDocs) async {
    if (_isInitialized) return;

    _setLoading(true);
    _error = null;

    try {
      // Initialize Firebase services
      _initializeFirebaseServices();
      
      print('🔍 Initializing with ${studentDocs.length} student documents');

      // Process student documents
      await _processStudentDocs(studentDocs);

      // Debug data state after initialization
      debugDataState();

      _isInitialized = true;
      _startCacheTimer();
      
    } catch (e) {
      await _handleError(e);
    } finally {
      _setLoading(false);
    }
  }

  // Initialize with student stream (for Google OAuth) - REAL-TIME UPDATES
  void initializeWithStudentStream(Stream<List<DocumentSnapshot>> studentStream, {required String parentEmail}) async {
    // Check if this is a different user logging in
    if (_parentEmail != null && _parentEmail != parentEmail) {
      print('🔄 Different user detected! Old: $_parentEmail, New: $parentEmail');
      print('🧹 Clearing old user data...');
      
      // Cancel existing subscriptions
      await _childrenSubscription?.cancel();
      _attendanceSubscriptions.values.forEach((sub) => sub.cancel());
      _taskSubscriptions.values.forEach((sub) => sub.cancel());
      _messageSubscriptions.values.forEach((sub) => sub.cancel());
      
      // Clear all subscriptions maps
      _attendanceSubscriptions.clear();
      _taskSubscriptions.clear();
      _messageSubscriptions.clear();
      _childrenSubscription = null;
      
      // Clear all data
      _children.clear();
      _attendanceCache.clear();
      _tasksCache.clear();
      _messagesCache.clear();
      _quarterGradesCache.clear();
      
      // Reset initial load flags
      _isTasksInitialLoad.clear();
      _isAttendanceInitialLoad.clear();
      _isMessagesInitialLoad.clear();
      _isStudentsInitialLoad = true;
      
      // Clear tracking data
      _previousTasksCount.clear();
      _previousAttendanceCount.clear();
      _previousMessagesCount.clear();
      _previousTaskScores.clear();
      
      // Reset state
      _isInitialized = false;
      
      print('✅ Old user data cleared successfully');
      notifyListeners();
    } else if (_childrenSubscription != null) {
      print('⚠️ Children stream already initialized for same user');
      return;
    }

    // Initialize Firebase services
    _initializeFirebaseServices();
    
    // Initialize notification tracking service
    await _notificationTracking.initialize();
    print('✅ Notification tracking initialized');

    // Store parent email for read status tracking
    _parentEmail = parentEmail;

    print('🔍 Setting up real-time student stream for: $parentEmail');

    _childrenSubscription = studentStream.listen(
      (studentDocs) async {
        print('🔄 Real-time update: Received ${studentDocs.length} student documents');
        
        // Store previous children IDs to detect new additions
        final previousChildrenIds = _children.map((c) => c.id).toSet();
        
        // Process the updated student documents
        await _processStudentDocs(studentDocs);
        
        // Get current children IDs after processing
        final currentChildrenIds = _children.map((c) => c.id).toSet();
        
        // Only show notifications after the first load in THIS session
        if (!_isStudentsInitialLoad) {
          // Detect new students added
          final newStudentIds = currentChildrenIds.difference(previousChildrenIds);
          
          if (newStudentIds.isNotEmpty) {
            print('🎉 NEW STUDENT(S) ADDED: ${newStudentIds.length}');
            for (var studentId in newStudentIds) {
              final newStudent = _children.firstWhere((c) => c.id == studentId);
              print('   ✅ ${newStudent.name} (${newStudent.grade} - ${newStudent.section})');
              
              // Show notification for new student
              _showNewStudentNotification(newStudent.name, newStudent.grade, newStudent.section);
            }
          }
        } else {
          print('📚 Session first load: ${_children.length} students loaded (no notifications)');
          _isStudentsInitialLoad = false; // Mark initial load as complete for this session
        }
        
        // Detect removed students
        final removedStudentIds = previousChildrenIds.difference(currentChildrenIds);
        if (removedStudentIds.isNotEmpty) {
          print('⚠️ STUDENT(S) REMOVED: ${removedStudentIds.length}');
          for (var studentId in removedStudentIds) {
            // Cancel subscriptions for removed students
            await _attendanceSubscriptions[studentId]?.cancel();
            await _taskSubscriptions[studentId]?.cancel();
            await _messageSubscriptions[studentId]?.cancel();
            _attendanceSubscriptions.remove(studentId);
            _taskSubscriptions.remove(studentId);
            _messageSubscriptions.remove(studentId);
            _attendanceCache.remove(studentId);
            _tasksCache.remove(studentId);
            _messagesCache.remove(studentId);
            _quarterGradesCache.remove(studentId);
            _childSectionMap.remove(studentId);
          }
        }
        
        // Debug data state
        debugDataState();
        
        if (!_isInitialized) {
          _isInitialized = true;
          _startCacheTimer();
        }
        
        notifyListeners();
      },
      onError: (error) {
        print('❌ Error in student stream: $error');
        _error = 'Failed to load student data: $error';
        notifyListeners();
      },
    );
  }

  // Process student documents and set up listeners (shared logic)
  Future<void> _processStudentDocs(List<DocumentSnapshot> studentDocs) async {
    // Convert DocumentSnapshots to Child objects
    final newChildren = <Child>[];
    final newChildSectionMap = <String, String>{};
    
    for (var doc in studentDocs) {
      if (!doc.exists) continue;
      
      final data = doc.data() as Map<String, dynamic>;
      String documentId = doc.id;
      String studentName = data['name'] ?? '';
      String sectionId = data['sectionId'] ?? '';
      String grade = data['grade'] ?? '';
      
      // ALWAYS fetch section and teacher info (ignore cached data in student doc)
      String sectionName = '';
      String teacherName = '';
      
      if (sectionId.isNotEmpty) {
        // Enrich data with section and teacher info
        print('🔍 Enriching student data for ${studentName} (sectionId: $sectionId)...');
        final sectionInfo = await _firestoreService?.getSectionInfo(sectionId);
        if (sectionInfo != null) {
          print('📋 Section document fields: ${sectionInfo.keys.toList()}');
          sectionName = sectionInfo['name'] ?? '';
          grade = sectionInfo['grade'] ?? grade;
          
          // Get teacher info - try multiple field names
          String teacherId = sectionInfo['teacherId'] ?? sectionInfo['ownerUid'] ?? '';
          print('👨‍🏫 Looking for teacher with ID: $teacherId');
          if (teacherId.isNotEmpty) {
            final teacherInfo = await _firestoreService?.getTeacherInfo(teacherId);
            if (teacherInfo != null) {
              teacherName = teacherInfo['name'] ?? '';
              print('   ✅ Found teacher: $teacherName');
            } else {
              print('   ❌ No teacher document found for ID: $teacherId');
            }
          } else {
            print('   ⚠️ No teacherId or ownerUid in section document');
          }
          print('   ✅ Enriched: Section: $sectionName, Teacher: $teacherName');
        } else {
          print('   ❌ Section document not found or permission denied');
        }
      }
      
      // Use enriched or existing values
      sectionName = sectionName.isEmpty ? 'N/A' : sectionName;
      teacherName = teacherName.isEmpty ? 'N/A' : teacherName;
      
      // Store sectionId mapping for later use with documentId as key
      if (sectionId.isNotEmpty && documentId.isNotEmpty) {
        newChildSectionMap[documentId] = sectionId;
        
        newChildren.add(Child(
          id: documentId, // Use documentId for Firebase queries
          name: studentName,
          grade: grade,
          section: sectionName,
          teacher: teacherName,
          status: 'present', // Default status
          profileImageUrl: data['profileImageUrl'] ?? '',
        ));
      }
    }

    // Update children list
    _children = newChildren;
    _childSectionMap = newChildSectionMap;

    print('🔍 Total children processed: ${_children.length}');
    for (var child in _children) {
      print('🔍 Child: ${child.name} (ID: ${child.id}) in ${child.section} with ${child.teacher}');
    }

    // Initialize data for each child using real-time streams
    for (Child child in _children) {
      // Only initialize if not already set up
      if (!_attendanceSubscriptions.containsKey(child.id)) {
        await _initializeChildData(child.id);
      }
    }
  }

  // Initialize data for a specific child using real-time streams
  Future<void> _initializeChildData(String childId) async {
    String? sectionId = _childSectionMap[childId];
    if (sectionId == null) {
      print('⚠️ No section ID found for student $childId');
      return;
    }

    try {
      print('🔍 Setting up real-time listeners for student $childId in section $sectionId');

      // Cancel existing subscriptions for this child
      _attendanceSubscriptions[childId]?.cancel();
      _taskSubscriptions[childId]?.cancel();
      _messageSubscriptions[childId]?.cancel();

      // Set up real-time attendance listener
      _attendanceSubscriptions[childId] = _firestoreService!
          .getAttendanceStreamForStudent(childId, sectionId)
          .listen((attendanceList) {
        // Check if this is the first time seeing this child's data in THIS session
        final isFirstLoadThisSession = _isAttendanceInitialLoad[childId] ?? true;
        
        if (isFirstLoadThisSession) {
          // First time seeing this child's data in this session - save baseline
          _previousAttendanceCount[childId] = attendanceList.length;
          _isAttendanceInitialLoad[childId] = false;
          print('📚 Session first load: ${attendanceList.length} attendance records for $childId (no notifications)');
        } else {
          // Not first time this session - check for NEW records and notify
          final previousCount = _previousAttendanceCount[childId] ?? 0;
          if (attendanceList.length > previousCount) {
            // New attendance record added - show notification
            final child = _children.firstWhere((c) => c.id == childId);
            final latestAttendance = attendanceList.first;
            _showAttendanceNotification(child.name, latestAttendance.status);
          }
          _previousAttendanceCount[childId] = attendanceList.length;
        }
        
        _attendanceCache[childId] = attendanceList;
        print('🔍 Real-time: Updated ${attendanceList.length} attendance records for $childId');
        notifyListeners();
      }, onError: (error) {
        print('❌ Real-time attendance error for $childId: $error');
      });

      // Set up real-time tasks listener
      _taskSubscriptions[childId] = _firestoreService!
          .getTasksStreamForStudent(childId, sectionId)
          .listen((tasksList) {
        final child = _children.firstWhere((c) => c.id == childId);
        
        // Check if this is the first time seeing this child's data in THIS session
        final isFirstLoadThisSession = _isTasksInitialLoad[childId] ?? true;
        
        if (isFirstLoadThisSession) {
          // First time this session - save baseline, don't notify
          final initialScores = <String, String>{};
          for (var task in tasksList) {
            initialScores[task.id] = task.score;
          }
          _previousTaskScores[childId] = initialScores;
          _previousTasksCount[childId] = tasksList.length;
          _isTasksInitialLoad[childId] = false;
          
          print('📚 Session first load: ${tasksList.length} tasks for $childId (no notifications)');
        } else {
          // Not first time this session - check for changes and notify
          final previousScores = _previousTaskScores[childId] ?? {};
          final currentScores = <String, String>{};
          
          // Check each task for new or updated scores
          for (var task in tasksList) {
            currentScores[task.id] = task.score;
            
            final previousScore = previousScores[task.id];
            final maxScore = task.maxScore ?? 100.0;
            
            if (previousScore == null && task.score != '0') {
              // New task with a score - notify
              print('🎉 New task graded: ${task.title} = ${task.score}/$maxScore');
              _showTaskGradedNotification(child.name, task.title, task.score, maxScore);
            } else if (previousScore != null && previousScore != task.score && task.score != '0') {
              // Score updated - notify
              print('📝 Task score updated: ${task.title} changed from $previousScore to ${task.score}');
              _showTaskGradedNotification(child.name, task.title, task.score, maxScore);
            }
          }
          
          // Update cache with current scores
          _previousTaskScores[childId] = currentScores;
          _previousTasksCount[childId] = tasksList.length;
        }
        
        _tasksCache[childId] = tasksList;
        print('🔍 Real-time: Updated ${tasksList.length} tasks for $childId');
        
        // Regenerate quarter grades when tasks are updated
        _generateQuarterGradesForChild(childId);
        
        notifyListeners();
      }, onError: (error) {
        print('❌ Real-time tasks error for $childId: $error');
      });

      // Set up real-time messages listener
      _messageSubscriptions[childId] = _firestoreService!
          .getMessagesStreamForStudent(childId, sectionId, parentEmail: _parentEmail)
          .listen((messagesList) {
        // Check if this is the first time seeing this child's data in THIS session
        final isFirstLoadThisSession = _isMessagesInitialLoad[childId] ?? true;
        
        if (isFirstLoadThisSession) {
          // First time this session - save baseline, don't notify
          _previousMessagesCount[childId] = messagesList.length;
          _isMessagesInitialLoad[childId] = false;
          print('📚 Session first load: ${messagesList.length} messages for $childId (no notifications)');
        } else {
          // Not first time this session - check for NEW messages and notify
          final previousCount = _previousMessagesCount[childId] ?? 0;
          if (messagesList.length > previousCount) {
            // New message received - show notification
            final child = _children.firstWhere((c) => c.id == childId);
            final latestMessage = messagesList.first;
            _showMessageNotification(child.name, latestMessage.senderName, latestMessage.content);
          }
          _previousMessagesCount[childId] = messagesList.length;
        }
        
        _messagesCache[childId] = messagesList;
        print('🔍 Real-time: Updated ${messagesList.length} messages for $childId');
        notifyListeners();
      }, onError: (error) {
        print('❌ Real-time messages error for $childId: $error');
      });

      print('✅ Real-time listeners set up successfully for student $childId');
    } catch (e) {
      print('❌ Error setting up real-time listeners for child $childId: $e');
    }
  }

  // Initialize with mock data (fallback)
  Future<void> initializeWithMockData() async {
    if (_isInitialized) return;

    _isLoading = true;
    // Don't call notifyListeners here to avoid setState during build

    try {
      // Mock children data
      _children = [
        Child(
          id: '1',
          name: 'John Santos',
          grade: 'Grade 3',
          section: 'Section A',
          teacher: 'Ms. Johnson',
          status: 'present',
        ),
        Child(
          id: '2',
          name: 'Sarah Santos',
          grade: 'Grade 5',
          section: 'Section B',
          teacher: 'Mr. Smith',
          status: 'absent',
        ),
      ];

      // Initialize with mock data for each child
      for (Child child in _children) {
        _initializeMockDataForChild(child.id);
      }

      _isInitialized = true;
      
    } catch (e) {
      await _handleError(e);
    } finally {
      _isLoading = false;
      // Only notify listeners at the end, after initialization is complete
      notifyListeners();
    }
  }

  void _initializeMockDataForChild(String childId) {
    // Mock attendance data
    _attendanceCache[childId] = [
      Attendance(
        id: '${childId}_1',
        childId: childId,
        date: '2024-10-04',
        status: 'present',
        timeIn: '7:30 AM',
        timeOut: '3:00 PM',
      ),
      Attendance(
        id: '${childId}_2',
        childId: childId,
        date: '2024-10-03',
        status: 'late',
        timeIn: '8:15 AM',
        timeOut: '3:00 PM',
        remarks: 'Traffic delay',
      ),
    ];

    // Mock tasks data
    _tasksCache[childId] = [
      Task(
        id: '${childId}_task_1',
        childId: childId,
        subject: 'Mathematics',
        title: 'Addition and Subtraction Quiz',
        score: '85',
        date: '2024-10-01',
        type: 'quiz',
        maxScore: 100,
        teacherName: 'Ms. Johnson',
      ),
      Task(
        id: '${childId}_task_2',
        childId: childId,
        subject: 'English',
        title: 'Reading Comprehension',
        score: '92',
        date: '2024-10-02',
        type: 'assignment',
        maxScore: 100,
        teacherName: 'Ms. Johnson',
      ),
    ];

    // Mock messages data
    _messagesCache[childId] = [
      Message(
        id: '${childId}_msg_1',
        childId: childId,
        senderName: 'Ms. Johnson',
        senderRole: 'teacher',
        content: 'John did excellent work on today\'s math assignment.',
        date: '2024-10-04',
        time: '2:30 PM',
        isRead: false,
      ),
    ];

    // Generate quarter grades from tasks
    _generateQuarterGradesForChild(childId);
  }

  // Data access methods
  List<Attendance> getAttendanceForChild(String childId) {
    return _attendanceCache[childId] ?? [];
  }

  List<Task> getTasksForChild(String childId) {
    return _tasksCache[childId] ?? [];
  }

  List<Message> getMessagesForChild(String childId) {
    return _messagesCache[childId] ?? [];
  }

  List<QuarterGrade> getQuarterGradesForChild(String childId) {
    return _quarterGradesCache[childId] ?? [];
  }

  // Helper methods for compatibility with existing UI
  Child? getChildById(String childId) {
    try {
      return _children.firstWhere((child) => child.id == childId);
    } catch (e) {
      return null;
    }
  }

  // Get unread message count for a child
  int getUnreadMessageCount(String childId) {
    List<Message> messages = _messagesCache[childId] ?? [];
    return messages.where((message) => !message.isRead).length;
  }

  // Get overall stats for a child
  Map<String, dynamic> getChildStats(String childId) {
    final attendance = getAttendanceForChild(childId);
    final tasks = getTasksForChild(childId);
    
    int presentCount = attendance.where((a) => a.status == 'present').length;
    int absentCount = attendance.where((a) => a.status == 'absent').length;
    int lateCount = attendance.where((a) => a.status == 'late').length;
    
    double attendanceRate = attendance.isEmpty 
        ? 0.0 
        : (presentCount + lateCount) / attendance.length * 100;
    
    // Calculate average grade (assuming percentage scores)
    double averageGrade = 0.0;
    if (tasks.isNotEmpty) {
      double totalScore = 0;
      int validScores = 0;
      for (var task in tasks) {
        final scoreStr = task.score.replaceAll('%', '');
        final score = double.tryParse(scoreStr);
        if (score != null) {
          totalScore += score;
          validScores++;
        }
      }
      averageGrade = validScores > 0 ? totalScore / validScores : 0.0;
    }
    
    return {
      'attendanceRate': attendanceRate,
      'averageGrade': averageGrade,
      'totalAttendance': attendance.length,
      'presentDays': presentCount,
      'absentDays': absentCount,
      'lateDays': lateCount,
      'totalTasks': tasks.length,
      'unreadMessages': getUnreadMessageCount(childId),
    };
  }

  // Quarter grades computation
  void _generateQuarterGradesForChild(String childId) {
    List<Task> tasks = _tasksCache[childId] ?? [];
    if (tasks.isEmpty) return;

    // Group by subject and quarter
    Map<String, Map<String, List<Task>>> groupedTasks = _groupTasksBySubjectAndQuarter(tasks);

    List<QuarterGrade> quarterGrades = [];

    groupedTasks.forEach((subject, quarterTasks) {
      quarterTasks.forEach((quarter, quarterTaskList) {
        if (quarterTaskList.isNotEmpty) {
          double averageGrade = _calculateAverageGrade(quarterTaskList);
          String letterGrade = _convertToPrimaryGrade(averageGrade);

          quarterGrades.add(QuarterGrade(
            id: '${childId}_${subject}_$quarter',
            childId: childId,
            subject: subject,
            quarter: quarter,
            grade: averageGrade,
            letterGrade: letterGrade,
            remarks: _generatePrimaryRemarks(averageGrade),
            teacher: quarterTaskList.first.teacherName ?? 'Unknown',
            academicYear: '2024-2025',
          ));
        }
      });
    });

    _quarterGradesCache[childId] = quarterGrades;
  }

  Map<String, Map<String, List<Task>>> _groupTasksBySubjectAndQuarter(List<Task> tasks) {
    Map<String, Map<String, List<Task>>> grouped = {};

    for (Task task in tasks) {
      String quarter = _getQuarterFromDate(task.date);
      
      if (!grouped.containsKey(task.subject)) {
        grouped[task.subject] = {};
      }
      
      if (!grouped[task.subject]!.containsKey(quarter)) {
        grouped[task.subject]![quarter] = [];
      }
      
      grouped[task.subject]![quarter]!.add(task);
    }

    return grouped;
  }

  String _getQuarterFromDate(String dateString) {
    try {
      DateTime date = DateTime.parse(dateString);
      int month = date.month;
      
      // Philippine school year quarters (approximate)
      if (month >= 6 && month <= 8) return 'Q1';
      if (month >= 9 && month <= 11) return 'Q2';
      if (month >= 12 || month <= 2) return 'Q3';
      if (month >= 3 && month <= 5) return 'Q4';
      
      return 'Q1'; // Default
    } catch (e) {
      return 'Q1'; // Default on error
    }
  }

  double _calculateAverageGrade(List<Task> tasks) {
    if (tasks.isEmpty) return 0.0;
    
    double totalScore = 0.0;
    double totalMaxScore = 0.0;
    
    for (Task task in tasks) {
      try {
        double score = double.parse(task.score);
        double maxScore = task.maxScore ?? 100.0;
        
        totalScore += score;
        totalMaxScore += maxScore;
      } catch (e) {
        // Skip invalid scores
        continue;
      }
    }
    
    if (totalMaxScore == 0) return 0.0;
    
    // Return percentage
    return (totalScore / totalMaxScore) * 100;
  }

  String _convertToPrimaryGrade(double percentage) {
    // Philippine Primary Education Grading System
    if (percentage >= 90) return 'O'; // Outstanding
    if (percentage >= 85) return 'VS'; // Very Satisfactory
    if (percentage >= 80) return 'S'; // Satisfactory
    if (percentage >= 75) return 'FS'; // Fairly Satisfactory
    return 'DNME'; // Did Not Meet Expectations
  }

  String _generatePrimaryRemarks(double percentage) {
    if (percentage >= 90) return 'Outstanding performance';
    if (percentage >= 85) return 'Very satisfactory performance';
    if (percentage >= 80) return 'Satisfactory performance';
    if (percentage >= 75) return 'Fairly satisfactory performance';
    return 'Needs improvement';
  }

  // Message operations
  /// Mark a message as read by current parent
  Future<void> markMessageAsRead(String messageId) async {
    try {
      if (_firestoreService == null || _parentEmail == null) {
        print('⚠️ Cannot mark message as read: service or email not initialized');
        // Just update local cache for fallback
        _updateLocalMessageAsRead(messageId);
        return;
      }

      await _firestoreService!.markMessageAsRead(messageId, _parentEmail!);
      
      // Update local cache
      _updateLocalMessageAsRead(messageId);
      
      notifyListeners();
    } catch (e) {
      print('Error marking message as read: $e');
    }
  }

  void _updateLocalMessageAsRead(String messageId) {
    _messagesCache.forEach((childId, messages) {
      for (int i = 0; i < messages.length; i++) {
        if (messages[i].id == messageId) {
          messages[i] = Message(
            id: messages[i].id,
            childId: messages[i].childId,
            senderName: messages[i].senderName,
            senderRole: messages[i].senderRole,
            content: messages[i].content,
            date: messages[i].date,
            time: messages[i].time,
            isRead: true,
            attachment: messages[i].attachment,
          );
          break;
        }
      }
    });
  }

  // Error handling & offline support
  Future<void> _handleError(dynamic error) async {
    _error = error.toString();
    _isLoading = false;
    
    if (error.toString().contains('unavailable') || 
        error.toString().contains('network')) {
      _isOffline = true;
      // Load cached data from local storage
      await _loadCachedData();
    }
    
    notifyListeners();
  }

  Future<void> retry() async {
    _error = null;
    _isOffline = false;
    _isInitialized = false;
    notifyListeners();
    
    // Reinitialize with current parent phone
    String parentPhone = _auth?.currentUser?.phoneNumber ?? '+63912345678';
    await initialize(parentPhone);
  }

  // Cache management
  void _startCacheTimer() {
    _cacheTimer?.cancel();
    _cacheTimer = Timer(_cacheTimeout, () {
      _saveToLocalStorage();
    });
  }

  Future<void> _saveToLocalStorage() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      
      // Cache children data
      List<String> childrenJson = _children.map((c) => jsonEncode(c.toMap())).toList();
      await prefs.setStringList('cached_children', childrenJson);
      
      // Cache attendance data
      Map<String, List<String>> attendanceJson = {};
      _attendanceCache.forEach((childId, attendance) {
        attendanceJson[childId] = attendance.map((a) => jsonEncode(a.toMap())).toList();
      });
      await prefs.setString('cached_attendance', jsonEncode(attendanceJson));
      
      // Cache tasks data
      Map<String, List<String>> tasksJson = {};
      _tasksCache.forEach((childId, tasks) {
        tasksJson[childId] = tasks.map((t) => jsonEncode(t.toMap())).toList();
      });
      await prefs.setString('cached_tasks', jsonEncode(tasksJson));
      
      // Cache messages data
      Map<String, List<String>> messagesJson = {};
      _messagesCache.forEach((childId, messages) {
        messagesJson[childId] = messages.map((m) => jsonEncode(m.toMap())).toList();
      });
      await prefs.setString('cached_messages', jsonEncode(messagesJson));
      
    } catch (e) {
      print('Error saving to local storage: $e');
    }
  }

  Future<void> _loadCachedData() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      
      // Load children data
      List<String>? childrenJson = prefs.getStringList('cached_children');
      if (childrenJson != null) {
        _children = childrenJson
            .map((json) => Child.fromMap(jsonDecode(json)))
            .toList();
      }
      
      // Load attendance data
      String? attendanceJson = prefs.getString('cached_attendance');
      if (attendanceJson != null) {
        Map<String, dynamic> decoded = jsonDecode(attendanceJson);
        _attendanceCache = {};
        decoded.forEach((childId, attendanceList) {
          _attendanceCache[childId] = (attendanceList as List)
              .map((json) => Attendance.fromMap(jsonDecode(json)))
              .toList();
        });
      }
      
      // Load tasks data
      String? tasksJson = prefs.getString('cached_tasks');
      if (tasksJson != null) {
        Map<String, dynamic> decoded = jsonDecode(tasksJson);
        _tasksCache = {};
        decoded.forEach((childId, tasksList) {
          _tasksCache[childId] = (tasksList as List)
              .map((json) => Task.fromMap(jsonDecode(json)))
              .toList();
        });
      }
      
      // Load messages data
      String? messagesJson = prefs.getString('cached_messages');
      if (messagesJson != null) {
        Map<String, dynamic> decoded = jsonDecode(messagesJson);
        _messagesCache = {};
        decoded.forEach((childId, messagesList) {
          _messagesCache[childId] = (messagesList as List)
              .map((json) => Message.fromMap(jsonDecode(json)))
              .toList();
        });
      }
      
      // Regenerate quarter grades from cached tasks
      _tasksCache.forEach((childId, tasks) {
        _generateQuarterGradesForChild(childId);
      });
      
    } catch (e) {
      print('Error loading cached data: $e');
    }
  }

  // Utility methods
  void _setLoading(bool loading) {
    if (_isLoading != loading) {
      _isLoading = loading;
      // Use post-frame callback to avoid setState during build
      WidgetsBinding.instance.addPostFrameCallback((_) {
        notifyListeners();
      });
    }
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }

  // Refresh all real-time connections
  Future<void> refreshRealTimeConnections() async {
    if (!_isInitialized) return;
    
    try {
      print('🔄 Refreshing real-time connections for all children...');
      
      for (Child child in _children) {
        await _initializeChildData(child.id);
      }
      
      print('✅ All real-time connections refreshed successfully');
    } catch (e) {
      print('❌ Error refreshing real-time connections: $e');
    }
  }

  // Force refresh data for a specific child
  Future<void> refreshChildData(String childId) async {
    try {
      print('🔄 Refreshing data for child: $childId');
      await _initializeChildData(childId);
      print('✅ Data refreshed for child: $childId');
    } catch (e) {
      print('❌ Error refreshing data for child $childId: $e');
    }
  }

  // Check connection status and reconnect if needed
  void checkAndReconnect() {
    if (!_isInitialized) return;
    
    bool hasActiveConnections = _attendanceSubscriptions.values.any((sub) => !sub.isPaused) ||
                               _taskSubscriptions.values.any((sub) => !sub.isPaused) ||
                               _messageSubscriptions.values.any((sub) => !sub.isPaused);
    
    if (!hasActiveConnections) {
      print('⚠️ No active connections detected, attempting to reconnect...');
      refreshRealTimeConnections();
    }
  }

  // ========== NOTIFICATION METHODS ==========
  
  /// Show local notification for new attendance
  Future<void> _showAttendanceNotification(String studentName, String status) async {
    final emoji = status == 'present' ? '✅' : status == 'absent' ? '❌' : '⏰';
    final title = '$emoji Attendance Update';
    final body = '$studentName was marked $status';
    
    // Add to notification history (returns false if duplicate)
    final wasAdded = _addNotificationToHistory(
      type: NotificationType.attendance,
      title: title,
      body: body,
      data: {
        'studentName': studentName,
        'status': status,
      },
    );
    
    // Only show popup notification if it was actually added to history
    if (wasAdded) {
      await FCMService.showLocalNotificationDirect(
        title: title,
        body: body,
        payload: 'attendance',
      );
      print('📢 Attendance notification sent: $studentName - $status');
    }
  }

  /// Show local notification for graded task
  Future<void> _showTaskGradedNotification(String studentName, String taskTitle, String score, double perfectScore) async {
    final scoreValue = double.tryParse(score) ?? 0.0;
    final percentage = (scoreValue / perfectScore * 100).toStringAsFixed(1);
    final title = '📝 New Grade';
    final body = '$studentName: $taskTitle - $score/$perfectScore ($percentage%)';
    
    // Add to notification history (returns false if duplicate)
    final wasAdded = _addNotificationToHistory(
      type: NotificationType.gradeUpdate,
      title: title,
      body: body,
      data: {
        'studentName': studentName,
        'taskTitle': taskTitle,
        'score': score,
        'perfectScore': perfectScore.toString(),
        'percentage': percentage,
      },
    );
    
    // Only show popup notification if it was actually added to history
    if (wasAdded) {
      await FCMService.showLocalNotificationDirect(
        title: title,
        body: body,
        payload: 'task_graded',
      );
      print('📢 Task graded notification sent: $studentName - $taskTitle');
    }
  }

  /// Show local notification for new message
  Future<void> _showMessageNotification(String studentName, String senderName, String content) async {
    final title = '💬 New Message from $senderName';
    final body = 'About $studentName: ${content.length > 50 ? content.substring(0, 50) + '...' : content}';
    
    // Add to notification history (returns false if duplicate)
    final wasAdded = _addNotificationToHistory(
      type: NotificationType.newMessage,
      title: title,
      body: body,
      data: {
        'studentName': studentName,
        'senderName': senderName,
        'content': content,
      },
    );
    
    // Only show popup notification if it was actually added to history
    if (wasAdded) {
      await FCMService.showLocalNotificationDirect(
        title: title,
        body: body,
        payload: 'message',
      );
      print('📢 Message notification sent: From $senderName about $studentName');
    }
  }

  /// Show local notification for new student added
  Future<void> _showNewStudentNotification(String studentName, String grade, String section) async {
    final title = '🎉 New Student Added';
    final body = '$studentName has been linked to your account ($grade - $section)';
    
    // Add to notification history (returns false if duplicate)
    final wasAdded = _addNotificationToHistory(
      type: NotificationType.newStudent,
      title: title,
      body: body,
      data: {
        'studentName': studentName,
        'grade': grade,
        'section': section,
      },
    );
    
    // Only show popup notification if it was actually added to history
    if (wasAdded) {
      await FCMService.showLocalNotificationDirect(
        title: title,
        body: body,
        payload: 'new_student',
      );
      print('📢 New student notification sent: $studentName');
    }
  }
  
  /// Add notification to history
  /// Returns true if notification was added, false if it was a duplicate
  bool _addNotificationToHistory({
    required NotificationType type,
    required String title,
    required String body,
    Map<String, dynamic>? data,
  }) {
    final timestamp = DateTime.now();
    final notificationId = '${type.name}_${title}_${timestamp.millisecondsSinceEpoch}';
    
    // Check if notification was already delivered using tracking service
    // This prevents showing the same notification twice across app sessions
    if (_notificationTracking.isNotificationDelivered(notificationId)) {
      print('⚠️ Notification already delivered (tracking service): $notificationId');
      return false;
    }
    
    // Check if a similar notification already exists in this session (prevent duplicates)
    // Compare by type, title, and body within the last 5 minutes
    final fiveMinutesAgo = timestamp.subtract(const Duration(minutes: 5));
    final isDuplicate = _notificationHistory.any((n) =>
      n.type == type &&
      n.title == title &&
      n.body == body &&
      n.timestamp.isAfter(fiveMinutesAgo)
    );
    
    if (isDuplicate) {
      print('⚠️ Duplicate notification prevented (5-min window): $title');
      return false; // Don't add duplicate
    }
    
    final notification = NotificationItem(
      id: notificationId,
      type: type,
      title: title,
      body: body,
      timestamp: timestamp,
      isRead: false,
      data: data,
    );
    
    // Mark as delivered in tracking service
    _notificationTracking.markAsDelivered(notificationId, timestamp);
    
    _notificationHistory.insert(0, notification); // Add to beginning
    _unreadNotificationCount++;
    
    // Keep only last 50 notifications
    if (_notificationHistory.length > 50) {
      _notificationHistory.removeLast();
    }
    
    // Save to persistent storage
    _saveNotificationsToStorage();
    
    notifyListeners();
    return true; // Successfully added
  }
  
  /// Save notifications to SharedPreferences
  Future<void> _saveNotificationsToStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final notificationsJson = _notificationHistory.map((n) => {
        'id': n.id,
        'type': n.type.index,
        'title': n.title,
        'body': n.body,
        'timestamp': n.timestamp.millisecondsSinceEpoch,
        'isRead': n.isRead,
        'data': n.data,
      }).toList();
      
      await prefs.setString('fled_notifications', jsonEncode(notificationsJson));
      print('💾 Saved ${_notificationHistory.length} notifications to storage');
    } catch (e) {
      print('❌ Error saving notifications: $e');
    }
  }
  
  /// Load notifications from SharedPreferences
  Future<void> loadNotificationsFromStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final notificationsString = prefs.getString('fled_notifications');
      
      if (notificationsString != null) {
        final List<dynamic> notificationsJson = jsonDecode(notificationsString);
        _notificationHistory.clear();
        
        for (var json in notificationsJson) {
          _notificationHistory.add(NotificationItem(
            id: json['id'] as String,
            type: NotificationType.values[json['type'] as int],
            title: json['title'] as String,
            body: json['body'] as String,
            timestamp: DateTime.fromMillisecondsSinceEpoch(json['timestamp'] as int),
            isRead: json['isRead'] as bool,
            data: json['data'] as Map<String, dynamic>?,
          ));
        }
        
        // Count unread notifications from loaded history
        _unreadNotificationCount = _notificationHistory.where((n) => !n.isRead).length;
        print('📥 Loaded ${_notificationHistory.length} notifications from storage ($_unreadNotificationCount unread)');
        notifyListeners();
      }
    } catch (e) {
      print('❌ Error loading notifications: $e');
    }
  }
  
  /// Clear all notifications
  void clearAllNotifications() {
    _notificationHistory.clear();
    _unreadNotificationCount = 0;
    _saveNotificationsToStorage();
    notifyListeners();
  }
  
  /// Mark notification as read
  void markNotificationAsRead(String notificationId) {
    final index = _notificationHistory.indexWhere((n) => n.id == notificationId);
    if (index != -1 && !_notificationHistory[index].isRead) {
      _notificationHistory[index] = _notificationHistory[index].copyWith(isRead: true);
      _unreadNotificationCount = (_unreadNotificationCount - 1).clamp(0, double.infinity).toInt();
      _saveNotificationsToStorage();
      notifyListeners();
    }
  }
  
  /// Mark all notifications as read
  void markAllNotificationsAsRead() {
    for (int i = 0; i < _notificationHistory.length; i++) {
      if (!_notificationHistory[i].isRead) {
        _notificationHistory[i] = _notificationHistory[i].copyWith(isRead: true);
      }
    }
    _unreadNotificationCount = 0;
    _saveNotificationsToStorage();
    notifyListeners();
  }

  // Cleanup
  @override
  void dispose() {
    _childrenSubscription?.cancel();
    _attendanceSubscriptions.values.forEach((sub) => sub.cancel());
    _taskSubscriptions.values.forEach((sub) => sub.cancel());
    _messageSubscriptions.values.forEach((sub) => sub.cancel());
    _cacheTimer?.cancel();
    super.dispose();
  }
}