# FLEDDM Parent App - Testing Guide

## Testing Checklist for Complete Flow

### 1. Authentication & Setup ✓
- [ ] Open app and verify splash screen appears
- [ ] Click "Sign in with Google"
- [ ] Verify Google account selection works
- [ ] Confirm successful sign-in redirects to dashboard
- [ ] Check that parent data is loaded correctly

### 2. Dashboard Testing ✓
- [ ] **Welcome Section**
  - Verify parent name displays correctly
  - Check gradient background and icon styling
  - Verify "Children" count is accurate
  - Verify "Unread Messages" count is accurate
  
- [ ] **Child Cards**
  - Test with multiple children if available
  - Verify each child card shows:
    - Name, grade, section, teacher
    - Gradient avatar with initials
    - Status indicator (present/absent/late)
    - Attendance rate percentage
    - Average grade percentage
    - Unread message count
  - Tap each card to navigate to student details
  
- [ ] **UI Elements**
  - Verify all gradients render correctly
  - Check shadows and borders appear properly
  - Test scroll behavior with multiple children
  - Verify refresh indicator works

### 3. Student Detail Screen Testing ✓

#### A. Profile Header
- [ ] Verify student name, grade, section display
- [ ] Check teacher name with school icon
- [ ] Verify gradient background and avatar styling
- [ ] Check status indicator

#### B. Stat Cards
- [ ] **Attendance Rate**: Verify percentage and color coding
  - Green: ≥95%
  - Yellow: 85-94%
  - Red: <85%
- [ ] **Average Grade**: Verify percentage and color coding
  - Green: ≥90%
  - Yellow: 80-89%
  - Red: <80%
- [ ] **Total Tasks**: Verify count
- [ ] **Pending Tasks**: Verify count

#### C. Attendance Tab
- [ ] Verify attendance summary section displays:
  - Total days
  - Present count (green)
  - Absent count (red)
  - Late count (yellow)
- [ ] Check attendance cards show:
  - Date with calendar icon
  - Time with clock icon
  - Status badge (color-coded)
  - Remarks in blue container
  - Subject information
- [ ] Verify gradient styling and icons
- [ ] Test scrolling through multiple attendance records
- [ ] Verify empty state if no attendance data

#### D. Tasks Tab
- [ ] Verify task cards display:
  - Task title
  - Subject badge with gradient
  - Type badge (Quiz/Assignment/Exam)
  - Due date
  - Score display with percentage
  - Gradient icon for task type
- [ ] Test score color coding:
  - Green: ≥80%
  - Yellow: 60-79%
  - Red: <60%
- [ ] Verify "Not yet graded" for ungraded tasks
- [ ] Test scrolling through multiple tasks
- [ ] Verify empty state if no tasks

#### E. Messages Tab
- [ ] **Message Cards**
  - Verify sender name and avatar (gradient)
  - Check date and time display
  - Verify subject badge (if present)
  - Check message preview (120 chars)
  - Verify "NEW" badge for unread messages
  - Check reply count indicator
  - Verify gradient styling is stronger for unread
  
- [ ] **Message Interaction**
  - Tap message to open detail view
  - Verify message is marked as read
  - Check gradient transitions
  - Test with multiple messages
  
- [ ] **Empty State**
  - Verify empty state shows when no messages
  - Check gradient icon and messaging

#### F. Grades Tab (Quarter Grades)
- [ ] Verify quarter grades display correctly
- [ ] Check subject breakdown if available
- [ ] Test scrolling behavior
- [ ] Verify empty state if no grades

### 4. Message Detail Screen Testing ✓
- [ ] **Header**
  - Verify sender information
  - Check subject display
  - Verify date and time
  
- [ ] **Message Content**
  - Verify full message text displays
  - Check white container with shadow
  - Verify gradient background
  
- [ ] **Replies Section**
  - Verify existing replies display correctly
  - Check alternating layout (parent/teacher)
  - Verify timestamps
  - Check gradient avatars and styling
  
- [ ] **Reply Functionality**
  - Type a reply in the input field
  - Verify "Send" button appears when text entered
  - Tap send button
  - Verify reply is sent successfully
  - Check reply appears in the list
  - Verify timestamp is correct
  - Test with empty message (should not send)

### 5. Real-time Updates Testing ✓

#### A. Setup for Testing
You'll need:
- Teacher web app open in browser
- Parent mobile app open
- Same student linked to both

#### B. Test Scenarios

**Attendance Updates:**
1. Teacher adds new attendance record
2. [ ] Verify parent app shows local notification
3. [ ] Check notification shows student name and status
4. [ ] Open app and verify attendance appears in list
5. [ ] Verify attendance stats update
6. [ ] Check UI reflects new data without refresh

**Task Updates:**
1. Teacher creates new task
2. [ ] Verify parent app shows local notification
3. [ ] Check notification shows task title and student
4. [ ] Open app and verify task appears in list
5. [ ] Verify pending tasks count updates
6. [ ] Check gradient styling applied correctly

**Grade Updates:**
1. Teacher grades a task
2. [ ] Verify parent app updates automatically
3. [ ] Check score displays with correct color
4. [ ] Verify average grade recalculates
5. [ ] Check percentage display is accurate

**Message Updates:**
1. Teacher sends new message
2. [ ] Verify parent app shows local notification
3. [ ] Check notification shows sender and preview
4. [ ] Open app and verify unread count increases
5. [ ] Verify "NEW" badge appears on message
6. [ ] Open message and verify marked as read
7. [ ] Check unread count decreases

