import 'dart:async';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

import '../../../commons/widgets/loader/loaders.dart';
import '../../../commons/widgets/network/network_manager.dart';
import '../../../data/repositories/user/app_user_repository.dart';
import '../../../data/services/didit_verification_service.dart';
import '../../../utils/constants/image_strings.dart';
import '../../../utils/popups/full_screen_loader.dart';
import 'package:truck_booking/features/shop/models/user_account_model.dart';
import '../screens/verification/didit_webview_screen.dart';
import 'user_controller.dart';

class VerificationController extends GetxController {
  static VerificationController get instance => Get.find();

  final diditService = Get.put(DiditVerificationService());
  final userRepository = AppUserRepository.instance;

  Rx<UserAccountModel> userModel = UserAccountModel.empty().obs;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _userStreamSubscription;

  // Legacy file fields maintained for backward compatibility
  Rx<File?> frontIdFile = Rx<File?>(null);
  Rx<File?> backIdFile = Rx<File?>(null);
  Rx<File?> selfieFile = Rx<File?>(null);
  Rx<File?> proofOfAddressFile = Rx<File?>(null);

  final companyNameSearch = TextEditingController();
  final registrationNumberInput = TextEditingController();

  final isLoading = false.obs;
  final isStartingVerification = false.obs;
  String? activeVendorSession;
  String? activeSessionId;

  @override
  void onInit() {
    super.onInit();
    if (Get.isRegistered<UserController>()) {
      userModel.value = UserController.instance.user.value;
    }
    loadCurrentUser();
    _startRealtimeUserStream();
  }

  @override
  void onClose() {
    _userStreamSubscription?.cancel();
    companyNameSearch.dispose();
    registrationNumberInput.dispose();
    super.onClose();
  }

