import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/app_colors.dart';
import '../../services/auth_service.dart';

/// Diálogo para que la persona con sesión cambie su propia contraseña.
Future<void> showChangePasswordDialog(BuildContext context, AuthService auth) =>
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ChangePasswordDialog(auth: auth),
    );

class _ChangePasswordDialog extends StatefulWidget {
  const _ChangePasswordDialog({required this.auth});

  final AuthService auth;

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  bool _hidden = true;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_current.text.isEmpty) {
      setState(() => _error = 'Escribe tu contraseña actual.');
      return;
    }
    if (_next.text != _confirm.text) {
      setState(() => _error = 'Las contraseñas nuevas no coinciden.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final error = await widget.auth.changePassword(
      current: _current.text,
      next: _next.text,
    );
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _saving = false;
        _error = error;
      });
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger.showSnackBar(
      const SnackBar(content: Text('Tu contraseña se cambió correctamente.')),
    );
  }

  InputDecoration _deco(String label) => InputDecoration(
    labelText: label,
    border: const OutlineInputBorder(),
    isDense: true,
    suffixIcon: IconButton(
      tooltip: _hidden ? 'Mostrar' : 'Ocultar',
      icon: Icon(
        _hidden ? Icons.visibility_outlined : Icons.visibility_off,
        size: 18,
      ),
      onPressed: () => setState(() => _hidden = !_hidden),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        'Cambiar contraseña',
        style: GoogleFonts.playfairDisplay(fontWeight: FontWeight.bold),
      ),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _current,
              enabled: !_saving,
              obscureText: _hidden,
              autofocus: true,
              decoration: _deco('Contraseña actual'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _next,
              enabled: !_saving,
              obscureText: _hidden,
              decoration: _deco('Nueva contraseña (mínimo 8 caracteres)'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _confirm,
              enabled: !_saving,
              obscureText: _hidden,
              decoration: _deco('Repetir nueva contraseña'),
              onSubmitted: (_) => _saving ? null : _submit(),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  color: const Color(0xFFBA1A1A),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
          onPressed: _saving ? null : _submit,
          child: Text(_saving ? 'Guardando…' : 'Cambiar contraseña'),
        ),
      ],
    );
  }
}
