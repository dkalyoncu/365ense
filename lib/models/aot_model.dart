class AotObject {
  final String name;
  final String type;
  final Map<String, String> stats; // Hata almamak için String-String yaptık
  final List<AotSection> sections;

  AotObject({
    required this.name,
    required this.type,
    required this.stats,
    required this.sections,
  });
}

class AotSection {
  final String title;
  final String type;
  final dynamic data;

  AotSection({
    required this.title,
    required this.type,
    required this.data,
  });
}