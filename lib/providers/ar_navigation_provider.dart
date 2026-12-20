import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:vector_math/vector_math_64.dart';
import '../services/ar_navigation_service.dart';
import '../models/coupon.dart';
import '../models/ar_node_3d.dart';
import '../models/product.dart';
import '../services/database_service.dart';
import 'localization/localized_values.dart';

/// AR Render Modları: Gerçek Sensör Tabanlı vs 2D Canvas Simülasyonu
enum ArRenderMode {
  /// Cihazın arka kamerası, LiDAR / derinlik sensörü ve 6DoF SLAM takibi
  nativeSensors,

  /// Donanım desteği olmayan veya emülatör ortamları için fütüristik 2D Canvas izdüşümü
  canvasSimulation,
}

/// AR Navigasyon ekranının durum yönetimini sağlayan Provider (ChangeNotifier).
class ArNavigationProvider with ChangeNotifier {
  final IArNavigationService _arService;

  ArNavigationProvider({IArNavigationService? arService})
      : _arService = arService ?? MockArNavigationService();

  // Render ve Donanım Durumu
  ArRenderMode _renderMode = ArRenderMode.canvasSimulation;
  bool _isHardwareSupported = false;
  bool _isPlaneCalibrated = false;

  // 3D Düğümler (Nodes)
  List<ArNode3D> _active3DNodes = [];
  ArNode3D? _shelfBillboardNode;
  ArNode3D? _chest3DNode;

  // Oyunlaştırma & Engel Durumu
  bool _hasObstacle = false;
  Point<int>? _obstaclePosition;
  bool _hasChest = false;
  Point<int>? _chestPosition;
  String? _chestCouponCode;
  double _chestDiscount = 0.0;
  bool _chestClaimed = false;

  bool get hasObstacle => _hasObstacle;
  Point<int>? get obstaclePosition => _obstaclePosition;
  bool get hasChest => _hasChest;
  Point<int>? get chestPosition => _chestPosition;
  String? get chestCouponCode => _chestCouponCode;
  double get chestDiscount => _chestDiscount;
  bool get chestClaimed => _chestClaimed;

  bool _isInitializing = false;
  bool _isCalibrated = false;
  Point<int>? _userPosition;
  double _userHeading = 0.0; // Derece cinsinden (0 - 360)
  List<Point<int>> _currentPath = [];
  int _activePathIndex = 0;
  String? _currentTargetLabel;
  Product? _targetProduct;
  String _navigationMessage = "";
  List<List<int>> _layout = [];

  // Getter'lar
  ArRenderMode get renderMode => _renderMode;
  bool get isHardwareSupported => _isHardwareSupported;
  bool get isPlaneCalibrated => _isPlaneCalibrated;
  List<ArNode3D> get active3DNodes => _active3DNodes;
  ArNode3D? get shelfBillboardNode => _shelfBillboardNode;
  ArNode3D? get chest3DNode => _chest3DNode;
  double get floorAltitude => _arService.floorAltitude;
  SpatialAnchor? get currentAnchor => _arService.currentAnchor;

  bool get isInitializing => _isInitializing;
  bool get isCalibrated => _isCalibrated;
  Point<int>? get userPosition => _userPosition;
  double get userHeading => _userHeading;
  List<Point<int>> get currentPath => _currentPath;
  int get activePathIndex => _activePathIndex;
  String? get currentTargetLabel => _currentTargetLabel;
  Product? get targetProduct => _targetProduct;
  String get navigationMessage => _navigationMessage;
  List<List<int>> get layout => _layout;
  double get remainingDistance => max(0.0, (_currentPath.length - 1 - _activePathIndex) * 2.0);

  /// Kullanıcının AR Kamera modu ile 2D Canvas simülasyonu arasında geçiş yapmasını sağlar.
  void toggleRenderMode() {
    if (_renderMode == ArRenderMode.nativeSensors) {
      _renderMode = ArRenderMode.canvasSimulation;
    } else {
      _renderMode = ArRenderMode.nativeSensors;
    }
    notifyListeners();
  }

