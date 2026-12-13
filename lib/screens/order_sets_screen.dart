import 'package:flutter/material.dart';
import '../models/order_set_model.dart';
import '../models/saved_patient_order_model.dart';
import '../services/local_db_service.dart';
import '../theme/app_theme.dart';
import 'manual_order_builder_screen.dart';

class OrderSetsScreen extends StatefulWidget {
  final Function(DoctorOrderSet) onSelectOrderForPatient;
  final Function(SavedPatientOrder) onSelectSavedPatientOrder;

  const OrderSetsScreen({
    super.key,
    required this.onSelectOrderForPatient,
    required this.onSelectSavedPatientOrder,
  });

  @override
  State<OrderSetsScreen> createState() => _OrderSetsScreenState();
}

class _OrderSetsScreenState extends State<OrderSetsScreen> {
  List<DoctorOrderSet> _allSets = [];
  List<SavedPatientOrder> _savedPatients = [];
  String _searchQuery = '';
  String _viewTab = 'Standing Templates';

  @override
  void initState() {
    super.initState();
    _reloadAll();
  }

  Future<void> _reloadAll() async {
    final sets = await LocalDbService.getOrderSets();
    final patients = await LocalDbService.getSavedPatientOrders();
    if (mounted) {
      setState(() {
        _allSets = sets;
        _savedPatients = patients;
      });
    }
  }

  Future<void> _openManualBuilder({DoctorOrderSet? existing}) async {
    final saved = await Navigator.push<DoctorOrderSet>(
      context,
      MaterialPageRoute(
        builder: (_) => ManualOrderBuilderScreen(initialOrderSet: existing),
      ),
    );
    if (saved != null) {
      await LocalDbService.upsertOrderSet(saved);
      await _reloadAll();
      widget.onSelectOrderForPatient(saved);
    }
  }

