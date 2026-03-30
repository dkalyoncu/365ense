import 'package:xml/xml.dart';
import '../models/aot_model.dart';
import 'dart:io';

class XmlParserService {
  static AotObject parse(String content, String filePath) {
    try {
      final document = XmlDocument.parse(content);
      final root = document.rootElement;
      
      // Dosya yolundan türü ve klasörü ayıkla
      final List<String> pathParts = filePath.split(Platform.pathSeparator);
      String folderName = "NESNE";
      
      if (pathParts.length > 1) {
        folderName = pathParts[pathParts.length - 2].replaceAll('Ax', '').toUpperCase();
      }

      final String objectName = root.findElements('Name').firstOrNull?.innerText ?? 
                                root.getAttribute('Name') ?? 
                                pathParts.last.replaceAll('.xml', '');

      Map<String, String> stats = {};
      List<AotSection> sections = [];

      // Metot ve İstatistik Ayrıştırma
      var methodNodes = root.descendants.where((n) => n is XmlElement && n.name.local == 'Method');
      stats["METOTLAR"] = methodNodes.length.toString();

      if (methodNodes.isNotEmpty) {
        var methodList = methodNodes.map((m) {
          var name = m.findElements('Name').firstOrNull?.innerText ?? 'Adsız';
          var returnType = m.findElements('ReturnType').firstOrNull?.findElements('TypeName').firstOrNull?.innerText ?? 'void';
          return {"Name": name, "Type": "Returns: $returnType"};
        }).toList();
        sections.add(AotSection(title: "METOT LİSTESİ", type: "List", data: methodList));
      }

      return AotObject(
        name: objectName, 
        type: folderName, 
        stats: stats, 
        sections: sections
      );
    } catch (e) {
      return AotObject(name: "Hata", type: "ERROR", stats: {}, sections: []);
    }
  }
}