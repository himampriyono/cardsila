import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';

import '../models/sibi_device.dart';

class CameraSettingsSheet extends StatefulWidget {
  final SibiDevice device;

  const CameraSettingsSheet({super.key, required this.device});

  @override
  State<CameraSettingsSheet> createState() => _CameraSettingsSheetState();
}

class _CameraSettingsSheetState extends State<CameraSettingsSheet> {
  static const Color _primaryGreen = Color(0xFF087A45);
  static const Color _bgColor = Color(0xFFF7FAF7);
  static const Color _borderColor = Color(0xFFE0EAE3);
  static const Color _dividerColor = Color(0xFFE5EDE7);
  static const Color _textPrimary = Color(0xFF13221B);
  static const Color _textSecondary = Color(0xFF53665B);

  final HttpClient _client = HttpClient();

  Map<String, dynamic> _settings = {};

  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  @override
  void dispose() {
    _client.close(force: true);
    super.dispose();
  }

  Future _request(Uri uri) async {
    final request = await _client
        .getUrl(uri)
        .timeout(const Duration(seconds: 5));

    final response = await request.close().timeout(const Duration(seconds: 5));

    final body = await utf8.decoder
        .bind(response)
        .join()
        .timeout(const Duration(seconds: 5));

    if (response.statusCode != 200) {
      throw HttpException('HTTP ${response.statusCode}: $body');
    }

    final decoded = jsonDecode(body);

    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid camera response');
    }

