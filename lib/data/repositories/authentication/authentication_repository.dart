import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:google_sign_in/google_sign_in.dart' as g_auth;
import '../../../commons/widgets/loader/loaders.dart';
import '../../../commons/widgets/splash/splash_screen.dart';

import '../../../features/personalization/controllers/address_controller.dart';
import '../../../features/personalization/controllers/user_controller.dart';
import '../../../navigation_menu.dart';
import '../../../utils/exceptions/firebase_auth_exception.dart';
import '../../../utils/exceptions/firebase_exception.dart';
import '../../../utils/exceptions/platform_exception.dart';

import '../../../routes/routes.dart';

class ShipperAuthFailureException implements Exception {
  final String code;
  final String message;

  const ShipperAuthFailureException(this.code, this.message);

  bool get isAccountNotFound =>
      code == 'user-not-found' ||
      code == 'invalid-credential' ||
      code == 'invalid-login-credentials' ||
      code == 'account-deleted';

  bool get isUnauthorizedRole =>
      code == 'unauthorized-role' ||
      code == 'unauthorized-driver' ||
      code == 'unauthorized-admin';

  bool get shouldSuggestSignUp =>
      isAccountNotFound || code == 'unauthorized-role' || code == 'unauthorized-driver';

  @override
  String toString() => message;
}

class AuthenticationRepository extends GetxController {
  static AuthenticationRepository get instance => Get.find();

  static const Set<String> allowedShipperRoles = {
    'shipper',
    'business_shipper',
    'user',
    'client',
    'owner',
    'agent',
  };

  static const Set<String> driverRoles = {
    'driver',
    'business_driver',
    'company_driver',
  };

  static const Set<String> adminRoles = {
    'admin',
    'administrator',
    'superadmin',
    'super_admin',
    'finance',
    'support',
    'customer_service',
    'operations',
    'fleet_manager',
    'marketing',
    'staff_admin',
  };

  static const Set<String> blockedStatuses = {
    'suspended',
    'blocked',
    'disabled',
  };

  final deviceStorage = GetStorage();
  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;
  final g_auth.GoogleSignIn _googleSignIn = g_auth.GoogleSignIn(
    clientId: kIsWeb
        ? '674897217546-29ovlhe4snqhllt8t8qccgh6e6clfpbn.apps.googleusercontent.com'
        : null,
    serverClientId: kIsWeb
        ? null
        : '674897217546-29ovlhe4snqhllt8t8qccgh6e6clfpbn.apps.googleusercontent.com',
  );

  User? get authUser => _auth.currentUser;

  @override
  void onReady() {
    AvailSplashHelper.removeSplash();
    screenRedirect();
  }

  /// Normalizes a route or URL path by removing query parameters, fragments,
  /// and trailing slashes (while preserving root '/').
  String _normalizeRoutePath(String rawPath) {
    final withoutQuery = rawPath.split('?').first.split('#').first.trim();
    if (withoutQuery.isEmpty || withoutQuery == '/') {
      return AvailRoutes.navigationMenu;
    }
    var normalized = withoutQuery.startsWith('/') ? withoutQuery : '/$withoutQuery';
    while (normalized.length > 1 && normalized.endsWith('/')) {
      normalized = normalized.substring(0, normalized.length - 1);
    }
    return normalized;
  }

