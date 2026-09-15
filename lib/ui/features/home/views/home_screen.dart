import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:contador/ui/core/app_provider.dart';
import 'package:contador/domain/models/category.dart';
import 'package:contador/domain/models/expense.dart';
import 'package:contador/ui/core/theme/app_theme.dart';
import 'package:contador/ui/core/widgets/expense_tile.dart';
import 'package:contador/ui/features/expenses/views/add_expense_screen.dart';
import 'package:contador/ui/features/budget_setup/views/budget_setup_screen.dart';

part 'widgets/app_drawer.dart';
part 'widgets/category_bar_chart.dart';
part 'widgets/daily_activity.dart';
part 'widgets/dashboard_tab.dart';
part 'widgets/day_detail_sheet.dart';
part 'widgets/hero_section.dart';
part 'widgets/history_tab.dart';
part 'widgets/month_picker.dart';
part 'widgets/recent_expenses.dart';
part 'widgets/spending_breakdown.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tabIndex = 0;
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  void _goToHistory() => setState(() => _tabIndex = 1);
  void _goToHome() => setState(() => _tabIndex = 0);
  void _openMenu() => _scaffoldKey.currentState?.openEndDrawer();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: AppTheme.background,
      drawerEnableOpenDragGesture: false,
      endDrawerEnableOpenDragGesture: true,
      endDrawer: _AppDrawer(
        onHistory: () {
          Navigator.pop(context);
          _goToHistory();
        },
        onSettings: (ctx) {
          Navigator.pop(context);
          Navigator.push(ctx,
              MaterialPageRoute(builder: (_) => const BudgetSetupScreen()));
        },
      ),
      body: IndexedStack(
        index: _tabIndex,
        children: [
          _DashboardTab(onShowHistory: _goToHistory, onOpenMenu: _openMenu),
          _HistoryTab(onBack: _goToHome),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const AddExpenseScreen()),
        ),
        backgroundColor: const Color(0xFFFF6B6B),
        elevation: 6,
        child: const Icon(Icons.add_rounded, size: 30, color: Colors.white),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
    );
  }
}
