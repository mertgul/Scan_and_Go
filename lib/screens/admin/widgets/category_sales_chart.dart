import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../../models/receipt.dart';

class CategorySalesChart extends StatefulWidget {
  final List<Receipt> receipts;
  final bool isDark;
  final bool isTurkish;

  const CategorySalesChart({
    super.key,
    required this.receipts,
    required this.isDark,
    required this.isTurkish,
  });

  @override
  State<CategorySalesChart> createState() => _CategorySalesChartState();
}

class _CategorySalesChartState extends State<CategorySalesChart> {
  int _touchedIndex = -1;

  @override
  Widget build(BuildContext context) {
    // 1. Kategori bazında toplam satışları hesapla
    final Map<String, double> categorySales = {};
    double totalSales = 0;

    for (var r in widget.receipts) {
      for (var item in r.items) {
        final rawCat = widget.isTurkish
            ? (item.product.turkishCategory.isEmpty ? 'Diğer' : item.product.turkishCategory)
            : (item.product.category.isEmpty ? 'Other' : item.product.category);
        
        // Eğer reyon detayı parantez içinde varsa temizle: "Meyve (A Reyonu)" -> "Meyve"
        final cat = rawCat.contains('(') ? rawCat.split('(')[0].trim() : rawCat;

        final price = item.product.discountPrice ?? item.product.price;
        final salesAmount = price * item.quantity;
        categorySales[cat] = (categorySales[cat] ?? 0.0) + salesAmount;
        totalSales += salesAmount;
      }
    }

    // 2. Kategorileri en yüksek ciroya göre sırala
    final sortedCategories = categorySales.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final List<_CategoryData> chartSections = [];
    final colors = [
      Colors.teal,
      Colors.blueAccent,
      Colors.amber.shade700,
      Colors.purple,
      Colors.pink,
      Colors.grey,
    ];

    for (int i = 0; i < sortedCategories.length; i++) {
      if (i < 5) {
        chartSections.add(_CategoryData(
          name: sortedCategories[i].key,
          value: sortedCategories[i].value,
          color: colors[i % colors.length],
        ));
      } else {
        // Geri kalanları "Diğer" grubunda topla
        final othersLabel = widget.isTurkish ? 'Diğer' : 'Others';
        final existingOthersIdx = chartSections.indexWhere((s) => s.name == othersLabel);
        if (existingOthersIdx >= 0) {
          chartSections[existingOthersIdx].value += sortedCategories[i].value;
        } else {
          chartSections.add(_CategoryData(
            name: othersLabel,
            value: sortedCategories[i].value,
            color: colors[5],
          ));
        }
      }
    }

    final cardColor = widget.isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final borderColor = widget.isDark ? Colors.grey.shade800 : Colors.grey.shade100;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.isTurkish ? 'Kategori Bazlı Satış Dağılımı' : 'Sales by Category',
            style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 24),
          if (totalSales == 0)
            SizedBox(
              height: 200,
              child: Center(
                child: Text(
                  widget.isTurkish ? 'Henüz veri bulunmuyor.' : 'No data available yet.',
                  style: GoogleFonts.outfit(color: Colors.grey),
                ),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth > 550;
                final pieSize = isWide ? 180.0 : 150.0;

                final sections = List.generate(chartSections.length, (i) {
                  final isTouched = i == _touchedIndex;
                  final radius = isTouched ? 45.0 : 35.0;
                  final percent = totalSales > 0 ? (chartSections[i].value / totalSales) * 100 : 0.0;

                  return PieChartSectionData(
                    color: chartSections[i].color,
                    value: chartSections[i].value,
                    radius: radius,
                    title: isTouched ? '${percent.toStringAsFixed(1)}%' : '',
                    titleStyle: GoogleFonts.outfit(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  );
                });

                final chartWidget = SizedBox(
                  height: pieSize,
                  width: pieSize,
                  child: PieChart(
                    PieChartData(
                      pieTouchData: PieTouchData(
                        touchCallback: (FlTouchEvent event, pieTouchResponse) {
                          setState(() {
                            if (!event.isInterestedForInteractions ||
                                pieTouchResponse == null ||
                                pieTouchResponse.touchedSection == null) {
                              _touchedIndex = -1;
                              return;
                            }
                            _touchedIndex = pieTouchResponse.touchedSection!.touchedSectionIndex;
                          });
                        },
                      ),
                      borderData: FlBorderData(show: false),
                      sectionsSpace: 3,
                      centerSpaceRadius: isWide ? 45 : 35,
                      sections: sections,
                    ),
                  ),
                );

                final legendsWidget = Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: List.generate(chartSections.length, (i) {
                    final section = chartSections[i];
                    final isTouched = i == _touchedIndex;
                    final percent = totalSales > 0 ? (section.value / totalSales) * 100 : 0.0;

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4.0),
                      child: Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: section.color,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              section.name,
                              style: GoogleFonts.outfit(
                                fontSize: 13,
                                fontWeight: isTouched ? FontWeight.bold : FontWeight.w500,
                                color: isTouched
                                    ? (widget.isDark ? Colors.white : Colors.black)
                                    : (widget.isDark ? Colors.grey.shade400 : Colors.grey.shade800),
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${section.value.toStringAsFixed(1)} TL (${percent.toStringAsFixed(1)}%)',
                            style: GoogleFonts.shareTechMono(
                              fontSize: 12,
                              fontWeight: isTouched ? FontWeight.bold : FontWeight.normal,
                              color: isTouched
                                  ? (widget.isDark ? Colors.white : Colors.black)
                                  : Colors.grey,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                );

                if (isWide) {
                  return Row(
                    children: [
                      chartWidget,
                      const SizedBox(width: 24),
                      Expanded(child: legendsWidget),
                    ],
                  );
                } else {
                  return Column(
                    children: [
                      Center(child: chartWidget),
                      const SizedBox(height: 20),
                      legendsWidget,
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

class _CategoryData {
  final String name;
  double value;
  final Color color;

  _CategoryData({
    required this.name,
    required this.value,
    required this.color,
  });
}
