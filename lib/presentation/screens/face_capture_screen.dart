import 'dart:io' show Platform;
import 'dart:math';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import '../../core/themes/app_theme.dart';

// ═════════════════════════════════════════════════════════════════════════════
// CONSTANTS
// ═════════════════════════════════════════════════════════════════════════════

/// Tenengrad gradient variance threshold. Below this = blurry image.
const double _kSharpnessThreshold = 100.0;

/// Average Y-plane luminance threshold. Below this = too dark.
const double _kLuminanceThreshold = 40.0;

/// Max allowed processing lag before we skip a frame.
const int _kMaxProcessingMs = 150;

// ═════════════════════════════════════════════════════════════════════════════
// SCREEN
// ═════════════════════════════════════════════════════════════════════════════

/// Full-screen face verification camera with real-time ML Kit validation.
///
/// Pops with the captured [String] file path on success, or `null` if the
/// user cancels. Example usage:
///
/// ```dart
/// final path = await Navigator.of(context)
///     .pushNamed(FaceCaptureScreen.routeName) as String?;
/// ```
class FaceCaptureScreen extends StatefulWidget {
  const FaceCaptureScreen({super.key});

  static const routeName = '/face-capture';

  @override
  State<FaceCaptureScreen> createState() => _FaceCaptureScreenState();
}

