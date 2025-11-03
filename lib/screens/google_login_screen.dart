import 'package:fleddm/theme/app_theme.dart';
import 'package:flutter/material.dart';
import '../services/google_sign_in_service.dart';
// import 'admin_data_setup_screen.dart';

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
        final hasChildren = await GoogleSignInService.hasLinkedChildren();

        if (!hasChildren && mounted) {
          await GoogleSignInService.signOut();
          
          setState(() {
            _errorMessage = 'No children found for your email address.\n\n'
                'Please ask your child\'s teacher to link your email '
                '(${userCredential.user?.email}) to their student profile.';
            _isLoading = false;
          });
          return;
        }

        if (mounted) {
          print('🎉 Sign-in successful! Waiting for AuthWrapper to navigate...');
        }
      } else {
        setState(() {
          _errorMessage = 'Sign-in was cancelled. Please try again.';
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        String errorMsg = 'Sign-in failed';
        
        if (e.toString().contains('No credential') || e.toString().contains('No credentials')) {
          errorMsg = 'Please add a Google account to your device:\n\n1. Open Settings\n2. Go to Accounts\n3. Add your Google account\n4. Then try again';
        }
        
        setState(() {
          _errorMessage = errorMsg;
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    print('🖼️ GoogleLoginScreen: Building login screen');
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF4CAF50), Color(0xFF45a049), Color(0xFF1976D2)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 140,
                      height: 140,
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(25),
                        border: Border.all(
                          color: Colors.white.withOpacity(0.3),
                          width: 3,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.2),
                            blurRadius: 20,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: const Icon(
                          Icons.school,
                          size: 80,
                          color: AppTheme.primaryGreen,
                        ),
                    ),
                  ),
                  const SizedBox(height: 32),
                  const Text('FLED', style: TextStyle(fontSize: 56, fontWeight: FontWeight.bold, color: Colors.white, letterSpacing: 2, shadows: [Shadow(color: Colors.black26, offset: Offset(0, 4), blurRadius: 8)]), textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  const Text('Family Link for Educational Development\nfor Parents', style: TextStyle(fontSize: 16, color: Colors.white, fontWeight: FontWeight.w300, letterSpacing: 0.5, height: 1.5), textAlign: TextAlign.center),
                  const SizedBox(height: 60),
                  Container(
                    padding: const EdgeInsets.all(28),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.15), blurRadius: 30, offset: const Offset(0, 15))],
                    ),
                    child: Column(
                      children: [
                        const Text('Welcome!', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Color(0xFF2D3748))),
                        const SizedBox(height: 8),
                        const Text(
                          'Sign in to track your child\'s progress',
                          style: TextStyle(fontSize: 14, color: Color(0xFF718096)),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 32),
                        if (_errorMessage != null) ...[
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(color: Colors.red.shade50, border: Border.all(color: Colors.red.shade300), borderRadius: BorderRadius.circular(12)),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(Icons.error_outline, color: Colors.red.shade700, size: 22),
                                const SizedBox(width: 12),
                                Expanded(child: Text(_errorMessage!, style: TextStyle(color: Colors.red.shade900, fontSize: 13, height: 1.4))),
                              ],
                            ),
                          ),
                          const SizedBox(height: 24),
                        ],
                        if (_isLoading)
                          Container(padding: const EdgeInsets.all(16), child: const CircularProgressIndicator(color: Color(0xFF4CAF50)))
                        else
                          Container(
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(colors: [Color(0xFF4CAF50), Color(0xFF45a049)]),
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: [BoxShadow(color: const Color(0xFF4CAF50).withOpacity(0.4), blurRadius: 12, offset: const Offset(0, 6))],
                            ),
                            child: ElevatedButton.icon(
                              onPressed: _handleGoogleSignIn,
                              icon: Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8)),
                                child: Image.network('https://www.gstatic.com/firebasejs/ui/2.0.0/images/auth/google.svg', height: 24, errorBuilder: (context, error, stackTrace) => const Icon(Icons.login, color: Color(0xFF4CAF50))),
                              ),
                              label: const Text('Sign in with Google', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: 0.5)),
                              style: ElevatedButton.styleFrom(backgroundColor: Colors.transparent, foregroundColor: Colors.white, shadowColor: Colors.transparent, padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Stay connected with your child\'s education',
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.white.withOpacity(0.9),
                      fontWeight: FontWeight.w300,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 48),
                  // TextButton.icon(
                  //   onPressed: () {
                  //     Navigator.push(context, MaterialPageRoute(builder: (context) => const AdminDataSetupScreen()));
                  //   },
                  //   icon: Icon(Icons.settings, size: 20, color: Colors.white.withOpacity(0.7)),
                  //   label: Text('Setup Test Data', style: TextStyle(color: Colors.white.withOpacity(0.7))),
                  // ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
