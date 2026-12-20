String _asText(dynamic value) {
  if (value == null) return '';
  if (value is List) {
    return value.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).join(', ');
  }
  return value.toString();
}