class _FaceCaptureScreenState extends State<FaceCaptureScreen>
    with WidgetsBindingObserver, TickerProviderStateMixin {
  // ── Camera & ML Kit ────────────────────────────────────────────────────────
  CameraController? _camera;
  FaceDetector?     _detector;
  bool _cameraReady    = false;
  bool _processing     = false;
  String? _initError;

  // ── Validation State ───────────────────────────────────────────────────────
  int    _faceCount      = 0;
  double _sharpness      = 0.0;
  double _luminance      = 0.0;
  bool   _capturing      = false;

  // Derived booleans
  bool get _faceOk     => _faceCount == 1;
  bool get _sharpOk    => _sharpness >= _kSharpnessThreshold;
  bool get _lightOk    => _luminance >= _kLuminanceThreshold;
  bool get _allOk      => _faceOk && _sharpOk && _lightOk;

  // ── Animations ─────────────────────────────────────────────────────────────
  late AnimationController _pulseCtrl;
  late Animation<double>   _pulseAnim;   // 1.0 → 1.04 → 1.0 (border glow)

  late AnimationController _snapCtrl;
  late Animation<double>   _snapAnim;    // 1.0 → 0.92 flash on capture

  // ── Web Simulator Overrides ────────────────────────────────────────────────
  bool _simMode   = false;
  bool _simFace   = true;
  bool _simSharp  = true;
  bool _simLight  = true;

  // ── Lifecycle ──────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _setupAnimations();
    _initCamera();
  }

  void _setupAnimations() {
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);

    _pulseAnim = Tween<double>(begin: 1.0, end: 1.04).animate(
      CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut),
    );

    _snapCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
    );

    _snapAnim = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.92), weight: 1),
      TweenSequenceItem(tween: Tween(begin: 0.92, end: 1.0), weight: 1),
    ]).animate(CurvedAnimation(parent: _snapCtrl, curve: Curves.easeInOut));
  }

  Future<void> _initCamera() async {
    if (kIsWeb) {
      setState(() {
        _simMode   = true;
        _faceCount = 1;
        _sharpness = _kSharpnessThreshold + 1;
        _luminance = _kLuminanceThreshold + 1;
        _cameraReady = true;
      });
      return;
    }

    // Create ML Kit detector
    _detector = FaceDetector(
      options: FaceDetectorOptions(
        performanceMode:    FaceDetectorMode.accurate,
        enableClassification: false,
        enableTracking:     false,
        minFaceSize:        0.20, // Face must occupy ≥20% of frame
      ),
    );

    try {
      final cameras = await availableCameras();
      final front = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );

      _camera = CameraController(
        front,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: Platform.isAndroid
            ? ImageFormatGroup.yuv420
            : ImageFormatGroup.bgra8888,
      );

      await _camera!.initialize();
      if (!mounted) return;

      setState(() => _cameraReady = true);

      await _camera!.startImageStream(_onFrame);
    } catch (e) {
      if (mounted) setState(() => _initError = e.toString());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final ctrl = _camera;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    if (state == AppLifecycleState.inactive) {
      ctrl.dispose();
    } else if (state == AppLifecycleState.resumed) {
      _initCamera();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _camera?.dispose();
    _detector?.close();
    _pulseCtrl.dispose();
    _snapCtrl.dispose();
    super.dispose();
  }

  // ── Frame Processing ───────────────────────────────────────────────────────

  void _onFrame(CameraImage img) {
    if (_processing) return;
    _processing = true;
    _processFrameAsync(img).whenComplete(() => _processing = false);
  }

  Future<void> _processFrameAsync(CameraImage img) async {
    final stopwatch = Stopwatch()..start();
    try {
      // A. Sharpness (Tenengrad gradient, Y-plane only, sampled)
      final double sharpness = _calcSharpness(img);

      // B. Luminance (average Y value, centre half, sampled)
      final double luminance = _calcLuminance(img);

      // C. Face count via ML Kit
      int faceCount = 0;
      final inputImage = _buildInputImage(img);
      if (inputImage != null && stopwatch.elapsedMilliseconds < _kMaxProcessingMs) {
        final faces = await _detector!.processImage(inputImage);
        faceCount = faces.length;
      }

      if (!mounted) return;
      setState(() {
        _faceCount = faceCount;
        _sharpness = sharpness;
        _luminance = luminance;
      });
    } catch (_) {
      // Silently skip bad frames
    }
  }

  // ── Haversine-style sharpness: Tenengrad gradient variance ────────────────

  double _calcSharpness(CameraImage img) {
    final plane        = img.planes[0];
    final bytes        = plane.bytes;
    final int width    = img.width;
    final int height   = img.height;
    final int stride   = plane.bytesPerRow;

    // Sample centre third
    final int r0 = height ~/ 3, r1 = (2 * height) ~/ 3;
    final int c0 = width  ~/ 3, c1 = (2 * width)  ~/ 3;

    double sum = 0.0;
    int    n   = 0;

    for (int y = r0; y < r1; y += 4) {
      for (int x = c0; x < c1; x += 4) {
        final int i  = y * stride + x;
        final int ir = i + 1;
        final int id = (y + 1) * stride + x;

        if (ir < bytes.length && id < bytes.length) {
          final int gx = bytes[ir] - bytes[i];
          final int gy = bytes[id] - bytes[i];
          sum += (gx * gx + gy * gy).toDouble();
          n++;
        }
      }
    }

    return n == 0 ? 0.0 : sum / n;
  }

  // ── Average luminance (Y plane, centre half) ──────────────────────────────

  double _calcLuminance(CameraImage img) {
    final plane      = img.planes[0];
    final bytes      = plane.bytes;
    final int width  = img.width;
    final int height = img.height;
    final int stride = plane.bytesPerRow;

    final int r0 = height ~/ 4, r1 = (3 * height) ~/ 4;
    final int c0 = width  ~/ 4, c1 = (3 * width)  ~/ 4;

    int sum = 0, n = 0;

    for (int y = r0; y < r1; y += 8) {
      for (int x = c0; x < c1; x += 8) {
        final int i = y * stride + x;
        if (i < bytes.length) { sum += bytes[i]; n++; }
      }
    }

    return n == 0 ? 0.0 : sum / n;
  }

  // ── InputImage builder ────────────────────────────────────────────────────

  InputImage? _buildInputImage(CameraImage img) {
    final desc = _camera?.description;
    if (desc == null) return null;

    final rotation = InputImageRotationValue.fromRawValue(desc.sensorOrientation);
    if (rotation == null) return null;

    if (Platform.isAndroid) {
      return InputImage.fromBytes(
        bytes: _yuv420ToNv21(img),
        metadata: InputImageMetadata(
          size:       Size(img.width.toDouble(), img.height.toDouble()),
          rotation:   rotation,
          format:     InputImageFormat.nv21,
          bytesPerRow: img.width,
        ),
      );
    } else {
      // iOS: BGRA8888, single plane
      return InputImage.fromBytes(
        bytes: img.planes[0].bytes,
        metadata: InputImageMetadata(
          size:       Size(img.width.toDouble(), img.height.toDouble()),
          rotation:   rotation,
          format:     InputImageFormat.bgra8888,
          bytesPerRow: img.planes[0].bytesPerRow,
        ),
      );
    }
  }

  /// Converts Android YUV_420_888 to NV21 (required by ML Kit on Android).
  Uint8List _yuv420ToNv21(CameraImage img) {
    final int w = img.width, h = img.height;
    final yPlane = img.planes[0];
    final uPlane = img.planes[1];
    final vPlane = img.planes[2];

    final nv21 = Uint8List(w * h + (w * h ~/ 2));

    // Copy Y plane (handle row stride)
    if (yPlane.bytesPerRow == w) {
      nv21.setRange(0, w * h, yPlane.bytes);
    } else {
      for (int row = 0; row < h; row++) {
        nv21.setRange(
          row * w, (row + 1) * w,
          yPlane.bytes.sublist(
            row * yPlane.bytesPerRow,
            row * yPlane.bytesPerRow + w,
          ),
        );
      }
    }

    // Interleave VU planes (NV21 = VU order)
    final int uvW = w ~/ 2, uvH = h ~/ 2;
    final int vStride = vPlane.bytesPerRow;
    final int vPixel  = vPlane.bytesPerPixel ?? 1;
    int id = w * h;

    for (int y = 0; y < uvH; y++) {
      for (int x = 0; x < uvW; x++) {
        final int uvIdx = y * vStride + x * vPixel;
        nv21[id++] = vPlane.bytes[uvIdx];
        nv21[id++] = uPlane.bytes[uvIdx];
      }
    }

    return nv21;
  }

  // ── Capture ────────────────────────────────────────────────────────────────

  Future<void> _capture() async {
    if (_capturing || !_allOk) return;
    setState(() => _capturing = true);

    await _snapCtrl.forward(from: 0);

    try {
      final XFile file = await _camera!.takePicture();
      if (mounted) Navigator.of(context).pop(file.path);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal mengambil foto: $e'),
            backgroundColor: AppColors.error,
          ),
        );
        setState(() => _capturing = false);
      }
    }
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // BUILD
  // ═══════════════════════════════════════════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    // In simulator mode, override with toggle values
    final bool faceOk  = _simMode ? _simFace  : _faceOk;
    final bool sharpOk = _simMode ? _simSharp : _sharpOk;
    final bool lightOk = _simMode ? _simLight : _lightOk;
    final bool allOk   = faceOk && sharpOk && lightOk;

    final Color borderCol = allOk ? AppColors.success : AppColors.accent;

    return Scaffold(
      backgroundColor: AppColors.darkBackground,
      extendBodyBehindAppBar: true,
      appBar: _buildAppBar(),
      body: Builder(builder: (context) {
        if (_initError != null) return _buildError(_initError!);
        if (!_cameraReady)     return _buildLoading();
        return _buildBody(
          faceOk:    faceOk,
          sharpOk:   sharpOk,
          lightOk:   lightOk,
          allOk:     allOk,
          borderCol: borderCol,
        );
      }),
    );
  }

  // ── AppBar ─────────────────────────────────────────────────────────────────

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      leading: IconButton(
        icon: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: Colors.black38,
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 18),
        ),
        onPressed: () => Navigator.of(context).pop(),
      ),
      title: const Text(
        'VERIFIKASI WAJAH',
        style: TextStyle(
          color:       Colors.white,
          fontSize:    15,
          fontWeight:  FontWeight.w900,
          letterSpacing: 2.0,
        ),
      ),
      centerTitle: true,
      actions: [
        if (_simMode)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: _SimBadge(),
          ),
      ],
    );
  }

  // ── Camera Body ────────────────────────────────────────────────────────────

  Widget _buildBody({
    required bool faceOk,
    required bool sharpOk,
    required bool lightOk,
    required bool allOk,
    required Color borderCol,
  }) {
    return Stack(
      fit: StackFit.expand,
      children: [
        // ── 1. Camera preview (or gradient in sim mode) ──
        if (_simMode)
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF112244), Color(0xFF060F1E)],
              ),
            ),
            child: const Center(
              child: Icon(Icons.face, size: 120, color: Colors.white12),
            ),
          )
        else
          _CameraPreviewFill(controller: _camera!),

        // ── 2. Dark vignette overlay ──
        const _VignetteOverlay(),

        // ── 3. Oval alignment frame ──
        Positioned.fill(
          child: AnimatedBuilder(
            animation: _pulseAnim,
            builder: (_, __) => CustomPaint(
              painter: _OvalOverlayPainter(
                borderColor: borderCol,
                scale:       allOk ? _pulseAnim.value : 1.0,
                strokeWidth: allOk ? 3.0 : 2.0,
                dashIfInvalid: !allOk,
              ),
            ),
          ),
        ),

        // ── 4. Corner brackets ──
        Positioned.fill(
          child: CustomPaint(
            painter: _CornerBracketsPainter(color: borderCol),
          ),
        ),

        // ── 5. Instruction badge (top) ──
        Positioned(
          top: MediaQuery.of(context).padding.top + kToolbarHeight + 12,
          left: 24,
          right: 24,
          child: _InstructionBadge(allOk: allOk),
        ),

        // ── 6. Simulator toggles ──
        if (_simMode)
          Positioned(
            top: MediaQuery.of(context).padding.top + kToolbarHeight + 70,
            left: 24,
            right: 24,
            child: _SimulatorPanel(
              faceOn:  _simFace,
              sharpOn: _simSharp,
              lightOn: _simLight,
              onFaceToggle:  () => setState(() => _simFace  = !_simFace),
              onSharpToggle: () => setState(() => _simSharp = !_simSharp),
              onLightToggle: () => setState(() => _simLight = !_simLight),
            ),
          ),

        // ── 7. Bottom validation panel + capture button ──
        Positioned(
          bottom: 0,
          left: 0,
          right: 0,
          child: _BottomPanel(
            faceOk:     faceOk,
            sharpOk:    sharpOk,
            lightOk:    lightOk,
            allOk:      allOk,
            faceCount:  _faceCount,
            sharpness:  _sharpness,
            luminance:  _luminance,
            capturing:  _capturing,
            simMode:    _simMode,
            simFace:    _simFace,
            simSharp:   _simSharp,
            simLight:   _simLight,
            snapAnim:   _snapAnim,
            onCapture:  _capture,
          ),
        ),
      ],
    );
  }

  Widget _buildLoading() {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(color: AppColors.accent, strokeWidth: 2.5),
          SizedBox(height: 20),
          Text(
            'Menyalakan kamera…',
            style: TextStyle(color: Colors.white70, fontSize: 14),
          ),
        ],
      ),
    );
  }

  Widget _buildError(String msg) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.videocam_off_rounded, color: AppColors.error, size: 64),
            const SizedBox(height: 16),
            Text(
              'Kamera tidak dapat diakses',
              style: AppTextStyles.h5.copyWith(color: Colors.white),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              msg,
              style: AppTextStyles.bodySmall.copyWith(color: Colors.white54),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () {
                setState(() { _initError = null; _cameraReady = false; });
                _initCamera();
              },
              icon: const Icon(Icons.refresh),
              label: const Text('COBA LAGI'),
            ),
          ],
        ),
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// CHILD WIDGETS
// ═════════════════════════════════════════════════════════════════════════════

