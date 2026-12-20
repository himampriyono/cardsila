import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../controllers/sibi_controller.dart';
import '../models/sibi_gps.dart';

class GpsTrackingPage extends StatefulWidget {
  final SibiController controller;

  const GpsTrackingPage({super.key, required this.controller});

  @override
  State<GpsTrackingPage> createState() => _GpsTrackingPageState();
}

class _GpsTrackingPageState extends State<GpsTrackingPage> {
  static const Color _primaryGreen = Color(0xFF087A45);
  static const Color _activeGreen = Color(0xFF22C55E);
  static const Color _bgColor = Color(0xFFF7FAF7);
  static const Color _borderColor = Color(0xFFE0EAE3);
  static const Color _textPrimary = Color(0xFF13221B);
  static const Color _textSecondary = Color(0xFF53665B);

  final MapController _mapController = MapController();

  bool _mapReady = false;
  bool _followPosition = true;
  bool _useSatellite = true;
  bool _showDetails = false;

  @override
  void initState() {
    super.initState();
    widget.controller.trackingPosition.addListener(_onPositionChanged);
  }

  @override
  void dispose() {
    widget.controller.trackingPosition.removeListener(_onPositionChanged);
    _mapController.dispose();
    super.dispose();
  }

  void _onPositionChanged() {
    if (_followPosition) {
      _centerOnCurrentPosition();
    }
  }

