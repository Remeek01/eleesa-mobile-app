import 'dart:convert';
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

  static void open(
    BuildContext context,
    List<String> urls, {
    int initialIndex = 0,
    String title = '',
  }) {
    final valid = urls.where((u) => u.trim().isNotEmpty).toList();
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

  static Widget buildImage(String source, {BoxFit fit = BoxFit.cover, double? width, double? height}) {
    if (source.startsWith('data:image')) {
      final base64Part = source.split(',').last;
      return Image.memory(
        base64Decode(base64Part),
        fit: fit,
        width: width,
        height: height,
        errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined, color: Colors.white54, size: 42),
      );
    }
    return Image.network(
      source,
      fit: fit,
      width: width,
      height: height,
      errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined, color: Colors.white54, size: 42),
    );
  }

  @override
  State<FullScreenGalleryViewer> createState() => _FullScreenGalleryViewerState();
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