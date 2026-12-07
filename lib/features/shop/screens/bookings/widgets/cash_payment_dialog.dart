import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';

import '../../../../../commons/widgets/loader/loaders.dart';
import '../../../../../data/repositories/bookings/booking_repository.dart';
import '../../../../../utils/constants/colors.dart';
import '../../../../../utils/helpers/helper_functions.dart';
import '../../../../../utils/notifications/trip_payment_alert_service.dart';
import '../../../../personalization/controllers/localization_controller.dart';
import '../../../models/booking_model.dart';

/// Confirmation dialog shown when a shipper clicks "I Paid With Cash" on a delivered booking.
/// Dismisses the strict online payment banner and notifies the assigned driver to confirm receipt.
class CashPaymentConfirmDialog {
  static Future<bool> show(BuildContext context, BookingModel booking) async {
    final darkMode = AvailHelperFunctions.isDarkMode(context);
    final locCtrl = LocalizationController.instance;
    final formattedAmount = locCtrl.getFormattedPrice(booking.price);
    final displayId = booking.bookingId.isNotEmpty ? booking.bookingId : booking.id;
    bool isSubmitting = false;

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          return AlertDialog(
            backgroundColor: darkMode ? const Color(0xFF0F172A) : Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.green.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Iconsax.money_tick, color: Colors.green, size: 22),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Confirm Paid With Cash?',
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                  ),
                ),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: darkMode ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: darkMode ? Colors.grey.shade800 : const Color(0xFFE2E8F0),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Manifest #$displayId',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          fontFamily: 'monospace',
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Trip Fare: $formattedAmount',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                          color: AvailColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'By tapping confirm, the Pay Online prompt will be dismissed and your driver${(booking.driverName ?? '').isNotEmpty ? ' (${booking.driverName})' : ''} will be notified immediately to verify cash receipt.',
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.4,
                    color: darkMode ? Colors.white70 : Colors.black87,
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.amber.withValues(alpha: darkMode ? 0.14 : 0.12),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.amber.shade700.withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Iconsax.info_circle, size: 15, color: Colors.amber.shade800),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Only confirm if you have already handed the full cash fare to the driver. False payment claims can be disputed by the driver and reviewed by Admin.',
                          style: TextStyle(
                            fontSize: 11,
                            height: 1.35,
                            color: darkMode ? Colors.amber.shade200 : Colors.amber.shade900,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: isSubmitting ? null : () => Navigator.of(ctx).pop(false),
                child: const Text('Cancel'),
              ),
              ElevatedButton.icon(
                onPressed: isSubmitting
                    ? null
                    : () async {
                        setState(() => isSubmitting = true);
                        try {
                          await BookingRepository.instance.reportCashPayment(booking.id);
                          TripPaymentAlertService.instance.markBookingPromptHandled(booking.id);
                          if (ctx.mounted) Navigator.of(ctx).pop(true);
                          AvailLoaders.successSnackBar(
                            title: 'Cash Payment Reported',
                            message:
                                'Online payment dismissed. Driver has been notified to confirm cash receipt.',
                          );
                        } catch (e) {
                          if (ctx.mounted) setState(() => isSubmitting = false);
                          AvailLoaders.errorSnackBar(
                            title: 'Could Not Submit',
                            message: e.toString(),
                          );
                        }
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green.shade700,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                icon: isSubmitting
                    ? const SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Iconsax.tick_circle, size: 16),
                label: Text(
                  isSubmitting ? 'Submitting...' : 'Yes, I Paid Cash',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          );
        },
      ),
    );

    return result == true;
  }
}
