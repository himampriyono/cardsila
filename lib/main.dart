import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'controllers/sibi_controller.dart';
import 'pages/gesture_dictionary_page.dart';
import 'pages/gps_tracking_page.dart';
import 'widgets/camera_settings_sheet.dart';
import 'widgets/landmark_painter.dart';
import 'widgets/sibi_info_panel.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SibiApp());
}

class SibiApp extends StatelessWidget {
  const SibiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'CARDSILA',
      theme: ThemeData(
        brightness: Brightness.light,
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF7FAF7),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF087A45),
          brightness: Brightness.light,
          surface: Colors.white,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: Color(0xFF087A45),
          elevation: 0,
          centerTitle: false,
        ),
        cardColor: Colors.white,
        dividerColor: const Color(0xFFE5EDE7),
        progressIndicatorTheme: const ProgressIndicatorThemeData(
          color: Color(0xFF087A45),
        ),
      ),
      home: const SibiTestPage(),
    );
  }
}

class SibiTestPage extends StatefulWidget {
  const SibiTestPage({super.key});

  @override
  State<SibiTestPage> createState() => _SibiTestPageState();
}

class _SibiTestPageState extends State<SibiTestPage> {
  static const Color _primaryGreen = Color(0xFF087A45);
  static const Color _activeGreen = Color(0xFF22C55E);
  static const Color _bgColor = Color(0xFFF7FAF7);

  late final SibiController _controller;

  Size? _frameSize;
  bool _frameSizeLoading = false;
  int _currentVolume = 20;

