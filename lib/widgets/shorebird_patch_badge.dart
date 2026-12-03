import 'package:flutter/material.dart';
import 'package:shorebird_code_push/shorebird_code_push.dart';

class ShorebirdPatchBadge extends StatefulWidget {
  const ShorebirdPatchBadge({super.key});

  @override
  State<ShorebirdPatchBadge> createState() => _ShorebirdPatchBadgeState();
}

class _ShorebirdPatchBadgeState extends State<ShorebirdPatchBadge> {
  final _updater = ShorebirdUpdater();
  int? _currentPatchNumber;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadCurrentPatch();
  }

  Future<void> _loadCurrentPatch() async {
    try {
      final patch = await _updater.readCurrentPatch();
      if (!mounted) return;
      setState(() {
        _currentPatchNumber = patch?.number;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _currentPatchNumber = null;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Text('v1.4.1+1 • Checking patch...');
    }

    final status = _currentPatchNumber != null
        ? 'Patch #$_currentPatchNumber'
        : 'Base Release';

    return Text(
      'v1.4.1+1 • $status',
      style: Theme.of(context).textTheme.bodySmall,
    );
  }
}