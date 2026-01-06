import 'dart:ui';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:object_detection_app/app/data/providers/api.dart';
import 'package:object_detection_app/app/modules/login/views/login_view.dart';
import '../../../../core/theme/colors.dart';
import '../../../../core/theme/text_theme.dart';
import '../../../../core/utils/size.configs.dart';
import 'package:object_detection_app/app/core/widgets/sensor_marker.dart';
import '../controllers/home_controller.dart';

class HomeView extends StatefulWidget {
  const HomeView({Key? key}) : super(key: key);

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  String userName = 'Loading...';
  String branchName = 'BINUS';
  List<dynamic> sensors = [];
  bool isLoading = true;
  
  // Real-time user location
  LatLng? userLocation;
  StreamSubscription<Position>? _positionStream;
  
  // Periodic sensor refresh timer
  Timer? _sensorRefreshTimer;

  @override
  void initState() {
    super.initState();
    _loadData();
    _startLocationTracking();
    _startSensorRefresh();
  }
  
  @override
  void dispose() {
    _positionStream?.cancel();
    _sensorRefreshTimer?.cancel();
    super.dispose();
  }

  // Start real-time location tracking
  Future<void> _startLocationTracking() async {
    // Check and request permissions
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      return;
    }

    // Get initial position
    try {
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      if (mounted) {
        setState(() {
          userLocation = LatLng(position.latitude, position.longitude);
        });
      }
    } catch (e) {
      debugPrint('Error getting initial location: $e');
    }

