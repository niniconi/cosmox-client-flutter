import 'package:cosmox_client_flutter/l10n/app_localizations.dart';
import 'package:cosmox_client_flutter/presentation/widgets/form.dart';
import 'package:cosmox_client_flutter/core/common.dart';
import 'package:cosmox_client_flutter/core/global_keys.dart';
import 'package:cosmox_client_flutter/core/state.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:logging/logging.dart';
import 'package:provider/provider.dart';

class SelectServerPage extends StatefulWidget {
  const SelectServerPage({super.key});

  @override
  State<SelectServerPage> createState() => _SelectServerPageState();
}

class _SelectServerPageState extends State<SelectServerPage> {
  final Logger _logger = Logger('SelectServerPage');
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _addressController;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _addressController = TextEditingController(
      text: context.read<AuthController>().address ?? '',
    );
  }

  @override
  void dispose() {
    _addressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(40),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      AppLocalizations.of(context)!.pleaseSelectServer,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 50),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest
                            .withAlpha(75),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppLocalizations.of(context)!.example,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 8),
                          const Text("http://server.domain:port"),
                          const Text("https://192.168.1.1:8080"),
                        ],
                      ),
                    ),
                    const SizedBox(height: 50),
                    InputFormField(
                      labelText: AppLocalizations.of(context)!.serverAddress,
                      icon: const Icon(Icons.dns_outlined),
                      textInputAction: TextInputAction.done,
                      controller: _addressController,
                      enabled: !_isSubmitting,
                      onFieldSubmitted: (_) => _submitForm(),
                      validator: (val) => Validate.serverAddress(
                        val,
                        invalidText: AppLocalizations.of(
                          context,
                        )!.invalidAddress,
                      ),
                    ),
                    const SizedBox(height: 40),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      onPressed: _isSubmitting ? null : _submitForm,
                      child: _isSubmitting
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(
                              AppLocalizations.of(context)!.confirm,
                              style: const TextStyle(fontSize: 16),
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _submitForm() async {
    if (_isSubmitting || !_formKey.currentState!.validate()) return;
    _formKey.currentState!.save();

    final l10n = AppLocalizations.of(context)!;
    final auth = context.read<AuthController>();
    final address = _addressController.text.trim();
    setState(() => _isSubmitting = true);

    final result = await auth.selectServer(address);
    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (!result.isSuccess) {
      _logger.warning(
        'Server selection failed for $address: ${result.failure}',
      );
      scaffoldMessengerKey.currentState?.showSnackBar(
        SnackBar(content: Text(serverProbeFailureText(l10n, result.failure!))),
      );
      return;
    }

    switch (result.status) {
      case AuthStatus.serverUninitialized:
        context.go('/guide/1');
      case AuthStatus.unauthenticated:
        context.go('/login');
      case AuthStatus.authenticated:
        context.go('/home');
      case AuthStatus.serverUnselected:
        break;
    }
  }
}
