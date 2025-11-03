import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'fcm_service.dart';

/// Google Sign-In Service Class
class GoogleSignInService {
  static final FirebaseAuth _auth = FirebaseAuth.instance;
  static final GoogleSignIn _googleSignIn = GoogleSignIn.instance;
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static bool isInitialized = false;

  /// Normalize email to document ID (prevents duplicates)
  static String normalizeEmailToId(String email) {
    final normalized = email.trim().toLowerCase();
    return base64Url.encode(utf8.encode(normalized));
  }

  /// Initialize Google Sign-In with server client ID
  static Future<void> initSignIn() async {
    if (!isInitialized) {
      await _googleSignIn.initialize(
        serverClientId:
            '788493358840-cgsiv43m8glo3ioceu2s6bkei9ocudld.apps.googleusercontent.com',
      );
      isInitialized = true;
    }
  }

  /// Sign in with Google
  static Future<UserCredential?> signInWithGoogle() async {
    try {
      print('🔐 Starting Google sign-in...');
      
      await initSignIn();

      final GoogleSignInAccount googleUser = await _googleSignIn.authenticate();
      
      print('✅ Google account authenticated: ${googleUser.email}');

      final idToken = googleUser.authentication.idToken;
      final authorizationClient = googleUser.authorizationClient;

      GoogleSignInClientAuthorization? authorization =
          await authorizationClient.authorizationForScopes(['email', 'profile']);

      final accessToken = authorization?.accessToken;

      if (accessToken == null) {
        final authorization2 =
            await authorizationClient.authorizationForScopes(['email', 'profile']);
        
        if (authorization2?.accessToken == null) {
          throw FirebaseAuthException(
            code: 'missing-access-token',
            message: 'Failed to obtain access token from Google',
          );
        }
        authorization = authorization2;
      }

      final credential = GoogleAuthProvider.credential(
        accessToken: authorization!.accessToken,
        idToken: idToken,
      );

      final UserCredential userCredential =
          await _auth.signInWithCredential(credential);

      final User? user = userCredential.user;

      if (user != null) {
        print('✅ Firebase sign-in successful: ${user.email}');
        
        // Create or update user document
        await _createOrUpdateUserDocument(user);

        return userCredential;
      }

      return null;
    } catch (e) {
      print('❌ Google sign-in error: $e');
      rethrow;
    }
  }

  /// Create or update user document in Firestore
  static Future<void> _createOrUpdateUserDocument(User user) async {
    try {
      // Create/update in 'users' collection
      final userRef = _firestore.collection('users').doc(user.uid);
      final userDocSnapshot = await userRef.get();

      if (!userDocSnapshot.exists) {
        await userRef.set({
          'uid': user.uid,
          'email': user.email,
          'name': user.displayName ?? '',
          'photoURL': user.photoURL ?? '',
          'provider': 'google',
          'createdAt': FieldValue.serverTimestamp(),
        });
      } else {
        await userRef.update({
          'name': user.displayName ?? '',
          'photoURL': user.photoURL ?? '',
        });
      }

      // Update parent document in 'parents' collection if exists
      final parentId = normalizeEmailToId(user.email!);
      DocumentReference parentRef = _firestore.collection('parents').doc(parentId);
      DocumentSnapshot parentDoc = await parentRef.get();

      // If normalized ID doesn't exist, check for legacy document
      if (!parentDoc.exists) {
        final QuerySnapshot legacyParentSnapshot = await _firestore
            .collection('parents')
            .where('email', isEqualTo: user.email)
            .limit(1)
            .get();

        if (legacyParentSnapshot.docs.isNotEmpty) {
          print('⚠️ Found legacy parent document, will migrate on next getUserChildren() call');
          // Update the legacy document for now
          parentRef = legacyParentSnapshot.docs.first.reference;
          parentDoc = legacyParentSnapshot.docs.first;
        }
      }

      if (parentDoc.exists) {
        await parentRef.update({
          'name': user.displayName ?? parentDoc.get('name'),
          'lastLoginAt': FieldValue.serverTimestamp(),
        });
        print('✅ Updated parent document in parents collection');
      } else {
        print('⚠️ No parent document found for ${user.email}');
      }
    } catch (e) {
      print('❌ Error creating/updating user: $e');
      rethrow;
    }
  }