  /// Validates that a signed-in Firebase Auth user is strictly an authorized Shipper account.
  /// Blocks Drivers, Corporate Fleet Carriers, Company Roster Drivers, Admins, and deleted/suspended accounts.
  Future<void> validateShipperAccountAccess(
    User user, {
    bool allowOfflineBypass = false,
    bool allowNewGoogleUser = false,
  }) async {
    final normalizedEmail = (user.email ?? '').trim().toLowerCase();
    if (user.uid.startsWith('fleet_') ||
        (normalizedEmail.startsWith('driver_') && normalizedEmail.endsWith('@truckbooking.com'))) {
      throw const ShipperAuthFailureException(
        'unauthorized-driver',
        'Company driver accounts cannot sign in to the Haujzo Shipper app. Please use the Haujzo Pro Driver app.',
      );
    }

    DocumentSnapshot<Map<String, dynamic>>? userDoc;
    DocumentSnapshot<Map<String, dynamic>>? driverDoc;

    try {
      final results = await Future.wait([
        _db.collection('Users').doc(user.uid).get(),
        _db.collection('drivers').doc(user.uid).get(),
      ]);
      userDoc = results[0];
      driverDoc = results[1];
    } on FirebaseException catch (e) {
      if (allowOfflineBypass && (e.code == 'unavailable' || e.code == 'deadline-exceeded')) {
        return;
      }
      if (e.code == 'unavailable' || e.code == 'deadline-exceeded') {
        throw const ShipperAuthFailureException(
          'network-request-failed',
          'Unable to verify your account right now. Please check your internet connection and try again.',
        );
      }
      rethrow;
    }

    final userData = userDoc.exists ? userDoc.data() : null;
    final driverData = driverDoc.exists ? driverDoc.data() : null;

    final userRole = (userData?['role'] ?? '').toString().trim().toLowerCase();
    final driverRole = (driverData?['role'] ?? '').toString().trim().toLowerCase();
    final adminType = (userData?['adminType'] ?? '').toString().trim();

    // 1. Always block Admin accounts from signing into the Shipper app
    if (userData?['isSuperAdmin'] == true ||
        adminType.isNotEmpty ||
        adminRoles.contains(userRole) ||
        adminRoles.contains(driverRole)) {
      throw const ShipperAuthFailureException(
        'unauthorized-admin',
        'Admin accounts cannot sign in to the Haujzo Shipper app. Please use the Haujzo Admin Portal.',
      );
    }

    // 2. Always block Driver / Corporate Fleet Carrier accounts from signing into the Shipper app
    if (driverRoles.contains(userRole) ||
        driverRoles.contains(driverRole) ||
        (driverData != null && !allowedShipperRoles.contains(userRole))) {
      throw const ShipperAuthFailureException(
        'unauthorized-driver',
        'This account is registered as a Driver or Corporate Fleet Carrier. Please sign in on the Haujzo Pro Driver app, or create a separate Shipper account.',
      );
    }

    // 3. Validate Users/{uid} record if it exists
    if (userData != null) {
      if (userData['deletionRequested'] == true) {
        throw const ShipperAuthFailureException(
          'account-deleted',
          'This account has been deleted. Please create a new account to continue.',
        );
      }

      final status = (userData['status'] ?? '').toString().trim().toLowerCase();
      if (blockedStatuses.contains(status)) {
        throw const ShipperAuthFailureException(
          'user-disabled',
          'Your shipper account has been suspended. Please contact Haujzo support for assistance.',
        );
      }

      if (userRole.isEmpty || allowedShipperRoles.contains(userRole)) {
        return;
      }

      throw const ShipperAuthFailureException(
        'unauthorized-role',
        'This account is not authorized for the Haujzo Shipper app. Please sign in with a Shipper account or create one.',
      );
    }

    // 4. First-time Google Sign-In user with no existing profile anywhere -> allow record creation
    if (allowNewGoogleUser) {
      return;
    }

    throw const ShipperAuthFailureException(
      'unauthorized-role',
      'No Shipper profile was found for this account. Please create a new Shipper account to continue.',
    );
  }

  Future<void> _forceUnauthorizedSignOut(String reason) async {
    try {
      await _googleSignIn.signOut();
    } catch (_) {}
    try {
      if (_auth.currentUser != null) {
        await _auth.signOut();
      }
    } catch (_) {}

    if (Get.isRegistered<UserController>()) {
      UserController.instance.clearUserSession();
    }
    if (Get.isRegistered<NavigationController>()) {
      NavigationController.instance.selectedIndex.value = 0;
    }

    if (_normalizeRoutePath(Get.currentRoute) != AvailRoutes.signIn) {
      Get.offAllNamed(AvailRoutes.signIn);
    }
    AvailLoaders.errorSnackBar(
      title: 'Access Restricted',
      message: reason,
      duration: 6,
    );
  }

