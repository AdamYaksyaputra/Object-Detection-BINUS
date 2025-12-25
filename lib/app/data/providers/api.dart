import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:get_storage/get_storage.dart';

class ApiService {
  // URL API Object Detection
  // final baseUrl = 'https://api-objectdetection.qweersq.my.id';
  final baseUrl = 'http://192.168.1.29:3002';

  // Sistem Login atau Masuk
  Future<Map<String, dynamic>> loginUser(String email, String password) async {
    // URL Login Investor
    var url = '$baseUrl/api/mobile/login';

    // Permintaan HTTP POST ke URL
    var response = await http.post(
      Uri.parse(url),
      headers: <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
      body: jsonEncode(
        {
          'email': email,
          'password': password,
        },
      ),
    );

    // ignore: unnecessary_null_comparison
    if (response != null) {
      var jsonResponse = jsonDecode(response.body);
      if (jsonResponse['token'] != null) {
        // Jika Berhasil Login, Maka Simpan Token dan User Info di GetStorage
        var token = jsonResponse['token'];
        GetStorage storage = GetStorage();
        await storage.write('token', token);
        
        // Simpan user info untuk ditampilkan di foto
        if (jsonResponse['user'] != null) {
          await storage.write('user_name', jsonResponse['user']['name']);
          await storage.write('user_email', jsonResponse['user']['email']);
          await storage.write('user_id', jsonResponse['user']['id']);
          await storage.write('branch_id', jsonResponse['user']['branch_id']);
        }
      }
      return jsonResponse;
    } else {
      return {'message': 'Server error'};
    }
  }

  // Register device token ke server
  Future<bool> registerDeviceToken(String deviceToken) async {
    try {
      GetStorage storage = GetStorage();
      String? authToken = storage.read('token');

      if (authToken == null) {
        debugPrint('No auth token found');
        return false;
      }

      var url = '$baseUrl/api/device-token';
      var response = await http.post(
        Uri.parse(url),
        headers: <String, String>{
          'Content-Type': 'application/json; charset=UTF-8',
          'Authorization': 'Bearer $authToken',
        },
        body: jsonEncode({
          'device_token': deviceToken,
          'device_type': 'android',
        }),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        debugPrint('Device token registered successfully');
        return true;
      } else {
        debugPrint('Failed to register device token: ${response.body}');
        return false;
      }
    } catch (e) {
      debugPrint('Error registering device token: $e');
      return false;
    }
  }

