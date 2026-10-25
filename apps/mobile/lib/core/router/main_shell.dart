import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../features/doctor/domain/facility_relevance.dart';
import '../../features/doctor/presentation/find_hospital_page.dart';
import '../../features/history/presentation/history_page.dart';
import '../../features/home/presentation/home_page.dart';
import '../../features/profile/presentation/account_settings_page.dart';
import '../../features/test/presentation/start_test_page.dart';
import '../theme/theme.dart';
import '../widgets/bottom_nav.dart';

/// The persistent navigation bar: Home · History · Test · Care · Settings.
///
/// Test sits in the middle and is an *action*, not a tab. It pushes the phase
/// flow over this shell as a full-screen route, so the progress bar and exit
/// affordance own the chrome and a half-finished test cannot be abandoned by
/// a stray tab tap.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  /// Selects the Care tab from outside the shell (the Settings row, a report's
  /// Find action), optionally on [filter]. The shell keeps one Care page alive,
  /// so this reuses it rather than pushing a second copy (ELE-110). Does
  /// A debug build asserts when no shell is mounted; release does nothing.
  static void openCare({FacilityFilter? filter}) {
    assert(
      _MainShellState._active != null,
      'MainShell.openCare called with no mounted MainShell',
    );
    _MainShellState._active?._openCare(filter);
  }

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  static _MainShellState? _active;

  /// Tab index 0..3 (Home, History, Care, Settings); the Test FAB is not a tab.
  int _index = 0;

  /// One navigator per tab, so each keeps its own back stack instead of
  /// resetting when the user switches away and back.
  final _navigatorKeys = List.generate(4, (_) => GlobalKey<NavigatorState>());

  /// Tabs mount on first visit, not at startup. Care asks for the device's
  /// location as soon as it builds, and firing that the instant someone signs
  /// in is both a surprising permission prompt and a wasted request.
  final _visited = <int>{0};

  final _careFilter = CareFilterRequests();

  @override
  void initState() {
    super.initState();
    assert(
      _active == null,
      'A second MainShell was mounted while another is still registered',
    );
    _active = this;
  }

  @override
  void dispose() {
    if (_active == this) _active = null;
    _careFilter.dispose();
    super.dispose();
  }

  Widget _pageFor(int index) => switch (index) {
    0 => HomePage(
      onOpenCare: () => _selectTab(2),
      onOpenHistory: () => _selectTab(1),
      onOpenSettings: () => _selectTab(3),
    ),
    1 => const HistoryPage(),
    2 => FindHospitalPage(filterRequests: _careFilter),
    _ => const AccountSettingsPage(),
  };

  void _selectTab(int tab) => setState(() {
    _visited.add(tab);
    _index = tab;
  });

  void _openCare(FacilityFilter? filter) {
    // Set the chip before the tab builds so a first visit starts on it.
    if (filter != null) _careFilter.request(filter);
    _selectTab(2);
  }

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
        bottomNavigationBar: BottomNav(
          currentIndex: _index,
          onTestPressed: _startTest,
          onTabSelected: (tab) {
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
