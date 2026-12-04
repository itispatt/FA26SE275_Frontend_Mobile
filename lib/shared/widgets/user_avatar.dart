import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';

/// A person's avatar — falls back to the person icon not just when
/// [avatarUrl] is missing/empty, but also when it 404s or otherwise fails to
/// load, so a stale/broken URL from the backend shows a placeholder instead
/// of Flutter's default red-cross error image.
class UserAvatar extends StatefulWidget {
  const UserAvatar({super.key, required this.avatarUrl, required this.radius});

  final String? avatarUrl;
  final double radius;

  @override
  State<UserAvatar> createState() => _UserAvatarState();
}

class _UserAvatarState extends State<UserAvatar> {
  bool _failed = false;

  @override
  void didUpdateWidget(covariant UserAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.avatarUrl != widget.avatarUrl) _failed = false;
  }

  @override
  Widget build(BuildContext context) {
    final avatarUrl = widget.avatarUrl;
    final hasAvatar = !_failed && avatarUrl != null && avatarUrl.isNotEmpty;
    return CircleAvatar(
      radius: widget.radius,
      backgroundColor: AppColors.muted,
      backgroundImage: hasAvatar ? NetworkImage(avatarUrl) : null,
      onBackgroundImageError: hasAvatar ? (_, _) => setState(() => _failed = true) : null,
      child: hasAvatar ? null : Icon(Icons.person, size: widget.radius),
    );
  }
}