  /// AR Donanımını ve sensör oturumunu başlatır.
  Future<void> initializeAR() async {
    if (_isInitializing) return;
    _isInitializing = true;
    notifyListeners();

    try {
      _isHardwareSupported = await _arService.checkHardwareSupport();
      await _arService.initializeAR();

      // Donanım varsa varsayılan olarak gerçek sensör modunu aç, yoksa canvas simülasyonuna geç
      if (_isHardwareSupported) {
        _renderMode = ArRenderMode.nativeSensors;
      } else {
        _renderMode = ArRenderMode.canvasSimulation;
      }
    } catch (e) {
      if (kDebugMode) print("AR Init Error: $e");
      _renderMode = ArRenderMode.canvasSimulation;
    } finally {
      _isInitializing = false;
      notifyListeners();
    }
  }

  /// LiDAR / Derinlik kamerasından zemin düzlemi yakalandığında çağrılır.
  void onPlaneDetected(double detectedAltitude) {
    _arService.onPlaneDetected(detectedAltitude);
    _isPlaneCalibrated = true;
    _regenerate3DNodes();
    notifyListeners();
  }

  /// Aktif alışveriş rotasını AR sağlayıcısına kaydeder.
  void setPath(
    List<Point<int>> path,
    String? targetLabel,
    bool isTurkish, {
    List<List<int>>? layout,
    Product? targetProduct,
  }) {
    _layout = layout ?? [];
    _currentPath = _arService.projectPathTo3DSpace(path);
    _currentTargetLabel = targetLabel;
    _targetProduct = targetProduct;
    _activePathIndex = 0;

    if (_isCalibrated && _userPosition != null) {
      _findClosestPathIndex();
    }

    _regenerate3DNodes();
    _updateNavigationMessage(isTurkish);
    notifyListeners();
  }

  double _computeHeading(Point<int> from, Point<int> to) {
    final dx = to.x - from.x;
    final dy = to.y - from.y;
    if (dx == 0 && dy == 0) return _userHeading;
    final angle = atan2(dy.toDouble(), dx.toDouble()) * (180.0 / pi);
    return (angle + 360.0) % 360.0;
  }

  /// Gerçek mağaza rotasının başlangıç noktasından anında kalibrasyon başlatır.
  bool calibrateAtRouteStart(bool isTurkish) {
    if (_currentPath.isEmpty) return false;
    _userPosition = _currentPath.first;
    _userHeading = _currentPath.length > 1
        ? _computeHeading(_currentPath[0], _currentPath[1])
        : 90.0;
    _isCalibrated = true;
    _activePathIndex = 0;
    _hasObstacle = false;
    _obstaclePosition = null;
    _regenerate3DNodes();
    _updateNavigationMessage(isTurkish);
    notifyListeners();
    return true;
  }

  /// Simülasyonda bir önceki adıma geri döner.
  void stepBackward(bool isTurkish) {
    if (!_isCalibrated || _currentPath.isEmpty) return;
    _hasObstacle = false;
    _obstaclePosition = null;
    if (_activePathIndex > 0) {
      _activePathIndex--;
      _userPosition = _currentPath[_activePathIndex];
      if (_activePathIndex < _currentPath.length - 1) {
        _userHeading = _computeHeading(
          _currentPath[_activePathIndex],
          _currentPath[_activePathIndex + 1],
        );
      }
      _updateNavigationMessage(isTurkish);
      notifyListeners();
    }
  }

