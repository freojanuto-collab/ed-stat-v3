import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/order_set_model.dart';
import '../models/saved_patient_order_model.dart';
import '../services/google_drive_sync_service.dart';
import '../services/local_db_service.dart';
import '../theme/app_theme.dart';
import 'order_sets_screen.dart';
import 'active_patient_screen.dart';
import 'dose_calculator_screen.dart';
import 'reference_vault_screen.dart';

class HomeShell extends StatefulWidget {
  final bool isDarkMode;
  final VoidCallback onToggleTheme;

  const HomeShell({
    super.key,
    required this.isDarkMode,
    required this.onToggleTheme,
  });

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _selectedIndex = 0;
  DoctorOrderSet? _activeOrderSet;
  SavedPatientOrder? _loadedSavedPatient;

  @override
  void initState() {
    super.initState();
    _initDefaultActiveOrder();
    GoogleDriveSyncService.instance.addListener(_onSyncChanged);
    GoogleDriveSyncService.instance.trySilentSignIn();
  }

  @override
  void dispose() {
    GoogleDriveSyncService.instance.removeListener(_onSyncChanged);
    super.dispose();
  }

  void _onSyncChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _initDefaultActiveOrder() async {
    final sets = await LocalDbService.getOrderSets();
    if (sets.isNotEmpty && mounted) {
      setState(() => _activeOrderSet = sets.first);
    }
  }

  void _loadOrderToActivePatient(DoctorOrderSet orderSet) {
    setState(() {
      _loadedSavedPatient = null;
      _activeOrderSet = orderSet.copyWith();
      _selectedIndex = 1;
    });
  }

  void _loadSavedPatientChart(SavedPatientOrder saved) {
    setState(() {
      _loadedSavedPatient = saved;
      _activeOrderSet = saved.orderSet;
      _selectedIndex = 1;
    });
  }

  void _insertCalculatedLineIntoActiveOrder(String line, {required bool isEmergency}) {
    if (_activeOrderSet == null) return;
    setState(() {
      if (isEmergency) {
        _activeOrderSet!.statMedications.add(line);
      } else {
        _activeOrderSet!.maintenanceMedications.add(line);
      }
      _selectedIndex = 1;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Added to ${isEmergency ? "STAT" : "Maintenance"} Orders'),
        backgroundColor: isEmergency ? ClinicalColors.emergencyRed : ClinicalColors.normalGreen,
      ),
    );
  }

