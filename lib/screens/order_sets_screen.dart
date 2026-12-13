import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/order_set_model.dart';
import '../models/saved_patient_order_model.dart';
import '../services/local_db_service.dart';
import '../services/reference_rag_service.dart';
import '../theme/app_theme.dart';
import 'ai_order_generator_modal.dart';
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

  Future<void> _openAiGenerator() async {
    final created = await showModalBottomSheet<DoctorOrderSet>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const AiOrderGeneratorModal(),
    );
    if (created != null) {
      final editable = await Navigator.push<DoctorOrderSet>(
        context,
        MaterialPageRoute(
          builder: (_) => ManualOrderBuilderScreen(initialOrderSet: created),
        ),
      );
      final finalSet = editable ?? created;
      await LocalDbService.upsertOrderSet(finalSet);
      await _reloadAll();
      widget.onSelectOrderForPatient(finalSet);
    }
  }

  Future<void> _openDoctorsNoteToOrderModal() async {
    final noteCtrl = TextEditingController();
    final prefs = await SharedPreferences.getInstance();
    final apiKeyCtrl =
        TextEditingController(text: prefs.getString('gemini_api_key') ?? '');
    bool converting = false;

    if (!mounted) return;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.description_outlined,
                      color: ClinicalColors.normalGreen),
                  SizedBox(width: 8),
                  Text(
                    "Doctor's Note → Doctor's Order",
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                "Upload or paste your Doctor's Note. Orders are formatted using your Reference Vault files, and you can edit before saving.",
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await FilePicker.platform.pickFiles(
                      withData: true,
                      type: FileType.custom,
                      allowedExtensions: ['pdf', 'md', 'txt'],
                    );
                    if (picked == null || picked.files.isEmpty) return;
                    final pf = picked.files.first;
                    String extracted = '';
                    if (!kIsWeb && pf.path != null) {
                      final bytes = await File(pf.path!).readAsBytes();
                      extracted = ReferenceRagService.extractTextFromBytes(
                          bytes, pf.name);
                    } else if (pf.bytes != null) {
                      extracted = ReferenceRagService.extractTextFromBytes(
                          pf.bytes!, pf.name);
                    }
                    if (extracted.isNotEmpty) {
                      setModalState(() => noteCtrl.text = extracted);
                    }
                  },
                  icon: const Icon(Icons.upload_file, size: 17),
                  label: const Text("Upload Doctor's Note (.pdf, .md, .txt)"),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: noteCtrl,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: "Doctor's Note Content",
                  hintText:
                      'Paste or upload clinical progress note / consultation note...',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: apiKeyCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Gemini API Key (Saved Locally)',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: ClinicalColors.normalGreen,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                  ),
                  onPressed: converting
                      ? null
                      : () async {
                          if (noteCtrl.text.trim().isEmpty) return;
                          setModalState(() => converting = true);
                          await prefs.setString(
                              'gemini_api_key', apiKeyCtrl.text.trim());
                          final chunks =
                              await ReferenceRagService.searchRelevantChunks(
                                  noteCtrl.text.trim());
                          final extraction =
                              await ReferenceRagService
                                  .generateGroundedOrderFromDoctorsNote(
                            geminiApiKey: apiKeyCtrl.text.trim(),
                            doctorsNoteText: noteCtrl.text.trim(),
                            retrievedChunks: chunks,
                          );
                          final draft = extraction.orderSet;
                          if (ctx.mounted) Navigator.pop(ctx);
                          if (!mounted) return;
                          final edited =
                              await Navigator.push<DoctorOrderSet>(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ManualOrderBuilderScreen(
                                initialOrderSet: draft.copyWith(
                                  specialOrders: [
                                    ...draft.specialOrders,
                                    if (extraction.culledFreeTypeDraft.isNotEmpty)
                                      'Culled Note Draft: ${extraction.culledFreeTypeDraft}',
                                  ],
                                ),
                              ),
                            ),
                          );
                          if (edited != null) {
                            await LocalDbService.upsertOrderSet(edited);
                            await _reloadAll();
                            widget.onSelectOrderForPatient(edited);
                          }
                        },
                  icon: converting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.auto_fix_high),
                  label: Text(converting
                      ? "Formatting Order from Vault..."
                      : "Build & Edit Order Before Saving"),
                ),
              ),
            ],
          ),
        ),
      ),
    );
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

  Future<void> _confirmDeleteDiagnosisOrder(DoctorOrderSet item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Diagnosis Order?'),
        content: Text(
            'Remove "${item.title}" from your saved diagnosis order sets?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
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
        content:
        content: Text("Delete saved Doctor's Order for \"${p.patientName}\"?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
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
          Row(
            children: [
              Expanded(
                child: _ActionCard(
                  title: 'AI Diagnosis Order',
                  subtitle: 'From Reference Vault',
                  icon: Icons.auto_awesome_outlined,
                  accent: ClinicalColors.normalGreen,
                  onTap: _openAiGenerator,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ActionCard(
                  title: "From Doctor's Note",
                  subtitle: 'Upload & Edit Order',
                  icon: Icons.description_outlined,
                  accent: ClinicalColors.inkPrimary,
                  onTap: _openDoctorsNoteToOrderModal,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ActionCard(
                  title: 'New Manual Order',
                  subtitle: 'Custom Chart & Orders',
                  icon: Icons.edit_note,
                  accent: ClinicalColors.emergencyRed,
                  onTap: () => _openManualBuilder(),
                ),
              ),
            ],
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
                label: Text('Diagnosis Orders (${_allSets.length})'),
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
                          "No saved patient orders yet.\nOpen a diagnosis order, enter Patient Name, and tap Save Chart.",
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
                                    tooltip: 'Edit Patient Chart',
                                    icon: const Icon(Icons.edit_outlined,
                                        size: 19),
                                    onPressed: () =>
                                        widget.onSelectSavedPatientOrder(p),
                                  ),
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
                            '${item.isEmergency ? "Emergency" : "Routine"} • ${item.statMedications.length} STAT • ${item.labsSelected.length} Labs',
                            style: TextStyle(fontSize: 12, color: badgeColor),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Edit Diagnosis Order',
                                icon: const Icon(Icons.edit_outlined, size: 19),
                                onPressed: () =>
                                    _openManualBuilder(existing: item),
                              ),
                              IconButton(
                                tooltip: 'Delete Diagnosis Order',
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

class _ActionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final VoidCallback onTap;

  const _ActionCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: accent.withOpacity(0.45), width: 1.2),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: accent, size: 22),
            const SizedBox(height: 6),
            Text(title,
                style: TextStyle(
                    fontWeight: FontWeight.w700, fontSize: 13, color: accent)),
            const SizedBox(height: 2),
            Text(subtitle, style: const TextStyle(fontSize: 11)),
          ],
        ),
      ),
    );
  }
}