  @override
  void initState() {
    super.initState();

    _controller = SibiController();
    _controller.initialize();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _loadFrameSize(Uint8List bytes) {
    if (_frameSize != null || _frameSizeLoading) return;

    _frameSizeLoading = true;
    _decodeFrameSize(bytes);
  }

  Future<void> _decodeFrameSize(Uint8List bytes) async {
    ui.Codec? codec;

    try {
      codec = await ui.instantiateImageCodec(bytes);
      final decodedFrame = await codec.getNextFrame();
      final image = decodedFrame.image;

      final size = Size(image.width.toDouble(), image.height.toDouble());

      image.dispose();

      if (!mounted) return;

      setState(() {
        _frameSize = size;
      });
    } catch (error) {
      debugPrint('[SIBI] Frame dimension error: $error');
    } finally {
      codec?.dispose();
      _frameSizeLoading = false;
    }
  }

  void _showGpsTracking() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => GpsTrackingPage(controller: _controller),
      ),
    );
  }

  void _showKamus() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => GestureDictionaryPage()));
  }

  void _showCameraSettings() {
    final device = _controller.device;
    if (device == null || !_controller.connected) return;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      // backgroundColor: const Color(0xFF101820),
      backgroundColor: const Color(0xFFF7FAF7),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (context) => CameraSettingsSheet(device: device),
    );
  }

  void _showVolumeControl() {
    if (!_controller.connected) return;

    double volume = _currentVolume.toDouble();

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.black12,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: _primaryGreen.withOpacity(0.10),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.volume_up_rounded,
                            color: _primaryGreen,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Text(
                            'Volume Audio Perangkat',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF13221B),
                            ),
                          ),
                        ),
                        Text(
                          '${volume.round()} / 30',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: _primaryGreen,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        activeTrackColor: _primaryGreen,
                        thumbColor: _primaryGreen,
                        inactiveTrackColor: _primaryGreen.withOpacity(0.18),
                      ),
                      child: Slider(
                        value: volume,
                        min: 0,
                        max: 30,
                        divisions: 30,
                        label: volume.round().toString(),
                        onChanged: (value) {
                          setSheetState(() {
                            volume = value;
                          });
                        },
                        onChangeEnd: (value) async {
                          final rounded = value.round();
                          _currentVolume = rounded;

                          final success = await _controller.setVolume(rounded);
                          if (!success && mounted) {
                            ScaffoldMessenger.of(this.context).showSnackBar(
                              const SnackBar(
                                content: Text('Gagal mengatur volume'),
                              ),
                            );
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final Widget body;
        if (_controller.initializing) {
          body = _buildLoadingBody();
        } else if (_controller.frame == null && !_controller.connected) {
          body = _buildWaitingBody();
        } else {
          body = _buildCameraBody();
        }

        return Scaffold(
          backgroundColor: _bgColor,
          appBar: _buildAppBar(),
          body: body,
          bottomNavigationBar: _controller.initializing
              ? null
              : _buildBottomActionBar(),
        );
      },
    );
  }

  PreferredSizeWidget _buildAppBar() {
    final online = _controller.connected;

    return AppBar(
      backgroundColor: Colors.white,
      foregroundColor: _primaryGreen,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      titleSpacing: 16,
      bottom: const PreferredSize(
        preferredSize: Size.fromHeight(1),
        child: Divider(height: 1, thickness: 1, color: Color(0xFFE5EDE7)),
      ),
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'CARDSILA',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.0,
              color: _primaryGreen,
            ),
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: online
                  ? _activeGreen.withOpacity(0.12)
                  : Colors.red.withOpacity(0.08),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: online
                    ? _activeGreen.withOpacity(0.35)
                    : Colors.red.withOpacity(0.28),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: online ? _activeGreen : Colors.red,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  online ? 'ONLINE' : 'OFFLINE',
                  style: TextStyle(
                    color: online ? _primaryGreen : Colors.red.shade700,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        if (_controller.device != null) _buildBatteryBadge(),
        const SizedBox(width: 12),
      ],
    );
  }

  Widget _buildBatteryBadge() {
    final valid = _controller.batteryValid;
    final percentage = _controller.batteryPercentage;
    final voltage = _controller.batteryVoltage;
    final isUsbPower = valid && voltage < 2.5;

    final Color badgeColor;
    final IconData badgeIcon;
    final String label;
    final String tooltipText;

    if (!valid) {
      badgeColor = Colors.grey.shade600;
      badgeIcon = Icons.battery_unknown_rounded;
      label = '--%';
      tooltipText = 'Data baterai belum tersedia';
    } else if (isUsbPower) {
      badgeColor = _primaryGreen;
      badgeIcon = Icons.usb_rounded;
      label = 'USB';
      tooltipText = 'Daya USB (${voltage.toStringAsFixed(2)} V)';
    } else {
      label = '$percentage%';
      tooltipText = 'Baterai $percentage% (${voltage.toStringAsFixed(2)} V)';

      if (percentage <= 20) {
        badgeColor = Colors.red.shade600;
      } else if (percentage <= 50) {
        badgeColor = Colors.orange.shade700;
      } else {
        badgeColor = _primaryGreen;
      }

      if (percentage <= 10) {
        badgeIcon = Icons.battery_0_bar_rounded;
      } else if (percentage <= 25) {
        badgeIcon = Icons.battery_1_bar_rounded;
      } else if (percentage <= 40) {
        badgeIcon = Icons.battery_2_bar_rounded;
      } else if (percentage <= 60) {
        badgeIcon = Icons.battery_3_bar_rounded;
      } else if (percentage <= 80) {
        badgeIcon = Icons.battery_4_bar_rounded;
      } else {
        badgeIcon = Icons.battery_full_rounded;
      }
    }

    return Center(
      child: Tooltip(
        message: tooltipText,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: badgeColor.withOpacity(0.10),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: badgeColor.withOpacity(0.25)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(badgeIcon, color: badgeColor, size: 17),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  color: badgeColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomActionBar() {
    final online = _controller.connected && _controller.device != null;

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFE5EDE7))),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            children: [
              Expanded(
                child: _BottomActionItem(
                  icon: Icons.my_location_rounded,
                  label: 'Posisi',
                  enabled: true,
                  onTap: _showGpsTracking,
                ),
              ),
              Expanded(
                child: _BottomActionItem(
                  icon: Icons.menu_book_rounded,
                  label: 'Kamus',
                  enabled: true,
                  onTap: _showKamus,
                ),
              ),
              Expanded(
                child: _BottomActionItem(
                  icon: Icons.volume_up_rounded,
                  label: 'Volume',
                  enabled: online,
                  onTap: _showVolumeControl,
                ),
              ),
              Expanded(
                child: _BottomActionItem(
                  icon: Icons.tune_rounded,
                  label: 'Kamera',
                  enabled: online,
                  onTap: _showCameraSettings,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLoadingBody() {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(color: _primaryGreen, strokeWidth: 2.8),
          SizedBox(height: 16),
          Text(
            'Menyiapkan sistem SIBI...',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: Color(0xFF4A5D52),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWaitingBody() {
    final hasDevice = _controller.device != null;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: _primaryGreen.withOpacity(0.10),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  hasDevice ? Icons.wifi_off_rounded : Icons.wifi_find_rounded,
                  size: 38,
                  color: _primaryGreen,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                hasDevice
                    ? 'Perangkat Terputus'
                    : 'Menunggu Perangkat CARDSILA',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF13221B),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                hasDevice
                    ? 'Menunggu koneksi kamera tersambung kembali.'
                    : 'Nyalakan perangkat dan aktifkan Hotspot HP dengan pengaturan di bawah.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.45,
                  color: Color(0xFF53665B),
                ),
              ),
              if (!hasDevice) ...[
                const SizedBox(height: 20),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFE0EAE3)),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pengaturan Hotspot',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: _primaryGreen,
                          letterSpacing: 0.4,
                        ),
                      ),
                      SizedBox(height: 10),
                      _HotspotInfoRow(label: 'SSID', value: 'cardsila'),
                      SizedBox(height: 6),
                      _HotspotInfoRow(label: 'Password', value: 'cardsila'),
                    ],
                  ),
                ),
              ],
              if (_controller.error != null) ...[
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.red.withOpacity(0.06),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.red.withOpacity(0.20)),
                  ),
                  child: Text(
                    _controller.error!,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: Colors.red.shade700),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCameraBody() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      child: Column(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Container(
                width: double.infinity,
                color: const Color(0xFF0E1512),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Camera (hanya widget ini yang rebuild tiap frame)
                    ValueListenableBuilder<Uint8List?>(
                      valueListenable: _controller.frameNotifier,
                      builder: (context, frame, _) {
                        if (frame == null) {
                          return const Center(
                            child: CircularProgressIndicator(
                              color: _activeGreen,
                            ),
                          );
                        }

                        if (_frameSize == null) {
                          _loadFrameSize(frame);
                        }

                        return Image.memory(
                          frame,
                          fit: BoxFit.contain,
                          gaplessPlayback: true,
                          filterQuality: FilterQuality.low,
                        );
                      },
                    ),

                    // Handmark
                    if (_frameSize != null)
                      CustomPaint(
                        painter: LandmarkPainter(
                          hands: _controller.hands,
                          sourceSize: _frameSize!,
                        ),
                      ),

                    // Indikator FPS ringkas di sudut kiri atas
                    if (_controller.streamFps > 0)
                      Positioned(
                        top: 10,
                        left: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.50),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '${_controller.streamFps} FPS',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SibiInfoPanel(prediction: _controller.prediction),
        ],
      ),
    );
  }
}

class _BottomActionItem extends StatelessWidget {
  const _BottomActionItem({
    required this.icon,
    required this.label,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = enabled ? const Color(0xFF087A45) : Colors.black26;

    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HotspotInfoRow extends StatelessWidget {
  const _HotspotInfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 13, color: Color(0xFF53665B)),
        ),
        Text(
          value,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: Color(0xFF13221B),
          ),
        ),
      ],
    );
  }
}
