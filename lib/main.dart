import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:camera/camera.dart';
import 'welcome_page.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Custom error handling to prevent red screen errors
  FlutterError.onError = (FlutterErrorDetails details) {
    // Log the error but don't show the red screen
    debugPrint('Flutter Error: ${details.toString()}');

    // In debug mode, you can still see errors in console
    // but they won't show the red screen overlay
    if (details.stack != null) {
      debugPrint('Stack trace: ${details.stack.toString()}');
    }
  };

  // Initialize Firebase
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    print("Firebase initialized successfully");

    // Optional: Try anonymous login
    await FirebaseAuth.instance.signInAnonymously();
    print("Signed in anonymously");
  } catch (e) {
    print("Firebase init or auth failed: $e");
  }

  // Initialize cameras
  final cameras = await availableCameras();

  // Hide system UI overlays for a cleaner look
  WidgetsBinding.instance.addPostFrameCallback((_) {
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.immersiveSticky,
      overlays: [SystemUiOverlay.top],
    );
  });

  // Run the original app
  runApp(MyApp(cameras: cameras));
}

class MyApp extends StatelessWidget {
  final List<CameraDescription> cameras;

  const MyApp({super.key, required this.cameras});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Music Mood App',

      // Remove debug banner
      debugShowCheckedModeBanner: false,

      // Custom error widget instead of red screen
      builder: (context, widget) {
        // Custom error widget - makes errors invisible
        ErrorWidget.builder = (FlutterErrorDetails errorDetails) {
          return Container(
            color: Colors.transparent, // Make errors invisible
            child: const Center(
              child: SizedBox.shrink(), // Empty widget
            ),
          );
        };

        return widget!;
      },

      theme: ThemeData(
        primarySwatch: Colors.purple,
        visualDensity: VisualDensity.adaptivePlatformDensity,
        // Smooth page transitions
        pageTransitionsTheme: const PageTransitionsTheme(
          builders: {
            TargetPlatform.android: CupertinoPageTransitionsBuilder(),
            TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          },
        ),
      ),

      home: WelcomePage(cameras: cameras),
    );
  }
}