  /// Get user's children (students) by email - REAL-TIME STREAM
  static Stream<List<DocumentSnapshot>> getUserChildrenStream() {
    final user = _auth.currentUser;
    if (user == null || user.email == null) {
      print('❌ No authenticated user or email');
      return Stream.value([]);
    }

    print('🔍 Setting up real-time stream for parent with email: ${user.email}');

    final parentId = normalizeEmailToId(user.email!);
    
    return _firestore
        .collection('parents')
        .doc(parentId)
        .snapshots()
        .asyncMap((parentSnapshot) async {
      // Handle legacy documents if needed
      DocumentSnapshot? parentDoc = parentSnapshot;
      
      if (!parentDoc.exists) {
        print('⚠️ Parent document not found with normalized ID: $parentId');
        print('🔄 Trying legacy query method...');
        
        final QuerySnapshot parentQuerySnapshot = await _firestore
            .collection('parents')
            .where('email', isEqualTo: user.email)
            .limit(1)
            .get();

        if (parentQuerySnapshot.docs.isEmpty) {
          print('❌ No parent document found for ${user.email}');
          return <DocumentSnapshot>[];
        }

        final oldDoc = parentQuerySnapshot.docs.first;
        print('✅ Found legacy parent document: ${oldDoc.id}');
        
        // Migrate to normalized structure
        try {
          final oldData = oldDoc.data() as Map<String, dynamic>;
          await _firestore.collection('parents').doc(parentId).set({
            ...oldData,
            'migratedFrom': oldDoc.id,
            'migratedAt': FieldValue.serverTimestamp(),
          });
          print('✅ Successfully migrated parent document to ID: $parentId');
          
          parentDoc = await _firestore.collection('parents').doc(parentId).get();
        } catch (migrationError) {
          print('❌ Migration failed: $migrationError');
          parentDoc = oldDoc;
        }
      }

      // Get linkedStudentIds from parent document
      final parentData = parentDoc.data() as Map<String, dynamic>;
      final List<dynamic> linkedStudentIds = parentData['linkedStudentIds'] ?? [];

      print('🔄 Real-time update: Found ${linkedStudentIds.length} linked students');

      if (linkedStudentIds.isEmpty) {
        return <DocumentSnapshot>[];
      }

      // Fetch all student documents
      List<DocumentSnapshot> students = [];
      for (String studentId in linkedStudentIds) {
        final studentDoc = await _firestore
            .collection('students')
            .doc(studentId)
            .get();
        
        if (studentDoc.exists) {
          students.add(studentDoc);
          print('   ✅ Fetched student: ${studentDoc.id} - ${studentDoc.get('name')}');
        }
      }

      print('✅ Total students in stream: ${students.length}');
      return students;
    });
  }

