import 'dart:math' as math;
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

class _Grid3dLabScreenState extends State<Grid3dLabScreen>
    with SingleTickerProviderStateMixin {
  static const List<_MachineSpec> _machines = [
    _MachineSpec(
      key: 'transformer',
      title: '33/11 kV Power Transformer',
      subtitle: 'ONAN Oil-Immersed \u2022 Dyn11 Vector Group \u2022 R-Y-B Phases',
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

  late final AnimationController _simController;
  int _selectedIndex = 0;
  double _loadPercent = 65;
  double _rotX = -0.32;
  double _rotY = 0.52;
  bool _isEnergized = true;
  bool _useCadWhenAvailable = false;
  ManipulatorType _manipulatorType = ManipulatorType.ORBIT;
  bool _assetAvailable = false;
  bool _checkingAsset = true;

  _MachineSpec get _current => _machines[_selectedIndex];

  @override
  void initState() {
    super.initState();
    _simController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat();
    _checkModelAsset();
  }

  @override
  void dispose() {
    _simController.dispose();
    super.dispose();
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
    final loadFactor = _isEnergized ? (_loadPercent / 100.0) : 0.0;
    final activeKva = _current.ratedKva * loadFactor;
    final iPrimary = activeKva / (1.732 * _current.primaryKv);
    final coreLossKw = _isEnergized ? _current.ratedKva * 0.0022 : 0.0;
    final copperLossKw = (_current.ratedKva * 0.0085) * loadFactor * loadFactor;
    final efficiency = activeKva == 0
        ? 0.0
        : (activeKva / (activeKva + coreLossKw + copperLossKw)) * 100.0;
    final hotSpotTemp =
        _isEnergized ? (36.0 + (_loadPercent * 0.48)).round() : 29;
    final isOverload = _isEnergized && _loadPercent > 85;

    return AnimatedBuilder(
      animation: eleesaTheme,
      builder: (context, _) {
        final p = eleesaTheme.paletteForRole(widget.roleKey);
        return Scaffold(
          backgroundColor: p.canvas,
          appBar: AppBar(
            backgroundColor: p.surface,
            foregroundColor: p.textPrimary,
            title: const Text('3D Grid & Machines Lab'),
            actions: [
              IconButton(
                tooltip: _isEnergized ? 'De-energize Breaker' : 'Energize Breaker',
                icon: Icon(
                  _isEnergized ? Icons.bolt_rounded : Icons.power_off_rounded,
                  color: _isEnergized ? const Color(0xFFFFBE0B) : Colors.redAccent,
                ),
                onPressed: () {
                  setState(() => _isEnergized = !_isEnergized);
                  if (_isEnergized) {
                    _simController.repeat();
                  } else {
                    _simController.stop();
                  }
                },
              ),
              IconButton(
                tooltip: 'Reset 3D Angle',
                icon: Icon(Icons.refresh_rounded, color: p.accent),
                onPressed: () {
                  setState(() {
                    _rotX = -0.32;
                    _rotY = 0.52;
                  });
                },
              ),
              if (_assetAvailable)
                IconButton(
                  tooltip: _useCadWhenAvailable
                      ? 'Switch to Colored 3D Simulation'
                      : 'Switch to CAD PBR Model',
                  icon: Icon(
                    _useCadWhenAvailable
                        ? Icons.animation_rounded
                        : Icons.threesixty_rounded,
                    color: p.accent,
                  ),
                  onPressed: () {
                    setState(() {
                      _useCadWhenAvailable = !_useCadWhenAvailable;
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
                    else if (_assetAvailable && _useCadWhenAvailable)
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
                      _buildInteractive3dCanvas(p, loadFactor),
                    Positioned(
                      top: 12,
                      left: 12,
                      right: 12,
                      child: IgnorePointer(
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: p.surface.withValues(alpha: 0.88),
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
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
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
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: (_isEnergized
                                              ? const Color(0xFF10B981)
                                              : Colors.redAccent)
                                          .withValues(alpha: 0.2),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      _isEnergized ? 'ENERGIZED' : 'ISOLATED',
                                      style: TextStyle(
                                        color: _isEnergized
                                            ? const Color(0xFF34D399)
                                            : Colors.redAccent,
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ],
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
                    Positioned(
                      bottom: 10,
                      left: 14,
                      right: 14,
                      child: IgnorePointer(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _phaseLegendDot('Phase R (33 kV)', const Color(0xFFE63946)),
                            const SizedBox(width: 10),
                            _phaseLegendDot('Phase Y', const Color(0xFFFFBE0B)),
                            const SizedBox(width: 10),
                            _phaseLegendDot('Phase B', const Color(0xFF3A86FF)),
                            const SizedBox(width: 10),
                            _phaseLegendDot('LV Copper', const Color(0xFFD97706)),
                          ],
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
                          'RATED LOAD FACTOR: ${_loadPercent.round()}% (Drag 3D model to orbit)',
                          style: TextStyle(
                            color: isOverload ? Colors.redAccent : p.accent,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.7,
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

  Widget _phaseLegendDot(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInteractive3dCanvas(EleesaPalette p, double loadFactor) {
    return GestureDetector(
      onPanUpdate: (details) {
        setState(() {
          _rotY += details.delta.dx * 0.012;
          _rotX = (_rotX + details.delta.dy * 0.012).clamp(-1.25, 1.25);
        });
      },
      child: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, 0.1),
            radius: 0.95,
            colors: [Color(0xFF132238), Color(0xFF060B14)],
          ),
        ),
        child: AnimatedBuilder(
          animation: _simController,
          builder: (_, __) => CustomPaint(
            painter: _Colored3dMachinePainter(
              isMotor: _selectedIndex == 1,
              phase: _isEnergized ? _simController.value * 2 * math.pi : 0.0,
              rotX: _rotX,
              rotY: _rotY,
              loadFactor: loadFactor,
            ),
          ),
        ),
      ),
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
}

class _Vec3 {
  final double x, y, z;
  const _Vec3(this.x, this.y, this.z);
}

class _Face3D {
  final List<Offset> pts;
  final double depth;
  final Color color;
  const _Face3D(this.pts, this.depth, this.color);
}

class _Colored3dMachinePainter extends CustomPainter {
  final bool isMotor;
  final double phase;
  final double rotX;
  final double rotY;
  final double loadFactor;

  _Colored3dMachinePainter({
    required this.isMotor,
    required this.phase,
    required this.rotX,
    required this.rotY,
    required this.loadFactor,
  });

  Offset _project(_Vec3 v, Size size, List<double> outZ) {
    final cosY = math.cos(rotY);
    final sinY = math.sin(rotY);
    final x1 = v.x * cosY - v.z * sinY;
    final z1 = v.x * sinY + v.z * cosY;

    final cosX = math.cos(rotX);
    final sinX = math.sin(rotX);
    final y2 = v.y * cosX - z1 * sinX;
    final z2 = v.y * sinX + z1 * cosX;

    const fov = 500.0;
    final scale = fov / (fov + z2 + 250.0);
    outZ.add(z2);
    return Offset(size.width / 2 + x1 * scale, size.height / 2 + 26 + y2 * scale);
  }

  void _addBox(
    List<_Face3D> faces,
    Size size,
    double cx,
    double cy,
    double cz,
    double w,
    double h,
    double d,
    Color base,
  ) {
    final hw = w / 2, hh = h / 2, hd = d / 2;
    final verts = [
      _Vec3(cx - hw, cy - hh, cz - hd),
      _Vec3(cx + hw, cy - hh, cz - hd),
      _Vec3(cx + hw, cy + hh, cz - hd),
      _Vec3(cx - hw, cy + hh, cz - hd),
      _Vec3(cx - hw, cy - hh, cz + hd),
      _Vec3(cx + hw, cy - hh, cz + hd),
      _Vec3(cx + hw, cy + hh, cz + hd),
      _Vec3(cx - hw, cy + hh, cz + hd),
    ];
    const quads = [
      [0, 1, 2, 3, 1.0],
      [5, 4, 7, 6, 0.72],
      [4, 0, 3, 7, 0.85],
      [1, 5, 6, 2, 0.85],
      [4, 5, 1, 0, 1.14],
      [3, 2, 6, 7, 0.62],
    ];
    for (final q in quads) {
      final pts = <Offset>[];
      final zs = <double>[];
      for (int i = 0; i < 4; i++) {
        pts.add(_project(verts[q[i] as int], size, zs));
      }
      final shade = (q[4] as double).clamp(0.5, 1.2);
      final shaded = Color.fromARGB(
        (base.a * 255).round(),
        ((base.r * 255) * shade).round().clamp(0, 255),
        ((base.g * 255) * shade).round().clamp(0, 255),
        ((base.b * 255) * shade).round().clamp(0, 255),
      );
      final avgZ = zs.reduce((a, b) => a + b) / 4.0;
      faces.add(_Face3D(pts, avgZ, shaded));
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final faces = <_Face3D>[];
    const steelCore = Color(0xFF475569);
    const phaseColors = [
      Color(0xFFE63946), // R - Red
      Color(0xFFFFBE0B), // Y - Yellow
      Color(0xFF3A86FF), // B - Blue
    ];

    if (isMotor) {
      // 3-Phase Induction Motor Stator Frame & Rotating Shaft
      _addBox(faces, size, 0, 0, 0, 170, 150, 150, const Color(0xFF1E3A5F));
      _addBox(faces, size, 0, 86, 0, 190, 22, 170, steelCore);
      for (int i = 0; i < 3; i++) {
        final angle = phase + (i * 2 * math.pi / 3);
        final wy = math.sin(angle) * 42;
        final wz = math.cos(angle) * 42;
        _addBox(faces, size, 0, wy, wz, 110, 26, 26, phaseColors[i]);
      }
      // Rotor & Drive Shaft
      _addBox(faces, size, 0, 0, 0, 240, 32, 32, const Color(0xFFCBD5E1));
    } else {
      // 3-Phase Core-Type Power Transformer (33/11 kV)
      // Base Skid & Top/Bottom Laminated Silicon-Steel Yokes
      _addBox(faces, size, 0, 102, 0, 250, 16, 68, const Color(0xFF1E293B));
      _addBox(faces, size, 0, -82, 0, 232, 26, 38, steelCore);
      _addBox(faces, size, 0, 82, 0, 232, 26, 38, steelCore);

      const limbXs = [-84.0, 0.0, 84.0];
      for (int i = 0; i < 3; i++) {
        final lx = limbXs[i];
        final pColor = phaseColors[i];
        final wave = math.sin(phase - (i * 2 * math.pi / 3));
        final pulse = (0.85 + 0.25 * wave * loadFactor).clamp(0.65, 1.25);

        // Core Limb
        _addBox(faces, size, lx, 0, 0, 26, 138, 32, steelCore);

        // Inner LV Copper Winding (11 kV)
        _addBox(faces, size, lx, 0, 0, 44, 110, 46, const Color(0xFFD97706));

        // Outer HV Phase-Colored Winding (33 kV)
        final energizedCoil = Color.fromARGB(
          255,
          ((pColor.r * 255) * pulse).round().clamp(0, 255),
          ((pColor.g * 255) * pulse).round().clamp(0, 255),
          ((pColor.b * 255) * pulse).round().clamp(0, 255),
        );
        _addBox(faces, size, lx, 0, 0, 60, 86, 60, energizedCoil);

        // HV Porcelain Bushing + Phase Terminal Cap
        _addBox(faces, size, lx, -112, 0, 14, 34, 14, const Color(0xFFE2E8F0));
        _addBox(faces, size, lx, -132, 0, 8, 10, 8, pColor);
      }
    }

    faces.sort((a, b) => b.depth.compareTo(a.depth));
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.85
      ..color = Colors.black45;

    for (final f in faces) {
      final path = Path()..addPolygon(f.pts, true);
      canvas.drawPath(path, Paint()..color = f.color);
      canvas.drawPath(path, stroke);
    }

    // Animated Magnetic Flux Particles
    if (loadFactor > 0.01) {
      final fluxPaint = Paint()..color = const Color(0xFF38BDF8);
      const limbXs = [-84.0, 0.0, 84.0];
      for (int i = 0; i < 3; i++) {
        final offsetY = math.sin(phase - (i * 2 * math.pi / 3)) * 62.0;
        final zs = <double>[];
        final pt = _project(_Vec3(limbXs[i], offsetY, -32), size, zs);
        canvas.drawCircle(pt, 4.5, fluxPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _Colored3dMachinePainter old) => true;
}