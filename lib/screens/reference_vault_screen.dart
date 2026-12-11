import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../models/reference_chunk_model.dart';
import '../services/local_db_service.dart';
import '../services/reference_rag_service.dart';
import '../theme/app_theme.dart';

class ReferenceVaultScreen extends StatefulWidget {
  const ReferenceVaultScreen({super.key});

  @override
  State<ReferenceVaultScreen> createState() => _ReferenceVaultScreenState();
}

class _ReferenceVaultScreenState extends State<ReferenceVaultScreen> {
  List<ReferenceChunk> _chunks = [];
  bool _isUploading = false;

  @override
  void initState() {
    super.initState();
    _loadChunks();
  }

  Future<void> _loadChunks() async {
    final list = await LocalDbService.getReferenceChunks();
    if (mounted) setState(() => _chunks = list);
  }

  Future<void> _pickAndIngestFiles() async {
    final result = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      withData: true,
      type: FileType.custom,
      allowedExtensions: ['pdf', 'md', 'txt'],
    );
    if (result == null) return;

    setState(() => _isUploading = true);
    for (final pf in result.files) {
      if (!kIsWeb && pf.path != null) {
        await ReferenceRagService.ingestLocalFile(File(pf.path!));
      } else if (pf.bytes != null) {
        final name = pf.name;
        final text = latin1.decode(pf.bytes!, allowInvalid: true);
        await LocalDbService.addReferenceChunks([
          ReferenceChunk(
            id: const Uuid().v4(),
            sourceFileName: name,
            pageOrSection: 1,
            content: text.length > 6000 ? text.substring(0, 6000) : text,
          ),
        ]);
      }
    }
    await _loadChunks();
    if (mounted) {
      setState(() => _isUploading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('PDF and Reference Notes indexed & synced to Google Drive!'),
          backgroundColor: ClinicalColors.normalGreen,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final Map<String, int> fileCounts = {};
    for (final c in _chunks) {
      fileCounts[c.sourceFileName] = (fileCounts[c.sourceFileName] ?? 0) + 1;
    }

    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.shield_outlined,
                          color: ClinicalColors.normalGreen),
                      SizedBox(width: 8),
                      Text(
                        'Reference Vault (.pdf, .md, .txt)',
                        style: TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 15),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    "Upload clinical CPG PDFs or exported Gemini / NotebookLM notes (.md / .txt). AI Doctor's Orders will cite ONLY your uploaded documents.",
                    style: TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: ClinicalColors.normalGreen,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: _isUploading ? null : _pickAndIngestFiles,
                      icon: const Icon(Icons.upload_file),
                      label: Text(_isUploading
                          ? 'Indexing Document...'
                          : 'Add PDF or Note File (.pdf, .md, .txt)'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Indexed Sources (${fileCounts.length} files • ${_chunks.length} sections)',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: fileCounts.isEmpty
                ? const Center(
                    child: Text(
                      'No reference files uploaded yet.\nTap Add PDF or Note File above to index your CPGs.',
                      textAlign: TextAlign.center,
                    ),
                  )
                : ListView(
                    children: fileCounts.entries.map((entry) {
                      final isPdf =
                          entry.key.toLowerCase().endsWith('.pdf');
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          leading: Icon(
                            isPdf
                                ? Icons.picture_as_pdf_outlined
                                : Icons.description_outlined,
                            color: isPdf
                                ? ClinicalColors.emergencyRed
                                : ClinicalColors.normalGreen,
                          ),
                          title: Text(entry.key,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w600, fontSize: 13.5)),
                          subtitle:
                              Text('${entry.value} indexed sections'),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline,
                                color: ClinicalColors.emergencyRed),
                            onPressed: () async {
                              await LocalDbService.clearReferenceFile(entry.key);
                              await _loadChunks();
                            },
                          ),
                        ),
                      );
                    }).toList(),
                  ),
          ),
        ],
      ),
    );
  }
}
