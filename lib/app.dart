import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'core/theme/app_theme.dart';
import 'features/home/home_screen.dart';
import 'features/search/search_provider.dart';
import 'features/search/search_screen.dart';
import 'features/results/results_screen.dart';

class FaceFindApp extends StatelessWidget {
  const FaceFindApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => SearchProvider(),
      child: MaterialApp(
        title: 'FaceFind',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.darkTheme,
        initialRoute: '/',
        routes: {
          '/': (ctx) => const HomeScreen(),
          '/search': (ctx) => const SearchScreen(),
          '/results': (ctx) => const ResultsScreen(),
        },
      ),
    );
  }
}
