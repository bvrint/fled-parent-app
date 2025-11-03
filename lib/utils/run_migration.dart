import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'sample_data_migration.dart';

// Main function to run the sample data migration
void main() async {
  print('Starting FLED sample data migration...');
  
  try {
    // Initialize Firebase for the emulator
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: 'demo-api-key',
        appId: 'demo-app-id',
        messagingSenderId: 'demo-sender-id',
        projectId: 'fled-parent-demo',
      ),
    );

    // Connect to Firebase emulators
    FirebaseFirestore.instance.useFirestoreEmulator('127.0.0.1', 8080);
    await FirebaseAuth.instance.useAuthEmulator('127.0.0.1', 9099);

    print('✓ Connected to Firebase emulators');

    // Run the migration
    await SampleDataMigration.migrateAllSampleData();
    
    print('✓ Sample data migration completed successfully!');
    print('You can now view the data in the Firebase Emulator UI at http://127.0.0.1:4000');
    exit(0);
  } catch (e) {
    print('❌ Migration failed: $e');
    exit(1);
  }
}