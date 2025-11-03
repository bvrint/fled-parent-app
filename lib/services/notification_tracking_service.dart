import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Service to track delivered notifications and prevent duplicates
class NotificationTrackingService {
  static const String _deliveredNotificationsKey = 'delivered_notifications';
  static const String _lastNotificationTimestampKey = 'last_notification_timestamp';
  static const String _processedMessagesKey = 'processed_fcm_messages';
  static const String _hasCompletedInitialLoadKey = 'has_completed_initial_load';
  
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  
  // In-memory cache of delivered notification IDs
  final Set<String> _deliveredNotificationIds = {};
  DateTime? _lastNotificationTimestamp;
  final Set<String> _processedMessageIds = {};
  bool _hasCompletedInitialLoad = false;
  
  /// Initialize the service by loading persisted data
  Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    
    // Load delivered notification IDs
    final deliveredJson = prefs.getStringList(_deliveredNotificationsKey) ?? [];
    _deliveredNotificationIds.addAll(deliveredJson);
    
    // Load last notification timestamp
    final lastTimestamp = prefs.getInt(_lastNotificationTimestampKey);
    if (lastTimestamp != null) {
      _lastNotificationTimestamp = DateTime.fromMillisecondsSinceEpoch(lastTimestamp);
    }
    
    // Load processed FCM message IDs
    final processedJson = prefs.getStringList(_processedMessagesKey) ?? [];
    _processedMessageIds.addAll(processedJson);
    
    // Load initial load completion status
    _hasCompletedInitialLoad = prefs.getBool(_hasCompletedInitialLoadKey) ?? false;
    
    print('📦 NotificationTracking initialized: ${_deliveredNotificationIds.length} delivered, last timestamp: $_lastNotificationTimestamp, initial load completed: $_hasCompletedInitialLoad');
  }
  
  /// Check if a notification has already been delivered
  bool isNotificationDelivered(String notificationId) {
    return _deliveredNotificationIds.contains(notificationId);
  }
  
  /// Check if an FCM message has been processed
  bool isMessageProcessed(String messageId) {
    return _processedMessageIds.contains(messageId);
  }
  
  /// Check if a notification is older than the last processed timestamp
  bool isNotificationOld(DateTime notificationTime) {
    if (_lastNotificationTimestamp == null) return false;
    return notificationTime.isBefore(_lastNotificationTimestamp!) || 
           notificationTime.isAtSameMomentAs(_lastNotificationTimestamp!);
  }
  
  /// Mark a notification as delivered
  Future<void> markAsDelivered(String notificationId, DateTime timestamp) async {
    _deliveredNotificationIds.add(notificationId);
    
    // Update last timestamp if this is newer
    if (_lastNotificationTimestamp == null || timestamp.isAfter(_lastNotificationTimestamp!)) {
      _lastNotificationTimestamp = timestamp;
    }
    
    await _persistDeliveredNotifications();
    print('✅ Notification marked as delivered: $notificationId');
  }
  
  /// Mark an FCM message as processed
  Future<void> markMessageAsProcessed(String messageId) async {
    _processedMessageIds.add(messageId);
    await _persistProcessedMessages();
    print('✅ FCM message marked as processed: $messageId');
  }
  
  /// Update Firestore notification document to mark as delivered
  Future<void> markNotificationDeliveredInFirestore(String notificationPath) async {
    try {
      await _firestore.doc(notificationPath).update({
        'isDelivered': true,
        'deliveredAt': FieldValue.serverTimestamp(),
      });
      print('✅ Firestore notification marked as delivered: $notificationPath');
    } catch (e) {
      print('⚠️ Could not mark notification as delivered in Firestore: $e');
      // Don't throw - this is a non-critical operation
    }
  }
  
  /// Mark notification as read in Firestore
  Future<void> markNotificationAsRead(String notificationPath) async {
    try {
      await _firestore.doc(notificationPath).update({
        'isRead': true,
        'readAt': FieldValue.serverTimestamp(),
      });
      print('✅ Notification marked as read: $notificationPath');
    } catch (e) {
      print('⚠️ Could not mark notification as read: $e');
    }
  }
  
  /// Get the last notification timestamp for query filtering
  DateTime? getLastNotificationTimestamp() {
    return _lastNotificationTimestamp;
  }
  
  /// Check if the app has completed its initial data load
  bool hasCompletedInitialLoad() {
    return _hasCompletedInitialLoad;
  }
  
  /// Mark initial load as completed (prevents notification spam on first app launch)
  Future<void> markInitialLoadCompleted() async {
    if (_hasCompletedInitialLoad) return; // Already marked
    
    _hasCompletedInitialLoad = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_hasCompletedInitialLoadKey, true);
    print('✅ Initial load marked as completed');
  }
  
  /// Clear all tracking data (call on logout)
  Future<void> clearAll() async {
    _deliveredNotificationIds.clear();
    _processedMessageIds.clear();
    _lastNotificationTimestamp = null;
    _hasCompletedInitialLoad = false;
    
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_deliveredNotificationsKey);
    await prefs.remove(_lastNotificationTimestampKey);
    await prefs.remove(_processedMessagesKey);
    await prefs.remove(_hasCompletedInitialLoadKey);
    
    print('🗑️ All notification tracking data cleared');
  }
  
  /// Persist delivered notifications to SharedPreferences
  Future<void> _persistDeliveredNotifications() async {
    final prefs = await SharedPreferences.getInstance();
    
    // Keep only the last 100 notifications to prevent unbounded growth
    final recentIds = _deliveredNotificationIds.toList();
    if (recentIds.length > 100) {
      _deliveredNotificationIds.clear();
      _deliveredNotificationIds.addAll(recentIds.sublist(recentIds.length - 100));
    }
    
    await prefs.setStringList(_deliveredNotificationsKey, _deliveredNotificationIds.toList());
    
    if (_lastNotificationTimestamp != null) {
      await prefs.setInt(_lastNotificationTimestampKey, _lastNotificationTimestamp!.millisecondsSinceEpoch);
    }
  }
  
  /// Persist processed FCM messages
  Future<void> _persistProcessedMessages() async {
    final prefs = await SharedPreferences.getInstance();
    
    // Keep only the last 50 message IDs
    final recentIds = _processedMessageIds.toList();
    if (recentIds.length > 50) {
      _processedMessageIds.clear();
      _processedMessageIds.addAll(recentIds.sublist(recentIds.length - 50));
    }
    
    await prefs.setStringList(_processedMessagesKey, _processedMessageIds.toList());
  }
  
  /// Clean up old delivered notifications (older than 7 days)
  Future<void> cleanupOldNotifications() async {
    final sevenDaysAgo = DateTime.now().subtract(const Duration(days: 7));
    
    if (_lastNotificationTimestamp != null && _lastNotificationTimestamp!.isBefore(sevenDaysAgo)) {
      // If all notifications are old, clear everything
      await clearAll();
      print('🧹 Cleaned up all old notification tracking data');
    }
  }
}
