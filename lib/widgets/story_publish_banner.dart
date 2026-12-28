import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';

class StoryPublishBanner extends StatelessWidget {
  const StoryPublishBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: StoryPublishQueue.instance,
      builder: (context, _) {
        final queue = StoryPublishQueue.instance;
        if (queue.jobs.isEmpty) return const SizedBox.shrink();
        final failed = queue.lastFailed;
        return Material(
          color: failed ? const Color(0xFFFFEBEE) : const Color(0xFFE3F2FD),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                if (queue.isBusy)
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  Icon(
                    failed
                        ? Icons.error_outline
                        : Icons.cloud_upload_outlined,
                    size: 20,
                    color: failed ? Colors.red : Brand.terracotta,
                  ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    queue.lastMessage ??
                        (queue.isBusy
                            ? 'Story တင်နေသည်…'
                            : 'Story တင်ခြင်း မပြီးသေးပါ'),
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
                if (failed)
                  TextButton(
                    onPressed: () => queue.retryFailed(),
                    child: const Text('ပြန်တင်မည်'),
                  ),
                // Always offer a way out so progress never hangs
                // on screen with no cancel/dismiss.
                TextButton(
                  onPressed: () {
                    for (final job in [...queue.jobs]) {
                      queue.cancelJob(job.id);
                    }
                  },
                  child: Text(failed ? 'ပိတ်မည်' : 'Cancel'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
