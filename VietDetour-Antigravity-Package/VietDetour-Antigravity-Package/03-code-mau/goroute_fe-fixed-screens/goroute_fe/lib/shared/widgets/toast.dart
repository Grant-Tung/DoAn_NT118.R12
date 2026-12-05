import 'package:flutter/material.dart';

/// Black pill toast "Đã thêm" shown at the top (phone_06 / 07).
/// Uses a floating SnackBar styled as a dark pill.
void showAddedToast(BuildContext context, {String message = 'Đã thêm'}) {
  ScaffoldMessenger.of(context).hideCurrentSnackBar();
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.auto_awesome, size: 16, color: Colors.white),
          const SizedBox(width: 8),
          Text(
            message,
            style: const TextStyle(fontWeight: FontWeight.w700, color: Colors.white),
          ),
        ],
      ),
      backgroundColor: Colors.black87,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      margin: const EdgeInsets.only(top: 8, left: 100, right: 100, bottom: 0),
      duration: const Duration(seconds: 2),
    ),
  );
}
