import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../../../widgets/app_cached_image.dart';
import '../../../models/product.dart';
import '../../../providers/localization_provider.dart';
import '../../../providers/theme_provider.dart';
import '../../../providers/currency_provider.dart';
import '../../../services/object_detection_service.dart';

class ObjectDetectionDialog extends StatefulWidget {
  const ObjectDetectionDialog({super.key});

  @override
  State<ObjectDetectionDialog> createState() => _ObjectDetectionDialogState();
}

class _ObjectDetectionDialogState extends State<ObjectDetectionDialog> {
  bool _isLoading = true;
  List<DetectedObject> _predictions = [];
  DetectedObject? _selectedObject;
  double _weight = 1.0; // in kg
  int _quantity = 1; // for pieces (e.g., simit)

  @override
  void initState() {
    super.initState();
    _runDetection();
  }

  Future<void> _runDetection({String? mockTag}) async {
    setState(() {
      _isLoading = true;
      _selectedObject = null;
    });
    final results = await ObjectDetectionService.detectObjects(mockTag: mockTag);
    setState(() {
      _predictions = results;
      _selectedObject = results.isNotEmpty ? results.first : null;
      _isLoading = false;
      // Reset weight or quantity based on item type
      if (_selectedObject?.product.id == 'simit') {
        _quantity = 1;
      } else {
        _weight = 1.0;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final loc = Provider.of<LocalizationProvider>(context);
    final theme = Provider.of<ThemeProvider>(context);
    final currency = Provider.of<CurrencyProvider>(context);
    final isDark = theme.isDarkMode;

    final primaryColor = isDark ? const Color(0xFF2DD4BF) : const Color(0xFF0F766E);
    final cardColor = isDark ? const Color(0xFF1E293B) : Colors.white;

    return Dialog(
      backgroundColor: cardColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Row(
                children: [
                  Icon(Icons.auto_awesome, color: primaryColor),
                  const SizedBox(width: 8),
                  Text(
                    loc.isTurkish ? 'Yapay Zeka Nesne Tanıma' : 'AI Object Detection',
                    style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 18),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Viewfinder simulation
              Container(
                height: 160,
                decoration: BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: primaryColor.withValues(alpha: 0.3), width: 2),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // Simulated camera texture / background image representing product
                    if (!_isLoading && _selectedObject != null)
                      Opacity(
                        opacity: 0.6,
                        child: AppCachedImage(
                          imageUrl: _selectedObject!.product.imageUrl,
                          width: double.infinity,
                          height: double.infinity,
                          fit: BoxFit.cover,
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    
                    // Scanning target box
                    Container(
                      width: 130,
                      height: 130,
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: _isLoading ? Colors.teal : Colors.greenAccent,
                          width: 2,
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),

                    if (_isLoading)
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const CircularProgressIndicator(color: Colors.teal),
                          const SizedBox(height: 12),
                          Text(
                            loc.isTurkish ? 'Görüntü analiz ediliyor...' : 'Analyzing stream...',
                            style: GoogleFonts.outfit(color: Colors.white70, fontSize: 12),
                          ),
                        ],
                      )
                    else if (_selectedObject != null)
                      Positioned(
                        bottom: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.black87,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '${loc.isTurkish ? _selectedObject!.product.turkishName : _selectedObject!.product.name} (${(_selectedObject!.confidence * 100).toStringAsFixed(0)}%)',
                            style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Mock scan controller (for emulator testing)
              Text(
                loc.isTurkish ? 'Simüle Edilecek Nesne (Test Modu)' : 'Object to Simulate (Test Mode)',
                style: GoogleFonts.outfit(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey),
              ),
              const SizedBox(height: 6),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildMockButton('apple', '🍎 ${loc.isTurkish ? 'Elma' : 'Apple'}'),
                    const SizedBox(width: 8),
                    _buildMockButton('tomato', '🍅 ${loc.isTurkish ? 'Domates' : 'Tomato'}'),
                    const SizedBox(width: 8),
                    _buildMockButton('cucumber', '🥒 ${loc.isTurkish ? 'Salatalık' : 'Cucumber'}'),
                    const SizedBox(width: 8),
                    _buildMockButton('banana', '🍌 ${loc.isTurkish ? 'Muz' : 'Banana'}'),
                    const SizedBox(width: 8),
                    _buildMockButton('simit', '🥯 ${loc.isTurkish ? 'Simit' : 'Simit'}'),
                  ],
                ),
              ),
              const Divider(height: 24),

              if (!_isLoading && _selectedObject != null) ...[
                // List predicted objects
                Text(
                  loc.isTurkish ? 'AI Tahmin Sonuçları' : 'AI Prediction Results',
                  style: GoogleFonts.outfit(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey),
                ),
                const SizedBox(height: 8),
                Column(
                  children: _predictions.map((pred) {
                    final isSelected = _selectedObject?.product.id == pred.product.id;
                    final predName = loc.isTurkish ? pred.product.turkishName : pred.product.name;
                    return Semantics(
                      button: true,
                      selected: isSelected,
                      label: '$predName, %${(pred.confidence * 100).toStringAsFixed(0)} ${loc.isTurkish ? "doğruluk" : "confidence"}',
                      child: InkWell(
                        onTap: () {
                          setState(() {
                            _selectedObject = pred;
                            if (_selectedObject?.product.id == 'simit') {
                              _quantity = 1;
                            } else {
                              _weight = 1.0;
                            }
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                          margin: const EdgeInsets.only(bottom: 6),
                          decoration: BoxDecoration(
                            color: isSelected ? primaryColor.withValues(alpha: 0.1) : Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isSelected ? primaryColor : Colors.transparent,
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  predName,
                                  style: GoogleFonts.outfit(fontWeight: isSelected ? FontWeight.bold : FontWeight.normal),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Row(
                                children: [
                                  Container(
                                    width: 60,
                                    height: 6,
                                    decoration: BoxDecoration(
                                      color: isDark ? Colors.grey.shade800 : Colors.grey.shade200,
                                      borderRadius: BorderRadius.circular(3),
                                    ),
                                    alignment: Alignment.centerLeft,
                                    child: Container(
                                      width: 60 * pred.confidence,
                                      decoration: BoxDecoration(
                                        color: isSelected ? primaryColor : Colors.grey,
                                        borderRadius: BorderRadius.circular(3),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '${(pred.confidence * 100).toStringAsFixed(0)}%',
                                    style: GoogleFonts.shareTechMono(
                                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                      color: isSelected ? primaryColor : Colors.grey,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const Divider(height: 24),

                // Weight or Quantity Selection
                if (_selectedObject!.product.id == 'simit') ...[
                  // Piece counter for Simit
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              loc.isTurkish ? 'Adet Seçimi' : 'Quantity Selection',
                              style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 14),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${currency.format(_selectedObject!.product.price)} / ${loc.isTurkish ? 'Adet' : 'Piece'}',
                              style: GoogleFonts.outfit(fontSize: 11, color: Colors.grey),
                            ),
                          ],
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Semantics(
                            button: true,
                            label: loc.isTurkish ? 'Adet azalt' : 'Decrease quantity',
                            child: IconButton(
                              icon: const Icon(Icons.remove_circle_outline),
                              onPressed: _quantity > 1 ? () => setState(() => _quantity--) : null,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4.0),
                            child: Text(
                              '$_quantity',
                              style: GoogleFonts.shareTechMono(fontWeight: FontWeight.bold, fontSize: 18),
                            ),
                          ),
                          Semantics(
                            button: true,
                            label: loc.isTurkish ? 'Adet artır' : 'Increase quantity',
                            child: IconButton(
                              icon: const Icon(Icons.add_circle_outline),
                              onPressed: () => setState(() => _quantity++),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ] else ...[
                  // Weight slider for produce
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              loc.isTurkish ? 'Ağırlık Belirleyin' : 'Specify Weight',
                              style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 14),
                            ),
                          ),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '${_weight.toStringAsFixed(2)} kg',
                              style: GoogleFonts.shareTechMono(fontWeight: FontWeight.bold, fontSize: 16, color: primaryColor),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${currency.format(_selectedObject!.product.price)} / kg',
                        style: GoogleFonts.outfit(fontSize: 11, color: Colors.grey),
                      ),
                      Semantics(
                        label: '${loc.isTurkish ? "Ağırlık ayarı" : "Weight adjustment"}: ${_weight.toStringAsFixed(2)} kg',
                        child: Slider.adaptive(
                          min: 0.1,
                          max: 5.0,
                          divisions: 98,
                          activeColor: primaryColor,
                          value: _weight,
                          onChanged: (val) => setState(() => _weight = double.parse(val.toStringAsFixed(2))),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),

                // Final summary amount card
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.black26 : Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          loc.isTurkish ? 'Toplam Tutar:' : 'Total Amount:',
                          style: GoogleFonts.outfit(fontWeight: FontWeight.w600, fontSize: 14),
                        ),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          currency.format(
                            _selectedObject!.product.id == 'simit'
                                ? _selectedObject!.product.price * _quantity
                                : _selectedObject!.product.price * _weight,
                          ),
                          style: GoogleFonts.shareTechMono(
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                            color: primaryColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 24),

              // Actions
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(loc.translate('cancel')),
                  ),
                  const SizedBox(width: 8),
                  Semantics(
                    button: true,
                    label: loc.isTurkish ? 'Tanınan ürünü sepete ekle' : 'Add detected product to cart',
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: (_isLoading || _selectedObject == null)
                          ? null
                          : () {
                              final baseProd = _selectedObject!.product;
                              
                              // Calculate values for custom weighted product
                              final String formattedWeight = baseProd.id == 'simit'
                                  ? '$_quantity ${loc.isTurkish ? 'Adet' : 'Pcs'}'
                                  : '${_weight.toStringAsFixed(2)} kg';
                              final double calculatedPrice = baseProd.id == 'simit'
                                  ? baseProd.price * _quantity
                                  : baseProd.price * _weight;

                              // Create customized Product model representing weight / pieces
                              final customizedProduct = Product(
                                id: 'weighted_${baseProd.id}_${DateTime.now().millisecondsSinceEpoch}',
                                barcode: baseProd.barcode,
                                name: '${baseProd.name} ($formattedWeight)',
                                turkishName: '${baseProd.turkishName} ($formattedWeight)',
                                description: baseProd.description,
                                turkishDescription: baseProd.turkishDescription,
                                price: calculatedPrice,
                                costPrice: calculatedPrice * 0.6,
                                imageUrl: baseProd.imageUrl,
                                category: baseProd.category,
                                turkishCategory: baseProd.turkishCategory,
                              );

                              Navigator.pop(context, customizedProduct);
                            },
                      child: Text(loc.isTurkish ? 'Sepete Ekle' : 'Add to Cart'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMockButton(String tag, String label) {
    final isSelected = _selectedObject?.product.id == tag;
    return InkWell(
      onTap: () => _runDetection(mockTag: tag),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? Colors.teal : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.teal),
        ),
        child: Text(
          label,
          style: GoogleFonts.outfit(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: isSelected ? Colors.white : Colors.teal,
          ),
        ),
      ),
    );
  }
}
