import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:thermion_flutter/thermion_flutter.dart';
import 'package:vector_math/vector_math_64.dart' as v;
import '../../theme/theme_controller.dart';

class _MachineSpec {
  final String key;
  final String title;
  final String subtitle;
  final String glbAssetPath;
  final double ratedKva;
  final double primaryKv;
  final double secondaryKv;

  const _MachineSpec({
    required this.key,
    required this.title,
    required this.subtitle,
    required this.glbAssetPath,
    required this.ratedKva,
    required this.primaryKv,
    required this.secondaryKv,
  });
}

class Grid3dLabScreen extends StatefulWidget {
  final String roleKey;

  const Grid3dLabScreen({super.key, required this.roleKey});

  @override
  State<Grid3dLabScreen> createState() => _Grid3dLabScreenState();
}

class _Grid3dLabScreenState extends State<Grid3dLabScreen> {
  static const List<_MachineSpec> _machines = [
    _MachineSpec(
      key: 'transformer',
      title: '33/11 kV Power Transformer',
      subtitle: 'ONAN Oil-Immersed \u2022 Dyn11 Vector Group',
      glbAssetPath: 'assets/models/transformer_33_11kv.glb',
      ratedKva: 5000,
      primaryKv: 33.0,
      secondaryKv: 11.0,
    ),
    _MachineSpec(
      key: 'motor',
      title: '3-Phase Squirrel-Cage Motor',
      subtitle: '415 V \u2022 50 Hz \u2022 4-Pole Stator & Rotor',
      glbAssetPath: 'assets/models/induction_motor_3ph.glb',
      ratedKva: 250,
      primaryKv: 0.415,
      secondaryKv: 0.415,
    ),
  ];

  int _selectedIndex = 0;
  double _loadPercent = 55;
  ManipulatorType _manipulatorType = ManipulatorType.ORBIT;
  bool _assetAvailable = false;
  bool _checkingAsset = true;

  _MachineSpec get _current => _machines[_selectedIndex];

  @override
  void initState() {
    super.initState();
    _checkModelAsset();
  }

  Future<void> _checkModelAsset() async {
    setState(() => _checkingAsset = true);
    try {
      await rootBundle.load(_current.glbAssetPath);
      if (mounted) {
        setState(() {
          _assetAvailable = true;
          _checkingAsset = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _assetAvailable = false;
          _checkingAsset = false;
        });
      }
    }
  }

  Future<void> _onViewerReady(ThermionViewer viewer) async {
    await viewer.addDirectLight(
      DirectLight.sun(direction: v.Vector3(0, -1, -1)),
    );
  }

  void _selectMachine(int index) {
    if (_selectedIndex == index) return;
    setState(() {
      _selectedIndex = index;
    });
    _checkModelAsset();
  }

