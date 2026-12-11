import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/skeleton.dart';
import '../../../../core/api/loyalty_service.dart';
import '../../data/models/loyalty_transactions_response.dart';
import '../../domain/entities/loyalty.dart';
import '../../../../core/network/api_error_messages.dart';

class CustomerLoyaltyHistoryScreen extends StatefulWidget {
  const CustomerLoyaltyHistoryScreen({super.key});

  @override
  State<CustomerLoyaltyHistoryScreen> createState() => _CustomerLoyaltyHistoryScreenState();
}

class _CustomerLoyaltyHistoryScreenState extends State<CustomerLoyaltyHistoryScreen> {
  static const _pageSize = 20;

  final _loyaltyService = LoyaltyService();
  final _scrollController = ScrollController();

  LoyaltyBalance? _balance;
  List<LoyaltyTransaction> _transactions = [];
  int _nextPage = 0;
  bool _hasNextPage = true;
  bool _isLoading = true;
  bool _isLoadingMore = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _load();
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_isLoadingMore || !_hasNextPage) return;
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 200) {
      _loadMore();
    }
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([_loyaltyService.getBalance(), _loyaltyService.getTransactions(page: 0, size: _pageSize)]);
      if (!mounted) return;
      final balance = results[0] as LoyaltyBalance;
      final page = results[1] as LoyaltyTransactionsResponse;
      setState(() {
        _balance = balance;
        _transactions = page.data;
        _hasNextPage = page.hasNextPage;
        _nextPage = 1;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = displayErrorMessage(e, fallback: 'Không thể tải điểm thưởng.');
        _isLoading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    setState(() => _isLoadingMore = true);
    try {
      final page = await _loyaltyService.getTransactions(page: _nextPage, size: _pageSize);
      if (!mounted) return;
      setState(() {
        _transactions = [..._transactions, ...page.data];
        _hasNextPage = page.hasNextPage;
        _nextPage += 1;
        _isLoadingMore = false;
      });
    } catch (_) {
      if (!mounted) return;
      // A failed "load more" shouldn't disrupt what's already on screen —
      // just stop trying; the user can retry by scrolling again.
      setState(() => _isLoadingMore = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Điểm thưởng')),
      body: _isLoading
          ? const _LoyaltySkeleton()
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_error!, textAlign: TextAlign.center, style: theme.bodyMedium),
                    const SizedBox(height: AppSpacing.md),
                    OutlinedButton(onPressed: _load, child: const Text('Thử lại')),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                controller: _scrollController,
                padding: const EdgeInsets.all(AppSpacing.base),
                children: [
                  if (_balance != null) _BalanceCard(balance: _balance!),
                  const SizedBox(height: AppSpacing.lg),
                  Text('Lịch sử giao dịch', style: theme.titleMedium),
                  const SizedBox(height: AppSpacing.sm),
                  if (_transactions.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
                      child: Center(child: Text('Chưa có giao dịch điểm thưởng nào.', style: theme.bodyMedium)),
                    )
                  else
                    for (final tx in _transactions) ...[
                      _TransactionTile(transaction: tx),
                      const SizedBox(height: AppSpacing.sm),
                    ],
                  if (_isLoadingMore)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                ],
              ),
            ),
    );
  }
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({required this.balance});

  final LoyaltyBalance balance;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.stars_rounded, color: AppColors.primary),
              const SizedBox(width: AppSpacing.sm),
              Text('Số dư điểm', style: theme.bodyMedium),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text('${balance.balance}', style: theme.headlineMedium?.copyWith(color: AppColors.primary)),
          const Divider(height: AppSpacing.lg),
          _PriceRow(label: 'Nhận diện ảnh nguyên liệu', price: balance.ingredientImagePrice),
          const SizedBox(height: AppSpacing.xs),
          _PriceRow(label: 'Trích xuất công thức từ video', price: balance.recipeVideoPrice),
        ],
      ),
    );
  }
}

class _PriceRow extends StatelessWidget {
  const _PriceRow({required this.label, required this.price});

