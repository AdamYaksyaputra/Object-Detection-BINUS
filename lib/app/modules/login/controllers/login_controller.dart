import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:object_detection_app/app/routes/app_pages.dart';
import '../../../data/providers/api.dart';

class LoginController extends GetxController {
  var isLoading = false.obs;
  var errorMessage = ''.obs;

  Future<void> loginUser(String email, String password) async {
    try {
      isLoading.value = true;
      var response = await ApiService().loginUser(email, password);
      if (response['token'] != null) {
        // Register FCM device token setelah login berhasil
        final storage = GetStorage();
        final fcmToken = storage.read('fcm_token');
        if (fcmToken != null) {
          await ApiService().registerDeviceToken(fcmToken);
        }
        
        // Pindah ke halaman Home
        Get.offAllNamed(Routes.HOME);
      } else {
        // Jika Terjadi Kesalahan, Tampilkan Pesan Error
        errorMessage.value = "Email atau Password Salah";
      }
    } catch (e) {
      debugPrint('Login Error Detail: $e');
      debugPrint('Error Type: ${e.runtimeType}');
      errorMessage.value = "Login Error: $e";
    } finally {
      isLoading.value = false;
    }
  }
}
