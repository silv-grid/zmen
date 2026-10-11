import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../features/doctor/presentation/find_hospital_page.dart';
import '../../features/history/presentation/history_page.dart';
import '../../features/home/presentation/home_page.dart';
import '../../features/profile/presentation/account_settings_page.dart';
import '../../features/test/presentation/start_test_page.dart';
import '../theme/theme.dart';

/// The persistent navigation bar, matching FlutterFlow's shared navbar
/// component: Home · History · Test · Maps · Settings.
///
/// Test sits in the middle and is an *action*, not a tab. It pushes the phase
/// flow over this shell as a full-screen route, so the progress bar and exit
/// affordance own the chrome and a half-finished test cannot be abandoned by
/// a stray tab tap.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  /// Index into [_tabs], not into the navigation bar — the centre Test button
  /// occupies a bar slot but is never a selectable tab.
  int _index = 0;

  static const _testSlot = 2;

  /// One navigator per tab, so each keeps its own back stack instead of
  /// resetting when the user switches away and back.
  final _navigatorKeys = List.generate(4, (_) => GlobalKey<NavigatorState>());

  /// Tabs mount on first visit, not at startup. Maps asks for the device's
  /// location and queries Overpass as soon as it builds, and firing that the
  /// instant someone signs in — before they have asked for a map — is both a
  /// surprising permission prompt and a wasted request.
  final _visited = <int>{0};

  Widget _pageFor(int index) => switch (index) {
    0 => HomePage(onOpenCare: () => _selectTab(2)),
    1 => const HistoryPage(),
    2 => const FindHospitalPage(),
    _ => const AccountSettingsPage(),
  };

  void _selectTab(int tab) => setState(() {
    _visited.add(tab);
    _index = tab;
  });

  /// Bar slot -> tab index, skipping the centre action.
  int _tabForSlot(int slot) => slot > _testSlot ? slot - 1 : slot;

  int _slotForTab(int tab) => tab >= _testSlot ? tab + 1 : tab;

  void _startTest() => Navigator.of(
    context,
    rootNavigator: true,
  ).push(MaterialPageRoute(builder: (_) => const StartTestPage()));

  Future<bool> _handleBack() async {
    final navigator = _navigatorKeys[_index].currentState;
    if (navigator != null && navigator.canPop()) {
      navigator.pop();
      return false;
    }
    // Back from a non-Home tab returns to Home rather than closing the app.
    if (_index != 0) {
      setState(() => _index = 0);
      return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _handleBack()) {
          // MainShell is the only route in the root navigator, so popping it
          // would leave an empty navigator and a blank screen. Background the
          // app, which is what a back press at a tab root should do.
          await SystemNavigator.pop();
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.surfaceContainerLowest,
        body: IndexedStack(
          index: _index,
          children: [
            for (var i = 0; i < _navigatorKeys.length; i++)
              if (_visited.contains(i))
                Navigator(
                  key: _navigatorKeys[i],
                  onGenerateRoute: (_) =>
                      MaterialPageRoute(builder: (_) => _pageFor(i)),
                )
              else
                const SizedBox.shrink(),
          ],
        ),
        bottomNavigationBar: _NavBar(
          selectedSlot: _slotForTab(_index),
          onSelect: (slot) {
            if (slot == _testSlot) {
              _startTest();
              return;
            }
            final tab = _tabForSlot(slot);
            // Tapping the active tab pops that tab back to its root.
            if (tab == _index) {
              _navigatorKeys[tab].currentState?.popUntil((r) => r.isFirst);
              return;
            }
            _selectTab(tab);
          },
        ),
      ),
    );
  }
}

class _NavBar extends StatelessWidget {
  const _NavBar({required this.selectedSlot, required this.onSelect});

  final int selectedSlot;
  final ValueChanged<int> onSelect;

  /// Shared height for the icon row, so every label sits on one baseline
  /// regardless of whether the slot holds a 24px glyph or the Test pill.
  static const iconSlotHeight = 30.0;

  static const _items = [
    (icon: Icons.home_outlined, active: Icons.home, label: 'Home'),
    (icon: Icons.history_outlined, active: Icons.history, label: 'History'),
    (icon: Icons.science_outlined, active: Icons.science, label: 'Test'),
    (icon: Icons.map_outlined, active: Icons.map, label: 'Maps'),
    (icon: Icons.settings_outlined, active: Icons.settings, label: 'Settings'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        border: Border(
          top: BorderSide(color: AppColors.surfaceContainerHighest, width: 0.5),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: Row(
            children: [
              for (var slot = 0; slot < _items.length; slot++)
                Expanded(
                  child: slot == _MainShellState._testSlot
                      ? _TestButton(onTap: () => onSelect(slot))
                      : _NavItem(
                          icon: _items[slot].icon,
                          activeIcon: _items[slot].active,
                          label: _items[slot].label,
                          selected: slot == selectedSlot,
                          onTap: () => onSelect(slot),
                        ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.primary : AppColors.onSurfaceVariant;

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              height: _NavBar.iconSlotHeight,
              child: Icon(selected ? activeIcon : icon, size: 24, color: color),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                height: 1.2,
                color: color,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The centre action. It reads as the primary thing this app is for, so it
/// carries the brand fill rather than sitting flush with its neighbours.
class _TestButton extends StatelessWidget {
  const _TestButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Start a test',
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 46,
              height: _NavBar.iconSlotHeight,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(999),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.30),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: const Icon(
                Icons.add,
                size: 20,
                color: AppColors.surfaceContainerLowest,
              ),
            ),
            const SizedBox(height: 2),
            const Text(
              'Test',
              style: TextStyle(
                fontSize: 11,
                height: 1.2,
                color: AppColors.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