/// Fills the entire scaffold with the camera preview, scaled correctly.
class _CameraPreviewFill extends StatelessWidget {
  const _CameraPreviewFill({required this.controller});
  final CameraController controller;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final camRatio = controller.value.aspectRatio;
    final screenRatio = size.width / size.height;

    double scale = camRatio < screenRatio
        ? size.height * camRatio / size.width
        : size.width / (size.height * camRatio);

    // Slightly over-scale to avoid black bars at edges
    scale = max(scale, 1.0);

    return Transform.scale(
      scale: scale,
      child: Center(child: CameraPreview(controller)),
    );
  }
}

/// Radial dark vignette around the edges.
class _VignetteOverlay extends StatelessWidget {
  const _VignetteOverlay();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: Alignment.center,
          radius: 1.1,
          colors: [Colors.transparent, Colors.black.withValues(alpha: 0.55)],
          stops: const [0.5, 1.0],
        ),
      ),
    );
  }
}

/// Small "Web Simulator" badge shown in the AppBar.
class _SimBadge extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.accent.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Text(
        'SIM',
        style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900),
      ),
    );
  }
}

/// Instruction card shown above the oval.
class _InstructionBadge extends StatelessWidget {
  const _InstructionBadge({required this.allOk});
  final bool allOk;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: allOk
              ? AppColors.success.withValues(alpha: 0.6)
              : AppColors.accent.withValues(alpha: 0.4),
          width: 1.5,
        ),
      ),
      child: Row(
        children: [
          Icon(
            allOk ? Icons.check_circle_outline : Icons.info_outline,
            color: allOk ? AppColors.success : AppColors.accent,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              allOk
                  ? 'Wajah terdeteksi! Siap mengambil foto.'
                  : 'Posisikan wajah di dalam bingkai oval. Pastikan pencahayaan cukup.',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                height: 1.45,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Toggle buttons for simulator mode.
class _SimulatorPanel extends StatelessWidget {
  const _SimulatorPanel({
    required this.faceOn,
    required this.sharpOn,
    required this.lightOn,
    required this.onFaceToggle,
    required this.onSharpToggle,
    required this.onLightToggle,
  });

  final bool faceOn, sharpOn, lightOn;
  final VoidCallback onFaceToggle, onSharpToggle, onLightToggle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.accent.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.accent.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _SimToggle(
            icon: faceOn ? Icons.face : Icons.face_retouching_off,
            label: 'Wajah',
            active: faceOn,
            onTap: onFaceToggle,
          ),
          _SimToggle(
            icon: sharpOn ? Icons.photo_filter : Icons.blur_on,
            label: 'Fokus',
            active: sharpOn,
            onTap: onSharpToggle,
          ),
          _SimToggle(
            icon: lightOn ? Icons.wb_sunny : Icons.wb_sunny_outlined,
            label: 'Cahaya',
            active: lightOn,
            onTap: onLightToggle,
          ),
        ],
      ),
    );
  }
}

