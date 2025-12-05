import 'package:flutter/material.dart';
import 'dart:math';
import 'package:camera/camera.dart';
import 'face_detection_page.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'auth_page.dart';
import 'account_page.dart';
import 'manual_mood_selection_page.dart';

class WelcomePage extends StatefulWidget {
  final List<CameraDescription> cameras; // Add cameras parameter

  const WelcomePage({super.key, required this.cameras});

  @override
  State<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends State<WelcomePage>
    with TickerProviderStateMixin {
  late AnimationController _fadeController;
  late AnimationController _floatingController;
  late AnimationController _pulseController;

  late Animation<double> _fadeAnimation;
  late Animation<double> _floatingAnimation;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();

    // Fade in animation for main content
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _fadeController, curve: Curves.easeOut));

    // Floating animation for music notes
    _floatingController = AnimationController(
      duration: const Duration(seconds: 3),
      vsync: this,
    )..repeat();
    _floatingAnimation = Tween<double>(begin: -10.0, end: 10.0).animate(
      CurvedAnimation(parent: _floatingController, curve: Curves.easeInOut),
    );

    // Pulse animation for button
    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    )..repeat(reverse: true);
    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.05).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _fadeController.forward();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _floatingController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF6B46C1), // Purple
              Color(0xFF3B82F6), // Blue
              Color(0xFF1E40AF), // Darker blue
              Color(0xFF7C3AED), // Violet
            ],
            stops: [0.0, 0.4, 0.7, 1.0],
          ),
        ),
        child: SafeArea(
          child: Stack(
            children: [
              // Floating musical elements background
              ...List.generate(15, (index) => _buildFloatingMusicNote(index)),

              // Main content
              Center(
                child: FadeTransition(
                  opacity: _fadeAnimation,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // App logo/icon
                        Container(
                          width: 150,
                          height: 150,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withOpacity(0.3),
                              width: 2,
                            ),
                            image: DecorationImage(
                              image: AssetImage('assets/logo.png'),
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),

                        const SizedBox(height: 60),

                        // Main headline
                        const Text(
                          'LET YOUR HEART CHOOSE\nTHE PLAYLIST.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 36,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                            height: 1.2,
                            letterSpacing: -0.5,
                          ),
                        ),

                        const SizedBox(height: 24),

                        // Subtitle
                        Text(
                          'Discover music that matches your mood through ML-driven emotion detection',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 18,
                            color: Colors.white.withOpacity(0.9),
                            height: 1.5,
                            fontWeight: FontWeight.w300,
                          ),
                        ),

                        const SizedBox(height: 80),

                        // Main CTA button
                        AnimatedBuilder(
                          animation: _pulseAnimation,
                          builder: (context, child) {
                            return Transform.scale(
                              scale: _pulseAnimation.value,
                              child: Container(
                                width: double.infinity,
                                height: 60,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(30),
                                  gradient: const LinearGradient(
                                    colors: [
                                      Color(0xFFFF6B6B), // Coral
                                      Color(0xFFFF8E53), // Orange
                                    ],
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(
                                        0xFFFF6B6B,
                                      ).withOpacity(0.4),
                                      blurRadius: 20,
                                      offset: const Offset(0, 10),
                                    ),
                                  ],
                                ),
                                child: Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(30),
                                    onTap: () {
                                      // Navigate to face detection page with cameras
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder:
                                              (context) => FaceDetectionPage(
                                                cameras:
                                                    widget
                                                        .cameras, // Pass cameras
                                              ),
                                        ),
                                      );
                                    },
                                    child: const Center(
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            Icons.favorite,
                                            color: Colors.white,
                                            size: 24,
                                          ),
                                          SizedBox(width: 12),
                                          Text(
                                            'Start Music Journey',
                                            style: TextStyle(
                                              fontSize: 18,
                                              fontWeight: FontWeight.w600,
                                              color: Colors.white,
                                              letterSpacing: 0.5,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),

                        const SizedBox(height: 32),

                        // Skip option
                        // Skip option - replace the existing TextButton with this
                        TextButton(
                          onPressed: () {
                            // Navigate to manual mood selection page
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder:
                                    (context) =>
                                        const ManualMoodSelectionPage(),
                              ),
                            );
                          },
                          child: Text(
                            'Or choose mood manually',
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.8),
                              fontSize: 16,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Decorative elements
              Positioned(
                top: 100,
                right: 30,
                child: AnimatedBuilder(
                  animation: _floatingAnimation,
                  builder: (context, child) {
                    return Transform.translate(
                      offset: Offset(0, _floatingAnimation.value),
                      child: Icon(
                        Icons.headphones,
                        size: 40,
                        color: Colors.white.withOpacity(0.1),
                      ),
                    );
                  },
                ),
              ),

              Positioned(
                bottom: 150,
                left: 40,
                child: AnimatedBuilder(
                  animation: _floatingAnimation,
                  builder: (context, child) {
                    return Transform.translate(
                      offset: Offset(0, -_floatingAnimation.value),
                      child: Icon(
                        Icons.queue_music,
                        size: 35,
                        color: Colors.white.withOpacity(0.15),
                      ),
                    );
                  },
                ),
              ),
              Positioned(
                top: 10,
                right: 10,
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      colors: [
                        Color.fromARGB(255, 7, 18, 171), // Coral
                        Color.fromARGB(255, 20, 25, 173), // Orange
                      ],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.3),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: IconButton(
                    onPressed: () async {
                      final user = FirebaseAuth.instance.currentUser;
                      if (user == null) {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const AuthPage()),
                        );
                      }
                      if (FirebaseAuth.instance.currentUser != null) {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder:
                                (_) => AccountPage(defaultEmotion: "Happy"),
                          ),
                        );
                      }
                    },
                    icon: const Icon(
                      Icons.account_circle,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFloatingMusicNote(int index) {
    final random = Random(index);
    final left = random.nextDouble() * MediaQuery.of(context).size.width;
    final top = random.nextDouble() * MediaQuery.of(context).size.height;
    final size = 15.0 + random.nextDouble() * 10;
    final opacity = 0.05 + random.nextDouble() * 0.1;

    return Positioned(
      left: left,
      top: top,
      child: AnimatedBuilder(
        animation: _floatingController,
        builder: (context, child) {
          return Transform.translate(
            offset: Offset(
              sin(_floatingController.value * 2 * pi + index) * 10,
              cos(_floatingController.value * 2 * pi + index) * 15,
            ),
            child: Icon(
              _getMusicIcon(index),
              size: size,
              color: Colors.white.withOpacity(opacity),
            ),
          );
        },
      ),
    );
  }

  IconData _getMusicIcon(int index) {
    final icons = [
      Icons.music_note,
      Icons.audiotrack,
      Icons.music_off,
      Icons.queue_music,
      Icons.album,
    ];
    return icons[index % icons.length];
  }
}