  /// 3D Yön Okları, Reyon Tabelası ve Ödül Sandığını yeniden üretir.
  void _regenerate3DNodes() {
    if (_currentPath.isEmpty) {
      _active3DNodes = [];
      _shelfBillboardNode = null;
      _chest3DNode = null;
      return;
    }

    _active3DNodes = _arService.generatePathNodes(_currentPath);

    if (_currentTargetLabel != null && _currentTargetLabel!.isNotEmpty) {
      _shelfBillboardNode = _arService.createShelfBillboardNode(_currentPath.last, _currentTargetLabel!);
    } else {
      _shelfBillboardNode = null;
    }

    if (_hasChest && _chestPosition != null && !_chestClaimed) {
      _chest3DNode = _arService.createChestNode(_chestPosition!);
    } else {
      _chest3DNode = null;
    }
  }

  /// Duvar/Direkteki QR Kodu okutarak konumu kalibre eder.
  Future<bool> calibrateWithQR(String qrData, bool isTurkish) async {
    final anchorData = await _arService.scanAnchor(qrData);
    if (anchorData != null) {
      _userPosition = anchorData["location"];
      _userHeading = anchorData["bearing"];
      _isCalibrated = true;

      if (_currentPath.isNotEmpty) {
        _findClosestPathIndex();
      }

      _regenerate3DNodes();
      _updateNavigationMessage(isTurkish);
      notifyListeners();
      return true;
    }
    return false;
  }

  /// Kalibrasyonu sıfırlar (Kamera yeniden QR okutma moduna geçer).
  void resetCalibration(bool isTurkish) {
    _isCalibrated = false;
    _userPosition = null;
    _userHeading = 0.0;
    _activePathIndex = 0;
    _hasObstacle = false;
    _obstaclePosition = null;
    _hasChest = false;
    _chestPosition = null;
    _chestCouponCode = null;
    _chestClaimed = false;
    _shelfBillboardNode = null;
    _chest3DNode = null;
    _active3DNodes = [];
    _updateNavigationMessage(isTurkish);
    notifyListeners();
  }

  /// Simülasyon modunda kullanıcının rotada bir adım ilerlemesini sağlar.
  void simulateStep(bool isTurkish) {
    if (!_isCalibrated || _currentPath.isEmpty) return;
    if (_hasObstacle) return; // Blocked by obstacle!

    if (_activePathIndex < _currentPath.length - 1) {
      _activePathIndex++;
      _userPosition = _currentPath[_activePathIndex];

      // Bir sonraki noktaya göre yön açısını (heading) hesapla
      if (_activePathIndex < _currentPath.length - 1) {
        final nextPt = _currentPath[_activePathIndex + 1];
        final currentPt = _currentPath[_activePathIndex];

        final dx = nextPt.x - currentPt.x;
        final dy = nextPt.y - currentPt.y;

        double angle = atan2(dy.toDouble(), dx.toDouble()) * (180.0 / pi);
        _userHeading = (angle + 360) % 360;
      }

      // Trigger AR Chest dynamic simulation at step index 2 (if path is long enough)
      if (_activePathIndex == 2 && _currentPath.length > 3 && !_chestClaimed) {
        _hasChest = true;
        _chestPosition = _currentPath[_activePathIndex + 1];
        _chestCouponCode = 'AR-CHEST-15';
        _chestDiscount = 0.15;
        _chest3DNode = _arService.createChestNode(_chestPosition!);
        try {
          DatabaseService.addCoupon(Coupon(code: 'AR-CHEST-15', discountPercent: 0.15));
        } catch (_) {}
      }

      // Trigger AR Obstacle dynamic simulation at step index 4 (if path is long enough)
      if (_activePathIndex == 4 && _currentPath.length > 5) {
        _hasObstacle = true;
        _obstaclePosition = _currentPath[_activePathIndex + 1];
      }

      _updateNavigationMessage(isTurkish);
      notifyListeners();
    }
  }

  /// Rekalküle/Bypass engeli etrafından dolaşmak için rotayı ilerletir.
  void bypassObstacle(bool isTurkish) {
    if (!_hasObstacle) return;
    _hasObstacle = false;
    _obstaclePosition = null;

    if (_activePathIndex < _currentPath.length - 1) {
      _activePathIndex++;
      _userPosition = _currentPath[_activePathIndex];
    }
    _updateNavigationMessage(isTurkish);
    notifyListeners();
  }

