import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

import '../../../../commons/widgets/loader/loaders.dart';
import '../../../../commons/widgets/network/network_manager.dart';
import '../../../../data/repositories/authentication/authentication_repository.dart';
import '../../../../routes/routes.dart';
import '../../../../utils/constants/image_strings.dart';
import '../../../../utils/popups/full_screen_loader.dart';
import '../../../personalization/controllers/user_controller.dart';

class LoginController extends GetxController {
  // Variables
  final rememberMe = false.obs;
  final hidePassword = true.obs;
  final localStorage = GetStorage();
  final email = TextEditingController();
  final password = TextEditingController();
  GlobalKey<FormState> loginFormKey = GlobalKey<FormState>();

  final userController = UserController.instance;

  @override
  void onInit() {
    // Read from GetStorage safely — if null, use empty string
    email.text = localStorage.read('REMEMBER_ME_MAIL') ?? '';
    password.text = localStorage.read('REMEMBER_ME_PASSWORD') ?? '';
    super.onInit();
  }

  void _showLoginError(Object e) {
    final isUnauthorized = e is ShipperAuthFailureException && e.isUnauthorizedRole;
    final isNotFound = e is ShipperAuthFailureException && e.isAccountNotFound;
    final showSignUp = e is ShipperAuthFailureException && e.shouldSuggestSignUp;

    final title = isUnauthorized
        ? 'Access Restricted'
        : (isNotFound ? 'Account Not Found' : 'Sign In Failed');

    AvailLoaders.errorSnackBar(
      title: title,
      message: e.toString(),
      duration: (isUnauthorized || showSignUp) ? 6 : 4,
      mainButton: showSignUp
          ? TextButton(
              onPressed: () {
                if (Get.isSnackbarOpen) Get.back();
                Get.toNamed(AvailRoutes.signup);
              },
              child: const Text(
                'Sign Up',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
            )
          : null,
    );
  }

  /// Login function with strict Shipper role verification
  Future<void> loginWithEmailAndPassword() async {
    try {
      // Start Loading
      AvailFullScreenLoader.openLoadingDialog(
        'Logging you in...',
        AvailImages.loadingAnimation,
      );

      // Check internet connectivity
      final isConnected = await NetworkManager.instance.isConnected();
      if (!isConnected) {
        AvailFullScreenLoader.stopLoading();
        return;
      }

      // Form validation
      if (!loginFormKey.currentState!.validate()) {
        AvailFullScreenLoader.stopLoading();
        return;
      }

      // Save Remember Me if enabled
      if (rememberMe.value) {
        localStorage.write('REMEMBER_ME_MAIL', email.text.trim());
        localStorage.write('REMEMBER_ME_PASSWORD', password.text.trim());
      }

      // Login user using email and password (validates Shipper role inside repository)
      await AuthenticationRepository.instance.loginWithEmailAndPassword(
        email.text.trim(),
        password.text.trim(),
      );

      // Remove loader
      AvailFullScreenLoader.stopLoading();

      // Redirect
      await AuthenticationRepository.instance.onLoginSuccess();
      await AuthenticationRepository.instance.screenRedirect();
    } catch (e) {
      // Remove loader
      AvailFullScreenLoader.stopLoading();
      _showLoginError(e);
    }
  }

  /// Google Authentication SignIn with strict Shipper role verification
  Future<void> googleSignIn() async {
    try {
      // Start Loading
      AvailFullScreenLoader.openLoadingDialog(
        'Logging you in...',
        AvailImages.loadingAnimation,
      );

      // Check internet connectivity
      final isConnected = await NetworkManager.instance.isConnected();
      if (!isConnected) {
        AvailFullScreenLoader.stopLoading();
        return;
      }

      // Google Authentication (blocks Driver/Admin accounts before saving any record)
      final userCredentials = await AuthenticationRepository.instance.signInWithGoogle();

      if (userCredentials == null) {
        AvailFullScreenLoader.stopLoading();
        return;
      }

      // Save user records (creates shipper profile only if new user)
      await userController.saveUserRecord(userCredentials);

      // Trigger Data Migration
      await AuthenticationRepository.instance.onLoginSuccess();

      // Remove loader
      AvailFullScreenLoader.stopLoading();

      // Redirect User
      await AuthenticationRepository.instance.screenRedirect();
    } catch (e) {
      // Remove loader
      AvailFullScreenLoader.stopLoading();
      _showLoginError(e);
    }
  }
}
