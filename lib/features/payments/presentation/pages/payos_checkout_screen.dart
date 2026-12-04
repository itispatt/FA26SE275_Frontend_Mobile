import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../../../../core/constants/api_constants.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';

/// True when [url] is where PayOS sends the browser after the customer paid
/// or cancelled — the backend's `PAYOS_RETURN_URL` / `PAYOS_CANCEL_URL`.
/// Blank entries never match, so with nothing configured the screen is only
/// closed by hand.
bool isPayosReturnUrl(String url, List<String> returnUrls) {
  for (final prefix in returnUrls) {
    final trimmed = prefix.trim();
    if (trimmed.isNotEmpty && url.startsWith(trimmed)) return true;
  }
  return false;
}

/// Shows a PayOS `checkoutUrl` inside the app.
///
/// Closing it — the X, the system back button, or reaching the configured
/// return/cancel URL — just pops: the PayOS page itself says nothing about
/// whether the order was paid. The caller must reload the order and trust
/// its `status` (the webhook can land a few seconds after the page closes).
class PayosCheckoutScreen extends StatefulWidget {
  const PayosCheckoutScreen({super.key, required this.checkoutUrl, this.returnUrls});

  final String checkoutUrl;

  /// Defaults to [ApiConstants.payosReturnUrls].
  final List<String>? returnUrls;

  @override
  State<PayosCheckoutScreen> createState() => _PayosCheckoutScreenState();
}

class _PayosCheckoutScreenState extends State<PayosCheckoutScreen> {
  late final WebViewController _controller;
  late final List<String> _returnUrls = widget.returnUrls ?? ApiConstants.payosReturnUrls;
  bool _isLoading = true;
  String? _error;
  bool _isConfirmingExit = false;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: _onNavigationRequest,
          onPageStarted: (_) {
            if (mounted) setState(() => _isLoading = true);
          },
          onPageFinished: (_) {
            if (mounted) setState(() => _isLoading = false);
          },
          onWebResourceError: (error) {
            if (!mounted || error.isForMainFrame == false) return;
            setState(() {
              _isLoading = false;
              _error = 'Không tải được trang thanh toán. Vui lòng kiểm tra kết nối và thử lại.';
            });
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.checkoutUrl));
  }

  NavigationDecision _onNavigationRequest(NavigationRequest request) {
    if (isPayosReturnUrl(request.url, _returnUrls)) {
      // The exit dialog may be on top: close it first so the pop below
      // closes this screen, not the dialog.
      if (_isConfirmingExit) Navigator.of(context).pop(false);
      Navigator.of(context).pop();
      return NavigationDecision.prevent;
    }
    final uri = Uri.tryParse(request.url);
    if (uri == null) return NavigationDecision.prevent;
    if (uri.scheme == 'http' || uri.scheme == 'https' || uri.scheme == 'about') return NavigationDecision.navigate;
    // `momo://…`, a banking app's own scheme, `intent://…`: a WebView can't
    // open these itself, so hand them to the OS.
    _openExternally(uri);
    return NavigationDecision.prevent;
  }

  Future<void> _openExternally(Uri uri) async {
    var opened = false;
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      opened = false;
    }
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không mở được ứng dụng ngân hàng. Bạn có thể quét mã QR bằng ứng dụng ngân hàng.')),
      );
    }
  }

  void _retry() {
    setState(() {
      _error = null;
      _isLoading = true;
    });
    _controller.loadRequest(Uri.parse(widget.checkoutUrl));
  }

  /// System Back: step back inside the payment page first.
  Future<void> _handleBack() async {
    final canGoBack = await _controller.canGoBack();
    if (!mounted) return;
    if (canGoBack) {
      await _controller.goBack();
    } else {
      await _close();
    }
  }

  /// Asks before leaving a live payment page; a failed load has nothing to lose.
  Future<void> _close() async {
    if (_error != null) return Navigator.of(context).pop();
    if (_isConfirmingExit) return;
    _isConfirmingExit = true;
    final leave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Thoát thanh toán?'),
        content: const Text('Đơn hàng đã được tạo. Bạn có thể thanh toán lại trong chi tiết đơn.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Ở lại')),
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: const Text('Thoát')),
        ],
      ),
    );
    _isConfirmingExit = false;
    if (leave == true && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBack();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(icon: const Icon(Icons.close), tooltip: 'Đóng', onPressed: _close),
          title: const Text('Thanh toán PayOS'),
        ),
        body: Stack(
          children: [
            if (_error == null)
              WebViewWidget(controller: _controller)
            else
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.error_outline, size: 40, color: AppColors.destructive),
                      const SizedBox(height: AppSpacing.md),
                      Text(_error!, textAlign: TextAlign.center),
                      const SizedBox(height: AppSpacing.md),
                      AppButton(label: 'Thử lại', onPressed: _retry),
                    ],
                  ),
                ),
              ),
            if (_isLoading && _error == null) const LinearProgressIndicator(),
          ],
        ),
      ),
    );
  }
}
