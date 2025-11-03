# 🔄 Migration Guide: Phone OTP → Google OAuth

## ⚠️ Important: API Compatibility Issue

The `google_sign_in` package version 6.2.1 has platform-specific APIs that differ from the standard Flutter mobile implementation. Before proceeding, we need to:

1. Check which platform you're targeting (Android/iOS mobile vs Web/Desktop)
2. Install the correct dependencies
3. Configure platform-specific files

---

## 📋 Pre-Migration Checklist

### ✅ What You Need Before Starting:

1. **Firebase Console Access**
   - Admin access to project: `fledd-2e273`
   - Ability to enable Google Auth provider
   - Ability to add SHA-1 fingerprints

2. **Student Data Requirements**
   - Existing students have `parentPhone` field
   - Teachers must add `parentEmail` field to student records
   - Migration script will help populate missing emails

3. **Teacher Coordination**
   - Teachers need to collect parent email addresses
   - Teachers update student records in Firebase Console or web dashboard
   - Communication to parents about authentication change

---

## 🔧 Step-by-Step Implementation

### STEP 1: Enable Google Authentication in Firebase Console

1. Go to [Firebase Console](https://console.firebase.google.com/)
2. Select project: `fledd-2e273`
3. Navigate to **Authentication** → **Sign-in method**
4. Click on **Google** provider
5. Click **Enable**
6. Set support email (your email)
7. Click **Save**

### STEP 2: Add SHA-1 Fingerprint (Already Done ✅)

You already added:
```
56:89:CA:DA:1C:51:4D:EA:57:7B:95:C2:B1:A2:75:B8:19:A2:32:C0
```

### STEP 3: Download Updated `google-services.json`

1. Firebase Console → Project Settings
2. Scroll to **Your apps** → Android app
3. Click **Download google-services.json**
4. Replace file in: `/Users/jhonrussellrodriguez/appproj/fleddm/android/app/google-services.json`

---

## 📱 Platform-Specific Configuration

### Android Configuration

#### A. Update `android/app/build.gradle.kts`

Add at the bottom (after dependencies block):

```kotlin
apply(plugin = "com.google.gms.google-services")
```

Ensure minSdk is at least 21:

```kotlin
defaultConfig {
    minSdk = 21
}
```

#### B. Update `android/build.gradle.kts`

Add Google Services classpath:

```kotlin
buildscript {
    dependencies {
        classpath("com.google.gms:google-services:4.4.0")
    }
}
```

---

### iOS Configuration

#### A. Update `ios/Runner/Info.plist`

Add before the final `</dict>` tag:

```xml
<!-- Google Sign-In -->
<key>CFBundleURLTypes</key>
<array>
    <dict>
        <key>CFBundleTypeRole</key>
        <string>Editor</string>
        <key>CFBundleURLSchemes</key>
        <array>
            <!-- Replace with your REVERSED_CLIENT_ID from GoogleService-Info.plist -->
            <string>com.googleusercontent.apps.484988555302-XXXXXXXX</string>
        </array>
    </dict>
</array>
```

#### B. Download `GoogleService-Info.plist`

1. Firebase Console → Project Settings → iOS app
2. Download `GoogleService-Info.plist`
3. Add to `/Users/jhonrussellrodriguez/appproj/fleddm/ios/Runner/`
4. Open the file and find `REVERSED_CLIENT_ID`
5. Copy that value to `Info.plist` (replace the XXXXXXXX above)

---

## 💾 Database Migration

### Option A: Manual Migration (Small Number of Students)

For each student in Firebase Console:

1. Go to Firestore → `students` collection
2. Open each student document
3. Add new field: `parentEmail` = "parent@example.com"
4. Keep `parentPhone` field (for backward compatibility)

### Option B: Automated Migration Script

Create `lib/utils/migrate_to_email.dart`:

```dart
import 'package:cloud_firestore/cloud_firestore.dart';

class MigrationHelper {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Migrate students from parentPhone to parentEmail
  /// This is a ONE-TIME operation for existing students
  static Future<void> migrateStudentsToEmail() async {
    try {
      print('🔄 Starting migration...');
      
      // Get all students
      final QuerySnapshot studentsSnapshot = 
          await _firestore.collection('students').get();
      
      int migratedCount = 0;
      int skippedCount = 0;
      
      for (var doc in studentsSnapshot.docs) {
        final data = doc.data() as Map<String, dynamic>;
        
        // Skip if already has parentEmail
        if (data.containsKey('parentEmail') && 
            data['parentEmail'] != null && 
            data['parentEmail'].toString().isNotEmpty) {
          print('⏭️  Skipping ${doc.id} - already has parentEmail');
          skippedCount++;
          continue;
        }
        
        // OPTION 1: If you have email-phone mapping, use it
        // final parentPhone = data['parentPhone'];
        // final parentEmail = await lookupEmailForPhone(parentPhone);
        
        // OPTION 2: Use a default pattern (NOT RECOMMENDED for production)
        // final studentId = data['studentId'];
        // final parentEmail = 'parent_${studentId}@temporary.fled.com';
        
        // OPTION 3: Wait for teacher to manually add email
        print('⚠️  ${doc.id} needs manual email entry');
        continue;
        
        // Uncomment to actually update:
        // await doc.reference.update({
        //   'parentEmail': parentEmail,
        //   'migrationDate': FieldValue.serverTimestamp(),
        // });
        // migratedCount++;
        // print('✅ Migrated ${doc.id}');
      }
      
      print('🎉 Migration complete!');
      print('✅ Migrated: $migratedCount students');
      print('⏭️  Skipped: $skippedCount students (already had email)');
      print('⚠️  Remaining: ${studentsSnapshot.docs.length - migratedCount - skippedCount} students need manual entry');
      
    } catch (e) {
      print('❌ Migration error: $e');
      rethrow;
    }
  }
}
```

### Running the Migration:

**IMPORTANT**: Test in a development environment first!

```dart
// In main.dart or a debug screen
import 'utils/migrate_to_email.dart';

// Call this ONCE
await MigrationHelper.migrateStudentsToEmail();
```

---

## 🔐 Update Firestore Security Rules

Replace phone-based rules with email-based rules:

### OLD Rules (Phone-based):
```javascript
match /students/{studentId} {
  allow read: if request.auth != null && 
                 request.auth.token.phone_number == resource.data.parentPhone;
}
```

### NEW Rules (Email-based):
```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    
    // Helper functions
    function isSignedIn() {
      return request.auth != null;
    }
    
    function isParentOf(studentId) {
      return isSignedIn() && 
        get(/databases/$(database)/documents/students/$(studentId)).data.parentEmail == request.auth.token.email;
    }
    
    // Users collection
    match /users/{userId} {
      allow read, write: if isSignedIn() && request.auth.uid == userId;
    }
    
    // Students collection
    match /students/{studentId} {
      allow read: if isParentOf(studentId);
      allow write: if false; // Only teachers can modify
    }
    
    // Attendance sessions
    match /attendanceSessions/{sessionId} {
      allow read: if isSignedIn();
      // TODO: Add logic to check if parent owns any students in this session
    }
    
    // Task scores
    match /taskScores/{taskId} {
      allow read: if isSignedIn();
      // TODO: Add logic to check if parent owns any students with scores
    }
    
    // Messages
    match /messages/{messageId} {
      allow read: if isSignedIn();
      // TODO: Add logic to check if message is for parent's students
    }
  }
}
```

---

## 🚀 Implementation Code

### 1. Google Login Screen

Create `lib/screens/google_login_screen.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/google_sign_in_service.dart';

class GoogleLoginScreen extends StatefulWidget {
  const GoogleLoginScreen({super.key});

  @override
  State<GoogleLoginScreen> createState() => _GoogleLoginScreenState();
}

class _GoogleLoginScreenState extends State<GoogleLoginScreen> {
  bool _isLoading = false;
  String? _errorMessage;

  Future<void> _handleGoogleSignIn() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final userCredential = await GoogleSignInService.signInWithGoogle();

      if (userCredential != null) {
        // Check if user has linked children
        final hasChildren = await GoogleSignInService.hasLinkedChildren();

        if (!hasChildren && mounted) {
          // Sign out if no children found
          await GoogleSignInService.signOut();
          
          setState(() {
            _errorMessage = 'No children found for your email address.\\n\\n'
                'Please ask your child\\'s teacher to link your email '
                '(${userCredential.user?.email}) to their student profile.';
            _isLoading = false;
          });
          return;
        }

        // Success - AuthWrapper will handle navigation
        if (mounted) {
          // Navigation will happen automatically via auth state stream
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Sign-in failed: ${e.toString()}';
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Logo
              const Icon(
                Icons.family_restroom,
                size: 80,
                color: Colors.blue,
              ),
              const SizedBox(height: 16),
              
              // App Name
              const Text(
                'FLED',
                style: TextStyle(
                  fontSize: 48,
                  fontWeight: FontWeight.bold,
                  color: Colors.blue,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              
              // Subtitle
              const Text(
                'Family Link Educational Dashboard',
                style: TextStyle(fontSize: 16, color: Colors.grey),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 48),

              // Error Message
              if (_errorMessage != null) ...[
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    border: Border.all(color: Colors.red.shade300),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.error_outline, color: Colors.red.shade700),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: TextStyle(color: Colors.red.shade900),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
              ],

              // Google Sign In Button
              if (_isLoading)
                const Center(child: CircularProgressIndicator())
              else
                ElevatedButton.icon(
                  onPressed: _handleGoogleSignIn,
                  icon: Image.network(
                    'https://www.gstatic.com/firebasejs/ui/2.0.0/images/auth/google.svg',
                    height: 24,
                    errorBuilder: (context, error, stackTrace) =>
                        const Icon(Icons.login),
                  ),
                  label: const Text(
                    'Sign in with Google',
                    style: TextStyle(fontSize: 16),
                  ),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.all(16),
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.black87,
                    elevation: 2,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                      side: const BorderSide(color: Colors.grey, width: 1),
                    ),
                  ),
                ),
              
              const SizedBox(height: 24),
              
              // Info text
              const Text(
                'Sign in with your Google account to view your child\\'s '
                'attendance, tasks, and messages.',
                style: TextStyle(fontSize: 14, color: Colors.grey),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
```

### 2. Update AuthWrapper

Update `lib/widgets/auth_wrapper.dart`:

```dart
import '../screens/google_login_screen.dart'; // Add this import

// Change this line:
// return const PhoneAuthScreen();
// To:
return const GoogleLoginScreen();
```

---

## ✅ Testing Checklist

### Before Testing:
- [ ] Google Auth enabled in Firebase Console
- [ ] SHA-1 added to Firebase Android app
- [ ] `google-services.json` downloaded and placed in `android/app/`
- [ ] At least one student has `parentEmail` field set to your test email
- [ ] `google_sign_in` package installed (`flutter pub get`)

### Test Scenarios:

#### 1. Successful Sign-In
- [ ] Tap "Sign in with Google"
- [ ] Select Google account
- [ ] See loading indicator
- [ ] Redirected to home screen
- [ ] Can see children's data

#### 2. No Children Found
- [ ] Sign in with email NOT in any student's `parentEmail`
- [ ] See error message: "No children found..."
- [ ] Automatically signed out
- [ ] Back to login screen

#### 3. Sign-Out
- [ ] Tap sign-out button
- [ ] Redirected to login screen
- [ ] Tapping "Sign in with Google" asks to select account again

#### 4. Multiple Children
- [ ] Parent email linked to 2+ students
- [ ] Can see all children after sign-in
- [ ] Can view each child's data

---

## 🔄 Rollback Plan (If Needed)

If Google OAuth causes issues, you can roll back:

1. **Revert `auth_wrapper.dart`:**
   ```dart
   return const PhoneAuthScreen(); // Instead of GoogleLoginScreen
   ```

2. **Keep both auth methods:**
   ```dart
   // Show a choice screen
   return const AuthMethodChoiceScreen(); // New screen with 2 buttons
   ```

3. **Firestore rules:** Support both phone and email temporarily:
   ```javascript
   function isParent(studentId) {
     let student = get(/databases/$(database)/documents/students/$(studentId)).data;
     return request.auth.token.phone_number == student.parentPhone ||
            request.auth.token.email == student.parentEmail;
   }
   ```

---

## 📊 Migration Timeline

### Week 1: Preparation
- [ ] Enable Google Auth in Firebase
- [ ] Communicate to teachers about change
- [ ] Teachers collect parent emails
- [ ] Update student records with `parentEmail`

### Week 2: Development
- [ ] Configure Android/iOS for Google Sign-In
- [ ] Implement `GoogleSignInService`
- [ ] Create `GoogleLoginScreen`
- [ ] Update `AuthWrapper`
- [ ] Test with real accounts

### Week 3: Testing
- [ ] Internal testing with teachers
- [ ] Beta testing with 5-10 parents
- [ ] Fix bugs
- [ ] Update Firestore rules

### Week 4: Rollout
- [ ] Deploy to production
- [ ] Monitor error rates
- [ ] Support parents with issues
- [ ] Deprecate phone OTP (optional)

---

## ❓ FAQ

**Q: Can we support both Phone OTP and Google OAuth?**
A: Yes, but adds complexity. Not recommended unless absolutely needed.

**Q: What happens to existing phone auth users?**
A: They need to sign in with Google using their linked email address.

**Q: How do teachers add parent emails?**
A: Via Firebase Console or teacher web dashboard (if you build that feature).

**Q: What if parent doesn't have Gmail?**
A: Google Auth works with any email domain, not just Gmail.

**Q: Is this free?**
A: Yes, Google Auth is free on Firebase Spark plan.

---

## 🆘 Troubleshooting

### Issue: "Developer error" on sign-in
**Solution:** SHA-1 fingerprint not added or `google-services.json` not updated

### Issue: "Sign in cancelled by user" always happens
**Solution:** Check `AndroidManifest.xml` has correct permissions

### Issue: User signs in but sees "No children found"
**Solution:** Verify `parentEmail` in student document matches exactly

### Issue: iOS build fails
**Solution:** Make sure `GoogleService-Info.plist` is added to Xcode project

---

## 📞 Next Steps

1. **Fix `google_sign_in_service.dart` API compatibility issue**
2. **Configure Android (`build.gradle.kts`)**
3. **Configure iOS (`Info.plist`)**
4. **Test sign-in flow**
5. **Migrate student data (add `parentEmail`)**
6. **Update Firestore security rules**
7. **Deploy to production**

Let me know which step you want to tackle next!