  /// Hazine sandığını açıp ödülü toplar.
  void claimChest() {
    _chestClaimed = true;
    _hasChest = false;
    _chest3DNode = null;
    notifyListeners();
  }

  /// Kullanıcının kamera ekranına dokunduğu noktada 3D etkileşim testi (Raycast) yapar.
  ArNode3D? handleScreenTap(Vector3 rayOrigin, Vector3 rayDirection) {
    // 1. Öncelikli etkileşimli nesneler (Sandık, Reyon Tabelası)
    final interactiveTargets = <ArNode3D>[];
    if (_chest3DNode != null) interactiveTargets.add(_chest3DNode!);
    if (_shelfBillboardNode != null) interactiveTargets.add(_shelfBillboardNode!);

    final interactiveHit = _arService.hitTest(rayOrigin, rayDirection, interactiveTargets);
    if (interactiveHit != null) {
      if (interactiveHit.type == ArNodeType.chest) {
        claimChest();
      }
      return interactiveHit;
    }

    // 2. Etkileşimli nesne vurulmadıysa diğer zemin yön okları test edilir
    return _arService.hitTest(rayOrigin, rayDirection, _active3DNodes);
  }

  /// Kullanıcının konumuna en yakın path noktasının indeksini bulur.
  void _findClosestPathIndex() {
    if (_userPosition == null || _currentPath.isEmpty) return;

    double minDistance = double.maxFinite;
    int closestIndex = 0;

    for (int i = 0; i < _currentPath.length; i++) {
      final pt = _currentPath[i];
      final dist = sqrt(pow(pt.x - _userPosition!.x, 2) + pow(pt.y - _userPosition!.y, 2));
      if (dist < minDistance) {
        minDistance = dist;
        closestIndex = i;
      }
    }

    _activePathIndex = closestIndex;
  }

  String _tr(String key, bool isTurkish, {Map<String, String>? params}) {
    final lang = isTurkish ? 'tr' : 'en';
    String text = LocalizedValues.localizedValues[lang]?[key] ??
        LocalizedValues.localizedValues['en']?[key] ??
        key;
    if (params != null) {
      params.forEach((k, v) => text = text.replaceAll('{$k}', v));
    }
    return text;
  }

  /// Türkçe / İngilizce yönergeleri günceller.
  void _updateNavigationMessage(bool isTurkish) {
    if (!_isCalibrated) {
      _navigationMessage = _tr('ar_scan_anchor_hint', isTurkish);
      return;
    }

    if (_currentPath.isEmpty) {
      _navigationMessage = _tr('ar_no_route_found', isTurkish);
      return;
    }

    if (_activePathIndex >= _currentPath.length - 1) {
      _navigationMessage = _tr('ar_destination_reached', isTurkish);
      return;
    }

    // Bir sonraki adımın yönünü kameranın mevcut bakış açısına göre belirle
    final current = _currentPath[_activePathIndex];
    final next = _currentPath[_activePathIndex + 1];

    final targetAngle = _computeHeading(current, next);
    final rel = ((targetAngle - _userHeading + 540.0) % 360.0) - 180.0;

    if (rel.abs() <= 40.0) {
      _navigationMessage = _tr('ar_go_straight', isTurkish);
    } else if (rel > 40.0 && rel < 135.0) {
      _navigationMessage = _tr('ar_turn_right', isTurkish);
    } else if (rel < -40.0 && rel > -135.0) {
      _navigationMessage = _tr('ar_turn_left', isTurkish);
    } else {
      _navigationMessage = _tr('ar_turn_around', isTurkish);
    }

    if (_currentTargetLabel != null && _currentTargetLabel!.isNotEmpty) {
      _navigationMessage += _tr('ar_target_suffix', isTurkish, params: {'target': _currentTargetLabel!});
    }
  }
}
