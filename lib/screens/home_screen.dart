import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/theme/app_colors.dart';
import '../providers/cart_provider.dart';
import '../providers/localization_provider.dart';
import '../utils/image_precache_helper.dart';
import 'scanner_screen.dart';
import 'cart_screen.dart';
import 'profile_screen.dart';
import 'favorites/favorites_screen.dart';
import 'home/categories_screen.dart';
import 'home/home_view.dart';
import 'home/models/home_category.dart';
import '../widgets/offline_banner.dart';
import '../widgets/voice_assistant_widget.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;
  HomeCategory? _selectedCategory;
  final Set<int> _visitedTabs = {0};

  void _openScanner() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ScannerScreen()),
    );
  }

  void _openCategories(HomeCategory? category) {
    setState(() {
      _selectedCategory = category;
      _currentIndex = 1;
      _visitedTabs.add(1);
    });
  }

  void _selectTab(int index, {bool resetCategory = false}) {
    setState(() {
      if (resetCategory) _selectedCategory = null;
      _currentIndex = index;
      _visitedTabs.add(index);
    });
  }

  @override
  Widget build(BuildContext context) {
    ImagePrecacheHelper.precacheProductImages(context);

    final localization = Provider.of<LocalizationProvider>(context);
    final totalItems = context.select<CartProvider, int>((c) => c.totalItems);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isTr = localization.isTurkish;

    Widget buildTab(int index) {
      if (!_visitedTabs.contains(index)) {
        return const SizedBox.shrink();
      }
      switch (index) {
        case 0:
          return HomeView(
            onOpenScanner: _openScanner,
            onOpenCategories: _openCategories,
          );
        case 1:
          return CategoriesScreen(
            initialCategory: _selectedCategory,
            onOpenScanner: _openScanner,
          );
        case 2:
          return CartScreen(onOpenScanner: _openScanner);
        case 3:
          return const FavoritesScreen();
        case 4:
        default:
          return const ProfileScreen();
      }
    }

    return Scaffold(
      body: Column(
        children: [
          const OfflineBanner(),
          Expanded(
            child: IndexedStack(
              index: _currentIndex,
              children: List<Widget>.generate(5, buildTab),
            ),
          ),
        ],
      ),
      floatingActionButton: const VoiceAssistantWidget(),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: isDark ? AppColors.cardDark : Colors.white,
          border: Border(
            top: BorderSide(
              color: isDark ? AppColors.borderDark : const Color(0xFFECEEF2),
              width: 1,
            ),
          ),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 66,
            child: Row(
              children: [
                _BottomNavItem(
                  icon: Icons.home_outlined,
                  activeIcon: Icons.home_rounded,
                  label: isTr ? 'Ana Sayfa' : 'Home',
                  isSelected: _currentIndex == 0,
                  isDark: isDark,
                  onTap: () => _selectTab(0),
                ),
                _BottomNavItem(
                  icon: Icons.grid_view_outlined,
                  activeIcon: Icons.grid_view_rounded,
                  label: isTr ? 'Kategoriler' : 'Categories',
                  isSelected: _currentIndex == 1,
                  isDark: isDark,
                  onTap: () => _selectTab(1, resetCategory: true),
                ),
                _BottomNavItem(
                  iconWidget: _BouncingCartBadge(count: totalItems, isSelected: false, isDark: isDark),
                  activeIconWidget: _BouncingCartBadge(count: totalItems, isSelected: true, isDark: isDark),
                  label: isTr ? 'Sepetim' : 'Cart',
                  isSelected: _currentIndex == 2,
                  isDark: isDark,
                  onTap: () => _selectTab(2),
                ),
                _BottomNavItem(
                  icon: Icons.favorite_border_rounded,
                  activeIcon: Icons.favorite_rounded,
                  label: isTr ? 'Favorilerim' : 'Favorites',
                  isSelected: _currentIndex == 3,
                  isDark: isDark,
                  onTap: () => _selectTab(3),
                ),
                _BottomNavItem(
                  icon: Icons.person_outline_rounded,
                  activeIcon: Icons.person_rounded,
                  label: isTr ? 'Hesabım' : 'Account',
                  isSelected: _currentIndex == 4,
                  isDark: isDark,
                  onTap: () => _selectTab(4),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BottomNavItem extends StatelessWidget {
  final IconData? icon;
  final IconData? activeIcon;
  final Widget? iconWidget;
  final Widget? activeIconWidget;
  final String label;
  final bool isSelected;
  final bool isDark;
  final VoidCallback onTap;

  const _BottomNavItem({
    this.icon,
    this.activeIcon,
    this.iconWidget,
    this.activeIconWidget,
    required this.label,
    required this.isSelected,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final activeColor = HomeMarketPalette.brandOrange;
    final inactiveColor = isDark ? const Color(0xFF94A3B8) : const Color(0xFF4B5563);
    final pillBg = isDark
        ? HomeMarketPalette.brandOrange.withValues(alpha: 0.18)
        : HomeMarketPalette.brandOrangeSoft;

    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              decoration: BoxDecoration(
                color: isSelected ? pillBg : Colors.transparent,
                borderRadius: BorderRadius.circular(14),
              ),
              child: isSelected
                  ? (activeIconWidget ??
                      Icon(activeIcon, size: 22, color: activeColor))
                  : (iconWidget ??
                      Icon(icon, size: 22, color: inactiveColor)),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.outfit(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? activeColor : inactiveColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BouncingCartBadge extends StatelessWidget {
  final int count;
  final bool isSelected;
  final bool isDark;

  const _BouncingCartBadge({
    required this.count,
    required this.isSelected,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final iconColor = isSelected
        ? HomeMarketPalette.brandOrange
        : (isDark ? const Color(0xFF94A3B8) : const Color(0xFF4B5563));

    return TweenAnimationBuilder<double>(
      key: ValueKey(count),
      tween: Tween<double>(begin: count > 0 ? 1.35 : 1.0, end: 1.0),
      duration: const Duration(milliseconds: 350),
      curve: Curves.elasticOut,
      builder: (context, scale, child) {
        return Transform.scale(
          scale: scale,
          child: child,
        );
      },
      child: Badge(
        label: Text(count.toString()),
        isLabelVisible: count > 0,
        backgroundColor: HomeMarketPalette.brandOrange,
        child: Icon(
          isSelected ? Icons.shopping_cart_rounded : Icons.shopping_cart_outlined,
          size: 22,
          color: iconColor,
        ),
      ),
    );
  }
}
