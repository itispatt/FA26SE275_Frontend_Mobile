import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/api/support_service.dart';
import '../../../../core/network/api_error.dart';
import '../../../../core/network/api_error_messages.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_input.dart';
import '../../../../shared/widgets/confirm_discard.dart';
import '../../../orders/domain/entities/order.dart';
import '../../domain/entities/support_request.dart';

enum ComplaintKind { lateDelivery, missingItem }

/// Returns the picked photos' file paths, empty when the user backed out.
typedef PickImages = Future<List<String>> Function(ImageSource source);

/// One evidence photo: uploading until it has a [url] or an [error].
class _Evidence {
  _Evidence(this.path);

  final String path;
  String? url;
  String? error;

  bool get isUploading => url == null && error == null;
}

/// `POST /orders/{id}/complaints`: a late delivery needs only a description;
/// missing items also need the lines and at least one photo. Pops `true` when
/// the order's requests changed (sent, or no longer allowed).
class ComplaintScreen extends StatefulWidget {
  const ComplaintScreen({super.key, required this.order, required this.kind, required this.service, this.pickImages});

  final Order order;
  final ComplaintKind kind;
  final SupportService service;

  /// Defaults to the device camera/gallery; a test passes a fake.
  final PickImages? pickImages;

  @override
  State<ComplaintScreen> createState() => _ComplaintScreenState();
}

class _ComplaintScreenState extends State<ComplaintScreen> {
  static const _maxDescription = 1000;

  /// The app's own limit; the backend has none.
  static const _maxPhotos = 5;

  final _description = TextEditingController();

  /// Missing quantity per order line id; absent = not missing.
  final Map<String, int> _missing = {};
  final List<_Evidence> _photos = [];
  bool _submitted = false;
  bool _isSending = false;

  bool get _isMissingItem => widget.kind == ComplaintKind.missingItem;

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  String? get _descriptionError =>
      _submitted && _description.text.trim().isEmpty ? 'Vui lòng mô tả vấn đề bạn gặp.' : null;
  String? get _itemsError => _submitted && _isMissingItem && _missing.isEmpty ? 'Chọn ít nhất một sản phẩm bị thiếu.' : null;
  String? get _photosError {
    if (!_submitted || !_isMissingItem) return null;
    if (_photos.isEmpty) return 'Thêm ít nhất một ảnh.';
    if (_photos.any((p) => p.error != null)) return 'Có ảnh chưa tải lên được. Hãy thử lại hoặc xóa ảnh đó.';
    return null;
  }

  bool get _isDirty => _description.text.isNotEmpty || _missing.isNotEmpty || _photos.isNotEmpty;

  /// Compressed (which also turns an iPhone's HEIC into JPEG, the only way the
  /// backend takes it) and scaled down, so 5MB is rarely reached.
  static Future<List<String>> _pickFromDevice(ImageSource source) async {
    final picker = ImagePicker();
    if (source == ImageSource.camera) {
      final photo = await picker.pickImage(source: source, imageQuality: 85, maxWidth: 1920, maxHeight: 1920);
      return [if (photo != null) photo.path];
    }
    final photos = await picker.pickMultiImage(imageQuality: 85, maxWidth: 1920, maxHeight: 1920);
    return [for (final photo in photos) photo.path];
  }