  final String label;
  final int price;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(child: Text(label, style: theme.bodySmall)),
        Text('$price điểm', style: theme.bodySmall?.copyWith(fontWeight: FontWeight.w600)),
      ],
    );
  }
}

class _TransactionTile extends StatelessWidget {
  const _TransactionTile({required this.transaction});

  final LoyaltyTransaction transaction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final isCredit = transaction.points >= 0;
    return AppCard(
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: AppColors.muted,
            child: Icon(_iconFor(transaction.type), size: 20, color: AppColors.primary),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_labelFor(transaction.type), style: theme.bodyMedium),
                if (transaction.note != null && transaction.note!.isNotEmpty)
                  Text(transaction.note!, style: theme.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                Text(_formatDate(transaction.createdAt), style: theme.bodySmall),
              ],
            ),
          ),
          Text(
            '${isCredit ? '+' : ''}${transaction.points}',
            style: theme.titleMedium?.copyWith(
              color: isCredit ? AppColors.success : AppColors.mutedForeground,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  String _labelFor(LoyaltyTransactionType type) {
    switch (type) {
      case LoyaltyTransactionType.welcome:
        return 'Điểm thưởng chào mừng';
      case LoyaltyTransactionType.orderEarn:
        return 'Tích điểm từ đơn hàng';
      case LoyaltyTransactionType.aiSpend:
        return 'Sử dụng tính năng AI';
      case LoyaltyTransactionType.aiRefundError:
        return 'Hoàn điểm do lỗi AI';
      case LoyaltyTransactionType.aiRefundPurchase:
        return 'Hoàn điểm (đã mua)';
      case LoyaltyTransactionType.unknown:
        return 'Giao dịch điểm thưởng';
    }
  }

  IconData _iconFor(LoyaltyTransactionType type) {
    switch (type) {
      case LoyaltyTransactionType.welcome:
        return Icons.card_giftcard;
      case LoyaltyTransactionType.orderEarn:
        return Icons.shopping_bag_outlined;
      case LoyaltyTransactionType.aiSpend:
        return Icons.auto_awesome;
      case LoyaltyTransactionType.aiRefundError:
      case LoyaltyTransactionType.aiRefundPurchase:
        return Icons.replay;
      case LoyaltyTransactionType.unknown:
        return Icons.stars_outlined;
    }
  }

  String _formatDate(DateTime date) {
    final local = date.toLocal();
    return '${local.day}/${local.month}/${local.year} ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }
}

/// First-load placeholder: balance card (label, big number, two price rows)
/// then transaction cards (round icon, label + date, points on the right).
class _LoyaltySkeleton extends StatelessWidget {
  const _LoyaltySkeleton();

  static Widget _priceRow(double labelWidth) {
    return Row(
      children: [
        AppSkeleton(width: labelWidth, height: 12, borderRadius: 6),
        const Spacer(),
        const AppSkeleton(width: 56, height: 12, borderRadius: 6),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Đang tải điểm thưởng',
      liveRegion: true,
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.base),
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    AppSkeleton.circle(size: 24),
                    SizedBox(width: AppSpacing.sm),
                    AppSkeleton(width: 80, height: 14, borderRadius: 7),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                const AppSkeleton(width: 96, height: 32, borderRadius: 8),
                const Divider(height: AppSpacing.lg),
                _priceRow(170),
                const SizedBox(height: AppSpacing.sm),
                _priceRow(140),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          const AppSkeleton(width: 140, height: 16, borderRadius: 8),
          const SizedBox(height: AppSpacing.sm),
          for (var i = 0; i < 5; i++) ...[
            AppCard(
              child: Row(
                children: [
                  const AppSkeleton.circle(size: 40),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppSkeleton(width: 150.0 - (i % 3) * 20, height: 14, borderRadius: 7),
                        const SizedBox(height: 6),
                        const AppSkeleton(width: 90, height: 12, borderRadius: 6),
                      ],
                    ),
                  ),
                  const AppSkeleton(width: 40, height: 18, borderRadius: 9),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
        ],
      ),
    );
  }
}
