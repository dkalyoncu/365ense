import 'package:flutter/material.dart';
import '../../models/aot_model.dart';

class DynamicRenderer extends StatelessWidget {
  final List<AotSection> sections; // Artık tek bir section değil, liste alıyor

  const DynamicRenderer({super.key, required this.sections});

  @override
  Widget build(BuildContext context) {
    const Color textPrimary = Color(0xFF24292F);
    const Color textSecondary = Color(0xFF57606A);
    const Color borderCol = Color(0xFFD0D7DE);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: sections.map((section) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Bölüm Başlığı
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16.0),
              child: Row(
                children: [
                  Text(
                    section.title,
                    style: const TextStyle(
                      color: textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Divider(color: borderCol, thickness: 1)),
                ],
              ),
            ),
            
            // Bölüm İçeriği (Dinamik Veri)
            if (section.type == 'List' && section.data is List)
              _buildListView(section.data, textPrimary, textSecondary, borderCol)
            else
              const Text("Görüntülenecek veri yok.", style: TextStyle(color: Colors.grey)),
              
            const SizedBox(height: 30),
          ],
        );
      }).toList(),
    );
  }

  // Generic Liste Görünümü
  Widget _buildListView(List<dynamic> data, Color primary, Color secondary, Color border) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: data.map((item) {
          // Veri bir Map ise (Örn: Name: '...', Type: '...')
          if (item is Map) {
            return Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: border.withValues(alpha: 0.5))),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(item['Name']?.toString() ?? 'Bilinmeyen', 
                       style: TextStyle(color: primary, fontSize: 13, fontWeight: FontWeight.w500)),
                  if (item.containsKey('Type') || item.containsKey('Related'))
                    Text(
                      (item['Type'] ?? item['Related']).toString(),
                      style: TextStyle(color: secondary, fontSize: 11, fontFamily: 'monospace'),
                    ),
                ],
              ),
            );
          }
          // Veri düz bir String ise
          return ListTile(
            title: Text(item.toString(), style: TextStyle(color: primary, fontSize: 13)),
          );
        }).toList(),
      ),
    );
  }
}