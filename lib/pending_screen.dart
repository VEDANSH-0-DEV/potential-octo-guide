import 'package:flutter/material.dart';

import 'main.dart' show sb;
import 'theme.dart';
import 'wizard.dart';

/// Shown to members whose profile hasn't been approved yet.
class PendingScreen extends StatelessWidget {
  const PendingScreen({super.key, required this.me, required this.onChanged});
  final Map<String, dynamic> me;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final rejected = me['status'] == 'rejected';
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Avatar(url: me['photo_url'], name: '${me['first_name']} ${me['surname']}', radius: 36),
                const SizedBox(height: 20),
                Text(rejected ? 'Your profile wasn’t approved' : 'Thanks, ${me['first_name']}',
                    style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: 10),
                Text(
                  rejected
                      ? 'An admin reviewed your details and didn’t approve them. Please contact the community admin to sort this out.'
                      : 'Your profile is saved and waiting for an admin to approve it. Once it’s approved you’ll be able to see the members directory.',
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
                const SizedBox(height: 24),
                FilledButton(onPressed: onChanged, child: const Text('Check again')),
                const SizedBox(height: 10),
                if (!rejected)
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 50),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => ProfileWizard(initial: me, onSaved: onChanged),
                    )),
                    child: const Text('Edit my details'),
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(onPressed: () => sb.auth.signOut(), child: const Text('Sign out')),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
