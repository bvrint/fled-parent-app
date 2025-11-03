# fleddm

# FLED Parent Mobile App

A Flutter mobile application for parents to view their children's school information and receive updates from teachers. This app provides a comprehensive dashboard for monitoring student attendance, grades, and communication with teachers.

## Features

### 🎨 Design & UI
- **Bootstrap-inspired Design**: Matches the existing FLED web dashboard with consistent colors and styling
- **Professional Interface**: Clean, card-based layout with intuitive navigation
- **Responsive Design**: Optimized for mobile devices with touch-friendly interactions
- **Custom Theme**: Consistent color scheme throughout the app

### 📱 Screens & Navigation
- **Splash Screen**: Branded loading screen with FLED logo
- **Login Screen**: Phone number verification system
- **Parent Dashboard**: Overview of all children with quick stats
- **Student Detail Screen**: Detailed view with tabbed navigation for:
  - Attendance tracking with visual status indicators
  - Tasks and grades with performance metrics
  - Messages from teachers and school administration

### 🎯 Key Features
- **Real-time Updates**: Pull-to-refresh functionality across all screens
- **Visual Status Indicators**: Color-coded attendance and grade status
- **Message System**: Communication platform with teachers
- **Performance Analytics**: Attendance rates and grade averages
- **Interactive Cards**: Touch-friendly interface elements

## Color Scheme

The app uses the same color palette as the FLED web dashboard:

- **Primary Blue**: `#2196F3` - Headers, buttons, and primary elements
- **Secondary Green**: `#28a745` - Success states and positive indicators
- **Background**: `#f8f9fa` - Light gray background
- **Card Surface**: `#ffffff` - White card backgrounds
- **Text Primary**: `#212529` - Main text content
- **Text Secondary**: `#6c757d` - Secondary text and labels
- **Danger Red**: `#dc3545` - Absent status and errors
- **Warning Yellow**: `#ffc107` - Late status and warnings

## Architecture

### State Management
- **Provider Pattern**: Used for state management and data flow
- **Reactive UI**: Widgets rebuild automatically when data changes
- **Separation of Concerns**: Clear separation between UI, data, and business logic

### Project Structure
```
lib/
├── main.dart                 # App entry point
├── theme/
│   └── app_theme.dart       # Centralized theme configuration
├── models/
│   └── models.dart          # Data models (Child, Attendance, Task, Message)
├── providers/
│   └── data_provider.dart   # State management and sample data
├── screens/
│   ├── splash_screen.dart
│   ├── login_screen.dart
│   ├── verification_screen.dart
│   ├── parent_dashboard_screen.dart
│   └── student_detail_screen.dart
└── widgets/
    ├── child_card.dart      # Reusable child information card
    ├── task_card.dart       # Task/grade display card
    ├── attendance_list.dart # Attendance history widget
    ├── tasks_list.dart      # Tasks and grades widget
    └── messages_list.dart   # Messages and communication widget
```

## Sample Data

The app includes comprehensive sample data for demonstration:

### Children
- **John Santos** (Grade 3, Section A, Ms. Johnson)
- **Sarah Santos** (Grade 5, Section B, Mr. Smith)

### Attendance Records
- Color-coded status: Present (green), Absent (red), Late (yellow)
- Time in/out tracking
- Attendance rate calculations
- Remarks for special circumstances

### Tasks & Grades
- Multiple subjects: Math, Science, English, Filipino
- Various task types: Quiz, Assignment, Exam
- Percentage scores with color-coded performance levels
- Teacher remarks and feedback

### Messages
- Teacher communications
- Administrative announcements
- Read/unread status tracking
- Timestamp and sender information

## Getting Started

### Prerequisites
- Flutter SDK (latest stable version)
- Dart SDK
- iOS Simulator / Android Emulator or physical device

### Installation

1. **Clone the repository**
   ```bash
   git clone <repository-url>
   cd fleddm
   ```

2. **Install dependencies**
   ```bash
   flutter pub get
   ```

3. **Run the app**
   ```bash
   flutter run
   ```

### Development

- **Hot Reload**: Use `r` in the terminal or IDE hot reload for quick development
- **Hot Restart**: Use `R` for full app restart
- **Debug Mode**: The app runs in debug mode by default with helpful error messages

## Testing

Run the widget tests:
```bash
flutter test
```

## Dependencies

- `flutter`: Flutter SDK
- `provider`: State management solution
- `cupertino_icons`: iOS-style icons

## Future Enhancements

This is a front-end only implementation. Future versions could include:

- **Backend Integration**: Real API connections for live data
- **Push Notifications**: Real-time alerts for important updates
- **Offline Support**: Local data caching and offline functionality
- **Multi-language Support**: Internationalization for multiple languages
- **Advanced Analytics**: Detailed performance insights and trends
- **File Attachments**: Support for downloading and viewing attachments
- **Calendar Integration**: Event scheduling and reminder system

## Design Guidelines

The app follows these design principles:

1. **Consistency**: Maintains visual consistency with the web dashboard
2. **Accessibility**: Touch-friendly interfaces with appropriate sizing
3. **Performance**: Smooth animations and responsive interactions
4. **Usability**: Intuitive navigation and clear information hierarchy
5. **Reliability**: Proper error handling and loading states

## License

This project is part of the FLED educational system.

---

**FLED Parent App** - Connecting parents with their children's educational journey.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Lab: Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Cookbook: Useful Flutter samples](https://docs.flutter.dev/cookbook)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
