import 'package:flutter/material.dart';
import '../../../models/receipt.dart';
import '../../../models/product.dart';
import '../../../providers/localization_provider.dart';
import '../widgets/weekly_sales_chart.dart';
import '../widgets/category_sales_chart.dart';
import '../widgets/payment_breakdown_card.dart';
import '../widgets/recent_transactions_card.dart';
import '../widgets/kpi_card.dart';
import '../widgets/low_stock_alert_card.dart';
import '../widgets/conflict_alert_card.dart';

class DashboardTab extends StatelessWidget {
  final double totalSales;
  final double totalProfit;
  final int totalTx;
  final int productsCount;
  final double avgTicketSize;
  final Map<String, double> paymentBreakdown;
  final List<Receipt> receipts;
  final List<Product> products;
  final List<Map<String, dynamic>> conflicts;
  final bool isDark;
  final LocalizationProvider localization;
  final Function(Receipt) onViewReceiptDetail;
  final VoidCallback onViewAllTransactions;
  final VoidCallback onRefresh;

  const DashboardTab({
    super.key,
    required this.totalSales,
    required this.totalProfit,
    required this.totalTx,
    required this.productsCount,
    required this.avgTicketSize,
    required this.paymentBreakdown,
    required this.receipts,
    required this.products,
    required this.conflicts,
    required this.isDark,
    required this.localization,
    required this.onViewReceiptDetail,
    required this.onViewAllTransactions,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final lowStockProducts = products
        .where((p) => p.stockQuantity < 5 && p.stockQuantity >= 0)
        .toList()
      ..sort((a, b) => a.stockQuantity.compareTo(b.stockQuantity));
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final int crossAxisCount = constraints.maxWidth > 900
                  ? 5
                  : (constraints.maxWidth > 600 ? 3 : (constraints.maxWidth > 480 ? 2 : 1));
              final double cardWidth = (constraints.maxWidth - (10 * (crossAxisCount - 1))) / crossAxisCount;
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  KpiCard(
                    title: localization.translate('total_sales'),
                    value: '${totalSales.toStringAsFixed(2)} TL',
                    icon: Icons.monetization_on,
                    color: Colors.teal,
                    width: cardWidth,
                    isDark: isDark,
                  ),
                  KpiCard(
                    title: localization.translate('total_profit'),
                    value: '${totalProfit.toStringAsFixed(2)} TL',
                    icon: Icons.trending_up,
                    color: Colors.green.shade600,
                    width: cardWidth,
                    isDark: isDark,
                  ),
                  KpiCard(
                    title: localization.translate('total_tx'),
                    value: totalTx.toString(),
                    icon: Icons.shopping_basket,
                    color: Colors.blueAccent,
                    width: cardWidth,
                    isDark: isDark,
                  ),
                  KpiCard(
                    title: localization.translate('product_count'),
                    value: productsCount.toString(),
                    icon: Icons.inventory_2,
                    color: Colors.purple,
                    width: cardWidth,
                    isDark: isDark,
                  ),
                  KpiCard(
                    title: localization.translate('avg_ticket'),
                    value: '${avgTicketSize.toStringAsFixed(2)} TL',
                    icon: Icons.analytics,
                    color: Colors.amber.shade800,
                    width: cardWidth,
                    isDark: isDark,
                  ),
                ],
              );
            },
          ),
          if (conflicts.isNotEmpty) ...[
            const SizedBox(height: 24),
            ConflictAlertCard(
              items: conflicts,
              isDark: isDark,
              localization: localization,
              onRefresh: onRefresh,
            ),
          ],
          if (lowStockProducts.isNotEmpty) ...[
            const SizedBox(height: 24),
            LowStockAlertCard(
              items: lowStockProducts,
              isDark: isDark,
              localization: localization,
            ),
          ],
          const SizedBox(height: 24),
          WeeklySalesChart(receipts: receipts, isDark: isDark, isTurkish: localization.isTurkish),
          const SizedBox(height: 24),
          CategorySalesChart(receipts: receipts, isDark: isDark, isTurkish: localization.isTurkish),
          const SizedBox(height: 24),
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth > 750) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 4,
                      child: PaymentBreakdownCard(
                        totalSales: totalSales,
                        paymentBreakdown: paymentBreakdown,
                        isDark: isDark,
                        isTurkish: localization.isTurkish,
                      ),
                    ),
                    const SizedBox(width: 20),
                    Expanded(
                      flex: 6,
                      child: RecentTransactionsCard(
                        receipts: receipts,
                        isDark: isDark,
                        isTurkish: localization.isTurkish,
                        onViewReceiptDetail: onViewReceiptDetail,
                        onViewAllTransactions: onViewAllTransactions,
                      ),
                    ),
                  ],
                );
              } else {
                return Column(
                  children: [
                    PaymentBreakdownCard(
                      totalSales: totalSales,
                      paymentBreakdown: paymentBreakdown,
                      isDark: isDark,
                      isTurkish: localization.isTurkish,
                    ),
                    const SizedBox(height: 20),
                    RecentTransactionsCard(
                      receipts: receipts,
                      isDark: isDark,
                      isTurkish: localization.isTurkish,
                      onViewReceiptDetail: onViewReceiptDetail,
                      onViewAllTransactions: onViewAllTransactions,
                    ),
                  ],
                );
              }
            },
          ),
        ],
      ),
    );
  }
}