  Future<void> _openGoogleDriveAccountModal() async {
    final sync = GoogleDriveSyncService.instance;
    final existingClientId = await sync.getSavedClientId();
    final clientIdCtrl = TextEditingController(text: existingClientId);

    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.cloud_sync_outlined, color: ClinicalColors.normalGreen),
            SizedBox(width: 8),
            Text('Google Account & Drive Auto-Sync',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                sync.isSignedIn
                    ? 'Signed in as: ${sync.currentUser!.email}\nAll saved patient charts, diagnosis templates, and notes sync automatically to your Google Drive.'
                    : 'Sign in with your Google Account so every chart and template you edit in any browser or Windows app automatically saves to your Google Drive.',
                style: const TextStyle(fontSize: 12.5),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: clientIdCtrl,
                decoration: const InputDecoration(
                  labelText: 'Google OAuth Web Client ID',
                  hintText: 'xxxxxx-xxxxxx.apps.googleusercontent.com',
                  helperText: 'Required once for browser Google Sign-In',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 12),
              if (sync.isSignedIn) ...[
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          await sync.pullFromDriveAndMerge();
                          await _initDefaultActiveOrder();
                          if (ctx.mounted) Navigator.pop(ctx);
                        },
                        icon: const Icon(Icons.cloud_download_outlined, size: 17),
                        label: const Text('Pull Now'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: ClinicalColors.normalGreen,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () async {
                          await sync.pushToDriveNow();
                          if (ctx.mounted) Navigator.pop(ctx);
                        },
                        icon: const Icon(Icons.cloud_upload_outlined, size: 17),
                        label: const Text('Sync Now'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: () async {
                    await sync.signOut();
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  icon: const Icon(Icons.logout,
                      size: 16, color: ClinicalColors.emergencyRed),
                  label: const Text('Sign Out',
                      style: TextStyle(color: ClinicalColors.emergencyRed)),
                ),
              ] else
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: ClinicalColors.normalGreen,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    onPressed: () async {
                      final ok = await sync.signInWithGoogle(
                        customClientId: clientIdCtrl.text,
                      );
                      if (ok) {
                        await _initDefaultActiveOrder();
                        if (ctx.mounted) Navigator.pop(ctx);
                      }
                    },
                    icon: const Icon(Icons.login),
                    label: const Text('Sign in with Google & Connect Drive'),
                  ),
                ),
              const Divider(height: 18),
              TextButton.icon(
                onPressed: () async {
                  final jsonStr = await LocalDbService.exportFullBackupJson();
                  await Clipboard.setData(ClipboardData(text: jsonStr));
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                icon: const Icon(Icons.copy, size: 16),
                label: const Text('Copy Manual JSON Backup to Clipboard'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sync = GoogleDriveSyncService.instance;
    final pages = [
      OrderSetsScreen(
        onSelectOrderForPatient: _loadOrderToActivePatient,
        onSelectSavedPatientOrder: _loadSavedPatientChart,
      ),
      ActivePatientScreen(
        orderSet: _activeOrderSet,
        savedPatientOrder: _loadedSavedPatient,
        onOrderUpdated: (updated) {
          setState(() => _activeOrderSet = updated);
        },
      ),
      DoseCalculatorScreen(
        onInsertOrderLine: _insertCalculatedLineIntoActiveOrder,
      ),
      const ReferenceVaultScreen(),
    ];

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 14,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: ClinicalColors.emergencyRed,
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Text(
                'ED-STAT',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                  fontSize: 15,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: InkWell(
                onTap: _openGoogleDriveAccountModal,
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: sync.isSignedIn
                        ? ClinicalColors.normalGreen.withOpacity(0.1)
                        : Colors.grey.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: sync.isSignedIn
                          ? ClinicalColors.normalGreen
                          : ClinicalColors.subtleBorder,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        sync.isSyncing
                            ? Icons.sync
                            : (sync.isSignedIn
                                ? Icons.cloud_done
                                : Icons.account_circle_outlined),
                        size: 15,
                        color: sync.isSignedIn
                            ? ClinicalColors.normalGreen
                            : ClinicalColors.inkSecondary,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          sync.isSignedIn
                              ? sync.currentUser!.email
                              : 'Sign in with Google (Drive Sync)',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: sync.isSignedIn
                                ? ClinicalColors.normalGreen
                                : ClinicalColors.inkPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Google Drive Cloud Sync Settings',
            icon: const Icon(Icons.cloud_sync_outlined, size: 21),
            onPressed: _openGoogleDriveAccountModal,
          ),
          IconButton(
            tooltip:
                widget.isDarkMode ? 'Light Paper Mode' : 'Low-Glare Night Mode',
            icon: Icon(
                widget.isDarkMode
                    ? Icons.light_mode_outlined
                    : Icons.dark_mode_outlined,
                size: 21),
            onPressed: widget.onToggleTheme,
          ),
        ],
      ),
      body: IndexedStack(
        index: _selectedIndex,
        children: pages,
      ),
      bottomNavigationBar: NavigationBar(
        height: 64,
        selectedIndex: _selectedIndex,
        onDestinationSelected: (idx) => setState(() => _selectedIndex = idx),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.folder_outlined),
            selectedIcon: Icon(Icons.folder),
            label: 'Charts & Sets',
          ),
          NavigationDestination(
            icon: Icon(Icons.assignment_outlined),
            selectedIcon: Icon(Icons.assignment),
            label: 'Active Patient',
          ),
          NavigationDestination(
            icon: Icon(Icons.calculate_outlined),
            selectedIcon: Icon(Icons.calculate),
            label: 'Dose & Drip',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book),
            label: 'Ref Vault',
          ),
        ],
      ),
    );
  }
}
