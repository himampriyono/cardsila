import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/gesture_dictionary_item.dart';

class GestureDictionaryPage extends StatefulWidget {
  const GestureDictionaryPage({super.key});

  @override
  State<GestureDictionaryPage> createState() => _GestureDictionaryPageState();
}

class _GestureDictionaryPageState extends State<GestureDictionaryPage> {
  static const Color _primaryGreen = Color(0xFF087A45);
  static const Color _bgColor = Color(0xFFF7FAF7);
  static const Color _surfaceTint = Color(0xFFF3F8F5);
  static const Color _borderColor = Color(0xFFE0EAE3);
  static const Color _dividerColor = Color(0xFFE5EDE7);
  static const Color _textPrimary = Color(0xFF13221B);
  static const Color _textSecondary = Color(0xFF53665B);

  final TextEditingController _searchController = TextEditingController();

  List<GestureDictionaryItem> _gestures = [];
  String _searchQuery = '';
  bool _loading = true;

  List<GestureDictionaryItem> get _filteredGestures {
    final query = _searchQuery.trim().toLowerCase();

    if (query.isEmpty) {
      return _gestures;
    }

    return _gestures.where((gesture) {
      return gesture.name.toLowerCase().contains(query);
    }).toList();
  }

  @override
  void initState() {
    super.initState();

    _searchController.addListener(() {
      if (!mounted) return;

      setState(() {
        _searchQuery = _searchController.text;
      });
    });

    _loadGestures();
  }

  Future<void> _loadGestures() async {
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);

      final assets = manifest
          .listAssets()
          .where(
            (path) =>
                path.startsWith('assets/gesture_dictionary/') &&
                path.toLowerCase().endsWith('.png'),
          )
          .toList();

      assets.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

      final gestures = assets.map((path) {
        final filename = path.split('/').last;
        final extensionIndex = filename.lastIndexOf('.');
        final rawName = extensionIndex == -1
            ? filename
            : filename.substring(0, extensionIndex);
        final name = rawName.replaceAll('_', ' ');

        return GestureDictionaryItem(name: name, imagePath: path);
      }).toList();

      if (!mounted) return;

      setState(() {
        _gestures = gestures;
        _loading = false;
      });
    } catch (e) {
      debugPrint('[GESTURE DICTIONARY] Failed to load assets: $e');

      if (!mounted) return;

      setState(() {
        _gestures = [];
        _loading = false;
      });
    }
  }

  void _showGestureDetail(GestureDictionaryItem gesture) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 24,
          ),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 420),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: _borderColor),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.14),
                  blurRadius: 28,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 12, 0),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'DETAIL ISYARAT',
                          style: TextStyle(
                            color: _primaryGreen,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.9,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Tutup',
                        onPressed: () => Navigator.of(dialogContext).pop(),
                        style: IconButton.styleFrom(
                          backgroundColor: _primaryGreen.withValues(
                            alpha: 0.08,
                          ),
                          foregroundColor: _primaryGreen,
                        ),
                        icon: const Icon(Icons.close_rounded, size: 20),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    constraints: const BoxConstraints(maxHeight: 340),
                    decoration: BoxDecoration(
                      color: _surfaceTint,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: _borderColor),
                    ),
                    child: Image.asset(gesture.imagePath, fit: BoxFit.contain),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                  child: Text(
                    gesture.name,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: _textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  PreferredSizeWidget _buildAppBar(int count) {
    return AppBar(
      backgroundColor: Colors.white,
      foregroundColor: _primaryGreen,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      titleSpacing: 4,
      bottom: const PreferredSize(
        preferredSize: Size.fromHeight(1),
        child: Divider(height: 1, thickness: 1, color: _dividerColor),
      ),
      title: const Text(
        'Kamus SIBI',
        style: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: _primaryGreen,
        ),
      ),
      actions: [
        if (!_loading)
          Center(
            child: Container(
              margin: const EdgeInsets.only(right: 14),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: _primaryGreen.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: _primaryGreen.withValues(alpha: 0.22),
                ),
              ),
              child: Text(
                '$count isyarat',
                style: const TextStyle(
                  color: _primaryGreen,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final gestures = _filteredGestures;

    return Scaffold(
      backgroundColor: _bgColor,
      appBar: _buildAppBar(gestures.length),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              child: TextField(
                controller: _searchController,
                style: const TextStyle(fontSize: 14, color: _textPrimary),
                decoration: InputDecoration(
                  hintText: 'Cari huruf, angka, atau kata...',
                  hintStyle: const TextStyle(
                    fontSize: 14,
                    color: _textSecondary,
                  ),
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    color: _primaryGreen,
                    size: 21,
                  ),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          tooltip: 'Hapus pencarian',
                          onPressed: _searchController.clear,
                          icon: const Icon(
                            Icons.close_rounded,
                            color: _textSecondary,
                            size: 20,
                          ),
                        )
                      : null,
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: _borderColor),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: _borderColor),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(
                      color: _primaryGreen,
                      width: 1.5,
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: _primaryGreen,
                        strokeWidth: 2.6,
                      ),
                    )
                  : gestures.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(28),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 72,
                              height: 72,
                              decoration: BoxDecoration(
                                color: _primaryGreen.withValues(alpha: 0.10),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.search_off_rounded,
                                color: _primaryGreen,
                                size: 32,
                              ),
                            ),
                            const SizedBox(height: 16),
                            const Text(
                              'Isyarat tidak ditemukan',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: _textPrimary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Coba gunakan kata kunci pencarian lain.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13.5,
                                color: _textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : GridView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 2, 16, 20),
                      itemCount: gestures.length,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                            childAspectRatio: 0.80,
                          ),
                      itemBuilder: (context, index) {
                        final gesture = gestures[index];

                        return Material(
                          color: Colors.white,
                          clipBehavior: Clip.antiAlias,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                            side: const BorderSide(color: _borderColor),
                          ),
                          child: InkWell(
                            onTap: () => _showGestureDetail(gesture),
                            child: Padding(
                              padding: const EdgeInsets.all(10),
                              child: Column(
                                children: [
                                  Expanded(
                                    child: Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: _surfaceTint,
                                        borderRadius: BorderRadius.circular(13),
                                      ),
                                      alignment: Alignment.center,
                                      child: Image.asset(
                                        gesture.imagePath,
                                        fit: BoxFit.contain,
                                        width: double.infinity,
                                        height: double.infinity,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 2,
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            gesture.name,
                                            style: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w700,
                                              color: _textPrimary,
                                            ),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        const Icon(
                                          Icons.arrow_outward_rounded,
                                          color: _primaryGreen,
                                          size: 16,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