  void _centerOnCurrentPosition() {
    final gps = widget.controller.trackingPosition.value;

    if (!_mapReady || gps == null || !gps.valid) {
      return;
    }

    _mapController.move(LatLng(gps.latitude, gps.longitude), 16);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgColor,
      appBar: _buildAppBar(),
      body: Stack(
        children: [
          // MAP
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: const LatLng(-2.5, 118.0),
              initialZoom: 5,
              onMapReady: () {
                _mapReady = true;
                _centerOnCurrentPosition();
              },
              onPositionChanged: (_, hasGesture) {
                if (hasGesture && _followPosition) {
                  setState(() {
                    _followPosition = false;
                  });
                }
              },
            ),
            children: [
              TileLayer(
                urlTemplate: _useSatellite
                    ? 'https://mt1.google.com/vt/lyrs=y&x={x}&y={y}&z={z}'
                    : 'https://mt1.google.com/vt/lyrs=m&x={x}&y={y}&z={z}',
                userAgentPackageName: 'com.hearmate_edu.app',
                maxNativeZoom: 20,
                maxZoom: 22,
              ),

              // GPS MARKER
              ValueListenableBuilder<SibiGps?>(
                valueListenable: widget.controller.trackingPosition,
                builder: (context, gps, _) {
                  if (gps == null || !gps.valid) {
                    return const SizedBox.shrink();
                  }

                  return MarkerLayer(
                    markers: [
                      Marker(
                        point: LatLng(gps.latitude, gps.longitude),
                        width: 46,
                        height: 46,
                        child: _buildLocationMarker(),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),

          // KONTROL PETA & KARTU INFO GPS
          Positioned(
            left: 14,
            right: 14,
            bottom: 14,
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _MapControlButton(
                    icon: _useSatellite
                        ? Icons.map_rounded
                        : Icons.satellite_alt_rounded,
                    tooltip: _useSatellite ? 'Peta Jalan' : 'Peta Satelit',
                    active: false,
                    onTap: () {
                      setState(() {
                        _useSatellite = !_useSatellite;
                      });
                    },
                  ),
                  const SizedBox(height: 10),
                  _MapControlButton(
                    icon: Icons.my_location_rounded,
                    tooltip: 'Pusatkan Lokasi',
                    active: _followPosition,
                    onTap: () {
                      setState(() {
                        _followPosition = true;
                      });
                      _centerOnCurrentPosition();
                    },
                  ),
                  const SizedBox(height: 12),
                  ValueListenableBuilder<SibiGps?>(
                    valueListenable: widget.controller.trackingPosition,
                    builder: (context, gps, _) => _buildGpsCard(gps),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: Colors.white,
      foregroundColor: _primaryGreen,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      titleSpacing: 4,
      bottom: const PreferredSize(
        preferredSize: Size.fromHeight(1),
        child: Divider(height: 1, thickness: 1, color: Color(0xFFE5EDE7)),
      ),
      title: const Text(
        'Pantau Posisi',
        style: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: _primaryGreen,
        ),
      ),
      actions: [
        ValueListenableBuilder<SibiGps?>(
          valueListenable: widget.controller.trackingPosition,
          builder: (context, gps, _) {
            final valid = gps != null && gps.valid;
            final dotColor = valid ? _activeGreen : Colors.orange.shade600;
            final textColor = valid ? _primaryGreen : Colors.orange.shade800;

            return Center(
              child: Container(
                margin: const EdgeInsets.only(right: 14),
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: dotColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: dotColor.withOpacity(0.32)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: dotColor,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      valid ? 'GPS AKTIF' : 'MENCARI',
                      style: TextStyle(
                        color: textColor,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildLocationMarker() {
    return Center(
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: _activeGreen.withOpacity(0.26),
          shape: BoxShape.circle,
        ),
        child: Center(
          child: Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(
              color: _primaryGreen,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.30),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGpsCard(SibiGps? gps) {
    final valid = gps != null && gps.valid;
    final sourceLabel = !valid
        ? '-'
        : (gps.source.toLowerCase() == 'phone'
              ? 'GPS HP'
              : gps.source.toUpperCase());

    return Material(
      color: Colors.white,
      elevation: 4,
      shadowColor: Colors.black.withOpacity(0.12),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: valid
            ? () {
                setState(() {
                  _showDetails = !_showDetails;
                });
              }
            : null,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _borderColor),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: (valid ? _primaryGreen : Colors.orange.shade700)
                          .withOpacity(0.10),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      valid
                          ? Icons.gps_fixed_rounded
                          : Icons.gps_not_fixed_rounded,
                      color: valid ? _primaryGreen : Colors.orange.shade700,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          valid
                              ? '${gps.latitude.toStringAsFixed(6)}, ${gps.longitude.toStringAsFixed(6)}'
                              : 'Menunggu sinyal GPS...',
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: _textPrimary,
                          ),
                        ),
                        // const SizedBox(height: 2),
                        // Text(
                        //   valid
                        //       ? 'Sumber: $sourceLabel'
                        //       : 'Pastikan lokasi perangkat aktif',
                        //   style: const TextStyle(
                        //     fontSize: 11.5,
                        //     color: _textSecondary,
                        //   ),
                        // ),
                      ],
                    ),
                  ),
                  if (valid)
                    Icon(
                      _showDetails
                          ? Icons.keyboard_arrow_down_rounded
                          : Icons.keyboard_arrow_up_rounded,
                      color: _textSecondary,
                    ),
                ],
              ),
              if (valid && _showDetails) ...[
                const SizedBox(height: 12),
                const Divider(height: 1, color: Color(0xFFE5EDE7)),
                const SizedBox(height: 12),
                Row(
                  children: [
                    // Expanded(
                    //   child: _MetricTile(
                    //     label: 'Ketinggian',
                    //     value: '${gps.altitude.toStringAsFixed(1)} m',
                    //   ),
                    // ),
                    Expanded(
                      child: _MetricTile(
                        label: 'Kecepatan',
                        value: '${(gps.speed * 3.6).toStringAsFixed(1)} km/j',
                      ),
                    ),
                    // Expanded(
                    //   child: _MetricTile(
                    //     label: 'Satelit',
                    //     value: '${gps.satellites}',
                    //   ),
                    // ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MapControlButton extends StatelessWidget {
  const _MapControlButton({
    required this.icon,
    required this.tooltip,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const primaryGreen = Color(0xFF087A45);

    return Tooltip(
      message: tooltip,
      child: Material(
        color: active ? primaryGreen : Colors.white,
        elevation: 3,
        shadowColor: Colors.black.withOpacity(0.16),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: active ? primaryGreen : const Color(0xFFE0EAE3),
              ),
            ),
            child: Icon(
              icon,
              size: 21,
              color: active ? Colors.white : primaryGreen,
            ),
          ),
        ),
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: Color(0xFF53665B)),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: Color(0xFF13221B),
          ),
        ),
      ],
    );
  }
}