  @override
  Widget build(BuildContext context) {
    final loadFactor = _loadPercent / 100.0;
    final activeKva = _current.ratedKva * loadFactor;
    final iPrimary = activeKva / (1.732 * _current.primaryKv);
    final coreLossKw = _current.ratedKva * 0.0022;
    final copperLossKw = (_current.ratedKva * 0.0085) * loadFactor * loadFactor;
    final efficiency = activeKva == 0
        ? 0.0
        : (activeKva / (activeKva + coreLossKw + copperLossKw)) * 100.0;
    final hotSpotTemp = (36.0 + (_loadPercent * 0.48)).round();
    final isOverload = _loadPercent > 85;

    return AnimatedBuilder(
      animation: eleesaTheme,
      builder: (context, _) {
        final p = eleesaTheme.paletteForRole(widget.roleKey);
        return Scaffold(
          backgroundColor: p.canvas,
          appBar: AppBar(
            backgroundColor: p.surface,
            foregroundColor: p.textPrimary,
            title: const Text('3D Grid & Machines Lab (C++ PBR)'),
            actions: [
              IconButton(
                tooltip: _manipulatorType == ManipulatorType.ORBIT
                    ? 'Switch to Free-Flight Camera'
                    : 'Switch to Orbit Camera',
                icon: Icon(
                  _manipulatorType == ManipulatorType.ORBIT
                      ? Icons.threesixty_rounded
                      : Icons.flight_takeoff_rounded,
                  color: p.accent,
                ),
                onPressed: () {
                  setState(() {
                    _manipulatorType =
                        _manipulatorType == ManipulatorType.ORBIT
                            ? ManipulatorType.FREE_FLIGHT
                            : ManipulatorType.ORBIT;
                  });
                },
              ),
            ],
          ),
          body: Column(
            children: [
              Container(
                color: p.surface,
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                child: Row(
                  children: List.generate(_machines.length, (i) {
                    final active = _selectedIndex == i;
                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: GestureDetector(
                          onTap: () => _selectMachine(i),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              color: active
                                  ? p.accent.withValues(alpha: 0.18)
                                  : p.canvas,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: active ? p.accent : p.border,
                              ),
                            ),
                            child: Text(
                              i == 0 ? '33/11 kV Transformer' : '3-Phase Motor',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: active ? p.accent : p.textSecondary,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ),
              Expanded(
                child: Stack(
                  children: [
                    if (_checkingAsset)
                      Center(
                        child: CircularProgressIndicator(color: p.accent),
                      )
                    else if (_assetAvailable)
                      ViewerWidget(
                        key: ValueKey(_current.key),
                        assetPath: _current.glbAssetPath,
                        initialCameraPosition: v.Vector3(0, 1.4, 3.6),
                        manipulatorType: _manipulatorType,
                        background: const Color(0xFF061018),
                        postProcessing: true,
                        transformToUnitCube: true,
                        onViewerAvailable: _onViewerReady,
                      )
                    else
                      _buildMissingModelNotice(p),
                    Positioned(
                      top: 12,
                      left: 12,
                      right: 12,
                      child: IgnorePointer(
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: p.surface.withValues(alpha: 0.86),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isOverload
                                  ? Colors.redAccent
                                  : p.accent.withValues(alpha: 0.45),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _current.title.toUpperCase(),
                                style: TextStyle(
                                  color: isOverload
                                      ? Colors.redAccent
                                      : p.accent,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.0,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _current.subtitle,
                                style: TextStyle(
                                  color: p.textSecondary,
                                  fontSize: 11.5,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  _metricBadge(
                                    p,
                                    'HV CURRENT',
                                    '${iPrimary.toStringAsFixed(1)} A',
                                  ),
                                  _metricBadge(
                                    p,
                                    'EFFICIENCY',
                                    '${efficiency.toStringAsFixed(2)}%',
                                  ),
                                  _metricBadge(
                                    p,
                                    'HOT-SPOT',
                                    '$hotSpotTemp \u00B0C',
                                    alert: isOverload,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                decoration: BoxDecoration(
                  color: p.surface,
                  border: Border(top: BorderSide(color: p.border)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'RATED LOAD FACTOR: ${_loadPercent.round()}%',
                          style: TextStyle(
                            color: isOverload ? Colors.redAccent : p.accent,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.1,
                          ),
                        ),
                        Text(
                          '${activeKva.round()} / ${_current.ratedKva.round()} kVA',
                          style: TextStyle(
                            color: p.textSecondary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      value: _loadPercent,
                      min: 10,
                      max: 115,
                      divisions: 21,
                      activeColor: isOverload ? Colors.redAccent : p.accent,
                      onChanged: (val) => setState(() => _loadPercent = val),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _metricBadge(
    EleesaPalette p,
    String label,
    String value, {
    bool alert = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: p.textSecondary,
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            color: alert ? Colors.redAccent : p.textPrimary,
            fontSize: 14,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _buildMissingModelNotice(EleesaPalette p) {
    return Center(
      child: Container(
        margin: const EdgeInsets.all(24),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: p.accent.withValues(alpha: 0.45)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.precision_manufacturing_rounded,
              color: p.accent,
              size: 42,
            ),
            const SizedBox(height: 12),
            Text(
              'Filament C++ Engine Ready',
              style: TextStyle(
                color: p.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Drop your PBR CAD model into:\n${_current.glbAssetPath}\nthen rebuild to render in native Vulkan / Metal.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: p.textSecondary,
                fontSize: 12.5,
                height: 1.45,
              ),
            ),
          ],
        ),
      ),
    );
  }
}