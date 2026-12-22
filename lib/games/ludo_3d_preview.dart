import 'dart:math' as math;

import 'package:flutter/material.dart' hide Material;
import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

/// A separate, experimental native 3D Ludo tabletop.
/// It deliberately does not replace the playable 2D board until device testing passes.
class Ludo3DPreviewPage extends StatefulWidget {
  const Ludo3DPreviewPage({super.key});

  @override
  State<Ludo3DPreviewPage> createState() => _Ludo3DPreviewPageState();
}

class _Ludo3DPreviewPageState extends State<Ludo3DPreviewPage> {
  static const _gold = Color(0xFFFFD27A);
  static const _background = Color(0xFF080A13);

  double _yaw = math.pi / 4;
  double _elevation = 7.8;
  double _radius = 10.4;

  late final Geometry _plinthGeometry =
      CuboidGeometry(vm.Vector3(8.7, 0.38, 8.7));
  late final Geometry _boardGeometry =
      CuboidGeometry(vm.Vector3(8.15, 0.16, 8.15));
  late final Geometry _homeGeometry =
      CuboidGeometry(vm.Vector3(2.55, 0.12, 2.55));
  late final Geometry _tileGeometry =
      CuboidGeometry(vm.Vector3(0.43, 0.075, 0.43));
  late final Geometry _centerGeometry =
      CuboidGeometry(vm.Vector3(1.38, 0.12, 1.38));
  late final Geometry _tokenBaseGeometry = CylinderGeometry(
    bottomRadius: 0.22,
    topRadius: 0.22,
    height: 0.13,
  );
  late final Geometry _tokenBodyGeometry = CylinderGeometry(
    bottomRadius: 0.16,
    topRadius: 0.19,
    height: 0.32,
  );
  late final Geometry _tokenCrownGeometry = SphereGeometry(radius: 0.19);
  late final Geometry _tokenRingGeometry = TorusGeometry(
    radius: 0.19,
    tubeRadius: 0.035,
  );

  late final Material _plinthMaterial = _pbr(
    const Color(0xFF9B6B2F), metallic: 0.82, roughness: 0.25,
  );
  late final Material _boardMaterial = _pbr(
    const Color(0xFF171B29), metallic: 0.62, roughness: 0.28,
  );
  late final Material _tileMaterial = _pbr(
    const Color(0xFFB9A98B), metallic: 0.22, roughness: 0.42,
  );
  late final Material _centerMaterial = _pbr(
    const Color(0xFFD6A64D), metallic: 0.9, roughness: 0.2,
  );
  late final Material _red = _pbr(
    const Color(0xFFE84661), metallic: 0.72, roughness: 0.2,
  );
  late final Material _blue = _pbr(
    const Color(0xFF35BBD9), metallic: 0.72, roughness: 0.2,
  );
  late final Material _yellow = _pbr(
    const Color(0xFFFFC34E), metallic: 0.72, roughness: 0.2,
  );
  late final Material _violet = _pbr(
    const Color(0xFF8A69E8), metallic: 0.72, roughness: 0.2,
  );
  late final Material _tokenGold = _pbr(
    const Color(0xFFFFE4A1), metallic: 0.95, roughness: 0.16,
  );

  Material _pbr(Color color, {double metallic = 0.3, double roughness = 0.4}) {
    return PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(color.r, color.g, color.b, 1)
      ..metallicFactor = metallic
      ..roughnessFactor = roughness;
  }

