import 'package:flutter/material.dart';
// GÖRSEL DEVRİM İÇİN İMPORTLAR:
import 'package:flutter_highlight/flutter_highlight.dart';
import 'package:flutter_highlight/themes/atom-one-dark.dart'; // VS Code'un meşhur teması
import '../../models/aot_model.dart';

class DynamicRenderer extends StatelessWidget {
  final List<AotSection> sections;

  const DynamicRenderer({super.key, required this.sections});

  @override
  Widget build(BuildContext context) {
    if (sections.isEmpty) {
      return const Text("Bu nesneye ait detay bulunamadı.", style: TextStyle(color: Colors.grey));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: sections.map((section) {
        return Container(
          margin: const EdgeInsets.only(bottom: 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // BÖLÜM BAŞLIĞI
              Text(section.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Color(0xFF24292F))),
              const Divider(),
              const SizedBox(height: 12),
              
              // BÖLÜM İÇERİĞİ (Gelişmiş Kod Görüntüleyici)
              ...section.data.map((item) {
                
                String detailText = item['Detail']?.toString().trim() ?? '';
                bool hasDetail = detailText.isNotEmpty;
                
                // Gelen metin bir kod parçası mı? (XmlParser'dan gelen bilgiye göre)
                // true ise jilet gibi renkli göstereceğiz, false ise normal label (Label: Müşteri gibi)
                bool isCodeBlock = section.type == "Code" || detailText.contains(RegExp(r'[{};]'));
                
                return Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.grey.withValues(alpha: 0.05),
                    border: Border.all(color: Colors.grey.withValues(alpha: 0.2)),
                    borderRadius: BorderRadius.circular(8)
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // METOT VEYA ALAN ADI VE TİPİ
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(item['Name'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.black87)),
                          ),
                          if (item['Type'] != null && item['Type'].toString().isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(color: const Color(0xFF0969DA).withValues(alpha: 0.1), borderRadius: BorderRadius.circular(4)),
                              child: Text(item['Type'] ?? '', style: const TextStyle(fontSize: 11, color: Color(0xFF0969DA), fontWeight: FontWeight.bold)),
                            )
                        ],
                      ),
                      
                      // DİNAMİK KOD RENKLENDİRME ALANI (Görsel Devrim)
                      if (hasDetail) ...[
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            // Eğer kodsa temanın arka planını kullan, değilse beyaz kalsın
                            color: isCodeBlock ? atomOneDarkTheme['root']!.backgroundColor : Colors.white,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: Colors.grey.withValues(alpha: 0.2))
                          ),
                          // İŞTE SİHİR BURADA:
                          // İŞTE SİHİR BURADA:
                          child: isCodeBlock 
                            ? HighlightView( 
                                detailText,
                                language: 'java', // 'x++' yerine 'cs' (C#) yapıyoruz
                                theme: atomOneDarkTheme, 
                                padding: const EdgeInsets.all(0),
                                textStyle: const TextStyle(
                                  fontFamily: 'monospace', 
                                  fontSize: 13, 
                                ),
                              )
                            : SelectableText( // Normal metin (Label vs.)
                                detailText,
                                style: const TextStyle(fontSize: 13, color: Colors.black87),
                              ),
                        )
                      ]
                    ],
                  ),
                );
              })
            ],
          ),
        );
      }).toList(),
    );
  }
}