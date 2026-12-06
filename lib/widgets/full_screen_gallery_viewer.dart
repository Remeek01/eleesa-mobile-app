import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';

class FullScreenGalleryViewer extends StatefulWidget {
  final List<String> imageUrls;
  final int initialIndex;
  final String title;

  const FullScreenGalleryViewer({
    super.key,
    required this.imageUrls,
    this.initialIndex = 0,
    this.title = '',
  });

  static String optimizeUrl(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.contains('res.cloudinary.com/') &&
        trimmed.contains('/image/upload/') &&
        !trimmed.contains('f_auto')) {
      return trimmed.replaceFirst(
        '/image/upload/',
        '/image/upload/f_auto,q_auto/',
      );
    }
    return trimmed;
  }

  static void open(
    BuildContext context,
    List<String> urls, {
    int initialIndex = 0,
    String title = '',
  }) {
    final valid = urls
        .map((u) => u.trim())
        .where((u) => u.isNotEmpty && !u.startsWith('preset:'))
        .toList();
    if (valid.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FullScreenGalleryViewer(
          imageUrls: valid,
          initialIndex: initialIndex.clamp(0, valid.length - 1),
          title: title,
        ),
      ),
    );
  }

  static Uint8List? _tryDecodeBase64(String source) {
    try {
      final base64Part =
          source.contains(',') ? source.split(',').last : source;
      return base64Decode(base64Part.replaceAll(RegExp(r'\s+'), ''));
    } catch (_) {
      return null;
    }
  }

  static Widget buildImage(
    String source, {
    BoxFit fit = BoxFit.cover,
    double? width,
    double? height,
  }) {
    final trimmed = source.trim();
    if (trimmed.isEmpty) {
      return const Icon(
        Icons.broken_image_outlined,
        color: Colors.white54,
        size: 42,
      );
    }

    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return Image.network(
        optimizeUrl(trimmed),
        fit: fit,
        width: width,
        height: height,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return SizedBox(
            width: width,
            height: height,
            child: const Center(
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2.2),
              ),
            ),
          );
        },
        errorBuilder: (_, __, ___) => const Icon(
          Icons.broken_image_outlined,
          color: Colors.white54,
          size: 42,
        ),
      );
    }

    final bytes = _tryDecodeBase64(trimmed);
    if (bytes == null || bytes.isEmpty) {
      return const Icon(
        Icons.broken_image_outlined,
        color: Colors.white54,
        size: 42,
      );
    }

    return Image.memory(
      bytes,
      fit: fit,
      width: width,
      height: height,
      gaplessPlayback: true,
      errorBuilder: (_, __, ___) => const Icon(
        Icons.broken_image_outlined,
        color: Colors.white54,
        size: 42,
      ),
    );
  }

  @override
  State<FullScreenGalleryViewer> createState() =>
      _FullScreenGalleryViewerState();
}

class _FullScreenGalleryViewerState extends State<FullScreenGalleryViewer> {
  late final PageController _pageController;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(
          widget.imageUrls.length > 1
              ? '${widget.title} (${_currentIndex + 1}/${widget.imageUrls.length})'
              : widget.title,
          style: const TextStyle(fontSize: 15),
        ),
      ),
      body: PageView.builder(
        controller: _pageController,
        itemCount: widget.imageUrls.length,
        onPageChanged: (i) => setState(() => _currentIndex = i),
        itemBuilder: (_, index) => Center(
          child: InteractiveViewer(
            minScale: 0.8,
            maxScale: 4.5,
            child: FullScreenGalleryViewer.buildImage(
              widget.imageUrls[index],
              fit: BoxFit.contain,
            ),
          ),
        ),
      ),
    );
  }
}