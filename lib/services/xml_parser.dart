import 'package:xml/xml.dart';
import '../models/aot_model.dart';
import 'dart:io';

class XmlParserService {
  // Artık dışarıdan JSON konfigürasyonunu (config) alıyor
  static AotObject parse(String content, String filePath, Map<String, dynamic> config) {
    try {
      final document = XmlDocument.parse(content);
      final root = document.rootElement;
      
      String rawType = root.name.local.toUpperCase();
      String type = rawType.replaceAll('AX', ''); // TABLE, CLASS, FORM
      
      String objectName = root.findElements('Name').firstOrNull?.innerText ?? 
                          filePath.split(Platform.pathSeparator).last.replaceAll('.xml', '');

      Map<String, String> stats = {};
      List<AotSection> sections = [];

      // JSON'dan bu nesne tipine ait kuralları çek (Bulamazsa DEFAULT kuralları kullan)
      List<dynamic> rules = config[type] ?? config['DEFAULT'] ?? [];

      for (var rule in rules) {
        String tag = rule['tag'] ?? '';
        String tagStartsWith = rule['tagStartsWith'] ?? '';
        String title = rule['title'] ?? 'DETAYLAR';

        // JSON'daki kurala uyan tüm XML nodelarını bul
        var nodes = root.descendants.where((n) => 
            n is XmlElement && 
            (tag.isNotEmpty ? n.name.local == tag : n.name.local.startsWith(tagStartsWith))
        );

        if (nodes.isNotEmpty) {
          // Dinamik İstatistikler (Yukarıdaki kutular otomatik dolacak!)
          stats[title] = nodes.length.toString();

          var dataList = [];
          for (var n in nodes) {
            final element = n as XmlElement;
            
            // 1. İSİM
            String name = element.findElements('Name').firstOrNull?.innerText ?? 
                          element.getAttribute('Name') ?? 
                          element.name.local;

            // 2. TİP (EDT, Enum, Visibility vb. dinamik arama)
            String itemType = element.findElements('ExtendedDataType').firstOrNull?.innerText ??
                              element.findElements('EnumType').firstOrNull?.innerText ??
                              element.findElements('Visibility').firstOrNull?.innerText ??
                              element.findElements('Type').firstOrNull?.innerText ?? '';
            
            // Alanlar için temizlik (AxTableFieldReal -> Real)
            if (itemType.isEmpty && tagStartsWith.isNotEmpty) {
              itemType = element.name.local.replaceAll(tagStartsWith, '');
            }

            // 3. DETAY (X++ Kodu, Label, İlişkili Tablo vb.)
            String detail = element.findElements('Source').firstOrNull?.innerText ??
                            element.findElements('Table').firstOrNull?.innerText ??
                            element.findElements('RelatedTable').firstOrNull?.innerText ??
                            element.findElements('Label').firstOrNull?.innerText ?? '';

            // Form Kontrolleri için özel (DataSource.DataField formatı)
            if (element.name.local.startsWith('AxFormControl')) {
              String df = element.findElements('DataField').firstOrNull?.innerText ?? '';
              String ds = element.findElements('DataSource').firstOrNull?.innerText ?? '';
              if (df.isNotEmpty) detail = "$ds.$df";
            }

            // Global Değişkenler için istisna
            if (element.name.local == 'Declaration') {
              name = 'Global Variables';
              detail = element.innerText.trim();
            }

            dataList.add({
              "Name": name,
              "Type": itemType,
              "Detail": detail
            });
          }
          sections.add(AotSection(title: title, type: "List", data: dataList));
        }
      }

      return AotObject(name: objectName, type: type, stats: stats, sections: sections);
    } catch (e) {
      return AotObject(name: "Hata", type: "ERROR", stats: {"DURUM": "Okunamadı"}, sections: []);
    }
  }
}