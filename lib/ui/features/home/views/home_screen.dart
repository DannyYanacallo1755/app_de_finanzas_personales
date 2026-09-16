import 'dart:math' as math;
import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:provider/provider.dart';
import 'package:contador/data/repositories/expense_repository.dart';
import 'package:contador/ui/core/app_provider.dart';
import 'package:contador/domain/models/category.dart';
import 'package:contador/domain/models/expense.dart';
import 'package:contador/domain/models/expense_filter.dart';
import 'package:contador/domain/models/month_key.dart';
import 'package:contador/domain/models/payment_method.dart';
import 'package:contador/domain/use_cases/expected_expense_service.dart';
import 'package:contador/ui/core/theme/app_theme.dart';
import 'package:contador/ui/core/widgets/payment_method_style.dart';
import 'package:contador/ui/core/widgets/expense_tile.dart';
import 'package:contador/ui/features/expenses/views/add_expense_screen.dart';
import 'package:contador/ui/features/budget_setup/views/budget_setup_screen.dart';
import 'package:contador/ui/features/comparison/views/month_comparison_screen.dart';
import 'package:contador/ui/features/money/views/wallet_sheet.dart';
import 'package:contador/ui/features/month_close/views/month_close_sheet.dart';
import 'package:contador/ui/features/recurring/views/recurring_expenses_screen.dart';

part 'widgets/app_drawer.dart';
part 'widgets/category_bar_chart.dart';
part 'widgets/category_detail_sheet.dart';
part 'widgets/daily_activity.dart';
part 'widgets/dashboard_tab.dart';
part 'widgets/expected_expenses_section.dart';
part 'widgets/expense_filter_sheet.dart';
part 'widgets/day_detail_sheet.dart';
part 'widgets/hero_section.dart';
part 'widgets/history_tab.dart';
part 'widgets/month_picker.dart';
part 'widgets/month_status_banner.dart';
part 'widgets/recent_expenses.dart';
part 'widgets/spending_breakdown.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  int _tabIndex = 0;
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  late final AppProvider _app;
  bool _closePromptOpen = false;
  final Set<String> _postponedCloses = {};

  @override
  void initState() {
    super.initState();
    _app = context.read<AppProvider>();
    _app.addListener(_maybePromptMonthClose);
    WidgetsBinding.instance.addObserver(this);
    _maybePromptMonthClose();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _app.removeListener(_maybePromptMonthClose);
    super.dispose();
  }

  /// Al volver a la app (quizá otro día o mes) se recargan los esperados.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _app.refreshRecurring();
  }

  /// Abre el resumen de cierre si hay un mes anterior sin cerrar. Si el
  /// usuario elige "Más tarde", no se vuelve a abrir en esta sesión.
  void _maybePromptMonthClose() {
    final key = _app.pendingCloseMonthKey;
    if (key == null || _closePromptOpen || _postponedCloses.contains(key)) {
      return;
    }
    _closePromptOpen = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final closed = await MonthCloseSheet.show(context, key);
      _closePromptOpen = false;
      if (closed != true) _postponedCloses.add(key);
      if (mounted) _maybePromptMonthClose();
    });
  }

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
        onCompare: () {
          Navigator.pop(context);
          Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) =>
                      MonthComparisonScreen(untilMonthKey: _app.monthKey)));
        },
        onRecurring: () {
          Navigator.pop(context);
          Navigator.push(context,
              MaterialPageRoute(builder: (_) => const RecurringExpensesScreen()));
        },
        onCloseMonth: () {
          Navigator.pop(context);
          MonthCloseSheet.show(context, _app.monthKey);
        },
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
