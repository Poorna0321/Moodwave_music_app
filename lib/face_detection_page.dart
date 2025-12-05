import 'dart:io';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter/services.dart';
import 'music_player_page.dart'; // Import the new music player page

class FaceDetectionPage extends StatefulWidget {
  final List<CameraDescription> cameras;

  const FaceDetectionPage({super.key, required this.cameras});

  @override
  State<FaceDetectionPage> createState() => _FaceDetectionPageState();
}

class _FaceDetectionPageState extends State<FaceDetectionPage>
    with WidgetsBindingObserver {
  CameraController? _cameraController;
  late FaceDetector _faceDetector;
  bool _isDetecting = false;
  bool _isDisposing = false;
  String _detectionResult = "Initializing...";
  int _frameSkipCounter = 0;
  bool _isUsingFrontCamera = true;
  bool _isSwitchingCamera = false;
  bool _isFlashOn = false;
  bool _isCheckingLighting = false;
  double _averageBrightness = 0.0;
  int _brightnessCheckCounter = 0;
  bool get _hasFlash => _cameraController?.value.flashMode != null;
  bool _shouldRestartCamera = true;
  bool _isNavigating = false;

  // Add this method to check image brightness
  double _calculateImageBrightness(CameraImage image) {
    try {
      final plane = image.planes.first;
      final bytes = plane.bytes;

      // Sample pixels from the center region of the image
      int sampleCount = 0;
      int totalBrightness = 0;

      // Get image dimensions
      final width = image.width;
      final height = image.height;

      // Sample from center region (middle 50% of image)
      final startX = (width * 0.25).round();
      final endX = (width * 0.75).round();
      final startY = (height * 0.25).round();
      final endY = (height * 0.75).round();

      // Sample every 10th pixel to improve performance
      for (int y = startY; y < endY; y += 20) {
        for (int x = startX; x < endX; x += 20) {
          final index = y * plane.bytesPerRow + x;
          if (index < bytes.length) {
            totalBrightness += bytes[index];
            sampleCount++;
          }
        }
      }

      if (sampleCount > 0) {
        return totalBrightness / sampleCount;
      }

      return 128.0; // Default medium brightness
    } catch (e) {
      debugPrint('Error calculating brightness: $e');
      return 128.0;
    }
  }

  // Add this method to control flash/torch
  Future<void> _controlFlash(bool turnOn) async {
    if (_cameraController == null || !_cameraController!.value.isInitialized) {
      return;
    }

    try {
      if (turnOn && _cameraController!.value.flashMode != FlashMode.torch) {
        await _cameraController!.setFlashMode(FlashMode.torch);
        setState(() => _isFlashOn = true);
        debugPrint('Flash turned ON');
      } else if (!turnOn &&
          _cameraController!.value.flashMode != FlashMode.off) {
        await _cameraController!.setFlashMode(FlashMode.off);
        setState(() => _isFlashOn = false);
        debugPrint('Flash turned OFF');
      }
    } catch (e) {
      debugPrint('Error controlling flash: $e');
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    debugPrint("Initializing FaceDetectionPage");
    _initFaceDetector();
    _requestCameraPermission();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);

    if (_cameraController == null || !_cameraController!.value.isInitialized) {
      return;
    }

    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
      case AppLifecycleState.hidden:
        // Stop camera when app goes to background
        _stopCamera();
        break;
      case AppLifecycleState.resumed:
        // Restart camera when app comes to foreground (only if this page is still active and should restart)
        if (mounted && _shouldRestartCamera) {
          Future.delayed(Duration(milliseconds: 500), () {
            if (mounted) {
              _initCamera();
            }
          });
        }
        break;
      case AppLifecycleState.inactive:
        // Turn off flash when app becomes inactive
        _controlFlash(false);
        break;
    }
  }

  void _initFaceDetector() {
    try {
      final options = FaceDetectorOptions(
        enableContours: false,
        enableClassification: true,
        enableLandmarks: true,
        performanceMode: FaceDetectorMode.accurate,
        minFaceSize: 0.1,
      );
      _faceDetector = FaceDetector(options: options);
      debugPrint("FaceDetector initialized");
    } catch (e) {
      debugPrint("FaceDetector init error: $e");
      setState(() {
        _detectionResult = "Error initializing detector: $e";
      });
    }
  }

  Future<void> _requestCameraPermission() async {
    try {
      var status = await Permission.camera.request();
      debugPrint("Camera permission status: $status");
      if (status.isGranted) {
        await _initCamera();
      } else if (status.isDenied) {
        debugPrint("Camera permission denied");
        setState(() {
          _detectionResult = "Camera permission denied";
        });
      } else if (status.isPermanentlyDenied) {
        debugPrint("Camera permission permanently denied");
        setState(() {
          _detectionResult = "Please enable camera permission in settings";
        });
        await openAppSettings();
      }
    } catch (e) {
      debugPrint("Permission request error: $e");
      setState(() {
        _detectionResult = "Permission error: $e";
      });
    }
  }

  Future<void> _initCamera() async {
    try {
      if (widget.cameras.isEmpty) {
        debugPrint("No cameras available");
        setState(() {
          _detectionResult = "No cameras available";
        });
        return;
      }

      // Dispose existing controller first
      if (_cameraController != null) {
        await _cameraController!.dispose();
        _cameraController = null;
      }

      CameraDescription selectedCamera;
      if (_isUsingFrontCamera) {
        selectedCamera = widget.cameras.firstWhere(
          (camera) => camera.lensDirection == CameraLensDirection.front,
          orElse: () => widget.cameras[0],
        );
      } else {
        selectedCamera = widget.cameras.firstWhere(
          (camera) => camera.lensDirection == CameraLensDirection.back,
          orElse: () => widget.cameras[0],
        );
      }

      debugPrint(
        "Selected camera: ${selectedCamera.name} (${selectedCamera.lensDirection})",
      );

      _cameraController = CameraController(
        selectedCamera,
        ResolutionPreset.medium,
        imageFormatGroup: ImageFormatGroup.yuv420,
      );

      await _cameraController!.initialize();

      // Check if widget is still mounted before proceeding
      if (!mounted) return;

      // Set initial flash mode
      await _cameraController!.setFlashMode(FlashMode.off);
      debugPrint("Camera initialized");

      await _cameraController!.startImageStream(_processCameraImage);

      setState(() {
        _detectionResult = "Camera ready - looking for faces...";
        _isSwitchingCamera = false;
      });
    } catch (e) {
      debugPrint("Camera initialization error: $e");
      if (mounted) {
        setState(() {
          _detectionResult = "Camera error: $e";
          _isSwitchingCamera = false;
        });
      }
    }
  }

  Future<void> _switchCamera() async {
    if (_isSwitchingCamera || widget.cameras.length < 2) return;

    setState(() {
      _isSwitchingCamera = true;
      _detectionResult = "Switching camera...";
    });

    try {
      await _controlFlash(false);
      await _cameraController?.stopImageStream();
      await _cameraController?.dispose();

      _isUsingFrontCamera = !_isUsingFrontCamera;
      await _initCamera();
    } catch (e) {
      debugPrint("Error switching camera: $e");
      setState(() {
        _detectionResult = "Error switching camera: $e";
        _isSwitchingCamera = false;
      });
    }
  }

  @override
  void dispose() {
    _isDisposing = true;
    WidgetsBinding.instance.removeObserver(this);
    _stopCamera();
    _faceDetector.close();
    super.dispose();
  }

  String _analyzeEmotion(Face face) {
    double smileProb = face.smilingProbability ?? 0.0;
    double leftEyeOpenProb = face.leftEyeOpenProbability ?? 1.0;
    double rightEyeOpenProb = face.rightEyeOpenProbability ?? 1.0;

    debugPrint(
      "Smile: $smileProb, LeftEye: $leftEyeOpenProb, RightEye: $rightEyeOpenProb",
    );

    int percentage = (smileProb * 100).round();

    if (smileProb > 0.4) {
      return "😊 Happy ($percentage%)";
    } else if (smileProb < 0.2) {
      double avgEyeOpen = (leftEyeOpenProb + rightEyeOpenProb) / 2;
      if (avgEyeOpen < 0.6) {
        return "😔 Sad ($percentage%)";
      }
      return "😐 Neutral ($percentage%)";
    } else {
      return "😐 Neutral ($percentage%)";
    }
  }

  Future<void> _processCameraImage(CameraImage image) async {
    if (_isDetecting ||
        _cameraController == null ||
        _isSwitchingCamera ||
        _isDisposing)
      return;

    _frameSkipCounter++;
    if (_frameSkipCounter % 3 != 0) {
      return;
    }

    _isDetecting = true;

    try {
      _brightnessCheckCounter++;
      if (_brightnessCheckCounter >= 20) {
        _brightnessCheckCounter = 0;
        _isCheckingLighting = true;

        final brightness = _calculateImageBrightness(image);
        _averageBrightness = brightness;

        // Auto-control flash based on brightness
        // Threshold: 80 is quite dark, 120 is moderately lit
        if (brightness < 80) {
          await _controlFlash(true); // Turn on flash in dark conditions
        } else if (brightness > 120) {
          await _controlFlash(false); // Turn off flash in bright conditions
        }

        _isCheckingLighting = false;
      }

      final inputImage = await _inputImageFromCameraImage(image);
      if (inputImage == null) {
        debugPrint("Failed to create InputImage");
        _isDetecting = false;
        return;
      }

      final List<Face> faces = await _faceDetector.processImage(inputImage);
      debugPrint("Detected ${faces.length} faces");

      if (!mounted) {
        _isDetecting = false;
        return;
      }

      if (faces.isNotEmpty) {
        final face = faces.first;
        final emotion = _analyzeEmotion(face);

        setState(() {
          _detectionResult = emotion;
        });
      } else {
        setState(() {
          _detectionResult = "No face detected - Move closer to camera";
        });
      }
    } catch (e) {
      debugPrint("Error processing image: $e");
      if (mounted) {
        setState(() {
          _detectionResult = "Processing error: $e";
        });
      }
    } finally {
      _isDetecting = false;
    }
  }

  Future<void> _stopCamera() async {
    try {
      debugPrint('Stopping camera...');

      // Turn off flash first
      await _controlFlash(false);

      // Stop image stream if it's running
      if (_cameraController != null &&
          _cameraController!.value.isInitialized &&
          _cameraController!.value.isStreamingImages) {
        await _cameraController!.stopImageStream();
        debugPrint('Image stream stopped');
      }

      // Dispose camera controller
      if (_cameraController != null) {
        await _cameraController!.dispose();
        _cameraController = null;
      }

      debugPrint('Camera completely stopped');
    } catch (e) {
      debugPrint('Error stopping camera: $e');
      // Force set controller to null even if dispose failed
      _cameraController = null;
    }
  }

  Future<InputImage?> _inputImageFromCameraImage(CameraImage image) async {
    if (_cameraController == null) {
      debugPrint("Camera controller is null");
      return null;
    }

    try {
      final WriteBuffer allBytes = WriteBuffer();
      for (final Plane plane in image.planes) {
        allBytes.putUint8List(plane.bytes);
      }
      final bytes = allBytes.done().buffer.asUint8List();

      final Size imageSize = Size(
        image.width.toDouble(),
        image.height.toDouble(),
      );

      final camera = widget.cameras.firstWhere(
        (c) => c.name == _cameraController!.description.name,
      );

      final sensorOrientation = camera.sensorOrientation;
      InputImageRotation rotation = InputImageRotation.rotation0deg;

      if (Platform.isAndroid) {
        var rotationCompensation =
            _orientations[_cameraController!.value.deviceOrientation] ?? 0;
        if (camera.lensDirection == CameraLensDirection.front) {
          rotationCompensation =
              (sensorOrientation + rotationCompensation) % 360;
        } else {
          rotationCompensation =
              (sensorOrientation - rotationCompensation + 360) % 360;
        }
        rotation =
            InputImageRotationValue.fromRawValue(rotationCompensation) ??
            InputImageRotation.rotation0deg;
      } else if (Platform.isIOS) {
        rotation =
            InputImageRotationValue.fromRawValue(sensorOrientation) ??
            InputImageRotation.rotation0deg;
      }

      InputImageFormat format = InputImageFormat.nv21;
      if (Platform.isIOS) {
        format = InputImageFormat.bgra8888;
      }

      final formatFromRaw = InputImageFormatValue.fromRawValue(
        image.format.raw,
      );
      if (formatFromRaw != null) {
        format = formatFromRaw;
      }

      final inputImage = InputImage.fromBytes(
        bytes: bytes,
        metadata: InputImageMetadata(
          size: imageSize,
          rotation: rotation,
          format: format,
          bytesPerRow: image.planes.first.bytesPerRow,
        ),
      );

      return inputImage;
    } catch (e) {
      debugPrint("Error converting image: $e");

      try {
        final plane = image.planes.first;
        return InputImage.fromBytes(
          bytes: plane.bytes,
          metadata: InputImageMetadata(
            size: Size(image.width.toDouble(), image.height.toDouble()),
            rotation: InputImageRotation.rotation0deg,
            format:
                Platform.isAndroid
                    ? InputImageFormat.nv21
                    : InputImageFormat.bgra8888,
            bytesPerRow: plane.bytesPerRow,
          ),
        );
      } catch (e2) {
        debugPrint("Fallback conversion also failed: $e2");
        return null;
      }
    }
  }

  final Map<DeviceOrientation, int> _orientations = {
    DeviceOrientation.portraitUp: 0,
    DeviceOrientation.landscapeLeft: 90,
    DeviceOrientation.portraitDown: 180,
    DeviceOrientation.landscapeRight: 270,
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          "Emotion Detection",
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w600,
            color: Colors.white,
            letterSpacing: 0.5,
          ),
        ),
        backgroundColor: Colors.transparent,
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF6B46C1), // Purple
                Color(0xFF3B82F6), // Blue
              ],
            ),
          ),
        ),
        elevation: 0,
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF1E40AF), // Darker blue
              Color(0xFF7C3AED), // Violet
            ],
          ),
        ),
        child:
            _cameraController == null || !_cameraController!.value.isInitialized
                ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 3,
                      ),
                      const SizedBox(height: 20),
                      Text(
                        _detectionResult,
                        style: TextStyle(
                          fontSize: 18,
                          color: Colors.white.withOpacity(0.9),
                          fontWeight: FontWeight.w400,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                )
                : Stack(
                  children: [
                    // Camera preview with proper scaling
                    SizedBox.expand(
                      child: FittedBox(
                        fit: BoxFit.cover,
                        child: SizedBox(
                          width:
                              _cameraController!.value.previewSize?.height ?? 1,
                          height:
                              _cameraController!.value.previewSize?.width ?? 1,
                          child: CameraPreview(_cameraController!),
                        ),
                      ),
                    ),
                    // Camera switch button (floating)
                    if (widget.cameras.length > 1)
                      Positioned(
                        top: 20,
                        right: 20,
                        child: FloatingActionButton(
                          mini: true,
                          onPressed: _isSwitchingCamera ? null : _switchCamera,
                          backgroundColor: Colors.transparent,
                          elevation: 0,
                          child: Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: [
                                  Color(0xFFFF6B6B), // Coral
                                  Color(0xFFFF8E53), // Orange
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
                            child: Center(
                              child:
                                  _isSwitchingCamera
                                      ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                      : Icon(
                                        _isUsingFrontCamera
                                            ? Icons.camera_front
                                            : Icons.camera_rear,
                                        color: Colors.white,
                                        size: 24,
                                      ),
                            ),
                          ),
                        ),
                      ),

                    if (_hasFlash)
                      Positioned(
                        top: 80, // Position below camera switch button
                        right: 20,
                        child: FloatingActionButton(
                          mini: true,
                          onPressed: () => _controlFlash(!_isFlashOn),
                          backgroundColor: Colors.transparent,
                          elevation: 0,
                          child: Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors:
                                    _isFlashOn
                                        ? [
                                          const Color(0xFFFFC107),
                                          const Color(0xFFFF9800),
                                        ]
                                        : [
                                          const Color(0xFF6B46C1),
                                          const Color(0xFF3B82F6),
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
                            child: Icon(
                              _isFlashOn ? Icons.flash_on : Icons.flash_off,
                              color: Colors.white,
                              size: 24,
                            ),
                          ),
                        ),
                      ),

                    // Detection result overlay with lock button
                    Positioned(
                      bottom: 0,
                      left: 0,
                      right: 0,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          vertical: 40,
                          horizontal: 20,
                        ),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.bottomCenter,
                            end: Alignment.topCenter,
                            colors: [
                              Color(0xFF6B46C1).withOpacity(0.9),
                              Color(0xFF3B82F6).withOpacity(0.7),
                              Colors.transparent,
                            ],
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _detectionResult,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 28,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.5,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  _isFlashOn ? Icons.flash_on : Icons.flash_off,
                                  color:
                                      _isFlashOn
                                          ? Colors.yellow
                                          : Colors.white.withOpacity(0.6),
                                  size: 16,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  _isFlashOn ? 'Flash: ON' : 'Flash: AUTO',
                                  style: TextStyle(
                                    color: Colors.white.withOpacity(0.8),
                                    fontSize: 14,
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Text(
                                  'Brightness: ${_averageBrightness.round()}',
                                  style: TextStyle(
                                    color: Colors.white.withOpacity(0.6),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              _isUsingFrontCamera
                                  ? "Using Front Camera"
                                  : "Using Back Camera",
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.8),
                                fontSize: 16,
                                fontWeight: FontWeight.w400,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 20),
                            Container(
                              width: 200,
                              height: 50,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(25),
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFFFF6B6B), // Coral
                                    Color(0xFFFF8E53), // Orange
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
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(25),
                                  onTap:
                                      (_detectionResult.contains("Happy") ||
                                                  _detectionResult.contains(
                                                    "Sad",
                                                  ) ||
                                                  _detectionResult.contains(
                                                    "Neutral",
                                                  )) &&
                                              !_isNavigating
                                          ? () async {
                                            if (_isNavigating) return;
                                            _isNavigating = true;

                                            // Stop camera completely before navigating
                                            await _stopCamera();
                                            _shouldRestartCamera = false;

                                            if (mounted && !_isDisposing) {
                                              final result =
                                                  await Navigator.push(
                                                    context,
                                                    MaterialPageRoute(
                                                      builder:
                                                          (
                                                            context,
                                                          ) => MusicPlayerPage(
                                                            emotion:
                                                                _detectionResult,
                                                          ),
                                                    ),
                                                  );

                                              _isNavigating = false;

                                              // When coming back, restart the camera
                                              if (mounted && !_isDisposing) {
                                                _shouldRestartCamera = true;
                                                await Future.delayed(
                                                  Duration(milliseconds: 300),
                                                );
                                                if (mounted && !_isDisposing) {
                                                  _initCamera();
                                                }
                                              }
                                            }
                                          }
                                          : null,
                                  child: const Center(
                                    child: Text(
                                      'Lock Emotion',
                                      style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.white,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
      ),
    );
  }
}
