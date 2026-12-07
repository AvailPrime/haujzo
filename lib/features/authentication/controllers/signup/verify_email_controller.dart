import 'dart:async';


import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';

import '../../../../commons/widgets/loader/loaders.dart';
import '../../../../commons/widgets/success_screen/success_screen.dart';
import '../../../../data/repositories/authentication/authentication_repository.dart';
import '../../../../utils/constants/image_strings.dart';
import '../../../../utils/constants/text_strings.dart';
import '../../../../routes/routes.dart';

class VerifyEmailController extends GetxController {
  static VerifyEmailController get instance => Get.find();

  Timer? _autoRedirectTimer;

  /// Send Email Whenever the verify email screen appears and set timer to auto redirect
  @override
  void onInit() {
    sendEmailVerification();
    setTimerForAutoRedirect();
    super.onInit();
  }

  @override
  void onClose() {
    _autoRedirectTimer?.cancel();
    _autoRedirectTimer = null;
    super.onClose();
  }

  /// Send verification link
  Future<void> sendEmailVerification() async {
    try {
      await AuthenticationRepository.instance.sendEmailVerification();
      AvailLoaders.successSnackBar(
          title: 'Success!',
          message: 'Email verification sent. Check your inbox and verify.');
    } catch (e) {
      AvailLoaders.errorSnackBar(title: 'Error!', message: e.toString());
    }
  }

  /// Timer to automatically redirect once email is verified
  void setTimerForAutoRedirect() {
    _autoRedirectTimer?.cancel();
    _autoRedirectTimer = Timer.periodic(
      const Duration(seconds: 5),
      (timer) async {
        try {
          final currentUser = FirebaseAuth.instance.currentUser;
          if (currentUser == null) {
            timer.cancel();
            return;
          }
          await currentUser.reload();
          final refreshedUser = FirebaseAuth.instance.currentUser;
          if (refreshedUser?.emailVerified ?? false) {
            timer.cancel();
            Get.off(
              () => SuccessScreen(
                image: AvailImages.successIllustration,
                title: AvailTexts.yourAccountCreatedTitle,
                subTitle: AvailTexts.yourAccountCreatedSubtitle,
                onPressed: () =>
                    AuthenticationRepository.instance.screenRedirect(),
              ),
              routeName: AvailRoutes.signupSuccess,
            );
          }
        } catch (_) {}
      },
    );
  }

  /// Manually check if Email Verified
  Future<void> checkEmailVerificationStatus() async {
    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null) {
        AuthenticationRepository.instance.screenRedirect();
        return;
      }
      await currentUser.reload();
      final refreshedUser = FirebaseAuth.instance.currentUser;
      if (refreshedUser != null && refreshedUser.emailVerified) {
        _autoRedirectTimer?.cancel();
        Get.off(
          () => SuccessScreen(
            image: AvailImages.successIllustration,
            title: AvailTexts.yourAccountCreatedTitle,
            subTitle: AvailTexts.yourAccountCreatedSubtitle,
            onPressed: () =>
                AuthenticationRepository.instance.screenRedirect(),
          ),
          routeName: AvailRoutes.signupSuccess,
        );
      } else {
        AvailLoaders.warningSnackBar(
          title: 'Email Not Verified Yet',
          message:
              'Please click the verification link in your email inbox (check Spam/Junk too), then tap Continue again.',
        );
      }
    } catch (e) {
      AvailLoaders.errorSnackBar(
        title: 'Verification Check Failed',
        message: 'Could not verify email status right now. Please try again.',
      );
    }
  }
}
