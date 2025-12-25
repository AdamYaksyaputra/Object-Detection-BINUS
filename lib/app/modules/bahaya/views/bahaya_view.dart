import 'dart:io';
import 'dart:ui';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get_storage/get_storage.dart';
import 'package:intl/intl.dart';
import 'package:object_detection_app/app/data/models/SensorDataDummy.dart';
import 'package:object_detection_app/app/data/providers/api.dart';
import 'package:object_detection_app/app/core/utils/watermark_utils.dart';
import '../../../../core/theme/colors.dart';
import '../../../../core/theme/text_theme.dart';
import '../../../../core/utils/size.configs.dart';
import '../../home/views/home_view.dart';
import '../../emergency/views/emergency_view.dart';
import '../controllers/bahaya_controller.dart';

class BahayaView extends StatefulWidget {
  final String? sensorId;
  final String? branchId;
  final String? alarmMessage;
  final DateTime? triggerTime;
  final String? historyId;

  const BahayaView({
    Key? key,
    this.sensorId,
    this.branchId,
    this.alarmMessage,
    this.triggerTime,
    this.historyId,
  }) : super(key: key);

  @override
  State<BahayaView> createState() => _BahayaViewState();
}

class _BahayaViewState extends State<BahayaView> {
  List<dynamic> sensors = [];
  bool isLoading = true;
  bool isEmergencyClicked = false; // Track if Emergency button was clicked

  // Real-time user location
  LatLng? userLocation;
  StreamSubscription<Position>? _positionStream;
  
  // Periodic sensor refresh timer
  Timer? _sensorRefreshTimer;

  // Getters for widget properties
  String? get sensorId => widget.sensorId;
  String? get branchId => widget.branchId;
  String? get alarmMessage => widget.alarmMessage;
  DateTime? get triggerTime => widget.triggerTime;
  String? get historyId => widget.historyId;

