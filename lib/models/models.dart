import 'package:cloud_firestore/cloud_firestore.dart';

class Child {
  final String id;
  final String name;
  final String grade;
  final String section;
  final String teacher;
  final String profileImageUrl;
  final String status; // present, absent, late

  Child({
    required this.id,
    required this.name,
    required this.grade,
    required this.section,
    required this.teacher,
    this.profileImageUrl = '',
    this.status = 'present',
  });

  // Firestore integration methods - Updated for real Firebase structure
  factory Child.fromMap(Map<String, dynamic> map) {
    return Child(
      id: map['studentId'] ?? map['id'] ?? '',  // Use studentId as primary ID
      name: map['name'] ?? '',
      grade: map['grade'] ?? '',
      section: map['sectionName'] ?? 'Section ${map['sectionId']?.substring(0, 8) ?? 'Unknown'}', // Use real section name
      teacher: map['teacherName'] ?? map['teacher'] ?? 'Unknown Teacher',
      profileImageUrl: map['profileImageUrl'] ?? '',
      status: map['status'] ?? map['currentStatus'] ?? 'unknown',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'grade': grade,
      'section': section,
      'teacherName': teacher,
      'profileImageUrl': profileImageUrl,
      'status': status,
    };
  }

  // Factory for FLED Firestore student document
  factory Child.fromFirestoreStudent(Map<String, dynamic> studentDoc) {
    return Child(
      id: studentDoc['id'] ?? '',
      name: studentDoc['name'] ?? '',
      grade: studentDoc['grade'] ?? '',
      section: studentDoc['section'] ?? '',
      teacher: studentDoc['teacherName'] ?? '',
      profileImageUrl: studentDoc['profileImageUrl'] ?? '',
      status: studentDoc['currentStatus'] ?? 'unknown',
    );
  }
}

class Attendance {
  final String id;
  final String childId;
  final String date;
  final String status; // present, absent, late
  final String? remarks;
  final String timeIn;
  final String? timeOut;

  Attendance({
    required this.id,
    required this.childId,
    required this.date,
    required this.status,
    this.remarks,
    this.timeIn = '',
    this.timeOut,
  });

  // Firestore integration methods
  factory Attendance.fromMap(Map<String, dynamic> map) {
    return Attendance(
      id: map['id'] ?? '',
      childId: map['studentId'] ?? '',
      date: map['date'] ?? '',
      status: map['status'] ?? 'unknown',
      remarks: map['notes'],
      timeIn: map['timeIn'] ?? '',
      timeOut: map['timeOut'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'studentId': childId,
      'date': date,
      'status': status,
      'notes': remarks,
      'timeIn': timeIn,
      'timeOut': timeOut,
    };
  }

  // Factory for FLED Firestore attendanceSessions document
  factory Attendance.fromFirestoreSession(Map<String, dynamic> sessionDoc) {
    return Attendance(
      id: sessionDoc['id'] ?? '',
      childId: sessionDoc['studentId'] ?? '',
      date: _formatDate(sessionDoc['date']),
      status: sessionDoc['status'] ?? 'unknown',
      timeIn: sessionDoc['timeIn'] ?? '',
      timeOut: sessionDoc['timeOut'] ?? '',
      remarks: sessionDoc['notes'],
    );
  }

  static String _formatDate(dynamic dateValue) {
    if (dateValue == null) return '';
    if (dateValue is String) return dateValue;
    // Handle Firestore Timestamp if needed
    return dateValue.toString();
  }
}

class Task {
  final String id;
  final String childId;
  final String subject;
  final String title;
  final String score;
  final String date;
  final String type; // quiz, assignment, exam
  final String? remarks;
  final double? maxScore;
  final String? teacherName;

  Task({
    required this.id,
    required this.childId,
    required this.subject,
    required this.title,
    required this.score,
    required this.date,
    this.type = 'assignment',
    this.remarks,
    this.maxScore,
    this.teacherName,
  });

  // Firestore integration methods
  factory Task.fromMap(Map<String, dynamic> map) {
    return Task(
      id: map['id'] ?? '',
      childId: map['studentId'] ?? '',
      subject: map['subject'] ?? '',
      title: map['title'] ?? '',
      score: map['score']?.toString() ?? '0',
      date: map['date'] ?? '',
      type: map['type'] ?? 'assignment',
      remarks: map['remarks'],
      maxScore: map['maxScore']?.toDouble(),
      teacherName: map['teacherName'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'studentId': childId,
      'subject': subject,
      'title': title,
      'score': score,
      'date': date,
      'type': type,
      'remarks': remarks,
      'maxScore': maxScore,
      'teacherName': teacherName,
    };
  }
}

class MessageReply {
  final String content;
  final String role; // teacher, parent
  final String senderName;
  final String senderUid;
  final DateTime timestamp;

