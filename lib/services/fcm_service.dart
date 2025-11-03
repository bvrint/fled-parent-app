import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'dart:convert';
import 'notification_tracking_service.dart';

/// FCM (Firebase Cloud Messaging) Service for Push Notifications
/// 100% FREE - No Blaze plan required!
class FCMService {
  static final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;
  static final FlutterLocalNotificationsPlugin _localNotifications = 
      FlutterLocalNotificationsPlugin();
  static final NotificationTrackingService _notificationTracking = NotificationTrackingService();

  /// Normalize email to document ID (same as GoogleSignInService)
  static String normalizeEmailToId(String email) {
    final normalized = email.trim().toLowerCase();
    return base64Url.encode(utf8.encode(normalized));
  }

  /// Initialize local notifications plugin
  static Future<void> _initializeLocalNotifications() async {
    // Create notification channel for Android
    const AndroidNotificationChannel channel = AndroidNotificationChannel(
      'fleddm_channel',
      'FLED Notifications',
      description: 'FLED parent app notifications',
      importance: Importance.high,
      playSound: true,
      enableVibration: true,
    );

    // Create the notification channel
    await _localNotifications
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);

    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    
    const DarwinInitializationSettings iosSettings =
        DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const InitializationSettings initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _localNotifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        print('🔔 Notification tapped: ${response.payload}');
        // Handle notification tap
        if (response.payload != null) {
          _handleNotificationTapFromPayload(response.payload!);
        }
      },
    );

    print('✅ Local notifications initialized with high-priority channel');
  }

  /// Initialize FCM and request permissions
  static Future<void> initialize() async {
    try {
      print('🔔 Initializing FCM service...');

      // Initialize notification tracking service
      await _notificationTracking.initialize();
      print('✅ Notification tracking initialized');

      // Initialize local notifications
      await _initializeLocalNotifications();

      // Request notification permissions
      NotificationSettings settings = await _messaging.requestPermission(
        alert: true,
        announcement: false,
        badge: true,
        carPlay: false,
        criticalAlert: false,
        provisional: false,
        sound: true,
      );

      if (settings.authorizationStatus == AuthorizationStatus.authorized) {
        print('✅ Notification permission granted');
        
        // Get FCM token
        String? token = await _messaging.getToken();
        if (token != null) {
          print('✅ FCM Token: $token');
          await _saveFCMToken(token);
        }

        // Listen for token refresh
        _messaging.onTokenRefresh.listen(_saveFCMToken);

        // Setup message handlers
        _setupMessageHandlers();
      } else if (settings.authorizationStatus == AuthorizationStatus.provisional) {
        print('⚠️ Notification permission granted provisionally');
      } else {
        print('❌ Notification permission denied');
      }
    } catch (e) {
      print('❌ Error initializing FCM: $e');
    }
  }

  /// Save FCM token to parent document
  static Future<void> _saveFCMToken(String token) async {
    try {
      final user = _auth.currentUser;
      if (user == null || user.email == null) {
        print('❌ No authenticated user, cannot save FCM token');
        return;
      }

      final parentId = normalizeEmailToId(user.email!);
      final parentRef = _firestore.collection('parents').doc(parentId);

      // Add token to fcmTokens array (prevents duplicates)
      await parentRef.update({
        'fcmTokens': FieldValue.arrayUnion([token]),
        'lastTokenUpdate': FieldValue.serverTimestamp(),
      });

      print('✅ FCM token saved to parent document');
    } catch (e) {
      print('❌ Error saving FCM token: $e');
    }
  }

  /// Setup message handlers for foreground, background, and terminated states
  static void _setupMessageHandlers() {
    // Handle messages when app is in foreground
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      print('🔔 Foreground message received:');
      print('   Title: ${message.notification?.title}');
      print('   Body: ${message.notification?.body}');
      print('   Data: ${message.data}');
      
      // Check if message was already processed
      final messageId = message.messageId ?? message.sentTime.toString();
      if (_notificationTracking.isMessageProcessed(messageId)) {
        print('⚠️ Message already processed: $messageId');
        return;
      }

      // Show local notification
      _showLocalNotification(message);
      _handleMessage(message);
      
      // Mark message as processed
      _notificationTracking.markMessageAsProcessed(messageId);
    });

    // Handle notification tap when app is in background
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      print('🔔 Background notification tapped:');
      print('   Data: ${message.data}');
      
      // Check if message was already processed
      final messageId = message.messageId ?? message.sentTime.toString();
      if (_notificationTracking.isMessageProcessed(messageId)) {
        print('⚠️ Background message already processed: $messageId');
        return;
      }
      
      _handleNotificationTap(message);
      
      // Mark message as processed
      _notificationTracking.markMessageAsProcessed(messageId);
    });

    // Check if app was opened from terminated state
    _messaging.getInitialMessage().then((RemoteMessage? message) {
      if (message != null) {
        print('🔔 App opened from terminated state:');
        print('   Data: ${message.data}');
        
        // Check if message was already processed
        final messageId = message.messageId ?? message.sentTime.toString();
        if (_notificationTracking.isMessageProcessed(messageId)) {
          print('⚠️ Terminated state message already processed: $messageId');
          return;
        }
        
        _handleNotificationTap(message);
        
        // Mark message as processed
        _notificationTracking.markMessageAsProcessed(messageId);
      }
    });
  }

  /// Show local notification
  static Future<void> _showLocalNotification(RemoteMessage message) async {
    const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      'fleddm_channel',
      'FLED Notifications',
      channelDescription: 'Notifications for attendance, grades, and messages',
      importance: Importance.max,
      priority: Priority.high,
      showWhen: true,
      icon: '@mipmap/ic_launcher',
      enableVibration: true,
      playSound: true,
      visibility: NotificationVisibility.public,
      category: AndroidNotificationCategory.message,
      ticker: 'FLED Update',
      styleInformation: BigTextStyleInformation(''),
    );

    const DarwinNotificationDetails iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
      interruptionLevel: InterruptionLevel.timeSensitive,
    );

    const NotificationDetails notificationDetails = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    final title = message.notification?.title ?? 'FLED';
    final body = message.notification?.body ?? 'New update';
    final payload = message.data['type'] ?? 'general';

    await _localNotifications.show(
      message.hashCode,
      title,
      body,
      notificationDetails,
      payload: payload,
    );

    print('✅ Local notification shown: $title - $body');
  }

  /// Handle notification tap from payload
  static void _handleNotificationTapFromPayload(String payload) {
    print('👆 Notification tapped - Payload: $payload');
    // Navigate based on payload type
    // You can implement navigation logic here
  }

  /// Handle incoming message
  static void _handleMessage(RemoteMessage message) {
    final data = message.data;
    final type = data['type'] as String?;

    print('📬 Message type: $type');
    
    switch (type) {
      case 'attendance':
        print('📋 Attendance update: ${data['studentName']} marked ${data['status']}');
        break;
      case 'task_graded':
        print('📝 Task graded: ${data['taskTitle']} - Score: ${data['score']}');
        break;
      case 'message':
        print('💬 New message from ${data['senderName']}: ${data['content']}');
        break;
      case 'message_reply':
        print('💬 Teacher replied to your message');
        break;
      default:
        print('📬 General notification');
    }
  }

  /// Handle notification tap (navigate to specific screen)
  static void _handleNotificationTap(RemoteMessage message) {
    final data = message.data;
    final type = data['type'] as String?;

    print('👆 Notification tapped - Type: $type');

    // TODO: Navigate to specific screen based on type
    // You can use Navigator or a navigation service here
    switch (type) {
      case 'attendance':
        // Navigate to attendance screen
        print('→ Navigate to Attendance');
        break;
      case 'task_graded':
        // Navigate to tasks screen
        print('→ Navigate to Tasks');
        break;
      case 'message':
      case 'message_reply':
        // Navigate to messages screen
        print('→ Navigate to Messages');
        break;
      default:
        // Navigate to home
        print('→ Navigate to Home');
    }
  }

  /// Remove FCM token on sign out
  static Future<void> removeFCMToken() async {
    try {
      final user = _auth.currentUser;
      if (user == null || user.email == null) {
        print('❌ No authenticated user');
        return;
      }

      final token = await _messaging.getToken();
      if (token == null) {
        print('❌ No FCM token to remove');
        return;
      }

      final parentId = normalizeEmailToId(user.email!);
      final parentRef = _firestore.collection('parents').doc(parentId);

      // Remove token from fcmTokens array
      await parentRef.update({
        'fcmTokens': FieldValue.arrayRemove([token]),
      });

      print('✅ FCM token removed from parent document');
    } catch (e) {
      print('❌ Error removing FCM token: $e');
    }
  }

  /// Delete FCM token (call on sign out)
  static Future<void> deleteToken() async {
    try {
      await _messaging.deleteToken();
      print('✅ FCM token deleted');
    } catch (e) {
      print('❌ Error deleting FCM token: $e');
    }
  }

  /// Send test notification (for debugging)
  static Future<void> sendTestNotification() async {
    const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      'fleddm_channel',
      'FLED Notifications',
      channelDescription: 'Notifications for attendance, grades, and messages',
      importance: Importance.max,
      priority: Priority.high,
      showWhen: true,
      icon: '@mipmap/ic_launcher',
      enableVibration: true,
      playSound: true,
      visibility: NotificationVisibility.public,
      ticker: 'Test Notification',
    );

    const DarwinNotificationDetails iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
      interruptionLevel: InterruptionLevel.timeSensitive,
    );

    const NotificationDetails notificationDetails = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _localNotifications.show(
      0,
      '📢 Test Notification',
      'This is a test notification from FLED - If you see this, notifications are working!',
      notificationDetails,
      payload: 'test',
    );

    print('✅ Test notification sent with max priority');
  }

  /// Show local notification directly (used by DataProvider)
  static Future<void> showLocalNotificationDirect({
    required String title,
    required String body,
    String? payload,
  }) async {
    final AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      'fleddm_channel',
      'FLED Notifications',
      channelDescription: 'Notifications for attendance, grades, and messages',
      importance: Importance.max,
      priority: Priority.high,
      showWhen: true,
      icon: '@mipmap/ic_launcher',
      enableVibration: true,
      playSound: true,
      visibility: NotificationVisibility.public,
      category: AndroidNotificationCategory.message,
      ticker: title,
      styleInformation: BigTextStyleInformation(body),
    );

    const DarwinNotificationDetails iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
      interruptionLevel: InterruptionLevel.timeSensitive,
    );

    final NotificationDetails notificationDetails = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _localNotifications.show(
      DateTime.now().millisecondsSinceEpoch.remainder(100000),
      title,
      body,
      notificationDetails,
      payload: payload,
    );

    print('✅ Direct notification sent: $title');
  }
}

/// Background message handler (must be top-level function)
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  print('🔔 Background message received:');
  print('   Title: ${message.notification?.title}');
  print('   Body: ${message.notification?.body}');
  print('   Data: ${message.data}');
}