  Future<void> _addPhotos() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Chụp ảnh'),
              onTap: () => Navigator.of(sheetContext).pop(ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Chọn từ thư viện'),
              onTap: () => Navigator.of(sheetContext).pop(ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;
    final List<String> paths;
    try {
      paths = await (widget.pickImages ?? _pickFromDevice)(source);
    } catch (_) {
      if (mounted) {
        _showMessage('Không thể mở ${source == ImageSource.camera ? 'máy ảnh' : 'thư viện ảnh'}.');
      }
      return;
    }
    if (!mounted || paths.isEmpty) return;
    final room = _maxPhotos - _photos.length;
    if (paths.length > room) _showMessage('Chỉ gửi được tối đa $_maxPhotos ảnh.');
    final added = [for (final path in paths.take(room)) _Evidence(path)];
    setState(() => _photos.addAll(added));
    added.forEach(_upload);
  }

  Future<void> _upload(_Evidence photo) async {
    setState(() => photo.error = null);
    try {
      final url = await widget.service.uploadEvidence(photo.path);
      if (mounted) setState(() => photo.url = url);
    } catch (e) {
      if (mounted) setState(() => photo.error = displayErrorMessage(e, fallback: 'Không tải được ảnh lên.'));
    }
  }

  void _showMessage(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  void _setMissing(OrderItem item, int quantity) {
    setState(() {
      if (quantity <= 0) {
        _missing.remove(item.id);
      } else {
        _missing[item.id] = quantity;
      }
    });
  }

  Future<void> _submit() async {
    setState(() => _submitted = true);
    if ([_descriptionError, _itemsError, _photosError].any((e) => e != null)) return;
    final messenger = ScaffoldMessenger.of(context);
    final description = _description.text.trim();
    setState(() => _isSending = true);
    try {
      if (_isMissingItem) {
        await widget.service.reportMissingItems(
          widget.order.id,
          description: description,
          items: [for (final e in _missing.entries) MissingItem(orderItemId: e.key, quantity: e.value)],
          evidenceUrls: [for (final photo in _photos) photo.url!],
        );
      } else {
        await widget.service.reportLateDelivery(widget.order.id, description: description);
      }
      if (!mounted) return;
      messenger.showSnackBar(const SnackBar(content: Text('Đã gửi yêu cầu cho cửa hàng.')));
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text(displayErrorMessage(e, fallback: 'Không gửi được yêu cầu, vui lòng thử lại.'))),
      );
      // The order moved on: let its screen show the real state.
      const stale = {'COMPLAINT_ORDER_STATUS_INVALID', 'COMPLAINT_REPLACEMENT_NOT_ALLOWED', 'COMPLAINT_ALREADY_EXISTS'};
      if (stale.contains(backendErrorCode(e))) return Navigator.of(context).pop(true);
      setState(() => _isSending = false);
    }
  }

  Future<void> _leave() async {
    final discard = await confirmDiscard(
      context,
      title: 'Bỏ yêu cầu?',
      message: 'Nội dung bạn vừa nhập sẽ không được lưu.',
    );
    if (discard && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final muted = theme.bodySmall?.copyWith(color: AppColors.mutedForeground);
    final isUploading = _photos.any((p) => p.isUploading);
    return PopScope(
      canPop: !_isDirty && !_isSending,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_isSending) _leave();
      },
      child: Scaffold(
        appBar: AppBar(title: Text(_isMissingItem ? 'Báo thiếu hàng' : 'Báo giao trễ')),
        body: ListView(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.base,
            AppSpacing.base,
            AppSpacing.base,
            AppSpacing.base + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            Text('Đơn ${widget.order.code}', style: theme.titleMedium),
            const SizedBox(height: AppSpacing.xs),
            Text(
              _isMissingItem
                  ? 'Cửa hàng sẽ kiểm tra và giao bù phần còn thiếu. Yêu cầu đã gửi thì không sửa được.'
                  : 'Cửa hàng sẽ kiểm tra và trả lời bạn trong đơn hàng này.',
              style: muted,
            ),
            const SizedBox(height: AppSpacing.lg),
            if (_isMissingItem) ...[
              AppFieldLabel('Sản phẩm bị thiếu *', hasError: _itemsError != null),
              for (final item in widget.order.items)
                _MissingItemRow(
                  item: item,
                  quantity: _missing[item.id] ?? 0,
                  onChanged: _isSending ? null : (quantity) => _setMissing(item, quantity),
                ),
              if (_itemsError != null) _ErrorText(_itemsError!),
              const SizedBox(height: AppSpacing.lg),
            ],
            AppFieldLabel('Mô tả *', hasError: _descriptionError != null),
            AppInput(
              controller: _description,
              hintText: _isMissingItem ? 'VD: Thiếu 1 gói bột mì' : 'VD: Quá ngày hẹn mà chưa nhận được hàng',
              errorText: _descriptionError,
              maxLines: 4,
              maxLength: _maxDescription,
              enabled: !_isSending,
              onChanged: (_) => setState(() {}),
            ),
            if (_isMissingItem) ...[
              const SizedBox(height: AppSpacing.md),
              AppFieldLabel('Ảnh kiện hàng (${_photos.length}/$_maxPhotos) *', hasError: _photosError != null),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final photo in _photos)
                    _PhotoTile(
                      photo: photo,
                      onRetry: _isSending ? null : () => _upload(photo),
                      onRemove: _isSending ? null : () => setState(() => _photos.remove(photo)),
                    ),
                  if (_photos.length < _maxPhotos) _AddPhotoTile(onTap: _isSending ? null : _addPhotos),
                ],
              ),
              // Once each: several photos often fail for the same reason.
              for (final error in {for (final photo in _photos) ?photo.error}) _ErrorText(error),
              if (_photosError != null) _ErrorText(_photosError!),
            ],
            const SizedBox(height: AppSpacing.xl),
            AppButton(
              label: isUploading ? 'Đang tải ảnh…' : 'Gửi yêu cầu',
              size: AppButtonSize.lg,
              isLoading: _isSending,
              onPressed: isUploading ? null : _submit,
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorText extends StatelessWidget {
  const _ErrorText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.xs),
    child: Text(text, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.destructive)),
  );
}