  Future<void> screenRedirect() async {
    final user = _auth.currentUser;

    // Enforce strict shipper role check on any persisted session before allowing access
    if (user != null) {
      try {
        await validateShipperAccountAccess(user, allowOfflineBypass: true);
      } on ShipperAuthFailureException catch (e) {
        await _forceUnauthorizedSignOut(e.message);
        return;
      } catch (_) {}
    }

    if (kIsWeb) {
      // On Flutter Web, keep every defined page and sub-page directly accessible
      // at its own URL without client-side redirects to /sign-in so visitors
      // and search engine crawlers (Googlebot) can load and index them cleanly.
      final rawCurrent =
          Get.currentRoute.isNotEmpty ? Get.currentRoute : Uri.base.path;
      final current = _normalizeRoutePath(rawCurrent);

      const webBrowseableRoutes = {
        AvailRoutes.navigationMenu,
        AvailRoutes.home,
        AvailRoutes.myBookings,
        AvailRoutes.truckDetails,
        AvailRoutes.userPaymentMethods,
        AvailRoutes.userAddress,
        AvailRoutes.notifications,
        AvailRoutes.settings,
        AvailRoutes.jobDispatch,
        AvailRoutes.termsOfService,
        AvailRoutes.privacyPolicy,
        AvailRoutes.aboutUs,
        AvailRoutes.helpSupport,
        AvailRoutes.signIn,
        AvailRoutes.signup,
        AvailRoutes.forgotPassword,
        AvailRoutes.resetPassword,
        AvailRoutes.onBoarding,
        AvailRoutes.noNetwork,
      };

      if (user == null && webBrowseableRoutes.contains(current)) {
        return;
      }

      const authRoutes = {
        AvailRoutes.signIn,
        AvailRoutes.signup,
        AvailRoutes.forgotPassword,
        AvailRoutes.resetPassword,
        AvailRoutes.onBoarding,
      };

      if (user != null && user.emailVerified && !authRoutes.contains(current)) {
        return;
      }
    }

    if (user != null) {
      if (user.emailVerified) {
        if (_normalizeRoutePath(Get.currentRoute) != AvailRoutes.navigationMenu) {
          Get.offAllNamed(AvailRoutes.navigationMenu);
        }
      } else {
        if (_normalizeRoutePath(Get.currentRoute) != AvailRoutes.verifyEmail) {
          Get.offAllNamed(AvailRoutes.verifyEmail, arguments: user.email);
        }
      }
    } else {
      if (_normalizeRoutePath(Get.currentRoute) != AvailRoutes.signIn) {
        Get.offAllNamed(AvailRoutes.signIn);
      }
    }
  }