    return decoded;
  }

  Future<void> _loadSettings() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final result = await _request(
        Uri.parse('${widget.device.apiUrl}/api/settings'),
      );

      if (!mounted) return;

      setState(() {
        _settings = result;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _applySetting(String key, int value) async {
    try {
      final uri = Uri.parse(
        '${widget.device.apiUrl}/api/control',
      ).replace(queryParameters: {key: value.toString()});

      final result = await _request(uri);

      if (!mounted) return;

      setState(() {
        _settings = result;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = 'Gagal mengubah $key: $e';
      });
    }
  }

  int _getValue(String key, int fallback) {
    final value = _settings[key];

    if (value is num) {
      return value.round();
    }

    return fallback;
  }

  Widget _sliderSetting({
    required String title,
    required String keyName,
    required int min,
    required int max,
    required int fallback,
    bool enabled = true,
  }) {
    final value = _getValue(keyName, fallback);

    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: enabled ? _textPrimary : Colors.black38,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: enabled
                      ? _primaryGreen.withValues(alpha: 0.10)
                      : Colors.black.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '$value',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: enabled ? _primaryGreen : Colors.black38,
                  ),
                ),
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: _primaryGreen,
              thumbColor: _primaryGreen,
              inactiveTrackColor: _primaryGreen.withValues(alpha: 0.16),
              disabledActiveTrackColor: Colors.black12,
              disabledInactiveTrackColor: Colors.black12,
              disabledThumbColor: Colors.black26,
              trackHeight: 3.5,
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
            ),
            child: Slider(
              value: value.clamp(min, max).toDouble(),
              min: min.toDouble(),
              max: max.toDouble(),
              divisions: max - min,
              onChanged: enabled
                  ? (newValue) {
                      setState(() {
                        _settings[keyName] = newValue.round();
                      });
                    }
                  : null,
              onChangeEnd: enabled
                  ? (newValue) {
                      _applySetting(keyName, newValue.round());
                    }
                  : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _switchSetting({required String title, required String keyName}) {
    final enabled = _getValue(keyName, 0) == 1;

    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(
        title,
        style: const TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
          color: _textPrimary,
        ),
      ),
      value: enabled,
      activeThumbColor: Colors.white,
      activeTrackColor: _primaryGreen,
      inactiveThumbColor: _textSecondary,
      inactiveTrackColor: _dividerColor,
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      onChanged: (value) {
        setState(() {
          _settings[keyName] = value ? 1 : 0;
        });

        _applySetting(keyName, value ? 1 : 0);
      },
    );
  }

  Widget _sectionCard({required String title, required List<Widget> children}) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: _primaryGreen,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.7,
            ),
          ),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final autoExposure = _getValue('ae', 1) == 1;
    final autoGain = _getValue('agc', 1) == 1;

    return Container(
      decoration: const BoxDecoration(
        color: _bgColor,
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.85,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 10),
                    Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.black12,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 10, 10, 12),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: _primaryGreen.withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.tune_rounded,
                              color: _primaryGreen,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Text(
                              'Pengaturan Kamera',
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w700,
                                color: _textPrimary,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: _loadSettings,
                            icon: const Icon(
                              Icons.refresh_rounded,
                              color: _primaryGreen,
                              size: 21,
                            ),
                            tooltip: 'Muat ulang',
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(
                              Icons.close_rounded,
                              color: _textSecondary,
                              size: 21,
                            ),
                            tooltip: 'Tutup',
                          ),
                        ],
                      ),
                    ),
                    const Divider(
                      height: 1,
                      thickness: 1,
                      color: _dividerColor,
                    ),
                  ],
                ),
              ),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: CircularProgressIndicator(
                    color: _primaryGreen,
                    strokeWidth: 2.6,
                  ),
                )
              else
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_error != null)
                          Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.red.withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: Colors.red.withValues(alpha: 0.22),
                              ),
                            ),
                            child: Text(
                              _error!,
                              style: TextStyle(
                                color: Colors.red.shade700,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        _sectionCard(
                          title: 'PENYESUAIAN GAMBAR',
                          children: [
                            _sliderSetting(
                              title: 'Brightness',
                              keyName: 'brightness',
                              min: -2,
                              max: 2,
                              fallback: 0,
                            ),
                            _sliderSetting(
                              title: 'Contrast',
                              keyName: 'contrast',
                              min: -2,
                              max: 2,
                              fallback: 0,
                            ),
                            _sliderSetting(
                              title: 'Saturation',
                              keyName: 'saturation',
                              min: -2,
                              max: 2,
                              fallback: 0,
                            ),
                            _sliderSetting(
                              title: 'Sharpness',
                              keyName: 'sharpness',
                              min: -3,
                              max: 3,
                              fallback: 2,
                            ),
                          ],
                        ),
                        _sectionCard(
                          title: 'EKSPOSUR',
                          children: [
                            _switchSetting(
                              title: 'Auto Exposure',
                              keyName: 'ae',
                            ),
                            const Divider(height: 8, color: _dividerColor),
                            _sliderSetting(
                              title: 'Exposure Compensation',
                              keyName: 'ae_level',
                              min: -2,
                              max: 2,
                              fallback: 0,
                              enabled: autoExposure,
                            ),
                            _sliderSetting(
                              title: 'Manual Exposure',
                              keyName: 'exposure',
                              min: 0,
                              max: 1200,
                              fallback: 490,
                              enabled: !autoExposure,
                            ),
                          ],
                        ),
                        _sectionCard(
                          title: 'KONTROL GAIN',
                          children: [
                            _switchSetting(
                              title: 'Auto Gain Control',
                              keyName: 'agc',
                            ),
                            const Divider(height: 8, color: _dividerColor),
                            _sliderSetting(
                              title: 'Manual Gain',
                              keyName: 'gain',
                              min: 0,
                              max: 30,
                              fallback: 2,
                              enabled: !autoGain,
                            ),
                          ],
                        ),
                        _sectionCard(
                          title: 'WARNA & ORIENTASI',
                          children: [
                            _switchSetting(
                              title: 'Auto White Balance',
                              keyName: 'awb',
                            ),
                            const Divider(height: 4, color: _dividerColor),
                            _switchSetting(
                              title: 'Horizontal Mirror',
                              keyName: 'hmirror',
                            ),
                            const Divider(height: 4, color: _dividerColor),
                            _switchSetting(
                              title: 'Vertical Flip',
                              keyName: 'vflip',
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
