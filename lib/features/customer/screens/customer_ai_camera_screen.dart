import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/tag_input.dart';

/// Mock camera/gallery capture: no real camera plugin wired up yet, so this
/// simulates AI ingredient detection on a "captured" photo.
class CustomerAiCameraScreen extends StatefulWidget {
  const CustomerAiCameraScreen({super.key});

  @override
  State<CustomerAiCameraScreen> createState() => _CustomerAiCameraScreenState();
}

class _CustomerAiCameraScreenState extends State<CustomerAiCameraScreen> {
  List<String>? _detected;
  bool _isProcessing = false;

  Future<void> _capture() async {
    setState(() => _isProcessing = true);
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    setState(() {
      _isProcessing = false;
      _detected = const ['Flour', 'Eggs', 'Butter'];
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Scan ingredients')),
      body: Padding(
        padding: const EdgeInsets.all(AppSpacing.base),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 1,
              child: Container(
                decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(12)),
                child: Center(
                  child: _isProcessing
                      ? const CircularProgressIndicator()
                      : const Icon(Icons.camera_alt_outlined, size: 48, color: AppColors.mutedForeground),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    label: 'Camera',
                    variant: AppButtonVariant.outline,
                    icon: const Icon(Icons.camera_outlined, size: 18),
                    onPressed: _isProcessing ? null : _capture,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: AppButton(
                    label: 'Gallery',
                    variant: AppButtonVariant.outline,
                    icon: const Icon(Icons.photo_library_outlined, size: 18),
                    onPressed: _isProcessing ? null : _capture,
                  ),
                ),
              ],
            ),
            if (_detected != null) ...[
              const SizedBox(height: AppSpacing.lg),
              Text('Detected ingredients — edit if needed', style: theme.titleMedium),
              const SizedBox(height: AppSpacing.sm),
              TagInput(tags: _detected!, onChanged: (tags) => setState(() => _detected = tags)),
              const SizedBox(height: AppSpacing.lg),
              AppButton(
                label: 'Confirm',
                onPressed: () => Navigator.of(context).pop(_detected),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