  @override
  void initState() {
    super.initState();
    _loadSensors();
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

  Future<void> _loadSensors() async {
    final apiService = ApiService();
    final sensorList = await apiService.getSensorsByBranch();

    if (mounted) {
      setState(() {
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

  // Build sensor markers with triggered sensor highlighted
  List<Marker> _buildSensorMarkers() {
    return sensors.map((sensor) {
      final lat = sensor['latitude'] as double? ?? 0.0;
      final lng = sensor['longitude'] as double? ?? 0.0;
      final code = sensor['code'] ?? 'Sensor';
      final id = sensor['id']?.toString() ?? '';
      
      // Check if this is the triggered sensor
      final isTriggered = sensorId != null && id == sensorId;
      
      return Marker(
        point: LatLng(lat, lng),
        width: isTriggered ? 60 : 40,
        height: isTriggered ? 60 : 40,
        child: Tooltip(
          message: '$code${isTriggered ? " (ALARM!)" : ""}',
          child: Icon(
            Icons.location_pin,
            color: isTriggered ? Colors.red : Colors.blue,
            size: isTriggered ? 60 : 40,
          ),
        ),
      );
    }).toList();
  }

  void showEmergencyDialog(BuildContext context) async {
    // Set emergency flag to true when button is clicked
    setState(() {
      isEmergencyClicked = true;
    });
    
    // Send emergency alert to backend (updates isEmergency and notifies other users)
    final apiService = ApiService();
    int? histId = historyId != null ? int.tryParse(historyId!) : null;
    apiService.sendEmergencyAlert(historyId: histId);
    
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
                  "Permintaan Bantuan",
                  style: textLargeBlackBold,
                ),
                SizedBox(
                  height: sizeH * 0.01,
                ),
                Text(
                  "Telah Dikirim",
                  style: textLargeBlack400,
                ),
                SizedBox(
                  height: sizeH * 0.025,
                ),
                GestureDetector(
                  onTap: () {
                    Navigator.of(context).pop();
                  },
                  child: Container(
                    width: sizeW,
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
                        "Tutup",
                        textAlign: TextAlign.center,
                        style: textLargeBlack700,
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

  void showHeningkanDialog(BuildContext context) async {
    SizeConfig().init(context);
    double sizeH = SizeConfig.screenHeight!;
    double sizeW = SizeConfig.screenWidth!;

    File? selectedImage;
    String? userName;
    String? userEmail;
    double? latitude;
    double? longitude;
    String? captureTime;
    bool isLoading = false;
    final descriptionController = TextEditingController();

    // Get user info from storage
    final storage = GetStorage();
    userName = storage.read('user_name') ?? 'Unknown User';
    userEmail = storage.read('user_email') ?? '';

    // Function to get current location
    Future<Position?> getCurrentLocation() async {
      bool serviceEnabled;
      LocationPermission permission;

      serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return null;
      }

      permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          return null;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        return null;
      }

      return await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
    }

    // Function to submit data
    Future<void> submitData(StateSetter setState) async {
      if (descriptionController.text.isEmpty) {
        Get.snackbar('Error', 'Keterangan harus diisi',
            backgroundColor: Colors.red, colorText: Colors.white);
        return;
      }

      setState(() => isLoading = true);

      try {
        final apiService = ApiService();
        Map<String, dynamic> result;
        
        // Apply watermark to photo if available
        File? photoToUpload = selectedImage;
        if (selectedImage != null) {
          final watermarkedPhoto = await WatermarkUtils.addWatermark(
            originalImage: selectedImage!,
            userName: userName ?? 'Unknown',
            captureTime: captureTime ?? DateFormat('dd MMM yyyy HH:mm:ss').format(DateTime.now()),
            latitude: latitude,
            longitude: longitude,
          );
          if (watermarkedPhoto != null) {
            photoToUpload = watermarkedPhoto;
          }
        }
        
        // If we have historyId, update existing record
        // Otherwise, create new one (fallback for older notifications)
        if (historyId != null && historyId!.isNotEmpty) {
          result = await apiService.updateHistory(
            historyId: int.tryParse(historyId!) ?? 0,
            description: descriptionController.text,
            isEmergency: isEmergencyClicked, // Use the flag from Emergency button
            photo: photoToUpload,
          );
        } else {
          // Fallback: create new history if no historyId
          result = await apiService.createHistory(
            sensorId: int.tryParse(sensorId ?? '1') ?? 1,
            description: descriptionController.text,
            isEmergency: isEmergencyClicked,
            photo: photoToUpload,
          );
        }

        if (result['success'] == true) {
          Get.snackbar('Sukses', 'Data berhasil disimpan',
              backgroundColor: Colors.green, colorText: Colors.white);
          Navigator.of(context).pop();
          Get.offAll(() => const HomeView());
        } else {
          Get.snackbar('Error', result['message'] ?? 'Gagal menyimpan data',
              backgroundColor: Colors.red, colorText: Colors.white);
        }
      } catch (e) {
        Get.snackbar('Error', 'Terjadi kesalahan: $e',
            backgroundColor: Colors.red, colorText: Colors.white);
      } finally {
        setState(() => isLoading = false);
      }
    }

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: 5,
            sigmaY: 5,
          ),
          child: StatefulBuilder(
            builder: (context, setState) {
              return AlertDialog(
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                    // Header
                    Text(
                      "Keterangan",
                      style: textLargeBlack700,
                    ),
                    SizedBox(
                      height: sizeH * 0.025,
                    ),

                    // Textfield Keterangan
                    TextField(
                      controller: descriptionController,
                      maxLines: 3,
                      decoration: InputDecoration(
                        hintText: 'Masukkan keterangan...',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 15,
                          vertical: 10,
                        ),
                      ),
                    ),
                    SizedBox(
                      height: sizeH * 0.025,
                    ),

                    // Upload Gambar dengan overlay
                    GestureDetector(
                      onTap: () async {
                        final picker = ImagePicker();
                        final pickedImage =
                            await picker.pickImage(source: ImageSource.camera);
                        if (pickedImage != null) {
                          // Get current location
                          Position? position = await getCurrentLocation();
                          
                          setState(() {
                            selectedImage = File(pickedImage.path);
                            captureTime = DateFormat('dd MMM yyyy HH:mm:ss').format(DateTime.now());
                            if (position != null) {
                              latitude = position.latitude;
                              longitude = position.longitude;
                            }
                          });
                        }
                      },
                      child: selectedImage != null
                          ? Stack(
                              children: [
                                SizedBox(
                                  width: sizeW,
                                  height: sizeH * 0.25,
                                  child: Image.file(
                                    selectedImage!,
                                    fit: BoxFit.contain,
                                  ),
                                ),
                                // Overlay dengan info user, timestamp, dan koordinat
                                Positioned(
                                  bottom: 0,
                                  left: 0,
                                  right: 0,
                                  child: Container(
                                    padding: const EdgeInsets.all(8),
                                    color: Colors.black.withOpacity(0.6),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          'User: $userName',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        Text(
                                          'Time: ${captureTime ?? "-"}',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 10,
                                          ),
                                        ),
                                        Text(
                                          'Lat: ${latitude?.toStringAsFixed(6) ?? "-"}, Lng: ${longitude?.toStringAsFixed(6) ?? "-"}',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 10,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : Container(
                              width: sizeW,
                              height: sizeH * 0.25,
                              decoration: BoxDecoration(
                                color: BrightGray,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: SilverFoil,
                                  width: 1,
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 75,
                                ),
                                child: Image.asset(
                                  'assets/images/BahayaHeningkanPhoto.png',
                                  fit: BoxFit.contain,
                                ),
                              ),
                            ),
                    ),
                    SizedBox(
                      height: sizeH * 0.025,
                    ),

                    // Button atau Tombol "Submit"
                    GestureDetector(
                      onTap: isLoading ? null : () => submitData(setState),
                      child: Container(
                        width: sizeW,
                        decoration: BoxDecoration(
                          color: isLoading ? Colors.grey : CaribbeanGreen,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 10,
                          ),
                          child: isLoading
                              ? const Center(
                                  child: SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2,
                                    ),
                                  ),
                                )
                              : Text(
                                  "Submit",
                                  textAlign: TextAlign.center,
                                  style: textLargeWhite700,
                                ),
                        ),
                      ),
                    ),
                    SizedBox(
                      height: sizeH * 0.025,
                    ),

                    // Button atau Tombol "Cancel"
                    GestureDetector(
                      onTap: () {
                        Navigator.of(context).pop();
                      },
                      child: Container(
                        width: sizeW,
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
                            "Cancel",
                            textAlign: TextAlign.center,
                            style: textLargeBlack700,
                          ),
                        ),
                      ),
                    ),
                    ],
                  ),
                ),
              );
            },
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
              // Sensor markers - triggered sensor is red and larger, always upright
              MarkerLayer(
                markers: _buildSensorMarkers(),
                rotate: true, // Counter-rotate markers to stay upright
              ),
            ],
          ),

          // Attribution OSM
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

          // Button atau Tombol "Bahaya"
          GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const EmergencyView(),
                ),
              );
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(
                vertical: 50,
                horizontal: 25,
              ),
              child: Container(
                width: sizeW,
                decoration: BoxDecoration(
                  color: MediumVermilion,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: const [
                    BoxShadow(
                      color: SilverFoil,
                      spreadRadius: 2,
                      blurRadius: 10,
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 10,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Image.asset(
                        'assets/images/BahayaWarning.png',
                        height: sizeH * 0.03,
                      ),
                      SizedBox(
                        width: sizeW * 0.025,
                      ),
                      Text(
                        "Bahaya",
                        textAlign: TextAlign.center,
                        style: textExtraLargeWhite700,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Navigasi Bawah
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              height: sizeH * 0.45,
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
                  // Text "Ada Yang Mendekat"
                  Text(
                    "Ada Yang Mendekat",
                    style: textExtraLargeBlackBold,
                  ),
                  SizedBox(
                    height: sizeH * 0.025,
                  ),

                  // Sensor, Emergency, dan Heningkan
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 25,
                    ),
                    child: Column(
                      children: [
                        // Sensor yang trigger - tampilkan info sensor dan waktu
                        Container(
                          width: sizeW,
                          padding: const EdgeInsets.all(15),
                          decoration: BoxDecoration(
                            color: MediumVermilion.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: MediumVermilion, width: 2),
                          ),
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    "Sensor ID:",
                                    style: textMediumBlack,
                                  ),
                                  Text(
                                    "Sensor ${sensorId ?? '-'}",
                                    style: textLargeBlack700,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    "Waktu:",
                                    style: textMediumBlack,
                                  ),
                                  Text(
                                    triggerTime != null 
                                      ? DateFormat('dd MMM yyyy HH:mm:ss').format(triggerTime!)
                                      : DateFormat('dd MMM yyyy HH:mm:ss').format(DateTime.now()),
                                    style: textLargeBlack700,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        SizedBox(
                          height: sizeH * 0.025,
                        ),

                        // Button atau Tombol "Emergency"
                        GestureDetector(
                          onTap: () {
                            showEmergencyDialog(context);
                          },
                          child: Container(
                            width: sizeW,
                            decoration: BoxDecoration(
                              color: MediumVermilion,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: 10,
                              ),
                              child: Text(
                                "Emergency",
                                textAlign: TextAlign.center,
                                style: textLargeWhite700,
                              ),
                            ),
                          ),
                        ),
                        SizedBox(
                          height: sizeH * 0.025,
                        ),

                        // Button atau Tombol "Heningkan"
                        GestureDetector(
                          onTap: () {
                            showHeningkanDialog(context);
                          },
                          child: Container(
                            width: sizeW,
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
                                "Heningkan",
                                textAlign: TextAlign.center,
                                style: textLargeBlack700,
                              ),
                            ),
                          ),
                        ),
                      ],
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
