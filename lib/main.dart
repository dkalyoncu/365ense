import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb; // Web/Masaüstü ayrımı için geri geldi
import 'package:file_picker/file_picker.dart';
import 'services/xml_parser.dart';
import 'models/aot_model.dart';
import 'ui/widgets/dynamic_renderer.dart';

void main() => runApp(const MaterialApp(
      title: "365ense",
      debugShowCheckedModeBanner: false,
      home: HomeScreen(),
    ));

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<AotObject> loadedObjects = [];
  AotObject? selectedObject;
  final TextEditingController _pathController = TextEditingController();

  // AKILLI SEÇİCİ: Web'de dosya seçtirir, Masaüstünde klasör seçtirir
  Future<void> _handleSelection() async {
    if (kIsWeb) {
      // CHROME (WEB) İÇİN ÇÖZÜM
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        allowMultiple: true,
        type: FileType.custom,
        allowedExtensions: ['xml'],
      );

      if (result != null) {
        List<AotObject> temp = [];
        for (var file in result.files) {
          if (file.bytes != null) {
            // Web'de path olmaz, bytes okunur
            final content = String.fromCharCodes(file.bytes!);
            temp.add(XmlParserService.parse(content, file.name));
          }
        }
        if (mounted) {
          setState(() {
            loadedObjects = temp;
            selectedObject = null;
          });
        }
      }
    } else {
      // MACOS (MASAÜSTÜ) İÇİN ÇÖZÜM
      String? selectedDirectory = await FilePicker.platform.getDirectoryPath();
      if (selectedDirectory != null) {
        setState(() {
          _pathController.text = selectedDirectory;
        });
        _startScanning(selectedDirectory);
      }
    }
  }

  // MACOS İÇİN KLASÖR TARAMA
  Future<void> _startScanning(String path) async {
    if (kIsWeb) {
      // Web'de path taraması tarayıcı güvenliğine takılır
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Chrome'da klasör yolu kullanılamaz. Lütfen yandaki ikondan dosyaları seçin.")),
      );
      return;
    }

    if (path.isEmpty) return;
    String formattedPath = path.trim();
    final dir = Directory(formattedPath);
    if (!await dir.exists()) return;

    List<AotObject> temp = [];
    try {
      final List<FileSystemEntity> allEntities = dir.listSync(recursive: true);
      for (var entity in allEntities) {
        if (entity is File && entity.path.toLowerCase().endsWith('.xml')) {
          final content = await entity.readAsString();
          temp.add(XmlParserService.parse(content, entity.path));
        }
      }
    } catch (e) {
      debugPrint("Tarama Hatası: $e");
    }

    if (!mounted) return;
    setState(() {
      loadedObjects = temp;
      selectedObject = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    const Color bgSecondary = Color(0xFFF6F8FA);
    const Color borderCol = Color(0xFFD0D7DE);
    const Color accentBlue = Color(0xFF0969DA);

    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          _buildHeader(bgSecondary, borderCol, accentBlue),
          _buildToolbar(borderCol, accentBlue),
          Expanded(
            child: Row(
              children: [
                _buildSidebar(bgSecondary, borderCol, accentBlue),
                Expanded(child: _buildMainContent(borderCol)),
              ],
            ),
          ),
          _buildFooter(bgSecondary, borderCol),
        ],
      ),
    );
  }

  Widget _buildHeader(Color bg, Color bc, Color ac) {
    return Container(
      height: 60,
      decoration: BoxDecoration(color: bg, border: Border(bottom: BorderSide(color: bc))),
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text("365ense", style: TextStyle(color: Colors.black, fontSize: 20, fontWeight: FontWeight.w900)),
          Row(children: [
            _navItem("NESNELER", true, ac),
            const SizedBox(width: 30),
            _navItem("İNCELEME ARAYÜZÜ", false, Colors.black),
            const SizedBox(width: 30),
            _navItem("ANALİZ VE ONAY", false, Colors.black),
          ]),
          const SizedBox(width: 20),
        ],
      ),
    );
  }

  Widget _navItem(String t, bool a, Color c) => Text(t, style: TextStyle(color: a ? c : c.withValues(alpha: 0.5), fontSize: 11, fontWeight: FontWeight.w800));

  Widget _buildToolbar(Color bc, Color ac) {
    return Container(
      height: 70,
      decoration: BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: bc))),
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _pathController,
              onSubmitted: (v) => _startScanning(v),
              decoration: InputDecoration(
                hintText: "",
                contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 15),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.folder_open_outlined, size: 20),
                  onPressed: _handleSelection, // AKILLI SEÇİCİ BURAYA BAĞLANDI
                  tooltip: "Dosya/Klasör Seç",
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          ElevatedButton(
            onPressed: () => _startScanning(_pathController.text),
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2DA44E),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6))),
            child: const Text("TARAMAYI BAŞLAT"),
          ),
        ],
      ),
    );
  }

  Widget _buildSidebar(Color bg, Color bc, Color ac) {
    if (loadedObjects.isEmpty) {
      return Container(width: 300, decoration: BoxDecoration(color: bg, border: Border(right: BorderSide(color: bc))));
    }

    Map<String, List<AotObject>> groups = {};
    for (var o in loadedObjects) {
      groups.putIfAbsent(o.type, () => []).add(o);
    }

    return Container(
      width: 300,
      decoration: BoxDecoration(color: bg, border: Border(right: BorderSide(color: bc))),
      child: ListView(
        children: groups.entries.map((g) {
          return ExpansionTile(
            initiallyExpanded: true,
            collapsedBackgroundColor: ac.withValues(alpha: 0.08),
            backgroundColor: ac.withValues(alpha: 0.03),
            shape: const Border(),
            collapsedShape: const Border(),
            title: Text(g.key, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: ac)),
            children: g.value.map((o) {
              return ListTile(
                dense: true,
                selected: selectedObject?.name == o.name,
                selectedTileColor: ac.withValues(alpha: 0.1),
                title: Text(o.name, style: const TextStyle(fontSize: 12), overflow: TextOverflow.ellipsis),
                onTap: () {
                  setState(() {
                    selectedObject = o;
                  });
                },
              );
            }).toList(),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildMainContent(Color bc) {
    if (selectedObject == null) return const SizedBox();
    return SingleChildScrollView(
      padding: const EdgeInsets.all(40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(selectedObject!.name, style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(color: Colors.blue.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(4)),
            child: Text(selectedObject!.type, style: const TextStyle(color: Colors.blue, fontSize: 10, fontWeight: FontWeight.bold)),
          ),
          const SizedBox(height: 32),
          Row(
            children: selectedObject!.stats.entries.map((e) {
              return Expanded(
                child: Container(
                  margin: const EdgeInsets.only(right: 16),
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(color: Colors.white, border: Border.all(color: bc), borderRadius: BorderRadius.circular(8)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(e.key, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey)),
                      const SizedBox(height: 8),
                      Text(e.value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w300)),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 32),
          DynamicRenderer(sections: selectedObject!.sections),
        ],
      ),
    );
  }

  Widget _buildFooter(Color bg, Color bc) {
    return Container(
      height: 32,
      decoration: BoxDecoration(color: bg, border: Border(top: BorderSide(color: bc))),
      child: const Center(child: Text("DK - 'Çalışıyorsa dokunma; sistemin bir bildiği var.'", style: TextStyle(fontSize: 9, fontStyle: FontStyle.italic, color: Colors.grey))),
    );
  }
}