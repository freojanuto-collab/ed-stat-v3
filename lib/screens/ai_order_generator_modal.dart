import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/order_set_model.dart';
import '../services/reference_rag_service.dart';
import '../theme/app_theme.dart';

class AiOrderGeneratorModal extends StatefulWidget {
  const AiOrderGeneratorModal({super.key});

  @override
  State<AiOrderGeneratorModal> createState() => _AiOrderGeneratorModalState();
}

class _AiOrderGeneratorModalState extends State<AiOrderGeneratorModal> {
  final _diagnosisController = TextEditingController();
  final _apiKeyController = TextEditingController();
  bool _isGenerating = false;

  @override
  void initState() {
    super.initState();
    _loadApiKey();
  }

  Future<void> _loadApiKey() async {
    final prefs = await SharedPreferences.getInstance();
    _apiKeyController.text = prefs.getString('gemini_api_key') ?? '';
  }

  Future<void> _generate() async {
    final diag = _diagnosisController.text.trim();
    if (diag.isEmpty) return;

    setState(() => _isGenerating = true);
    final prefs = await SharedPreferences.getInstance();
    final key = _apiKeyController.text.trim();
    await prefs.setString('gemini_api_key', key);

    final chunks = await ReferenceRagService.searchRelevantChunks(diag);
    final generated = await ReferenceRagService.generateGroundedOrderFromDiagnosis(
      geminiApiKey: key,
      diagnosis: diag,
      retrievedChunks: chunks,
    );

    if (!mounted) return;
    setState(() => _isGenerating = false);
    Navigator.pop(context, generated);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.verified_user_outlined, color: ClinicalColors.normalGreen),
              SizedBox(width: 8),
              Text(
                'Reference-Grounded Order Generator',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Pulls strictly from your uploaded PDFs & Gemini Notes (.pdf, .md, .txt).',
            style: TextStyle(fontSize: 12),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _diagnosisController,
            decoration: const InputDecoration(
              labelText: 'Diagnosis / Clinical Impression',
              hintText: 'e.g., Acute STEMI, Pediatric Status Epilepticus',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _apiKeyController,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'Gemini API Key (Saved Locally)',
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: ClinicalColors.normalGreen,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              onPressed: _isGenerating ? null : _generate,
              icon: _isGenerating
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.auto_awesome),
              label: Text(_isGenerating
                  ? 'Searching Your References...'
                  : "Generate Doctor's Order"),
            ),
          ),
        ],
      ),
    );
  }
}
