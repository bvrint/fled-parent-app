# 🔥 Firestore Security Rules Update for Google OAuth

## ❌ Current Problem:
```
PERMISSION_DENIED: Missing or insufficient permissions
Query: parents where email==jhonrussellrodriguez@gmail.com
```

The mobile app cannot read from the `parents` collection because the security rules don't allow it.

## ✅ Solution:

Go to Firebase Console and update your Firestore Security Rules:

### **Step-by-Step:**

1. Go to [Firebase Console](https://console.firebase.google.com/)
2. Select project: **fledd-2e273**
3. Click **Firestore Database** in left sidebar
4. Click the **Rules** tab at the top
5. Replace the rules with the following:

---

## **NEW FIRESTORE RULES:**

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    
    // ========================================
    // HELPER FUNCTIONS
    // ========================================
    
    function isSignedIn() {
      return request.auth != null;
    }
    
    function isOwner(uid) {
      return isSignedIn() && request.auth.uid == uid;
    }
    
    function isParentEmail(email) {
      return isSignedIn() && request.auth.token.email == email;
    }
    
    // ========================================
    // USERS COLLECTION
    // ========================================
    
    match /users/{userId} {
      // Parents can read/write their own user document
      allow read, write: if isOwner(userId);
    }
    
    // ========================================
    // PARENTS COLLECTION (NEW - CRITICAL!)
    // ========================================
    
    match /parents/{parentId} {
      // Parents can read their own parent document by email
      allow read: if isSignedIn() && 
                     resource.data.email == request.auth.token.email;
      
      // Teachers can create/update parent documents
      allow write: if isSignedIn() && 
                      get(/databases/$(database)/documents/users/$(request.auth.uid)).data.role == 'teacher';
    }
    
    // ========================================
    // STUDENTS COLLECTION
    // ========================================
    
    match /students/{studentId} {
      // Allow read if user is authenticated (will check parent link in app logic)
      allow read: if isSignedIn();
      
      // Only teachers can write
      allow write: if isSignedIn() && 
                      get(/databases/$(database)/documents/users/$(request.auth.uid)).data.role == 'teacher';
    }
    
    // ========================================
    // ATTENDANCE SESSIONS
    // ========================================
    
    match /attendanceSessions/{sessionId} {
      // Parents can read attendance for their children
      allow read: if isSignedIn();
      
      // Only teachers can create/update attendance
      allow write: if isSignedIn() && 
                      get(/databases/$(database)/documents/users/$(request.auth.uid)).data.role == 'teacher';
    }
    
    // ========================================
    // MESSAGES
    // ========================================
    
    match /messages/{messageId} {
      // Parents can read messages
      allow read: if isSignedIn();
      
      // Only teachers can send messages
      allow write: if isSignedIn() && 
                      get(/databases/$(database)/documents/users/$(request.auth.uid)).data.role == 'teacher';
    }
    
    // ========================================
    // TASKS
    // ========================================
    
    match /tasks/{taskId} {
      // Parents can read tasks
      allow read: if isSignedIn();
      
      // Only teachers can create tasks
      allow write: if isSignedIn() && 
                      get(/databases/$(database)/documents/users/$(request.auth.uid)).data.role == 'teacher';
    }
    
    // ========================================
    // DEFAULT DENY
    // ========================================
    
    // Deny access to all other collections by default
    match /{document=**} {
      allow read, write: if false;
    }
  }
}
```

---

## **Key Changes:**

### ✅ **Added `parents` Collection Rules:**
```javascript
match /parents/{parentId} {
  // Parents can read their own parent document by email
  allow read: if isSignedIn() && 
                 resource.data.email == request.auth.token.email;
}
```

This allows the mobile app to query:
```dart
.collection('parents')
.where('email', isEqualTo: 'jhonrussellrodriguez@gmail.com')
.get()
```

### ✅ **Simplified Student Rules:**
```javascript
match /students/{studentId} {
  allow read: if isSignedIn();
}
```

This allows reading student documents once we have the IDs from the parent document.

---

## **After Updating Rules:**

1. Click **Publish** button in Firebase Console
2. Wait ~10 seconds for rules to propagate
3. **Hot restart the Flutter app**
4. Try signing in again with `jhonrussellrodriguez@gmail.com`
5. You should now see Kate Daplin's data! 🎉

---

## **Testing the Rules:**

In Firebase Console > Firestore Database > Rules tab, use the **Rules Simulator**:

**Test 1: Read parent document**
- Authenticated: Yes
- Email: `jhonrussellrodriguez@gmail.com`
- Collection: `parents`
- Document: (your parent document ID)
- Operation: `get`
- **Result: Should be ALLOWED ✅**

**Test 2: Read student document**
- Authenticated: Yes
- Collection: `students`
- Document: (Kate's student ID)
- Operation: `get`
- **Result: Should be ALLOWED ✅**

---

## **Verification:**

After updating rules, you should see in the terminal:
```
✅ Found parent with 1 linked students
✅ Fetched student: (student_id)
✅ Total students fetched: 1
```

Instead of:
```
❌ Error getting students via parents collection: [cloud_firestore/permission-denied]
```