**Reply Updates:**
1. Parent sends reply to teacher
2. [ ] Verify teacher receives notification
3. [ ] Teacher sends reply back
4. [ ] Verify parent receives notification
5. [ ] Check reply appears in conversation
6. [ ] Verify real-time update without refresh

### 6. Push Notifications Testing (FCM) ✓

**Foreground (App Open):**
- [ ] Receive notification while app is open
- [ ] Verify local notification displays
- [ ] Check notification is dismissible
- [ ] Verify data updates in real-time

**Background (App Minimized):**
- [ ] Minimize app (don't close)
- [ ] Trigger notification from teacher app
- [ ] Verify notification appears in system tray
- [ ] Tap notification
- [ ] Verify app opens to relevant screen

**Terminated (App Closed):**
- [ ] Force close the app
- [ ] Trigger notification from teacher app
- [ ] Verify notification appears in system tray
- [ ] Tap notification
- [ ] Verify app launches and shows relevant data

**Multiple FCM Tokens:**
- [ ] Sign in on multiple devices
- [ ] Verify all devices receive notifications
- [ ] Sign out from one device
- [ ] Verify that device stops receiving notifications
- [ ] Other devices still receive notifications

### 7. Multiple Students Testing ✓
- [ ] Sign in as parent with 2+ children
- [ ] Verify dashboard shows all children
- [ ] Test switching between student detail screens
- [ ] Verify each student's data is separate
- [ ] Check notifications show correct student name
- [ ] Test real-time updates for different students
- [ ] Verify message counts are per-student
- [ ] Check attendance/task data doesn't mix

### 8. UI/UX Testing ✓

**Visual Consistency:**
- [ ] All cards have gradient backgrounds
- [ ] Icon containers have gradients and shadows
- [ ] Borders are 1.5-2px with opacity
- [ ] Rounded corners (12-20px)
- [ ] Color scheme consistent (green theme)
- [ ] Typography follows design system
- [ ] Shadows provide proper depth

**Responsive Design:**
- [ ] Test on different screen sizes
- [ ] Verify TabBarView scrolls properly
- [ ] Check no overflow errors
- [ ] Test landscape orientation
- [ ] Verify all text is readable
- [ ] Check touch targets are adequate

**Scroll Behavior:**
- [ ] Dashboard scrolls smoothly
- [ ] Student detail tabs scroll independently
- [ ] Long lists (attendance/tasks/messages) scroll
- [ ] No content is cut off
- [ ] Pull-to-refresh works on dashboard

### 9. Error Handling ✓
- [ ] Test with no internet connection
- [ ] Verify appropriate error messages
- [ ] Test recovery when connection restored
- [ ] Check empty states for all tabs
- [ ] Test with student who has no data
- [ ] Verify logout works properly
- [ ] Test sign-in failure scenarios

### 10. Performance Testing ✓
- [ ] App launches within 3 seconds
- [ ] Smooth animations and transitions
- [ ] No lag when scrolling lists
- [ ] Real-time updates appear quickly
- [ ] No memory leaks after extended use
- [ ] Battery usage is reasonable
- [ ] App doesn't crash during normal use

---

## Testing with Multiple Teachers

If you have students with different teachers:

1. **Data Isolation**
   - [ ] Verify each teacher's data is separate
   - [ ] Check messages from different teachers
   - [ ] Verify attendance from different classes
   - [ ] Test tasks from multiple subjects

2. **Notifications**
   - [ ] Receive notifications from Teacher A
   - [ ] Receive notifications from Teacher B
   - [ ] Verify student names are correct
   - [ ] Check data updates appropriately

---

## Known Issues to Verify Fixed

1. ✅ **Overflow Error**: Task cards had "RenderFlex overflowed by 16 pixels"
   - Fixed with Flexible widget wrapper

2. ✅ **Syntax Errors**: google_login_screen.dart had string escape issues
   - Fixed apostrophe escape sequences

3. ✅ **Scroll Issue**: TabBarView had fixed height limiting scroll
   - Fixed with dynamic height calculation

4. ✅ **Type Error**: task.score string used in division
   - Fixed with proper type handling

---

## Test Data Requirements

For comprehensive testing, you need:
- At least 2 students (preferably with different teachers)
- 5+ attendance records per student
- 5+ tasks per student (some graded, some pending)
- 3+ messages per student
- At least 1 message with replies
- Mix of Present/Absent/Late attendance statuses
- Mix of high/medium/low grades
- Different task types (Quiz, Assignment, Exam)

---

## Reporting Issues

When you find issues, note:
1. **What you were doing**: Specific steps to reproduce
2. **What happened**: The actual behavior
3. **What you expected**: The intended behavior
4. **Screenshots**: If UI-related
5. **Device**: OS version, screen size
6. **Console logs**: Any error messages

---

## Success Criteria

The app is ready for production when:
- ✅ All core features work reliably
- ✅ Real-time updates function properly
- ✅ Notifications work in all states
- ✅ UI is consistent and polished
- ✅ No crashes or errors during normal use
- ✅ Data loads and updates correctly
- ✅ Message replies work end-to-end
- ✅ Multiple students are handled properly
- ✅ All scroll issues are resolved
- ✅ Performance is acceptable

---

## Next Steps After Testing

1. **Fix any bugs found during testing**
2. **Optimize performance if needed**
3. **Add any missing features**
4. **Prepare for production deployment**
5. **Create user documentation**
6. **Set up app store listings**

Good luck with testing! 🚀