  // Create history (Heningkan submission)
  Future<Map<String, dynamic>> createHistory({
    required int sensorId,
    required String description,
    required bool isEmergency,
    File? photo,
  }) async {
    try {
      GetStorage storage = GetStorage();
      String? authToken = storage.read('token');
      
      // Read as dynamic and convert to int
      var userIdRaw = storage.read('user_id');
      var branchIdRaw = storage.read('branch_id');
      
      int? userId = userIdRaw is int ? userIdRaw : int.tryParse(userIdRaw?.toString() ?? '');
      int? branchId = branchIdRaw is int ? branchIdRaw : int.tryParse(branchIdRaw?.toString() ?? '');

      debugPrint('Auth token: $authToken');
      debugPrint('User ID: $userId (raw: $userIdRaw)');
      debugPrint('Branch ID: $branchId (raw: $branchIdRaw)');

      if (authToken == null || userId == null || branchId == null) {
        return {'success': false, 'message': 'User not logged in (token: ${authToken != null}, userId: $userId, branchId: $branchId)'};
      }

      var url = '$baseUrl/api/history';
      var request = http.MultipartRequest('POST', Uri.parse(url));
      
      // Add headers
      request.headers['Authorization'] = 'Bearer $authToken';
      
      // Add fields
      request.fields['sensor_id'] = sensorId.toString();
      request.fields['user_id'] = userId.toString();
      request.fields['branch_id'] = branchId.toString();
      request.fields['description'] = description;
      request.fields['date'] = DateTime.now().toIso8601String();
      request.fields['isEmergency'] = isEmergency ? '1' : '0';

      // Add photo if available
      if (photo != null) {
        var photoFile = await http.MultipartFile.fromPath(
          'photo_url',
          photo.path,
        );
        request.files.add(photoFile);
      }

      var streamedResponse = await request.send();
      var response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200 || response.statusCode == 201) {
        debugPrint('History created successfully');
        return {'success': true, 'data': jsonDecode(response.body)};
      } else {
        debugPrint('Failed to create history: ${response.body}');
        return {'success': false, 'message': 'Failed to save data'};
      }
    } catch (e) {
      debugPrint('Error creating history: $e');
      return {'success': false, 'message': e.toString()};
    }
  }

  // Get sensors by branch ID
  Future<List<dynamic>> getSensorsByBranch() async {
    try {
      GetStorage storage = GetStorage();
      String? authToken = storage.read('token');
      var branchIdRaw = storage.read('branch_id');
      int? branchId = branchIdRaw is int ? branchIdRaw : int.tryParse(branchIdRaw?.toString() ?? '');

      if (authToken == null || branchId == null) {
        debugPrint('No auth token or branch_id found');
        return [];
      }

      var url = '$baseUrl/api/sensors/branch/$branchId';
      var response = await http.get(
        Uri.parse(url),
        headers: <String, String>{
          'Authorization': 'Bearer $authToken',
        },
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as List<dynamic>;
      } else {
        debugPrint('Failed to get sensors: ${response.body}');
        return [];
      }
    } catch (e) {
      debugPrint('Error getting sensors: $e');
      return [];
    }
  }

  // Update existing history (called after sensor trigger)
  Future<Map<String, dynamic>> updateHistory({
    required int historyId,
    required String description,
    required bool isEmergency,
    List<File>? photos, // Changed to List for multiple photos (max 5)
  }) async {
    try {
      GetStorage storage = GetStorage();
      String? authToken = storage.read('token');
      var userIdRaw = storage.read('user_id');
      int? userId = userIdRaw is int ? userIdRaw : int.tryParse(userIdRaw?.toString() ?? '');

      if (authToken == null || userId == null) {
        return {'success': false, 'message': 'User not logged in'};
      }

      var url = '$baseUrl/api/history/$historyId';
      var request = http.MultipartRequest('PUT', Uri.parse(url));
      
      // Add headers
      request.headers['Authorization'] = 'Bearer $authToken';
      
      // Add fields
      request.fields['user_id'] = userId.toString();
      request.fields['description'] = description;
      request.fields['isEmergency'] = isEmergency ? '1' : '0';
      request.fields['status'] = '0'; // Mark as completed/resolved

      // Add multiple photos if available (max 5)
      if (photos != null && photos.isNotEmpty) {
        for (int i = 0; i < photos.length && i < 5; i++) {
          var photoFile = await http.MultipartFile.fromPath(
            'photos', // Using 'photos' for multer.array
            photos[i].path,
          );
          request.files.add(photoFile);
        }
      }

      var streamedResponse = await request.send();
      var response = await http.Response.fromStream(streamedResponse);

      debugPrint('Update history response: ${response.body}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        debugPrint('History updated successfully');
        return {'success': true, 'data': jsonDecode(response.body)};
      } else {
        debugPrint('Failed to update history: ${response.body}');
        return {'success': false, 'message': 'Failed to update data'};
      }
    } catch (e) {
      debugPrint('Error updating history: $e');
      return {'success': false, 'message': e.toString()};
    }
  }

  // Send emergency alert - updates history and notifies other users
  Future<Map<String, dynamic>> sendEmergencyAlert({int? historyId}) async {
    try {
      GetStorage storage = GetStorage();
      String? authToken = storage.read('token');

      if (authToken == null) {
        return {'success': false, 'message': 'User not logged in'};
      }

      var url = '$baseUrl/api/history/emergency-alert';
      var response = await http.post(
        Uri.parse(url),
        headers: <String, String>{
          'Content-Type': 'application/json; charset=UTF-8',
          'Authorization': 'Bearer $authToken',
        },
        body: jsonEncode({
          'history_id': historyId,
        }),
      );

      debugPrint('Emergency alert response: ${response.body}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        return {'success': true, 'data': jsonDecode(response.body)};
      } else {
        return {'success': false, 'message': 'Failed to send emergency alert'};
      }
    } catch (e) {
      debugPrint('Error sending emergency alert: $e');
      return {'success': false, 'message': e.toString()};
    }
  }
}