/// An ordered product with a 0..bought stepper for how many are missing.
class _MissingItemRow extends StatelessWidget {
  const _MissingItemRow({required this.item, required this.quantity, required this.onChanged});

  final OrderItem item;
  final int quantity;
  final ValueChanged<int>? onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final onChanged = this.onChanged;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${item.productName} (${item.unitName})', style: theme.bodyMedium),
              Text('Đã mua ${item.quantity}', style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground)),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Bớt ${item.productName}',
          onPressed: onChanged == null || quantity == 0 ? null : () => onChanged(quantity - 1),
          icon: const Icon(Icons.remove),
        ),
        SizedBox(
          width: 24,
          child: Text('$quantity', textAlign: TextAlign.center, style: theme.titleSmall),
        ),
        IconButton(
          tooltip: 'Thêm ${item.productName}',
          onPressed: onChanged == null || quantity >= item.quantity ? null : () => onChanged(quantity + 1),
          icon: const Icon(Icons.add),
        ),
      ],
    );
  }
}

const _tileSize = 88.0;

/// Photo preview with its upload state; a failed one is tapped to retry.
class _PhotoTile extends StatelessWidget {
  const _PhotoTile({required this.photo, required this.onRetry, required this.onRemove});

  final _Evidence photo;
  final VoidCallback? onRetry;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: _tileSize,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.file(
              File(photo.path),
              fit: BoxFit.cover,
              cacheWidth: 264,
              errorBuilder: (_, _, _) => const ColoredBox(
                color: AppColors.muted,
                child: Icon(Icons.image_outlined, color: AppColors.mutedForeground),
              ),
            ),
            if (photo.isUploading)
              const ColoredBox(
                color: Colors.black38,
                child: Center(
                  child: SizedBox.square(
                    dimension: 24,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  ),
                ),
              ),
            if (photo.error != null)
              Material(
                color: Colors.black54,
                child: InkWell(
                  onTap: onRetry,
                  child: const Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.refresh, color: Colors.white),
                      Text('Thử lại', style: TextStyle(color: Colors.white, fontSize: 12)),
                    ],
                  ),
                ),
              ),
            Positioned(
              top: 0,
              right: 0,
              child: IconButton(
                tooltip: 'Xóa ảnh',
                onPressed: onRemove,
                icon: const CircleAvatar(
                  radius: 10,
                  backgroundColor: Colors.black54,
                  child: Icon(Icons.close, size: 14, color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddPhotoTile extends StatelessWidget {
  const _AddPhotoTile({required this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: _tileSize,
      child: OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          padding: EdgeInsets.zero,
          side: const BorderSide(color: AppColors.border),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
        ),
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [Icon(Icons.add_a_photo_outlined), SizedBox(height: AppSpacing.xs), Text('Thêm ảnh', textAlign: TextAlign.center)],
        ),
      ),
    );
  }
}
