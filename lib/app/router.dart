import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:pfm_budget_app/app/theme.dart';
import 'package:pfm_budget_app/features/budget/domain/variance_calculator.dart';
import 'package:pfm_budget_app/features/budget/presentation/budget_breakdown_screen.dart';
import 'package:pfm_budget_app/features/cycles/presentation/dashboard_screen.dart';
import 'package:pfm_budget_app/features/history/presentation/cycle_detail_screen.dart';
import 'package:pfm_budget_app/features/history/presentation/history_reports_screen.dart';
import 'package:pfm_budget_app/features/meals/presentation/meal_planner_screen.dart';
import 'package:pfm_budget_app/features/planner/presentation/next_month_planner_screen.dart';
import 'package:pfm_budget_app/features/settings/presentation/settings_screen.dart';
import 'package:pfm_budget_app/features/wealth/presentation/accounts_wealth_screen.dart';

final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>();

GoRouter buildAppRouter() {
  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/dashboard',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return _AppShellScaffold(navigationShell: navigationShell);
        },
        branches: [
          // 0: Dashboard
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/dashboard',
                builder: (_, _) => const DashboardScreen(),
              ),
            ],
          ),
          // 1: Budget (supports optional ?category=wants|needs|savings)
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/budget',
                builder: (_, state) {
                  final rawCat = state.uri.queryParameters['category'];
                  BudgetCategoryType? filter;
                  if (rawCat != null && rawCat.isNotEmpty) {
                    filter = BudgetCategoryType.fromKey(rawCat);
                  }
                  return BudgetBreakdownScreen(categoryFilter: filter);
                },
              ),
            ],
          ),
          // 2: Meals
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/meals',
                builder: (_, _) => const MealPlannerScreen(),
              ),
            ],
          ),
          // 3: Accounts & Wealth
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/wealth',
                builder: (_, _) => const AccountsWealthScreen(),
              ),
            ],
          ),
          // 4: Next Month
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/planner',
                builder: (_, _) => const NextMonthPlannerScreen(),
              ),
            ],
          ),
          // 5: Charts (History & Reports)
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/history',
                builder: (_, _) => const HistoryReportsScreen(),
                routes: [
                  GoRoute(
                    path: ':cycleId',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (_, state) {
                      final id = int.parse(state.pathParameters['cycleId']!);
                      return CycleDetailScreen(cycleId: id);
                    },
                  ),
                ],
              ),
            ],
          ),
          // 6: Settings
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/settings',
                builder: (_, _) => const SettingsScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}

class _NavItem {
  const _NavItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

const _navItems = <_NavItem>[
  _NavItem(
    label: 'Dashboard',
    icon: Icons.dashboard_outlined,
    selectedIcon: Icons.dashboard,
  ),
  _NavItem(
    label: 'Budget',
    icon: Icons.account_balance_wallet_outlined,
    selectedIcon: Icons.account_balance_wallet,
  ),
  _NavItem(
    label: 'Meals',
    icon: Icons.restaurant_menu_outlined,
    selectedIcon: Icons.restaurant_menu,
  ),
  _NavItem(
    label: 'Wealth',
    icon: Icons.account_balance_outlined,
    selectedIcon: Icons.account_balance,
  ),
  _NavItem(
    label: 'Next Month',
    icon: Icons.event_note_outlined,
    selectedIcon: Icons.event_note,
  ),
  _NavItem(
    label: 'Charts',
    icon: Icons.bar_chart_outlined,
    selectedIcon: Icons.bar_chart,
  ),
  _NavItem(
    label: 'Settings',
    icon: Icons.settings_outlined,
    selectedIcon: Icons.settings,
  ),
];

class _AppShellScaffold extends StatelessWidget {
  const _AppShellScaffold({required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  void _selectTab(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 780;

    if (isWide) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: navigationShell.currentIndex,
              onDestinationSelected: _selectTab,
              labelType: NavigationRailLabelType.all,
              destinations: [
                for (final item in _navItems)
                  NavigationRailDestination(
                    icon: Icon(item.icon),
                    selectedIcon: Icon(item.selectedIcon),
                    label: Text(
                      item.label,
                      key: Key('nav_tab_${item.label}'),
                    ),
                  ),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: navigationShell),
          ],
        ),
      );
    }

    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            border: Border(
              top: BorderSide(
                color: Theme.of(context).dividerColor.withValues(alpha: 0.25),
              ),
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0; i < _navItems.length; i++)
                  _CompactBottomNavItem(
                    item: _navItems[i],
                    selected: navigationShell.currentIndex == i,
                    onTap: () => _selectTab(i),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CompactBottomNavItem extends StatelessWidget {
  const _CompactBottomNavItem({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final _NavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final activeColor = AppColors.brandDeepGreen;
    final inactiveColor =
        Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.62);

    return InkWell(
      key: Key('nav_tab_${item.label}'),
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minWidth: 64),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.brandMint.withValues(alpha: 0.45)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              selected ? item.selectedIcon : item.icon,
              size: 20,
              color: selected ? activeColor : inactiveColor,
            ),
            const SizedBox(height: 2),
            Text(
              item.label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? activeColor : inactiveColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