class _SimToggle extends StatelessWidget {
  const _SimToggle({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String   label;
  final bool     active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.success : AppColors.error;
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 2),
          Text(label, style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

/// Bottom panel: validation checklist + capture button.
class _BottomPanel extends StatelessWidget {
  const _BottomPanel({
    required this.faceOk,
    required this.sharpOk,
    required this.lightOk,
    required this.allOk,
    required this.faceCount,
    required this.sharpness,
    required this.luminance,
    required this.capturing,
    required this.simMode,
    required this.simFace,
    required this.simSharp,
    required this.simLight,
    required this.snapAnim,
    required this.onCapture,
  });

  final bool   faceOk, sharpOk, lightOk, allOk, capturing, simMode;
  final bool   simFace, simSharp, simLight;
  final int    faceCount;
  final double sharpness, luminance;
  final Animation<double> snapAnim;
  final VoidCallback onCapture;

  @override
  Widget build(BuildContext context) {
    final bottomPad = MediaQuery.of(context).padding.bottom;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.darkBackground.withValues(alpha: 0.96),
        borderRadius: const BorderRadius.only(
          topLeft:  Radius.circular(28),
          topRight: Radius.circular(28),
        ),
        border: Border(
          top: BorderSide(
            color: allOk
                ? AppColors.success.withValues(alpha: 0.3)
                : Colors.white.withValues(alpha: 0.07),
            width: 1.5,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.5),
            blurRadius: 24,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomPad),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle
          Center(
            child: Container(
              width: 36, height: 4,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          // Validation rows
          _ValidationRow(
            icon: Icons.face_retouching_natural,
            label: 'Deteksi Wajah',
            ok: faceOk,
            detail: simMode
                ? (simFace ? 'Terdeteksi (simulasi)' : 'Tidak terdeteksi (simulasi)')
                : (faceCount == 0
                    ? 'Tidak ada wajah'
                    : faceCount == 1
                        ? 'Terdeteksi: 1 wajah ✓'
                        : 'Terlalu banyak: $faceCount wajah'),
          ),
          const SizedBox(height: 8),
          _ValidationRow(
            icon: Icons.center_focus_strong,
            label: 'Ketajaman Gambar',
            ok: sharpOk,
            detail: simMode
                ? (simSharp ? 'Fokus cukup (simulasi)' : 'Buram (simulasi)')
                : 'Skor: ${sharpness.toStringAsFixed(0)} / min ${_kSharpnessThreshold.toStringAsFixed(0)}',
          ),
          const SizedBox(height: 8),
          _ValidationRow(
            icon: Icons.light_mode,
            label: 'Kondisi Pencahayaan',
            ok: lightOk,
            detail: simMode
                ? (simLight ? 'Cahaya cukup (simulasi)' : 'Terlalu gelap (simulasi)')
                : 'Luminansi: ${luminance.toStringAsFixed(0)} / min ${_kLuminanceThreshold.toStringAsFixed(0)}',
          ),

          const SizedBox(height: 20),

          // Capture button
          ScaleTransition(
            scale: snapAnim,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              decoration: BoxDecoration(
                gradient: allOk
                    ? const LinearGradient(
                        colors: [AppColors.accentLight, AppColors.accentDark],
                      )
                    : null,
                color: allOk ? null : AppColors.darkCard,
                borderRadius: BorderRadius.circular(16),
                boxShadow: allOk
                    ? [
                        BoxShadow(
                          color: AppColors.accent.withValues(alpha: 0.45),
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        )
                      ]
                    : [],
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: allOk && !capturing ? onCapture : null,
                  borderRadius: BorderRadius.circular(16),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 17),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (capturing)
                          const SizedBox(
                            width: 20, height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5, color: Colors.white,
                            ),
                          )
                        else
                          Icon(
                            allOk ? Icons.camera_alt_rounded : Icons.lock_outline_rounded,
                            color: allOk ? Colors.white : Colors.white38,
                            size: 22,
                          ),
                        const SizedBox(width: 10),
                        Text(
                          capturing ? 'MENGAMBIL FOTO…' : 'VERIFIKASI & AMBIL FOTO',
                          style: TextStyle(
                            fontSize:    14,
                            fontWeight:  FontWeight.w900,
                            letterSpacing: 1.0,
                            color: allOk ? Colors.white : Colors.white30,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ValidationRow extends StatelessWidget {
  const _ValidationRow({
    required this.icon,
    required this.label,
    required this.ok,
    required this.detail,
  });

  final IconData icon;
  final String   label, detail;
  final bool     ok;

  @override
  Widget build(BuildContext context) {
    final color = ok ? AppColors.success : AppColors.accent;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.22), width: 1),
      ),
      child: Row(
        children: [
          Container(
            width: 36, height: 36,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    )),
                const SizedBox(height: 2),
                Text(detail,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.55),
                      fontSize: 11,
                    )),
              ],
            ),
          ),
          Icon(
            ok ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
            color: color,
            size: 20,
          ),
        ],
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// CUSTOM PAINTERS
// ═════════════════════════════════════════════════════════════════════════════

/// Draws a dark semi-transparent mask with an oval cutout, plus a coloured
/// border around the cutout. Optionally dashes the border when invalid.
class _OvalOverlayPainter extends CustomPainter {
  _OvalOverlayPainter({
    required this.borderColor,
    this.scale       = 1.0,
    this.strokeWidth = 2.5,
    this.dashIfInvalid = false,
  });

  final Color  borderColor;
  final double scale;
  final double strokeWidth;
  final bool   dashIfInvalid;

  @override
  void paint(Canvas canvas, Size size) {
    // ── Oval geometry ────────────────────────────────────────────────────────
    final double ow = size.width  * 0.72 * scale;
    final double oh = size.height * 0.38 * scale;
    final double ox = (size.width  - ow) / 2;
    final double oy = (size.height - oh) / 2.4; // slightly above centre

    final Rect ovalRect = Rect.fromLTWH(ox, oy, ow, oh);

    // ── Mask (full screen minus oval) ─────────────────────────────────────
    final maskPaint = Paint()
      ..color = const Color(0xFF060F1E).withValues(alpha: 0.72)
      ..style = PaintingStyle.fill;

    final bg   = Path()..addRect(Rect.fromLTWH(0, 0, size.width, size.height));
    final oval = Path()..addOval(ovalRect);
    canvas.drawPath(
      Path.combine(PathOperation.difference, bg, oval),
      maskPaint,
    );

    // ── Border ─────────────────────────────────────────────────────────────
    final borderPaint = Paint()
      ..color      = borderColor
      ..style      = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap  = StrokeCap.round;

    if (dashIfInvalid) {
      _drawDashedOval(canvas, ovalRect, borderPaint);
    } else {
      canvas.drawOval(ovalRect, borderPaint);
    }
  }

  void _drawDashedOval(Canvas canvas, Rect rect, Paint paint) {
    const int segments = 28;
    final double cx = rect.center.dx, cy = rect.center.dy;
    final double rx = rect.width / 2, ry = rect.height / 2;
    const double step = 2 * pi / segments;

    for (int i = 0; i < segments; i += 2) {
      final double a0 = i * step;
      final double a1 = (i + 1) * step;
      final path = Path()
        ..moveTo(cx + rx * cos(a0), cy + ry * sin(a0));

      const int sub = 10;
      for (int j = 1; j <= sub; j++) {
        final double t = a0 + (a1 - a0) * j / sub;
        path.lineTo(cx + rx * cos(t), cy + ry * sin(t));
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_OvalOverlayPainter old) =>
      old.borderColor != borderColor ||
      old.scale != scale ||
      old.dashIfInvalid != dashIfInvalid;
}

/// Draws small L-shaped corner brackets at the four corners of the oval
/// bounding rectangle for a high-tech targeting look.
class _CornerBracketsPainter extends CustomPainter {
  _CornerBracketsPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const double bLen  = 22.0; // bracket arm length
    const double bW    = 3.0;  // stroke width
    // Oval bounds — must match _OvalOverlayPainter exactly
    final double ow = size.width  * 0.72;
    final double oh = size.height * 0.38;
    final double ox = (size.width  - ow) / 2;
    final double oy = (size.height - oh) / 2.4;

    final paint = Paint()
      ..color      = color
      ..style      = PaintingStyle.stroke
      ..strokeWidth = bW
      ..strokeCap  = StrokeCap.round;

    void bracket(double x, double y, double dx, double dy) {
      canvas.drawLine(Offset(x + dx * bLen, y), Offset(x, y), paint);
      canvas.drawLine(Offset(x, y), Offset(x, y + dy * bLen), paint);
    }

    // top-left corner of oval bounding box
    bracket(ox, oy, 1, 1);
    // top-right
    bracket(ox + ow, oy, -1, 1);
    // bottom-left
    bracket(ox, oy + oh, 1, -1);
    // bottom-right
    bracket(ox + ow, oy + oh, -1, -1);
  }

  @override
  bool shouldRepaint(_CornerBracketsPainter old) => old.color != color;
}
