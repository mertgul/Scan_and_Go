import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../../models/receipt.dart';

class WeeklySalesChart extends StatelessWidget {
  final List<Receipt> receipts;
  final bool isDark;
  final bool isTurkish;

  const WeeklySalesChart({
    super.key,
    required this.receipts,
    required this.isDark,
    required this.isTurkish,
  });

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final List<DateTime> pastDays = List.generate(7, (i) => today.subtract(Duration(days: 6 - i)));
    
    final Map<DateTime, double> salesByDay = {for (var day in pastDays) day: 0.0};
    
    for (var r in receipts) {
      final rDay = DateTime(r.date.year, r.date.month, r.date.day);
      if (salesByDay.containsKey(rDay)) {
        salesByDay[rDay] = salesByDay[rDay]! + r.totalAmount;
      }
    }

    final spots = List.generate(7, (i) {
      final day = pastDays[i];
      return FlSpot(i.toDouble(), salesByDay[day]!);
    });

    final maxSales = salesByDay.values.fold(10.0, (prev, val) => val > prev ? val : prev);
    final hasData = salesByDay.values.any((value) => value > 0);

    final primaryColor = Theme.of(context).colorScheme.primary;
    final secondaryColor = Theme.of(context).colorScheme.secondary;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isDark ? Colors.grey.shade800 : Colors.grey.shade100),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isTurkish ? 'Haftalık Satış Analizi' : 'Weekly Sales Analysis',
            style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 24),
          if (!hasData)
            SizedBox(
              height: 200,
              child: Center(
                child: Text(
                  isTurkish
                      ? 'Son 7 günde satış verisi bulunmuyor.'
                      : 'No sales data for the last 7 days.',
                  style: GoogleFonts.outfit(color: Colors.grey),
                ),
              ),
            )
          else
            SizedBox(
            height: 200,
            child: LineChart(
              LineChartData(
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: maxSales / 4,
                  getDrawingHorizontalLine: (value) {
                    return FlLine(
                      color: isDark ? Colors.grey.shade800 : Colors.grey.shade200,
                      strokeWidth: 1,
                      dashArray: [5, 5],
                    );
                  },
                ),
                titlesData: FlTitlesData(
                  show: true,
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 30,
                      interval: 1,
                      getTitlesWidget: (value, meta) {
                        final idx = value.toInt();
                        if (idx < 0 || idx >= 7) return const SizedBox.shrink();
                        final date = pastDays[idx];
                        final dayName = _getDayName(date.weekday, isTurkish);
                        return SideTitleWidget(
                          axisSide: meta.axisSide,
                          space: 8,
                          child: Text(
                            dayName,
                            style: GoogleFonts.outfit(
                              color: Colors.grey,
                              fontWeight: FontWeight.w500,
                              fontSize: 12,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 50,
                      getTitlesWidget: (value, meta) {
                        return SideTitleWidget(
                          axisSide: meta.axisSide,
                          space: 8,
                          child: Text(
                            '${value.toStringAsFixed(0)} ₺',
                            style: GoogleFonts.outfit(
                              color: Colors.grey,
                              fontSize: 10,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                borderData: FlBorderData(show: false),
                minX: 0,
                maxX: 6,
                minY: 0,
                maxY: maxSales * 1.15,
                lineTouchData: LineTouchData(
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipColor: (touchedSpot) => isDark ? const Color(0xFF334155) : const Color(0xFFCCFBF1),
                    getTooltipItems: (touchedSpots) {
                      return touchedSpots.map((spot) {
                        return LineTooltipItem(
                          '${spot.y.toStringAsFixed(2)} TL',
                          GoogleFonts.outfit(
                            color: isDark ? Colors.white : const Color(0xFF0F766E),
                            fontWeight: FontWeight.bold,
                          ),
                        );
                      }).toList();
                    },
                  ),
                ),
                lineBarsData: [
                  LineChartBarData(
                    spots: spots,
                    isCurved: true,
                    gradient: LinearGradient(
                      colors: [primaryColor, secondaryColor],
                    ),
                    barWidth: 4,
                    isStrokeCapRound: true,
                    dotData: const FlDotData(show: true),
                    belowBarData: BarAreaData(
                      show: true,
                      gradient: LinearGradient(
                        colors: [
                          primaryColor.withValues(alpha: 0.25),
                          secondaryColor.withValues(alpha: 0.05),
                        ],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _getDayName(int weekday, bool isTurkish) {
    if (isTurkish) {
      switch (weekday) {
        case DateTime.monday: return 'Pzt';
        case DateTime.tuesday: return 'Sal';
        case DateTime.wednesday: return 'Çar';
        case DateTime.thursday: return 'Per';
        case DateTime.friday: return 'Cum';
        case DateTime.saturday: return 'Cmt';
        case DateTime.sunday: return 'Paz';
        default: return '';
      }
    } else {
      switch (weekday) {
        case DateTime.monday: return 'Mon';
        case DateTime.tuesday: return 'Tue';
        case DateTime.wednesday: return 'Wed';
        case DateTime.thursday: return 'Thu';
        case DateTime.friday: return 'Fri';
        case DateTime.saturday: return 'Sat';
        case DateTime.sunday: return 'Sun';
        default: return '';
      }
    }
  }
}
