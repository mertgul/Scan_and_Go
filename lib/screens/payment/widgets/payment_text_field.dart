import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../providers/theme_provider.dart';
import 'package:provider/provider.dart';

class PaymentTextField extends StatelessWidget {
  final String labelText;
  final String hintText;
  final TextInputType keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final String? Function(String?)? validator;
  final void Function(String)? onChanged;
  final FocusNode? focusNode;
  final bool obscureText;

  const PaymentTextField({
    super.key,
    required this.labelText,
    required this.hintText,
    required this.keyboardType,
    this.inputFormatters,
    this.validator,
    this.onChanged,
    this.focusNode,
    this.obscureText = false,
  });

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);

    return Container(
      decoration: BoxDecoration(
        color: themeProvider.isDarkMode ? Colors.grey.shade900 : Colors.grey.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: themeProvider.isDarkMode ? Colors.grey.shade800 : Colors.grey.shade200,
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: TextFormField(
        focusNode: focusNode,
        obscureText: obscureText,
        keyboardType: keyboardType,
        inputFormatters: inputFormatters,
        validator: validator,
        onChanged: onChanged,
        style: GoogleFonts.outfit(),
        decoration: InputDecoration(
          labelText: labelText,
          labelStyle: GoogleFonts.outfit(color: Colors.grey),
          hintText: hintText,
          hintStyle: GoogleFonts.outfit(color: Colors.grey.shade400),
          border: InputBorder.none,
        ),
      ),
    );
  }
}
