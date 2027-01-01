import 'package:flutter/material.dart';

class PortalMaintenancePage extends StatelessWidget {
  const PortalMaintenancePage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'GymPix • Portal do Aluno',
                    style: theme.textTheme.labelLarge,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Portal em manutenção',
                    style: theme.textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Estamos atualizando o acesso ao portal. Para consultar mensalidades ou solicitar o Pix, fale com a sua academia.',
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
