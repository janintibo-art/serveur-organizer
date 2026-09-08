import 'package:flutter/material.dart';

import '../main.dart';
import '../services/app_controller.dart';
import '../widgets/mini_player.dart';
import 'browse_screen.dart';
import 'recent_screen.dart';
import 'servers_screen.dart';

/// Trois onglets, et la barre de lecture audio au-dessus.
class RootScreen extends StatefulWidget {
  const RootScreen({super.key});

  @override
  State<RootScreen> createState() => _RootScreenState();
}

class _RootScreenState extends State<RootScreen> {
  int _index = 0;

  final List<Widget> _pages = const [
    BrowseScreen(),
    RecentScreen(),
    ServersScreen(),
  ];

  @override
  void initState() {
    super.initState();
    // Sans serveur enregistré, l'onglet Parcourir n'a rien à montrer.
    if (app.servers.isEmpty) _index = 2;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: app,
      builder: (context, _) {
        return Scaffold(
          body: IndexedStack(index: _index, children: _pages),
          bottomNavigationBar: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const MiniPlayer(),
              Container(
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: Palette.line)),
                ),
                child: BottomNavigationBar(
                  currentIndex: _index,
                  onTap: (i) => setState(() => _index = i),
                  backgroundColor: Palette.ink,
                  selectedItemColor: Palette.shu,
                  unselectedItemColor: Palette.muted,
                  selectedFontSize: 11,
                  unselectedFontSize: 11,
                  type: BottomNavigationBarType.fixed,
                  items: const [
                    BottomNavigationBarItem(
                      icon: Icon(Icons.folder_open_outlined),
                      activeIcon: Icon(Icons.folder_open),
                      label: 'Parcourir',
                    ),
                    BottomNavigationBarItem(
                      icon: Icon(Icons.history_outlined),
                      activeIcon: Icon(Icons.history),
                      label: 'Reprendre',
                    ),
                    BottomNavigationBarItem(
                      icon: Icon(Icons.dns_outlined),
                      activeIcon: Icon(Icons.dns),
                      label: 'Serveurs',
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
