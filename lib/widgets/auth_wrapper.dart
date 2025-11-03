import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';
import '../providers/data_provider.dart';
import '../services/google_sign_in_service.dart';
import '../services/fcm_service.dart';
import '../screens/google_login_screen.dart';
import '../screens/parent_dashboard_screen.dart';
import '../screens/splash_screen.dart';
import '../debug_firebase.dart';

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        print('🔄 AuthWrapper: ConnectionState=${snapshot.connectionState}, hasData=${snapshot.hasData}');
        
        // Show loading while checking auth state
        if (snapshot.connectionState == ConnectionState.waiting) {
          print('⏳ AuthWrapper: Showing SplashScreen (waiting for auth state)');
          return const SplashScreen();
        }

        // User is authenticated
        if (snapshot.hasData && snapshot.data != null) {
          print('✅ AuthWrapper: User authenticated! Email=${snapshot.data!.email}');
          return DataInitializer(user: snapshot.data!);
        }

        // User is not authenticated - show Google login screen
        print('🔓 AuthWrapper: No user, showing GoogleLoginScreen');
        return const GoogleLoginScreen();
      },
    );
  }
}

class DataInitializer extends StatefulWidget {
  final User user;

  const DataInitializer({super.key, required this.user});

  @override
  State<DataInitializer> createState() => _DataInitializerState();
}

class _DataInitializerState extends State<DataInitializer> {
  bool _isInitialized = false;
  bool _hasError = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _initializeData();
  }

  Future<void> _initializeData() async {
    try {
      final dataProvider = context.read<DataProvider>();
      
      // Use email for Google OAuth authentication
      String userEmail = widget.user.email ?? '';
      print('🔍 Initializing DataProvider with email: $userEmail');
      
      if (userEmail.isEmpty) {
        throw Exception('No email found for user');
      }
      
      // For Google OAuth users, set up REAL-TIME stream for children
      print('🔍 Setting up real-time student stream using GoogleSignInService...');
      final childrenStream = GoogleSignInService.getUserChildrenStream();
      
      // Initialize DataProvider with the real-time stream and parent email
      dataProvider.initializeWithStudentStream(childrenStream, parentEmail: userEmail);
      
      // Load saved notifications from storage
      // All notifications are marked as read on logout, so no unread badge spam
      print('📥 Loading saved notifications...');
      await dataProvider.loadNotificationsFromStorage();
      
      // Initialize FCM for push notifications
      print('🔔 Initializing FCM for push notifications...');
      await FCMService.initialize();
      
      // Give the stream a moment to emit its first value
      await Future.delayed(const Duration(milliseconds: 500));
      
      if (mounted) {
        setState(() {
          _isInitialized = true;
        });
      }
    } catch (e) {
      print('❌ Error initializing Firebase data: $e');
      print('❌ Error type: ${e.runtimeType}');
      print('❌ Error details: ${e.toString()}');
      
      // Debug Firebase connection
      print('🔍 Running Firebase debug test...');
      await DebugFirebase.testFirebaseConnection();
      
      // Fallback to mock data on error
      try {
        print('🔄 Falling back to mock data...');
        final dataProvider = context.read<DataProvider>();
        await dataProvider.initializeWithMockData();
        
        if (mounted) {
          setState(() {
            _isInitialized = true;
          });
        }
      } catch (mockError) {
        if (mounted) {
          setState(() {
            _hasError = true;
            _errorMessage = 'Failed to load data: ${mockError.toString()}';
          });
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_hasError) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.error_outline,
                size: 64,
                color: Colors.red,
              ),
              const SizedBox(height: 16),
              Text(
                'Error Loading Data',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              Text(
                _errorMessage ?? 'Unknown error occurred',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () {
                  setState(() {
                    _hasError = false;
                    _errorMessage = null;
                  });
                  _initializeData();
                },
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    if (!_isInitialized) {
      return const SplashScreen();
    }

    return const ParentDashboardScreen();
  }
}