  /// Real-time Firestore Stream Listener for immediate UI update upon approval
  void _startRealtimeUserStream() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null && uid.isNotEmpty) {
      _userStreamSubscription?.cancel();
      _userStreamSubscription = FirebaseFirestore.instance
          .collection('Users')
          .doc(uid)
          .snapshots()
          .listen(
        (snapshot) {
          if (snapshot.exists && snapshot.data() != null) {
            final updatedUser = UserAccountModel.fromSnapshot(snapshot);
            userModel.value = updatedUser;
            userModel.refresh();

            // Sync with UserController if active
            if (Get.isRegistered<UserController>()) {
              final userCtrl = UserController.instance;
              userCtrl.user.value = updatedUser;
              userCtrl.user.refresh();
            }

            debugPrint(
              '[DIDIT REALTIME STREAM UPDATE] VerificationStatus: ${updatedUser.verificationStatus} | DiditStatus: ${updatedUser.diditStatus} | DiditVerified: ${updatedUser.diditVerified} | AdminApproval: ${updatedUser.adminApprovalStatus}',
            );
          }
        },
        onError: (e, stackTrace) {
          debugPrint('[DIDIT FIRESTORE STREAM ERROR] $e\n$stackTrace');
        },
      );
    }
  }

  Future<void> loadCurrentUser() async {
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid != null) {
        final user = await userRepository.fetchUserRecord(uid);
        userModel.value = user;
        userModel.refresh();
        if (Get.isRegistered<UserController>()) {
          UserController.instance.user.value = user;
          UserController.instance.user.refresh();
        }
        debugPrint(
          '[DIDIT LOAD USER RECORD SUCCESS] UID: $uid | Status: ${user.verificationStatus} / ${user.diditStatus} | AdminApproval: ${user.adminApprovalStatus}',
        );
      }
    } catch (e, stackTrace) {
      debugPrint('[DIDIT LOAD USER ERROR] $e\n$stackTrace');
    }
  }

  /// Start or resume Didit Real-Time Automated Verification Portal (KYC or KYB)
  /// via the secure server-side `createDiditSession` Cloud Function.
  Future<void> startDiditVerification({bool? isKyb}) async {
    if (isStartingVerification.value || isLoading.value) {
      debugPrint('[DIDIT START IGNORED] Verification initiation already in progress');
      return;
    }
    isStartingVerification.value = true;
    try {
      final isConnected = await NetworkManager.instance.isConnected();
      if (!isConnected) {
        debugPrint('[DIDIT START ERROR] Network not connected');
        AvailLoaders.warningSnackBar(
          title: 'No Internet',
          message: 'Please check your connection and try again.',
        );
        return;
      }

      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null || uid.isEmpty) {
        debugPrint('[DIDIT START ERROR] User ID is null or empty');
        AvailLoaders.errorSnackBar(title: 'Error', message: 'User account not found.');
        return;
      }

      final user = userModel.value;
      final bool runKyb = isKyb ?? (user.accountType == 'business');

      AvailFullScreenLoader.openLoadingDialog(
        'Initiating Didit ${runKyb ? "Business (KYB)" : "Individual (KYC)"} Verification...',
        AvailImages.loadingAnimation,
      );

      final sessionData = await diditService.createVerificationSession(isKyb: runKyb);
      final String selectedUrl = (sessionData['url'] ?? '').toString().trim();
      final String vendorSessionUid = (sessionData['vendorData'] ?? '').toString().trim();
      final String? actualSessionId = sessionData['actualSessionId'] != null &&
              sessionData['actualSessionId'].toString().trim().isNotEmpty
          ? sessionData['actualSessionId'].toString().trim()
          : (sessionData['sessionId'] != null &&
                  sessionData['sessionId'].toString().trim().contains('-')
              ? sessionData['sessionId'].toString().trim()
              : null);

      activeVendorSession = vendorSessionUid.isNotEmpty ? vendorSessionUid : null;
      activeSessionId = actualSessionId;

      if (selectedUrl.isEmpty) {
        AvailFullScreenLoader.stopLoading();
        AvailLoaders.errorSnackBar(
          title: 'Verification Unavailable',
          message: 'Unable to launch the verification session right now. Please try again shortly.',
        );
        return;
      }

      debugPrint(
        '[DIDIT START VERIFICATION] Type: ${runKyb ? "KYB" : "KYC"} | UID: $uid | VendorSession: $vendorSessionUid | SessionID: $actualSessionId | URL: $selectedUrl',
      );

      await loadCurrentUser();
      AvailFullScreenLoader.stopLoading();

      // Launch in WebView
      debugPrint('[DIDIT LAUNCHING IN-APP WEBVIEW] URL: $selectedUrl');
      await Get.to(
        () => DiditWebViewScreen(
          url: selectedUrl,
          title: runKyb ? 'Didit Business (KYB) Verification' : 'Didit Identity (KYC) Verification',
          isKyb: runKyb,
          vendorSessionId: vendorSessionUid.isNotEmpty ? vendorSessionUid : null,
        ),
        routeName: '/didit-verification-session',
      );

      debugPrint('[DIDIT RETURNED FROM WEBVIEW] Auto-syncing status for UID: $uid');
      await syncDiditVerificationStatus(
        isKyb: runKyb,
        expectedVendorSession: vendorSessionUid.isNotEmpty ? vendorSessionUid : null,
        expectedSessionId: actualSessionId,
      );
    } on FirebaseFunctionsException catch (e) {
      debugPrint('[DIDIT START VERIFICATION CF ERROR] ${e.code}: ${e.message}');
      AvailFullScreenLoader.stopLoading();
      AvailLoaders.errorSnackBar(
        title: 'Verification Error',
        message: e.message ?? 'Unable to start verification right now. Please try again.',
      );
    } catch (e, stackTrace) {
      debugPrint('[DIDIT START VERIFICATION EXCEPTION] $e\n$stackTrace');
      AvailFullScreenLoader.stopLoading();
      AvailLoaders.errorSnackBar(
        title: 'Verification Error',
        message: 'Unable to start verification right now. Please try again.',
      );
    } finally {
      isStartingVerification.value = false;
    }
  }

  /// Authoritatively sync verification status via the `syncDiditVerification` Cloud Function
  Future<void> syncDiditVerificationStatus({
    bool? isKyb,
    String? expectedVendorSession,
    String? expectedSessionId,
  }) async {
    try {
      final isConnected = await NetworkManager.instance.isConnected();
      if (!isConnected) return;

      AvailFullScreenLoader.openLoadingDialog(
        'Syncing Verification Status...',
        AvailImages.loadingAnimation,
      );

      final uid = FirebaseAuth.instance.currentUser?.uid;
      debugPrint('[DIDIT SYNC START] Target UID: $uid');

      bool flaggedDuplicate = false;
      String serverRejectionReason = '';
      if (uid != null && uid.isNotEmpty) {
        final bool isBiz = isKyb ?? userModel.value.isBusiness;
        final syncResult = await diditService.syncVerificationStatus(
          isKyb: isBiz,
          expectedVendorSession: expectedVendorSession ?? activeVendorSession,
          expectedSessionId: expectedSessionId ?? activeSessionId,
        );
        flaggedDuplicate = syncResult['flaggedDuplicate'] == true;
        serverRejectionReason = (syncResult['rejectionReason'] ?? '').toString().trim();
        await loadCurrentUser();
      }

      AvailFullScreenLoader.stopLoading();

      final user = userModel.value;
      final currentStatus = user.diditStatus;
      debugPrint(
        '[DIDIT FINAL SYNC STATUS] Status: $currentStatus | Verified: ${user.diditVerified} | AdminApproval: ${user.adminApprovalStatus} | Flagged: $flaggedDuplicate',
      );

      if (flaggedDuplicate && !user.canWork) {
        AvailLoaders.warningSnackBar(
          title: 'Security Review Required',
          message:
              'Your identity verification has been routed to our compliance team for manual review before activation.',
        );
      } else if (user.canWork) {
        AvailLoaders.successSnackBar(
          title: 'Account Fully Activated',
          message: 'Your account is verified and approved by admin. You can dispatch freight anytime!',
        );
      } else if (user.isUnderAdminReview) {
        AvailLoaders.successSnackBar(
          title: 'KYC Verified - Admin Review Pending',
          message: 'Identity verified successfully! Fleet Operations Admin is reviewing your profile for final activation.',
        );
      } else if (user.isAdminRejected) {
        AvailLoaders.errorSnackBar(
          title: 'Admin Review Declined',
          message: user.adminRejectionReason.isNotEmpty
              ? 'Reason: ${user.adminRejectionReason}'
              : 'Your verification was declined by the administration.',
        );
      } else if (currentStatus.toLowerCase() == 'declined' || user.verificationStatus == 'declined') {
        final reason = user.rejectionReason.isNotEmpty ? user.rejectionReason : serverRejectionReason;
        AvailLoaders.errorSnackBar(
          title: 'Verification Declined',
          message: reason.isNotEmpty
              ? reason
              : 'Your biometric/document verification was declined by Didit. Please try again.',
        );
      } else {
        AvailLoaders.warningSnackBar(
          title: 'Verification In Progress',
          message: 'Your verification status is being synced. Please tap refresh in a moment.',
        );
      }
    } on FirebaseFunctionsException catch (e) {
      debugPrint('[DIDIT MANUAL SYNC CF ERROR] ${e.code}: ${e.message}');
      AvailFullScreenLoader.stopLoading();
      AvailLoaders.errorSnackBar(
        title: 'Sync Failed',
        message: e.message ?? 'Unable to sync verification status right now. Please try again.',
      );
    } catch (e, stackTrace) {
      debugPrint('[DIDIT MANUAL SYNC ERROR] $e\n$stackTrace');
      AvailFullScreenLoader.stopLoading();
      AvailLoaders.errorSnackBar(
        title: 'Sync Failed',
        message: 'Unable to sync verification status right now. Please try again.',
      );
    }
  }

  /// Reset verification for the current active track (KYB or KYC) back to 'Not Started' / 'pending'
  /// via the `resetDiditVerification` Cloud Function.
  Future<void> resetVerificationForActiveTrack() async {
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null || uid.isEmpty) return;

      AvailFullScreenLoader.openLoadingDialog(
        'Resetting Verification...',
        AvailImages.loadingAnimation,
      );

      final isBiz = userModel.value.isBusiness;
      await diditService.resetVerificationStatus(isKyb: isBiz);
      activeVendorSession = null;
      activeSessionId = null;
      await loadCurrentUser();

      AvailFullScreenLoader.stopLoading();
      AvailLoaders.successSnackBar(
        title: 'Status Reset',
        message: 'Verification status has been reset to Not Started.',
      );
    } on FirebaseFunctionsException catch (e) {
      AvailFullScreenLoader.stopLoading();
      debugPrint('[DIDIT RESET CF ERROR] ${e.code}: ${e.message}');
      AvailLoaders.errorSnackBar(
        title: 'Reset Failed',
        message: e.message ?? 'Unable to reset verification status right now.',
      );
    } catch (e) {
      AvailFullScreenLoader.stopLoading();
      debugPrint('[DIDIT RESET ERROR] $e');
      AvailLoaders.errorSnackBar(
        title: 'Reset Failed',
        message: 'Unable to reset verification status right now.',
      );
    }
  }

  /// Save or update Shipper ID (National ID/Passport) or Company registration details
  Future<bool> saveShipperKycDocuments({
    String? idDocumentType,
    String? idDocumentName,
    String? idDocumentNumber,
    String? idDocumentExpiry,
    String? companyName,
    String? registrationNumber,
    String? businessAddress,
  }) async {
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null || uid.isEmpty) {
        AvailLoaders.errorSnackBar(title: 'Error', message: 'User session not found.');
        return false;
      }

      final isBiz = userModel.value.isBusiness;
      final updateData = <String, dynamic>{
        if (idDocumentType != null) 'idDocumentType': idDocumentType.trim(),
        if (idDocumentName != null) 'idDocumentName': idDocumentName.trim(),
        if (idDocumentNumber != null) 'idDocumentNumber': idDocumentNumber.trim(),
        if (idDocumentExpiry != null) 'idDocumentExpiry': idDocumentExpiry.trim(),
        if (companyName != null && companyName.trim().isNotEmpty) 'companyName': companyName.trim(),
        if (registrationNumber != null && registrationNumber.trim().isNotEmpty)
          'registrationNumber': registrationNumber.trim(),
        if (businessAddress != null && businessAddress.trim().isNotEmpty)
          'businessAddress': businessAddress.trim(),
        if (isBiz) 'kybFormSubmitted': true else 'kycFormSubmitted': true,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      await FirebaseFirestore.instance.collection('Users').doc(uid).set(updateData, SetOptions(merge: true));
      await loadCurrentUser();

      AvailLoaders.successSnackBar(
        title: 'Credentials Saved',
        message: 'Document details registered successfully. Ready for DIDIT Live Scan.',
      );
      return true;
    } catch (e) {
      AvailLoaders.errorSnackBar(title: 'Save Failed', message: e.toString());
      return false;
    }
  }

  /// Update shipper account type ('individual' vs 'business') with track separation
  Future<void> updateAccountType(
    String newType, {
    String? companyName,
    String? registrationNumber,
    String? businessAddress,
  }) async {
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null || uid.isEmpty) return;

      final isNewBusiness = newType.toLowerCase() == 'business';
      final currentUser = userModel.value;

      // Extract existing verification and admin approval status for the TARGET track
      final targetVerified = isNewBusiness
          ? currentUser.kybVerified
          : currentUser.kycVerified;
      final targetStatus = isNewBusiness
          ? (currentUser.kybStatus.isNotEmpty ? currentUser.kybStatus : 'Not Started')
          : (currentUser.kycStatus.isNotEmpty ? currentUser.kycStatus : 'Not Started');
      final targetAdminStatus = isNewBusiness
          ? (currentUser.kybAdminApprovalStatus.isNotEmpty ? currentUser.kybAdminApprovalStatus : 'pending')
          : (currentUser.kycAdminApprovalStatus.isNotEmpty ? currentUser.kycAdminApprovalStatus : 'pending');
      final targetRejectionReason = isNewBusiness
          ? currentUser.kybAdminRejectionReason
          : currentUser.kycAdminRejectionReason;

      final updateData = <String, dynamic>{
        'accountType': newType.toLowerCase(),
        'role': isNewBusiness ? 'business_shipper' : 'shipper',
        'verificationType': isNewBusiness ? 'kyb' : 'kyc',
        // Update top-level cache to match the TARGET track
        'diditStatus': targetStatus,
        'diditVerified': targetVerified,
        'verificationStatus': targetVerified ? 'approved' : (targetStatus == 'Not Started' ? 'unverified' : targetStatus.toLowerCase()),
        'adminApprovalStatus': targetAdminStatus,
        'adminApproved': targetAdminStatus.toLowerCase() == 'approved',
        'adminRejectionReason': targetRejectionReason,
        if (companyName != null && companyName.trim().isNotEmpty) 'companyName': companyName.trim(),
        if (registrationNumber != null && registrationNumber.trim().isNotEmpty)
          'registrationNumber': registrationNumber.trim(),
        if (businessAddress != null && businessAddress.trim().isNotEmpty)
          'businessAddress': businessAddress.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      };

      await FirebaseFirestore.instance.collection('Users').doc(uid).set(updateData, SetOptions(merge: true));
      await loadCurrentUser();

      AvailLoaders.successSnackBar(
        title: 'Account Type Switched',
        message: isNewBusiness
            ? 'Switched to Corporate Shipper. Business KYB & Admin Approval required to dispatch corporate freight.'
            : 'Switched to Individual Shipper. Personal KYC & Admin Approval required to dispatch personal freight.',
      );
    } catch (e) {
      AvailLoaders.errorSnackBar(title: 'Update Failed', message: e.toString());
    }
  }

  Future<void> pickImage(ImageSource source, String type) async {}
  Future<void> submitKycVerification() async {}
  Future<void> submitKybVerification() async {}
}