  void _showQuickOrderReference(DoctorOrderSet item) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        maxChildSize: 0.92,
        builder: (ctx, ctrl) => Padding(
          padding: const EdgeInsets.all(16),
          child: ListView(
            controller: ctrl,
            children: [
              Row(
                children: [
                  Icon(
                    item.isEmergency
                        ? Icons.emergency_outlined
                        : Icons.assignment_outlined,
                    color: item.isEmergency
                        ? ClinicalColors.emergencyRed
                        : ClinicalColors.normalGreen,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      item.title,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              const Divider(height: 16),
              Text('Working Impression: ${item.workingImpression}',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text(
                  'Disposition: ${item.admission['disposition'] ?? ''} | Diet: ${item.admission['diet'] ?? ''} | Activity: ${item.admission['activity'] ?? ''}'),
              Text(
                  'O2: ${item.nursing['o2_support'] ?? ''} | Vitals: ${item.nursing['vitals'] ?? ''}'),
              if (item.ivFluids.isNotEmpty) ...[
                const SizedBox(height: 8),
                const Text('IV Fluids:',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                ...item.ivFluids.map((e) => Text('• $e')),
              ],
              if (item.labsSelected.isNotEmpty) ...[
                const SizedBox(height: 8),
                const Text('Labs / Imaging:',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                Text(item.labsSelected.join(', ')),
              ],
              if (item.statMedications.isNotEmpty) ...[
                const SizedBox(height: 8),
                const Text('STAT Medications:',
                    style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: ClinicalColors.emergencyRed)),
                ...item.statMedications.map((e) => Text('• $e')),
              ],
              if (item.maintenanceMedications.isNotEmpty) ...[
                const SizedBox(height: 8),
                const Text('Maintenance / PRN Medications:',
                    style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: ClinicalColors.normalGreen)),
                ...item.maintenanceMedications.map((e) => Text('• $e')),
              ],
              if (item.specialOrders.isNotEmpty) ...[
                const SizedBox(height: 8),
                const Text('Special Orders:',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                ...item.specialOrders.map((e) => Text('• $e')),
              ],
              const SizedBox(height: 8),
              Text('WOF: ${item.wof}',
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 16),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: ClinicalColors.normalGreen,
                  foregroundColor: Colors.white,
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  widget.onSelectOrderForPatient(item);
                },
                icon: const Icon(Icons.assignment_turned_in_outlined),
                label: const Text("Load into Active Patient Order"),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmDeleteDiagnosisOrder(DoctorOrderSet item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Doctor Order Template?'),
        content: Text('Remove "${item.title}" from your order bank?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: ClinicalColors.emergencyRed,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await LocalDbService.deleteOrderSet(item.id);
      await _reloadAll();
    }
  }

  Future<void> _confirmDeletePatientChart(SavedPatientOrder p) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Patient Chart?'),
        content: Text("Delete saved Doctor's Order for \"${p.patientName}\"?"),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: ClinicalColors.emergencyRed,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await LocalDbService.deletePatientOrder(p.id);
      await _reloadAll();
    }
  }

  @override
  Widget build(BuildContext context) {
    final filteredPatients = _savedPatients.where((p) {
      if (_searchQuery.isEmpty) return true;
      final q = _searchQuery.toLowerCase();
      return p.patientName.toLowerCase().contains(q) ||
          p.orderSet.workingImpression.toLowerCase().contains(q);
    }).toList();

    final filteredTemplates = _allSets.where((s) {
      if (_searchQuery.isEmpty) return true;
      final q = _searchQuery.toLowerCase();
      return s.title.toLowerCase().contains(q) ||
          s.workingImpression.toLowerCase().contains(q);
    }).toList();

    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: ClinicalColors.normalGreen,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 13),
              ),
              onPressed: () => _openManualBuilder(),
              icon: const Icon(Icons.add_box_outlined),
              label: const Text("New Manual Doctor's Order Template"),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            decoration: const InputDecoration(
              hintText: 'Search diagnosis or patient name...',
              prefixIcon: Icon(Icons.search, size: 20),
            ),
            onChanged: (val) => setState(() => _searchQuery = val),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              ChoiceChip(
                label: Text("Doctor's Orders (${_allSets.length})"),
                selected: _viewTab == 'Standing Templates',
                onSelected: (_) =>
                    setState(() => _viewTab = 'Standing Templates'),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: Text('Patient Charts (${_savedPatients.length})'),
                selected: _viewTab == 'Patient Charts',
                onSelected: (_) => setState(() => _viewTab = 'Patient Charts'),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Refresh List',
                icon: const Icon(Icons.refresh, size: 20),
                onPressed: _reloadAll,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: _viewTab == 'Patient Charts'
                ? (filteredPatients.isEmpty
                    ? const Center(
                        child: Text(
                          "No saved patient orders yet.\nOpen a Doctor's Order, enter Patient Name, and tap Save Chart.",
                          textAlign: TextAlign.center,
                        ),
                      )
                    : ListView.builder(
                        itemCount: filteredPatients.length,
                        itemBuilder: (context, idx) {
                          final p = filteredPatients[idx];
                          return Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: ClinicalColors.normalGreen
                                    .withOpacity(0.12),
                                child: const Icon(Icons.person_outline,
                                    color: ClinicalColors.normalGreen),
                              ),
                              title: Text(
                                p.patientName.isEmpty
                                    ? 'Unnamed Patient'
                                    : p.patientName.toUpperCase(),
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700, fontSize: 14),
                              ),
                              subtitle: Text(
                                '${p.orderSet.workingImpression} • ${p.dateTimeStr}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12),
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: 'Delete Patient Chart',
                                    icon: const Icon(Icons.delete_outline,
                                        size: 19,
                                        color: ClinicalColors.emergencyRed),
                                    onPressed: () =>
                                        _confirmDeletePatientChart(p),
                                  ),
                                  FilledButton(
                                    onPressed: () =>
                                        widget.onSelectSavedPatientOrder(p),
                                    child: const Text('Open'),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ))
                : ListView.builder(
                    itemCount: filteredTemplates.length,
                    itemBuilder: (context, idx) {
                      final item = filteredTemplates[idx];
                      final badgeColor = item.isEmergency
                          ? ClinicalColors.emergencyRed
                          : ClinicalColors.normalGreen;

                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          onTap: () => _showQuickOrderReference(item),
                          leading: Icon(
                            item.isEmergency
                                ? Icons.emergency_outlined
                                : Icons.check_circle_outline,
                            color: badgeColor,
                          ),
                          title: Text(item.title,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w600, fontSize: 14)),
                          subtitle: Text(
                            '${item.isEmergency ? "Emergency" : "Routine"} • ${item.statMedications.length} STAT • ${item.labsSelected.length} Labs • Tap for Quick Ref',
                            style: TextStyle(fontSize: 12, color: badgeColor),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Edit Order Template',
                                icon: const Icon(Icons.edit_outlined, size: 19),
                                onPressed: () =>
                                    _openManualBuilder(existing: item),
                              ),
                              IconButton(
                                tooltip: 'Delete Order Template',
                                icon: const Icon(Icons.delete_outline,
                                    size: 19,
                                    color: ClinicalColors.emergencyRed),
                                onPressed: () =>
                                    _confirmDeleteDiagnosisOrder(item),
                              ),
                              FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: badgeColor,
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: () =>
                                    widget.onSelectOrderForPatient(item),
                                child: const Text('Use'),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