  Future<UserCredential> loginWithEmailAndPassword(String email, String password) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(email: email, password: password);
      final signedInUser = credential.user;
      if (signedInUser != null) {
        try {
          await validateShipperAccountAccess(signedInUser, allowOfflineBypass: false);
        } catch (_) {
          try {
            await _auth.signOut();
          } catch (_) {}
          rethrow;
        }
      }
      return credential;
    } on ShipperAuthFailureException {
      rethrow;
    } on FirebaseAuthException catch (e) {
      throw ShipperAuthFailureException(
        e.code.toLowerCase(),
        AvailFirebaseAuthException(e.code).message,
      );
    } on FirebaseException catch (e) {
      throw AvailFirebaseException(e.code).message;
    } on PlatformException catch (e) {
      throw AvailPlatformException(e.code).message;
    } catch (e) {
      throw 'Something went wrong. Please try again.';
    }
  }

  Future<UserCredential> registerWithEmailAndPassword(String email, String password) async {
    try {
      return await _auth.createUserWithEmailAndPassword(email: email, password: password);
    } on FirebaseAuthException catch (e) {
      throw AvailFirebaseAuthException(e.code).message;
    } on FirebaseException catch (e) {
      throw AvailFirebaseException(e.code).message;
    } catch (e) {
      throw 'Something went wrong. Please try again';
    }
  }

  Future<void> sendEmailVerification() async {
    try {
      await _auth.currentUser?.sendEmailVerification();
    } on FirebaseAuthException catch (e) {
      throw AvailFirebaseAuthException(e.code).message;
    } catch (e) {
      throw 'Something went wrong. Please try again';
    }
  }

  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (e) {
      throw AvailFirebaseAuthException(e.code).message;
    } catch (e) {
      throw 'Something went wrong. Please try again';
    }
  }

  Future<UserCredential?> signInWithGoogle() async {
    try {
      final g_auth.GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) return null;

      final g_auth.GoogleSignInAuthentication googleAuth = await googleUser.authentication;
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final userCredential = await _auth.signInWithCredential(credential);
      final signedInUser = userCredential.user;
      if (signedInUser != null) {
        try {
          await validateShipperAccountAccess(
            signedInUser,
            allowOfflineBypass: false,
            allowNewGoogleUser: true,
          );
        } catch (_) {
          try {
            await _googleSignIn.signOut();
          } catch (_) {}
          try {
            await _auth.signOut();
          } catch (_) {}
          rethrow;
        }
      }
      return userCredential;
    } on ShipperAuthFailureException {
      rethrow;
    } on FirebaseAuthException catch (e) {
      throw ShipperAuthFailureException(
        e.code.toLowerCase(),
        AvailFirebaseAuthException(e.code).message,
      );
    } catch (e) {
      throw 'Unable to complete Google Sign-In right now. Please try again.';
    }
  }

  Future<void> reAuthenticateWithEmailAndPassword(String email, String password) async {
    try {
      AuthCredential credential = EmailAuthProvider.credential(email: email, password: password);
      await _auth.currentUser?.reauthenticateWithCredential(credential);
    } catch (e) {
      throw 'Re-authentication failed';
    }
  }

  Future<void> deleteAccount() async {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) {
        throw 'No signed-in account found.';
      }

      final uid = currentUser.uid;
      final email = currentUser.email ?? '';
      final db = FirebaseFirestore.instance;

      // 1. Archive/scrub personal fields in Users/{uid} while auth token is still valid
      //    (permitted by isValidSelfAccountDeletionArchive() in firestore.rules)
      try {
        await db.collection('Users').doc(uid).update({
          'status': 'offline',
          'isOnline': false,
          'deletionRequested': true,
          'deletionRequestedAt': FieldValue.serverTimestamp(),
          'currentLocation': null,
          'fcmToken': '',
          'deviceToken': '',
          'profilePicture': '',
          'ProfilePicture': '',
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } catch (e) {
        debugPrint('Users/$uid archive scrub skipped: $e');
      }

      // 2. Log compliance deletion record (permitted by isValidAccountDeletionRequest)
      try {
        await db.collection('account_deletion_requests').add({
          'userId': uid,
          'email': email,
          'reason': 'User initiated permanent account deletion in-app',
          'status': 'completed',
          'platform': 'Haujzo Shipper',
          'requestedAt': FieldValue.serverTimestamp(),
        });
      } catch (e) {
        debugPrint('account_deletion_requests log skipped: $e');
      }

      // 3. Permanently delete Firebase Auth credentials
      await currentUser.delete();

      try {
        await _googleSignIn.signOut();
      } catch (_) {}

      if (Get.isRegistered<UserController>()) {
        UserController.instance.clearUserSession();
      }
      if (Get.isRegistered<NavigationController>()) {
        NavigationController.instance.selectedIndex.value = 0;
      }
    } on FirebaseAuthException catch (e) {
      throw AvailFirebaseAuthException(e.code).message;
    } on FirebaseException catch (e) {
      throw AvailFirebaseException(e.code).message;
    } on PlatformException catch (e) {
      throw AvailPlatformException(e.code).message;
    } catch (e) {
      if (e is String) rethrow;
      throw 'Delete account failed. Please try again.';
    }
  }

  Future<void> onLoginSuccess() async {
    if (Get.isRegistered<UserController>()) {
      await UserController.instance.refreshUserSession();
    }
    if (Get.isRegistered<AddressController>()) {
      await AddressController.instance.loadUserAddresses();
    }
    if (Get.isRegistered<NavigationController>()) {
      NavigationController.instance.selectedIndex.value = 0;
    }
  }

  Future<void> logout() async {
    try {
      try {
        await _googleSignIn.signOut();
      } catch (e) {
        debugPrint('GoogleSignIn signOut skipped: $e');
      }

      await _auth.signOut();

      if (Get.isRegistered<UserController>()) {
        UserController.instance.clearUserSession();
      }
      if (Get.isRegistered<NavigationController>()) {
        NavigationController.instance.selectedIndex.value = 0;
      }

      Get.offAllNamed(AvailRoutes.signIn);
    } on FirebaseAuthException catch (e) {
      throw AvailFirebaseAuthException(e.code).message;
    } on FirebaseException catch (e) {
      throw AvailFirebaseException(e.code).message;
    } on PlatformException catch (e) {
      throw AvailPlatformException(e.code).message;
    } catch (e) {
      throw 'Logout failed. Please try again.';
    }
  }
}
