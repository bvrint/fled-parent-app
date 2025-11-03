// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';
import 'package:fleddm/providers/data_provider.dart';
import 'package:fleddm/models/models.dart';

void main() {
  testWidgets('DataProvider test', (WidgetTester tester) async {
    final dataProvider = DataProvider();
    
    // Test that sample data is loaded
    expect(dataProvider.children.length, 2);
    expect(dataProvider.children[0].name, 'John Santos');
    expect(dataProvider.children[1].name, 'Sarah Santos');
    
    // Test attendance data
    final johnAttendance = dataProvider.getAttendanceForChild('1');
    expect(johnAttendance.isNotEmpty, true);
    
    // Test tasks data
    final johnTasks = dataProvider.getTasksForChild('1');
    expect(johnTasks.isNotEmpty, true);
    
    // Test messages data
    final johnMessages = dataProvider.getMessagesForChild('1');
    expect(johnMessages.isNotEmpty, true);
    
    // Test statistics calculation
    final johnStats = dataProvider.getChildStats('1');
    expect(johnStats['totalAttendance'], greaterThan(0));
    expect(johnStats['totalTasks'], greaterThan(0));
  });

  testWidgets('Child model test', (WidgetTester tester) async {
    final child = Child(
      id: 'test',
      name: 'Test Student',
      grade: 'Grade 1',
      section: 'Section A',
      teacher: 'Ms. Test',
    );
    
    expect(child.name, 'Test Student');
    expect(child.grade, 'Grade 1');
    expect(child.status, 'present'); // default value
  });
}