  List<Widget> _buildBoard() {
    final children = <Widget>[
      SceneNode(components: [
        DirectionalLightComponent(DirectionalLight(
          direction: vm.Vector3(-0.7, -1.2, -0.8),
          color: vm.Vector3(1.0, 0.84, 0.66),
          intensity: 3.2,
          castsShadow: true,
          shadowCascadeCount: 1,
          shadowMapResolution: 768,
          shadowMaxDistance: 22,
          shadowSoftness: 0.12,
        )),
      ]),
      SceneMesh(
        geometry: _plinthGeometry,
        material: _plinthMaterial,
        position: vm.Vector3(0, -0.23, 0),
      ),
      SceneMesh(
        geometry: _boardGeometry,
        material: _boardMaterial,
        position: vm.Vector3(0, 0.02, 0),
      ),
    ];

    final homes = <({double x, double z, Material material})>[
      (x: -2.72, z: -2.72, material: _red),
      (x: 2.72, z: -2.72, material: _blue),
      (x: -2.72, z: 2.72, material: _yellow),
      (x: 2.72, z: 2.72, material: _violet),
    ];

    for (final home in homes) {
      children.add(SceneMesh(
        geometry: _homeGeometry,
        material: home.material,
        position: vm.Vector3(home.x, 0.17, home.z),
      ));
      for (var row = 0; row < 2; row++) {
        for (var col = 0; col < 2; col++) {
          final x = home.x + (col == 0 ? -0.48 : 0.48);
          final z = home.z + (row == 0 ? -0.48 : 0.48);
          children.add(_token(x, z, home.material));
        }
      }
    }

    // Raised ivory route tiles form the classic cross around the center.
    for (var row = 0; row < 15; row++) {
      for (var col = 0; col < 15; col++) {
        final inCross = (row >= 6 && row <= 8) || (col >= 6 && col <= 8);
        final inCenter = row >= 6 && row <= 8 && col >= 6 && col <= 8;
        if (!inCross || inCenter) continue;
        final material = (row + col).isEven ? _tileMaterial : _boardMaterial;
        children.add(SceneMesh(
          geometry: _tileGeometry,
          material: material,
          position: vm.Vector3((col - 7) * 0.5, 0.145, (row - 7) * 0.5),
        ));
      }
    }

    children.add(SceneMesh(
      geometry: _centerGeometry,
      material: _centerMaterial,
      position: vm.Vector3(0, 0.19, 0),
    ));
    children.add(SceneMesh(
      geometry: _tokenRingGeometry,
      material: _tokenGold,
      position: vm.Vector3(0, 0.31, 0),
    ));
    return children;
  }

  Widget _token(double x, double z, Material color) {
    return SceneNode(
      position: vm.Vector3(x, 0.22, z),
      children: [
        SceneMesh(
          geometry: _tokenBaseGeometry,
          material: _tokenGold,
          position: vm.Vector3(0, 0.08, 0),
        ),
        SceneMesh(
          geometry: _tokenBodyGeometry,
          material: color,
          position: vm.Vector3(0, 0.29, 0),
        ),
        SceneMesh(
          geometry: _tokenCrownGeometry,
          material: color,
          position: vm.Vector3(0, 0.49, 0),
        ),
      ],
    );
  }

  void _onPanUpdate(DragUpdateDetails details) {
    setState(() {
      _yaw += details.delta.dx * 0.009;
      _elevation = (_elevation - details.delta.dy * 0.018).clamp(5.4, 10.5).toDouble();
    });
  }

  void _resetCamera() {
    setState(() {
      _yaw = math.pi / 4;
      _elevation = 7.8;
      _radius = 10.4;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: _background,
        foregroundColor: _gold,
        title: const Text(
          'آزمایش میز سه‌بعدی',
          style: TextStyle(color: _gold, fontWeight: FontWeight.w900),
        ),
        actions: [
          IconButton(
            tooltip: 'بازنشانی دوربین',
            onPressed: _resetCamera,
            icon: const Icon(Icons.center_focus_strong_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(18, 8, 18, 12),
              child: Text(
                'نمونه آزمایشی سه‌بعدی واقعی • مدل حجمی، متریال فیزیکی و نور محیط',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70, fontSize: 12, height: 1.7),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(26),
                  child: DecoratedBox(
                    decoration: const BoxDecoration(
                      gradient: RadialGradient(
                        center: Alignment(0, -0.2),
                        radius: 1.1,
                        colors: [Color(0xFF28243A), Color(0xFF090B13)],
                      ),
                    ),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onPanUpdate: _onPanUpdate,
                      child: SceneView.declarative(
                        exposure: 1.25,
                        renderMode: SceneRenderMode.onDemand,
                        settleFrames: 2,
                        pixelRatio: 1.0,
                        cameraBuilder: (_) => PerspectiveCamera(
                          fovRadiansY: 58 * math.pi / 180,
                          position: vm.Vector3(
                            math.sin(_yaw) * _radius,
                            _elevation,
                            math.cos(_yaw) * _radius,
                          ),
                          target: vm.Vector3(0, 0.1, 0),
                        ),
                        children: _buildBoard(),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
              child: Row(
                children: [
                  const Icon(Icons.threed_rotation_rounded, color: _gold),
                  const SizedBox(width: 9),
                  const Expanded(
                    child: Text(
                      'برای چرخاندن میز، انگشت را روی صفحه بکش.',
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ),
                  IconButton(
                    onPressed: () => setState(() {
                      _radius = (_radius - 0.8).clamp(8.0, 12.0).toDouble();
                    }),
                    icon: const Icon(Icons.zoom_in_rounded, color: _gold),
                  ),
                  IconButton(
                    onPressed: () => setState(() {
                      _radius = (_radius + 0.8).clamp(8.0, 12.0).toDouble();
                    }),
                    icon: const Icon(Icons.zoom_out_rounded, color: _gold),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