    // Stream location updates
    const locationSettings = LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 5, // Update when moved 5 meters
    );

    _positionStream = Geolocator.getPositionStream(locationSettings: locationSettings)
        .listen((Position position) {
      if (mounted) {
        setState(() {
          userLocation = LatLng(position.latitude, position.longitude);
        });
      }
    });
  }

  Future<void> _loadData() async {
    final storage = GetStorage();
    final name = storage.read('user_name') ?? 'User';
    
    // Load sensors
    final apiService = ApiService();
    final sensorList = await apiService.getSensorsByBranch();

    if (mounted) {
      setState(() {
        userName = name;
        sensors = sensorList;
        isLoading = false;
      });
    }
  }

  // Start periodic sensor refresh (every 30 seconds)
  void _startSensorRefresh() {
    _sensorRefreshTimer = Timer.periodic(const Duration(seconds: 30), (timer) {
      _refreshSensors();
    });
  }

  // Refresh sensors from API
  Future<void> _refreshSensors() async {
    final apiService = ApiService();
    final sensorList = await apiService.getSensorsByBranch();

    if (mounted) {
      setState(() {
        sensors = sensorList;
      });
    }
  }

  // Helper to safely parse double from String or number
  double _parseDouble(dynamic value) {
    if (value == null) return 0.0;
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0.0;
    return 0.0;
  }

  // Build sensor markers with status-based colors
  List<Marker> _buildSensorMarkers() {
    return sensors.map((sensor) {
      final lat = _parseDouble(sensor['latitude']);
      final lng = _parseDouble(sensor['longitude']);
      final code = sensor['code'] ?? 'Sensor';
      final isOn = sensor['isOn'] as bool? ?? false;
      final isDetected = sensor['isDetected'] as bool? ?? false;
      
      // Determine marker widget based on status
      Widget markerWidget;
      double markerSize = 45;
      
      if (isDetected) {
        // Triggered - Red with pulse animation
        markerWidget = PulsatingMarker(
          color: Colors.red,
          size: 50,
          tooltip: '$code\n⚠️ TRIGGERED',
        );
        markerSize = 80;
      } else if (isOn) {
        // Active - Green with glow
        markerWidget = StaticMarker(
          color: const Color(0xFF00DC7F),
          glowColor: const Color(0xFF00DC7F).withOpacity(0.3),
          size: 45,
          tooltip: '$code\n✓ Active',
          hasGlow: true,
        );
        markerSize = 55;
      } else {
        // Inactive - Gray, no effects
        markerWidget = StaticMarker(
          color: Colors.grey,
          glowColor: Colors.transparent,
          size: 45,
          tooltip: '$code\n○ Inactive',
          hasGlow: false,
        );
        markerSize = 50;
      }
      
      return Marker(
        point: LatLng(lat, lng),
        width: markerSize,
        height: markerSize,
        child: markerWidget,
      );
    }).toList();
  }

  // Konfirmasi Keluar Akun
  void showLogoutConfirmation(BuildContext context) {
    SizeConfig().init(context);
    double sizeH = SizeConfig.screenHeight!;
    double sizeW = SizeConfig.screenWidth!;

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: 5,
            sigmaY: 5,
          ),
          child: AlertDialog(
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  "Apakah Anda yakin ingin keluar dari akun Anda?",
                  textAlign: TextAlign.center,
                  style: textLargeBlackBold,
                ),
                SizedBox(
                  height: sizeH * 0.025,
                ),
                Row(
                  children: [
                    // Button atau Tombol "Tidak"
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          Navigator.of(context).pop();
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            color: BgWhite,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: DarkBlack,
                              width: 2,
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: 10,
                            ),
                            child: Text(
                              "Tidak",
                              style: textMediumBlack,
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: sizeW * 0.05,
                    ),

                    // Button atau Tombol "Ya"
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          // Clear storage on logout
                          final storage = GetStorage();
                          storage.erase();
                          Get.offAll(() => LoginView());
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            color: MediumVermilion,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: MediumVermilion,
                              width: 2,
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: 10,
                            ),
                            child: Text(
                              "Ya",
                              style: textMediumWhiteBold,
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // App Info Dialog
  void showAppInfoDialog(BuildContext context) {
    SizeConfig().init(context);
    double sizeH = SizeConfig.screenHeight!;
    double sizeW = SizeConfig.screenWidth!;

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: 5,
            sigmaY: 5,
          ),
          child: AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // App Icon/Logo
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.1),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Image.asset(
                      'assets/images/binusMLG.jfif',
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                SizedBox(height: sizeH * 0.02),
                
                // App Name
                Text(
                  "e-Monitoring",
                  style: textExtraLargeBlackBold,
                ),
                SizedBox(height: sizeH * 0.005),
                
                // Version
                Text(
                  "Versi 1.0.0",
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey[600],
                  ),
                ),
                SizedBox(height: sizeH * 0.02),
                
                // Description
                Text(
                  "Sistem Keamanan\nBINUS @Malang",
                  textAlign: TextAlign.center,
                  style: textMediumBlack,
                ),
                SizedBox(height: sizeH * 0.025),
                
                // Close Button
                GestureDetector(
                  onTap: () {
                    Navigator.of(context).pop();
                  },
                  child: Container(
                    width: sizeW * 0.5,
                    decoration: BoxDecoration(
                      color: CaribbeanGreen,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 10),
                      child: Text(
                        "Tutup",
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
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
  Widget build(BuildContext context) {
    SizeConfig().init(context);
    double sizeH = SizeConfig.screenHeight!;
    double sizeW = SizeConfig.screenWidth!;

    return Scaffold(
      body: Stack(
        children: [
          // Flutter Map - Open Street Map with sensor markers
          FlutterMap(
            options: MapOptions(
              initialCenter: LatLng(-7.939919, 112.681268),
              initialZoom: 18.2,
              minZoom: 16.4,
              maxZoom: 18.4,
              rotation: 55,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName:
                    'id.ac.univ.objectdetection/1.0 (contact: email@kampus.ac.id)',
              ),
              // User location accuracy circle (only if location available)
              if (userLocation != null)
                CircleLayer(
                  circles: [
                    CircleMarker(
                      point: userLocation!,
                      radius: 30,
                      color: Colors.blue.withOpacity(0.15),
                      borderColor: Colors.blue.withOpacity(0.5),
                      borderStrokeWidth: 2,
                    ),
                  ],
                ),
              // User location marker - Google Maps style blue dot (only if location available)
              if (userLocation != null)
                MarkerLayer(
                  markers: [
                    Marker(
                      point: userLocation!,
                      width: 24,
                      height: 24,
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.blue,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.3),
                              blurRadius: 6,
                              spreadRadius: 1,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  rotate: true,
                ),
              // Sensor markers - always upright
              MarkerLayer(
                markers: _buildSensorMarkers(),
                rotate: true, // Counter-rotate markers to stay upright
              ),
            ],
          ),

          Positioned(
            bottom: 6,
            right: 6,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
              color: Colors.white.withOpacity(0.7),
              child: const Text(
                '© OpenStreetMap contributors',
                style: TextStyle(fontSize: 11),
              ),
            ),
          ),

          // Section 1 - Navigasi Atas
          Padding(
            padding: const EdgeInsets.symmetric(
              vertical: 50,
              horizontal: 25,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.start,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Info Button
                InkWell(
                  onTap: () {
                    showAppInfoDialog(context);
                  },
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: BgWhite,
                      borderRadius: BorderRadius.circular(15),
                      boxShadow: const [
                        BoxShadow(
                          color: SilverFoil,
                          spreadRadius: 2,
                          blurRadius: 10,
                        ),
                      ],
                    ),
                    child: Icon(
                      Icons.info_outline_rounded,
                      size: sizeH * 0.035,
                      color: DarkBlack,
                    ),
                  ),
                ),
                SizedBox(
                  width: sizeW * 0.05,
                ),

                // Nama User - Dynamic
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: BgWhite,
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: const [
                        BoxShadow(
                          color: SilverFoil,
                          spreadRadius: 2,
                          blurRadius: 10,
                        ),
                      ],
                    ),
                    child: Text(
                      userName,
                      textAlign: TextAlign.center,
                      style: textLargeBlack700,
                    ),
                  ),
                ),
                SizedBox(
                  width: sizeW * 0.05,
                ),

                // Logout
                InkWell(
                  onTap: () {
                    showLogoutConfirmation(context);
                  },
                  child: Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: BgWhite,
                      borderRadius: BorderRadius.circular(15),
                      boxShadow: const [
                        BoxShadow(
                          color: SilverFoil,
                          spreadRadius: 2,
                          blurRadius: 10,
                        ),
                      ],
                    ),
                    child: Transform.scale(
                      scale: 0.75,
                      child: Image.asset(
                        'assets/images/HomeLogout.png',
                        height: sizeH * 0.05,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Section 2 - Navigasi Bawah
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              height: sizeH * 0.25,
              width: sizeW,
              decoration: const BoxDecoration(
                color: BgWhite,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(25),
                  topRight: Radius.circular(25),
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Campus Info Row - Image + Text
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Small Rounded Campus Image
                      Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.1),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.asset(
                            'assets/images/binusMLG.jfif',
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                      const SizedBox(width: 15),
                      // Campus Name
                      Text(
                        "BINUS @Malang",
                        style: textExtraLargeBlackBold,
                      ),
                    ],
                  ),
                  SizedBox(height: sizeH * 0.03),

                  // Status Indicator "Aman"
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 25),
                    child: Container(
                      width: sizeW,
                      decoration: BoxDecoration(
                        color: CaribbeanGreen,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Image.asset(
                              'assets/images/HomeSafe.png',
                              height: sizeH * 0.03,
                            ),
                            SizedBox(width: sizeW * 0.025),
                            Text(
                              "Aman",
                              style: textLargeWhite700,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Loading Overlay
          if (isLoading)
            Container(
              color: Colors.black.withOpacity(0.3),
              child: const Center(
                child: CircularProgressIndicator(
                  color: CaribbeanGreen,
                  strokeWidth: 3,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
