class ReferenceChunk {
  final String id;
  final String sourceFileName;
  final int pageOrSection;
  final String content;

  ReferenceChunk({
    required this.id,
    required this.sourceFileName,
    required this.pageOrSection,
    required this.content,
  });

  factory ReferenceChunk.fromJson(Map<String, dynamic> json) {
    return ReferenceChunk(
      id: json['id'] ?? '',
      sourceFileName: json['source_file_name'] ?? 'Reference',
      pageOrSection: (json['page_or_section'] ?? 1).toInt(),
      content: json['content'] ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'source_file_name': sourceFileName,
        'page_or_section': pageOrSection,
        'content': content,
      };
}