  MessageReply({
    required this.content,
    required this.role,
    required this.senderName,
    required this.senderUid,
    required this.timestamp,
  });

  factory MessageReply.fromMap(Map<String, dynamic> map) {
    return MessageReply(
      content: map['content'] ?? '',
      role: map['role'] ?? 'parent',
      senderName: map['senderName'] ?? '',
      senderUid: map['senderUid'] ?? '',
      timestamp: (map['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'content': content,
      'role': role,
      'senderName': senderName,
      'senderUid': senderUid,
      'timestamp': Timestamp.fromDate(timestamp),
    };
  }
}

class Message {
  final String id;
  final String childId;
  final String senderName;
  final String senderRole; // teacher, admin, parent
  final String content;
  final String date;
  final String time;
  final bool isRead;
  final String? attachment;
  final String? subject;
  final String? ownerUid;
  final String? sectionId;
  final List<MessageReply> replies;

  Message({
    required this.id,
    required this.childId,
    required this.senderName,
    required this.senderRole,
    required this.content,
    required this.date,
    required this.time,
    this.isRead = false,
    this.attachment,
    this.subject,
    this.ownerUid,
    this.sectionId,
    this.replies = const [],
  });

  // Firestore integration methods
  factory Message.fromMap(Map<String, dynamic> map) {
    // Parse replies if they exist
    List<MessageReply> repliesList = [];
    if (map['replies'] != null && map['replies'] is List) {
      repliesList = (map['replies'] as List)
          .map((replyMap) => MessageReply.fromMap(replyMap as Map<String, dynamic>))
          .toList();
    }

    return Message(
      id: map['id'] ?? '',
      childId: map['studentId'] ?? '',
      senderName: map['senderName'] ?? '',
      senderRole: map['senderRole'] ?? 'unknown',
      content: map['message'] ?? map['content'] ?? '',
      date: map['date'] ?? '',
      time: map['time'] ?? '',
      isRead: map['isRead'] ?? false,
      attachment: map['attachment'],
      subject: map['subject'],
      ownerUid: map['ownerUid'],
      sectionId: map['sectionId'],
      replies: repliesList,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'studentId': childId,
      'senderName': senderName,
      'senderRole': senderRole,
      'message': content,
      'content': content,
      'date': date,
      'time': time,
      'isRead': isRead,
      'attachment': attachment,
      'subject': subject,
      'ownerUid': ownerUid,
      'sectionId': sectionId,
      'replies': replies.map((reply) => reply.toMap()).toList(),
    };
  }
}

class Parent {
  final String id;
  final String name;
  final String phoneNumber;
  final String email;
  final List<String> childrenIds;

  Parent({
    required this.id,
    required this.name,
    required this.phoneNumber,
    required this.email,
    required this.childrenIds,
  });

  // Firestore integration methods
  factory Parent.fromMap(Map<String, dynamic> map) {
    return Parent(
      id: map['id'] ?? '',
      name: map['name'] ?? '',
      phoneNumber: map['phoneNumber'] ?? '',
      email: map['email'] ?? '',
      childrenIds: List<String>.from(map['childrenIds'] ?? []),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'phoneNumber': phoneNumber,
      'email': email,
      'childrenIds': childrenIds,
    };
  }
}

class QuarterGrade {
  final String id;
  final String childId;
  final String subject;
  final String quarter; // Q1, Q2, Q3, Q4
  final double grade;
  final String letterGrade; // O, VS, S, FS, DNME for Philippine primary
  final String remarks;
  final String teacher;
  final String academicYear;

  QuarterGrade({
    required this.id,
    required this.childId,
    required this.subject,
    required this.quarter,
    required this.grade,
    required this.letterGrade,
    required this.remarks,
    required this.teacher,
    required this.academicYear,
  });

  // Firestore integration methods
  factory QuarterGrade.fromMap(Map<String, dynamic> map) {
    return QuarterGrade(
      id: map['id'] ?? '',
      childId: map['childId'] ?? '',
      subject: map['subject'] ?? '',
      quarter: map['quarter'] ?? 'Q1',
      grade: map['grade']?.toDouble() ?? 0.0,
      letterGrade: map['letterGrade'] ?? 'DNME',
      remarks: map['remarks'] ?? '',
      teacher: map['teacher'] ?? '',
      academicYear: map['academicYear'] ?? '2024-2025',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'childId': childId,
      'subject': subject,
      'quarter': quarter,
      'grade': grade,
      'letterGrade': letterGrade,
      'remarks': remarks,
      'teacher': teacher,
      'academicYear': academicYear,
    };
  }
}