  /// Get user's children (students) by email - ONE-TIME FETCH (kept for backward compatibility)
  static Future<List<DocumentSnapshot>> getUserChildren() async {
    try {
      final user = _auth.currentUser;
      if (user == null || user.email == null) {
        print('❌ No authenticated user or email');
        return [];
      }

      print('🔍 Looking for parent with email: ${user.email}');

      // Try new normalized ID approach first
      final parentId = normalizeEmailToId(user.email!);
      DocumentSnapshot? parentDoc = await _firestore
          .collection('parents')
          .doc(parentId)
          .get();

      // If not found, fall back to old query method and migrate
      if (!parentDoc.exists) {
        print('⚠️ Parent document not found with normalized ID: $parentId');
        print('🔄 Trying legacy query method...');
        
        final QuerySnapshot parentSnapshot = await _firestore
            .collection('parents')
            .where('email', isEqualTo: user.email)
            .limit(1)
            .get();

        if (parentSnapshot.docs.isEmpty) {
          print('❌ No parent document found for ${user.email}');
          return [];
        }

        // Found old document - migrate it to new normalized ID structure
        final oldDoc = parentSnapshot.docs.first;
        print('✅ Found legacy parent document: ${oldDoc.id}');
        print('🔄 Migrating to normalized ID structure...');
        
        try {
          // Copy data to new normalized ID document
          final oldData = oldDoc.data() as Map<String, dynamic>;
          await _firestore.collection('parents').doc(parentId).set({
            ...oldData,
            'migratedFrom': oldDoc.id,
            'migratedAt': FieldValue.serverTimestamp(),
          });
          
          print('✅ Successfully migrated parent document to ID: $parentId');
          
          // Delete old document (optional - comment out if you want to keep it)
          // await oldDoc.reference.delete();
          // print('✅ Deleted old parent document: ${oldDoc.id}');
          
          // Fetch the newly created document
          parentDoc = await _firestore.collection('parents').doc(parentId).get();
        } catch (migrationError) {
          print('❌ Migration failed: $migrationError');
          print('⚠️ Using old document for this session');
          parentDoc = oldDoc;
        }
      } else {
        print('✅ Found parent with normalized ID: $parentId');
      }

      // Get linkedStudentIds from parent document
      final parentData = parentDoc.data() as Map<String, dynamic>;
      final List<dynamic> linkedStudentIds = parentData['linkedStudentIds'] ?? [];

      print('✅ Found parent with ${linkedStudentIds.length} linked students');
      print('   Student IDs: $linkedStudentIds');

      if (linkedStudentIds.isEmpty) {
        return [];
      }

      // Fetch all student documents using the IDs
      List<DocumentSnapshot> students = [];
      for (String studentId in linkedStudentIds) {
        final studentDoc = await _firestore
            .collection('students')
            .doc(studentId)
            .get();
        
        if (studentDoc.exists) {
          students.add(studentDoc);
          print('   ✅ Fetched student: ${studentDoc.id}');
        }
      }

      print('✅ Total students fetched: ${students.length}');
      
      return students;
    } catch (e) {
      print('❌ Error getting children: $e');
      return [];
    }
  }

  /// Check if user has linked children
  static Future<bool> hasLinkedChildren() async {
    final children = await getUserChildren();
    return children.isNotEmpty;
  }

  /// Get teacher info for a student
  static Future<DocumentSnapshot?> getTeacherForStudent(String studentId) async {
    try {
      final studentDoc = await _firestore.collection('students').doc(studentId).get();
      if (!studentDoc.exists) {
        print('❌ Student document not found: $studentId');
        return null;
      }
      
      final ownerUid = studentDoc.get('ownerUid') as String?;
      if (ownerUid == null) {
        print('❌ No ownerUid found for student: $studentId');
        return null;
      }
      
      final teacherDoc = await _firestore.collection('users').doc(ownerUid).get();
      if (!teacherDoc.exists) {
        print('❌ Teacher document not found: $ownerUid');
        return null;
      }
      
      print('✅ Found teacher for student $studentId: ${teacherDoc.get('name')}');
      return teacherDoc;
    } catch (e) {
      print('❌ Error getting teacher for student: $e');
      return null;
    }
  }

  /// Sign out from both Google and Firebase
  static Future<void> signOut() async {
    try {
      // Remove FCM token before signing out
      await FCMService.removeFCMToken();
      await FCMService.deleteToken();
      
      await _googleSignIn.signOut();
      await _auth.signOut();
      print('✅ Signed out successfully');
    } catch (e) {
      print('❌ Error signing out: $e');
      rethrow;
    }
  }

  /// Get current user
  static User? getCurrentUser() {
    return _auth.currentUser;
  }
}
