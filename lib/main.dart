import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:contador/data/repositories/budget_repository.dart';
import 'package:contador/data/repositories/contact_repository.dart';
import 'package:contador/data/repositories/debt_repository.dart';
import 'package:contador/data/repositories/expense_repository.dart';
import 'package:contador/data/repositories/firestore_budget_repository.dart';
import 'package:contador/data/repositories/firestore_contact_repository.dart';
import 'package:contador/data/repositories/firestore_debt_repository.dart';
import 'package:contador/data/repositories/firestore_expense_repository.dart';
import 'package:contador/data/repositories/firestore_recurring_expense_repository.dart';
import 'package:contador/data/repositories/recurring_expense_repository.dart';
import 'package:contador/data/services/firestore_service.dart';
import 'package:contador/domain/use_cases/expected_expense_service.dart';
import 'package:contador/domain/use_cases/month_closing_service.dart';
import 'package:contador/ui/core/app_provider.dart';
import 'package:contador/ui/core/theme/app_theme.dart';
import 'package:contador/ui/core/widgets/keyboard_dismiss_wrapper.dart';
import 'package:contador/ui/features/home/views/home_screen.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  final service = FirestoreService(FirebaseFirestore.instance);
  runApp(
    MyApp(
      budgets: FirestoreBudgetRepository(service),
      expenses: FirestoreExpenseRepository(service),
      recurring: FirestoreRecurringExpenseRepository(service),
      debts: FirestoreDebtRepository(service),
      contacts: FirestoreContactRepository(service),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({
    super.key,
    required this.budgets,
    required this.expenses,
    required this.recurring,
    required this.debts,
    required this.contacts,
  });

  final BudgetRepository budgets;
  final ExpenseRepository expenses;
  final RecurringExpenseRepository recurring;
  final DebtRepository debts;
  final ContactRepository contacts;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<BudgetRepository>.value(value: budgets),
        Provider<ExpenseRepository>.value(value: expenses),
        Provider<RecurringExpenseRepository>.value(value: recurring),
        Provider<DebtRepository>.value(value: debts),
        Provider<ContactRepository>.value(value: contacts),
        ChangeNotifierProvider(
          create: (_) => AppProvider(
            budgets: budgets,
            expenses: expenses,
            closing: MonthClosingService(budgets: budgets, expenses: expenses),
            expected: ExpectedExpenseService(
              recurring: recurring,
              expenses: expenses,
            ),
            debts: debts,
            contacts: contacts,
          )..init(),
        ),
      ],
      child: MaterialApp(
        title: 'Mis Bolsillos',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark,
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('es', 'ES')],
        builder: (context, child) =>
            KeyboardDismissWrapper(child: child ?? const SizedBox.shrink()),
        home: const HomeScreen(),
      ),
    );
  }
}
