import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../app/constants/app_constants.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/extensions/date_time_extensions.dart';
import '../../../core/validators/validators.dart';
import '../../../models/registration_request.dart';
import '../../../providers/auth_provider.dart';
import '../../../widgets/status_banner.dart';

/// Registration form. An account can only be created with a valid, unused
/// registration code issued by an administrator.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _firstName = TextEditingController();
  final _middleName = TextEditingController();
  final _lastName = TextEditingController();
  final _email = TextEditingController();
  final _username = TextEditingController();
  final _birthDateText = TextEditingController();
  final _code = TextEditingController();
  final _address = TextEditingController();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();

  DateTime? _birthDate;
  String? _profession;
  bool _obscurePassword = true;
  bool _obscureConfirm = true;

  @override
  void initState() {
    super.initState();
    // Clear any stale message left over from the login screen.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<AuthProvider>().clearError();
    });
  }

  @override
  void dispose() {
    for (final c in [
      _firstName,
      _middleName,
      _lastName,
      _email,
      _username,
      _birthDateText,
      _code,
      _address,
      _password,
      _confirmPassword,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickBirthDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _birthDate ?? DateTime(now.year - 18, now.month, now.day),
      firstDate: DateTime(1900),
      lastDate: now,
      helpText: 'Select birth date',
    );
    if (picked == null) return;
    setState(() {
      _birthDate = picked;
      _birthDateText.text = picked.toDateOnly();
    });
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final request = RegistrationRequest(
      firstName: _firstName.text,
      middleName: _middleName.text,
      lastName: _lastName.text,
      email: _email.text,
      username: _username.text,
      birthDate: _birthDate!,
      profession: _profession!,
      address: _address.text,
      registrationCode: _code.text,
      password: _password.text,
    );
    // On success the AuthGate replaces this screen with the home screen.
    await context.read<AuthProvider>().register(request);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = context.watch<AuthProvider>();
    final busy = auth.isBusy;

    return Scaffold(
      appBar: AppBar(title: const Text('Create account')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: ConstrainedBox(
              constraints:
                  const BoxConstraints(maxWidth: AppSpacing.maxContentWidth),
              child: AutofillGroup(
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Register', style: theme.textTheme.headlineSmall),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Fill in your details to start reviewing.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      const StatusBanner(
                        message:
                            'You need a ${AppConstants.registrationCodeLength}-character registration code from the administrator to create an account.',
                      ),
                      const SizedBox(height: AppSpacing.md),
                      if (auth.errorMessage != null) ...[
                        StatusBanner(
                          type: StatusBannerType.error,
                          message: auth.errorMessage!,
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      _sectionTitle(theme, 'Registration code'),
                      TextFormField(
                        controller: _code,
                        enabled: !busy,
                        textCapitalization: TextCapitalization.characters,
                        textInputAction: TextInputAction.next,
                        autocorrect: false,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9]')),
                          LengthLimitingTextInputFormatter(
                            AppConstants.registrationCodeLength,
                          ),
                          TextInputFormatter.withFunction(
                            (old, value) => value.copyWith(
                              text: value.text.toUpperCase(),
                            ),
                          ),
                        ],
                        decoration: const InputDecoration(
                          labelText: 'Registration code',
                          prefixIcon: Icon(Icons.vpn_key_outlined),
                        ),
                        validator: Validators.registrationCode,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      _sectionTitle(theme, 'Personal information'),
                      TextFormField(
                        controller: _firstName,
                        enabled: !busy,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.givenName],
                        decoration: const InputDecoration(labelText: 'First name'),
                        validator: (v) =>
                            Validators.personName(v, label: 'First name'),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TextFormField(
                        controller: _middleName,
                        enabled: !busy,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.middleName],
                        decoration: const InputDecoration(
                          labelText: 'Middle name (optional)',
                        ),
                        validator: (v) => Validators.personName(
                          v,
                          label: 'Middle name',
                          isRequired: false,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TextFormField(
                        controller: _lastName,
                        enabled: !busy,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.familyName],
                        decoration: const InputDecoration(labelText: 'Last name'),
                        validator: (v) =>
                            Validators.personName(v, label: 'Last name'),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TextFormField(
                        controller: _birthDateText,
                        enabled: !busy,
                        readOnly: true,
                        onTap: _pickBirthDate,
                        decoration: const InputDecoration(
                          labelText: 'Birth date',
                          hintText: 'YYYY-MM-DD',
                          prefixIcon: Icon(Icons.cake_outlined),
                          suffixIcon: Icon(Icons.calendar_today_outlined),
                        ),
                        validator: (_) => Validators.birthDate(_birthDate),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      DropdownButtonFormField<String>(
                        initialValue: _profession,
                        decoration: const InputDecoration(
                          labelText: 'Profession',
                          prefixIcon: Icon(Icons.work_outline),
                        ),
                        items: [
                          for (final p in AppConstants.professions)
                            DropdownMenuItem(value: p, child: Text(p)),
                        ],
                        onChanged:
                            busy ? null : (v) => setState(() => _profession = v),
                        validator: (v) => Validators.required(v, 'Profession'),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TextFormField(
                        controller: _address,
                        enabled: !busy,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.fullStreetAddress],
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Address',
                          prefixIcon: Icon(Icons.home_outlined),
                        ),
                        validator: (v) => Validators.required(v, 'Address'),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      _sectionTitle(theme, 'Account'),
                      TextFormField(
                        controller: _email,
                        enabled: !busy,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        autocorrect: false,
                        autofillHints: const [AutofillHints.email],
                        decoration: const InputDecoration(
                          labelText: 'Email (Gmail)',
                          prefixIcon: Icon(Icons.email_outlined),
                        ),
                        validator: Validators.email,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TextFormField(
                        controller: _username,
                        enabled: !busy,
                        textInputAction: TextInputAction.next,
                        autocorrect: false,
                        autofillHints: const [AutofillHints.newUsername],
                        decoration: const InputDecoration(
                          labelText: 'Username',
                          helperText: '4-20 letters, numbers or underscores',
                          prefixIcon: Icon(Icons.alternate_email),
                        ),
                        validator: Validators.username,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TextFormField(
                        controller: _password,
                        enabled: !busy,
                        obscureText: _obscurePassword,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.newPassword],
                        decoration: InputDecoration(
                          labelText: 'Password',
                          helperText:
                              'At least 8 characters with upper, lower case and a number',
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            tooltip: _obscurePassword
                                ? 'Show password'
                                : 'Hide password',
                            icon: Icon(_obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined),
                            onPressed: () => setState(
                                () => _obscurePassword = !_obscurePassword),
                          ),
                        ),
                        validator: Validators.password,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TextFormField(
                        controller: _confirmPassword,
                        enabled: !busy,
                        obscureText: _obscureConfirm,
                        textInputAction: TextInputAction.done,
                        onFieldSubmitted: (_) => _submit(),
                        decoration: InputDecoration(
                          labelText: 'Confirm password',
                          prefixIcon: const Icon(Icons.lock_reset_outlined),
                          suffixIcon: IconButton(
                            tooltip:
                                _obscureConfirm ? 'Show password' : 'Hide password',
                            icon: Icon(_obscureConfirm
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined),
                            onPressed: () =>
                                setState(() => _obscureConfirm = !_obscureConfirm),
                          ),
                        ),
                        validator: (v) =>
                            Validators.confirmPassword(v, _password.text),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      FilledButton(
                        onPressed: busy ? null : _submit,
                        child: busy
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Text('Create account'),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      TextButton(
                        onPressed:
                            busy ? null : () => Navigator.of(context).maybePop(),
                        child: const Text('Already have an account? Sign in'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(ThemeData theme, String text) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        child: Text(text, style: theme.textTheme.titleMedium),
      );
}
