import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show rootBundle;
import 'package:file_picker/file_picker.dart';
import 'package:flutter_highlight/flutter_highlight.dart';
import 'package:flutter_highlight/themes/vs2015.dart';
import 'services/xml_parser.dart';
import 'models/aot_model.dart';
import 'ui/widgets/dynamic_renderer.dart';

// ONAY MERKEZİ İÇİN MODEL (Yeni ve Güncellenen ayırımı için isNew eklendi)
class PendingChange {
  final String objectName;
  final String filePath;
  final String oldXml;
  final String newXml;
  final String prompt;
  final bool isNew; // YENİ: Nesne sıfırdan mı yaratıldı yoksa güncellendi mi?

  PendingChange({required this.objectName, required this.filePath, required this.oldXml, required this.newXml, required this.prompt, required this.isNew});
}

void main() => runApp(const MaterialApp(
      title: "365ense Copilot",
      debugShowCheckedModeBanner: false,
      home: HomeScreen(),
    ));

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // --- DYNAMICS 365 F&O RENK PALETİ ---
  final Color d365Blue = const Color(0xFF005A9E); 
  final Color d365Bg = const Color(0xFFF3F2F1); 
  final Color d365Border = const Color(0xFFE1DFDD); 
  final Color d365TextDark = const Color(0xFF323130);
  final Color d365Accent = const Color(0xFF0078D4);

  int _currentTab = 0; // 0: NESNELER, 1: İNCELEME, 2: AI STÜDYO, 3: ONAY MERKEZİ

  List<AotObject> loadedObjects = [];
  AotObject? selectedObject;
  final TextEditingController _pathController = TextEditingController();
  Map<String, dynamic> parserConfig = {};

  // İNCELEME ARAYÜZÜ YÖNETİMİ
  AotObject? inspectionSelectedObject;
  String _searchQuery = "";
  final TextEditingController _searchController = TextEditingController();

  // AI STÜDYO VE ONAY MERKEZİ YÖNETİMİ
  final TextEditingController _promptController = TextEditingController();
  List<PendingChange> pendingApprovals = [];
  PendingChange? selectedAiChange; 
  
  // YENİ: Dosya Yükleme için (Chat Prompt)
  List<PlatformFile> attachedFiles = [];

  @override
  void initState() {
    super.initState();
    _loadConfig();
  }

  Future<void> _loadConfig() async {
    try {
      String jsonString = await rootBundle.loadString('assets/data/config.json');
      setState(() { parserConfig = jsonDecode(jsonString); });
    } catch (e) { debugPrint("Config Hatası: $e"); }
  }

  Future<void> _handleSelection() async {
    if (kIsWeb) return;
    String? selectedDirectory = await FilePicker.platform.getDirectoryPath();
    if (selectedDirectory != null) {
      setState(() => _pathController.text = selectedDirectory);
      _startScanning(selectedDirectory);
    }
  }

  Future<void> _startScanning(String path) async {
    if (kIsWeb || path.isEmpty) return;
    final dir = Directory(path.trim());
    if (!await dir.exists()) return;

    List<AotObject> temp = [];
    try {
      final List<FileSystemEntity> allEntities = dir.listSync(recursive: true);
      for (var entity in allEntities) {
        if (entity is File && entity.path.toLowerCase().endsWith('.xml')) {
          final content = await entity.readAsString();
          temp.add(XmlParserService.parse(content, entity.path, parserConfig));
        }
      }
    } catch (e) { debugPrint("Tarama Hatası: $e"); }
    if (!mounted) return;
    setState(() { loadedObjects = temp; selectedObject = null; inspectionSelectedObject = null; });
  }

  // YENİ: AI Promt Dosya Ekleme
  Future<void> _attachFileToPrompt() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(allowMultiple: true);
    if (result != null) {
      setState(() {
        attachedFiles.addAll(result.files);
      });
    }
  }

  // AI Üretim Simülasyonu
  void _simulateAiGeneration() {
    if (_promptController.text.isEmpty) return;
    
    // Eğer soldan nesne seçilmişse Güncelleme (Update), seçilmemişse Yeni Oluşturma (Create)
    bool isNewObject = selectedObject == null;
    String targetName = isNewObject ? "Yeni_Nesne_AI_${pendingApprovals.length + 1}" : selectedObject!.name;
    
    String oldXml = isNewObject ? "" : "<?xml version=\"1.0\" encoding=\"utf-8\"?>\n<AxTable>\n  <Name>$targetName</Name>\n  <Fields>\n    \n  </Fields>\n</AxTable>";
    String newXml = "<?xml version=\"1.0\" encoding=\"utf-8\"?>\n<AxTable>\n  <Name>$targetName</Name>\n  <Fields>\n    \n    <AxTableField>\n      <Name>YapayZekaAlani</Name>\n      <Label>AI Tarafından Eklendi</Label>\n    </AxTableField>\n  </Fields>\n</AxTable>";

    var newChange = PendingChange(
      objectName: targetName,
      filePath: "/dummy/path/$targetName.xml",
      oldXml: oldXml,
      newXml: newXml,
      prompt: _promptController.text,
      isNew: isNewObject
    );

    setState(() {
      pendingApprovals.add(newChange);
      selectedAiChange = newChange;
      _promptController.clear();
      attachedFiles.clear(); // Dosyaları gönderdikten sonra temizle
    });
  }

  void _pushChangesToDisk() {
    setState(() { pendingApprovals.clear(); selectedAiChange = null; });
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Değişiklikler başarıyla Push edildi!", style: TextStyle(color: Colors.white)), backgroundColor: Colors.green));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          _buildHeader(),
          _buildToolbar(),
          Expanded(
            child: _currentTab == 0
                ? _buildObjectsTab()
                : _currentTab == 1
                    ? _buildInspectionTab() 
                    : _currentTab == 2
                        ? _buildAITab()
                        : _buildApprovalTab(),
          ),
          _buildFooter(),
        ],
      ),
    );
  }

  // --- HEADER ---
  Widget _buildHeader() {
    return Container(
      height: 60,
      decoration: BoxDecoration(color: d365Bg, border: Border(bottom: BorderSide(color: d365Border))),
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              const SizedBox(width: 8),
              Text("365ense", style: TextStyle(color: d365TextDark, fontSize: 18, fontWeight: FontWeight.w900)),
            ],
          ),
          Row(children: [
            _navItem("NESNELER", _currentTab == 0, () => setState(() => _currentTab = 0)),
            const SizedBox(width: 30),
            _navItem("İNCELEME ARAYÜZÜ", _currentTab == 1, () => setState(() => _currentTab = 1)),
            const SizedBox(width: 30),
            _navItem("AI STÜDYO", _currentTab == 2, () => setState(() => _currentTab = 2), isAI: true),
            const SizedBox(width: 30),
            InkWell(
              onTap: () => setState(() => _currentTab = 3),
              child: Row(
                children: [
                  Text("ONAY MERKEZİ", style: TextStyle(color: _currentTab == 3 ? Colors.green : d365TextDark.withValues(alpha: 0.6), fontSize: 12, fontWeight: FontWeight.w800)),
                  if (pendingApprovals.isNotEmpty) ...[
                    const SizedBox(width: 6),
                    Container(padding: const EdgeInsets.all(6), decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle), child: Text(pendingApprovals.length.toString(), style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold))),
                  ]
                ],
              ),
            ),
          ]),
          const SizedBox(width: 20),
        ],
      ),
    );
  }

  Widget _navItem(String t, bool isActive, VoidCallback onTap, {bool isAI = false}) {
    return InkWell(
      onTap: onTap,
      child: Text(t, style: TextStyle(color: isActive ? (isAI ? Colors.purple : d365Blue) : d365TextDark.withValues(alpha: 0.6), fontSize: 12, fontWeight: FontWeight.w800)),
    );
  }

  Widget _buildToolbar() {
    return Container(
      height: 70,
      decoration: BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: d365Border))),
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _pathController,
              onSubmitted: (v) => _startScanning(v),
              decoration: InputDecoration(
                hintText: "Paket veya Model Yolu Seçin...", 
                hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13),
                contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 15), 
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(4), borderSide: BorderSide(color: d365Border)), 
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(4), borderSide: BorderSide(color: d365Border)),
                suffixIcon: IconButton(icon: Icon(Icons.folder_open, color: d365Blue), onPressed: _handleSelection)
              ),
            ),
          ),
          const SizedBox(width: 12),
          ElevatedButton(
            onPressed: () => _startScanning(_pathController.text), 
            style: ElevatedButton.styleFrom(backgroundColor: d365Blue, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4))), 
            child: const Text("TARA")
          ),
        ],
      ),
    );
  }

  // --- SEKME 0: NESNELER ---
  Widget _buildObjectsTab() {
    return Row(
      children: [
        _buildSidebar(isObjectsTab: true),
        Expanded(child: _buildMainContent(selectedObject)),
      ],
    );
  }

  // --- SEKME 1: İNCELEME ARAYÜZÜ ---
  Widget _buildInspectionTab() {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: d365Border))),
          child: TextField(
            controller: _searchController,
            onChanged: (v) => setState(() => _searchQuery = v),
            decoration: InputDecoration(
              hintText: "Metot, Tablo, Alan veya X++ kodu içinde ara...",
              prefixIcon: Icon(Icons.search, color: d365Blue),
              filled: true,
              fillColor: d365Bg,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(4), borderSide: BorderSide.none),
            ),
          ),
        ),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildSidebar(isObjectsTab: false), 
              Expanded(
                child: _searchQuery.isNotEmpty 
                  ? _buildSearchResults() 
                  : _buildDependencyMatrix(), 
              ),
            ],
          ),
        )
      ],
    );
  }

  Widget _buildSearchResults() {
    List<Map<String, dynamic>> results = [];
    String query = _searchQuery.toLowerCase();

    for (var obj in loadedObjects) {
      if (obj.name.toLowerCase().contains(query)) {
        results.add({"obj": obj.name, "type": obj.type, "match": "Nesne Adı: ${obj.name}"});
      }
      for (var sec in obj.sections) {
        for (var item in sec.data) {
          if (item['Name'].toString().toLowerCase().contains(query) || item['Detail'].toString().toLowerCase().contains(query)) {
            results.add({"obj": obj.name, "type": obj.type, "section": sec.title, "itemName": item['Name'], "itemDetail": item['Detail']});
          }
        }
      }
    }

    if (results.isEmpty) return const Center(child: Text("Sonuç bulunamadı.", style: TextStyle(color: Colors.grey)));

    return ListView.builder(
      padding: const EdgeInsets.all(40),
      itemCount: results.length,
      itemBuilder: (ctx, i) {
        var r = results[i];
        return Container(
          margin: const EdgeInsets.only(bottom: 16),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(border: Border.all(color: d365Border), borderRadius: BorderRadius.circular(4)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: d365Blue.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(4)), child: Text(r['type'], style: TextStyle(fontSize: 10, color: d365Blue, fontWeight: FontWeight.bold))),
                  const SizedBox(width: 8),
                  Text(r['obj'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                ],
              ),
              if (r['section'] != null) ...[
                const SizedBox(height: 8),
                Text("${r['section']} -> ${r['itemName']}", style: const TextStyle(color: Colors.black54, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: const Color(0xFF1E1E1E), borderRadius: BorderRadius.circular(4)),
                  child: HighlightView(
                    r['itemDetail'].toString().length > 300 ? "${r['itemDetail'].toString().substring(0, 300)}..." : r['itemDetail'].toString(),
                    language: 'cs',
                    theme: vs2015Theme,
                    textStyle: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                  ),
                )
              ]
            ],
          ),
        );
      },
    );
  }

  Widget _buildDependencyMatrix() {
    if (inspectionSelectedObject == null) {
      return const Center(child: Text("Etki analizini görmek için soldan bir nesne seçin veya yukarıda arama yapın.", style: TextStyle(color: Colors.grey)));
    }

    String target = inspectionSelectedObject!.name;
    List<AotObject> usedIn = [];

    for (var obj in loadedObjects) {
      if (obj.name == target) continue;
      bool isUsed = false;
      for (var sec in obj.sections) {
        for (var item in sec.data) {
          if (item['Detail'].toString().contains(target) || item['Name'].toString().contains(target)) {
            isUsed = true; break;
          }
        }
        if (isUsed) break;
      }
      if (isUsed) usedIn.add(obj);
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("Bağımlılık Haritası: $target", style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          Text("Bu nesne ${usedIn.length} farklı yerde kullanılıyor.", style: const TextStyle(color: Colors.grey)),
          const SizedBox(height: 32),
          ...usedIn.map((obj) => Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: d365Bg, border: Border.all(color: d365Border), borderRadius: BorderRadius.circular(4)),
            child: Row(
              children: [
                Icon(obj.type == 'FORM' ? Icons.web_asset : obj.type == 'TABLE' ? Icons.table_chart : Icons.code, color: d365Blue, size: 20),
                const SizedBox(width: 12),
                Text(obj.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                const Spacer(),
                Text(obj.type, style: const TextStyle(color: Colors.grey, fontSize: 12)),
              ],
            ),
          )),
        ],
      ),
    );
  }

  // --- YENİDEN TASARLANAN SEKME 2: AI STÜDYO (FOOTER CHAT & SPLIT SCREEN) ---
  Widget _buildAITab() {
    List<PendingChange> newChanges = pendingApprovals.where((c) => c.isNew).toList();
    List<PendingChange> updatedChanges = pendingApprovals.where((c) => !c.isNew).toList();

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // SOL PANEL: Nesne Seçimi ve AI Değişiklikleri Listesi
        Container(
          width: 320,
          decoration: BoxDecoration(color: d365Bg, border: Border(right: BorderSide(color: d365Border))),
          child: Column(
            children: [
              // Üst Kısım: Mevcut Proje Nesneleri (Seçim İçin)
              Container(padding: const EdgeInsets.all(16), width: double.infinity, color: d365Border.withValues(alpha: 0.3), child: Text("1. AOT NESNELERİ (HEDEF SEÇ)", style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: d365Blue))),
              Expanded(
                flex: 1,
                child: _buildSidebarObjectsOnly(isAITab: true), // Sadece liste çizer
              ),
              
              // Alt Kısım: Yeni Eklenenler ve Güncellenenler
              Container(padding: const EdgeInsets.all(16), width: double.infinity, color: Colors.purple.withValues(alpha: 0.1), child: const Text("2. AI DEĞİŞİKLİKLERİ (SONUÇ)", style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.purple))),
              Expanded(
                flex: 1,
                child: ListView(
                  children: [
                    // YENİ EKLENENLER KATEGORİSİ
                    ExpansionTile(
                      initiallyExpanded: true,
                      title: Text("Yeni Eklenen Nesneler (${newChanges.length})", style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.green)),
                      children: newChanges.map((item) {
                        bool isSelected = selectedAiChange == item;
                        return ListTile(
                          dense: true,
                          selected: isSelected,
                          selectedTileColor: Colors.green.withValues(alpha: 0.1),
                          leading: const Icon(Icons.add_box, color: Colors.green, size: 16),
                          title: Text(item.objectName, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                          onTap: () => setState(() => selectedAiChange = item),
                        );
                      }).toList(),
                    ),
                    // GÜNCELLENENLER KATEGORİSİ
                    ExpansionTile(
                      initiallyExpanded: true,
                      title: Text("Güncellenen Nesneler (${updatedChanges.length})", style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.orange)),
                      children: updatedChanges.map((item) {
                        bool isSelected = selectedAiChange == item;
                        return ListTile(
                          dense: true,
                          selected: isSelected,
                          selectedTileColor: Colors.orange.withValues(alpha: 0.1),
                          leading: const Icon(Icons.edit_note, color: Colors.orange, size: 18),
                          title: Text(item.objectName, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                          onTap: () => setState(() => selectedAiChange = item),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              )
            ],
          ),
        ),
        
        // SAĞ PANEL: SPLIT SCREEN & FOOTER CHAT
        Expanded(
          child: Column(
            children: [
              // ÜST: SPLIT SCREEN (Bölünmüş Ekran - Ortalı Butonlar)
              Expanded(
                child: selectedAiChange == null 
                  ? Center(child: Text(selectedObject != null ? "${selectedObject!.name} seçildi. Yapay zekaya komut verin." : "İşlem yapmak için soldan bir nesne seçin veya sıfırdan oluşturmak için komut verin.", style: const TextStyle(color: Colors.grey)))
                  : Container(
                      color: const Color(0xFF1E1E1E), // Tüm arka planı koyu yaparak siyah/beyaz biçimsizliğini giderdik
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: Colors.grey.withValues(alpha: 0.2)))),
                            child: Row(
                              children: [
                                Expanded(child: Text("Mevcut Kod", style: TextStyle(color: Colors.grey.shade400, fontWeight: FontWeight.bold), textAlign: TextAlign.center)),
                                const Icon(Icons.compare_arrows, color: Colors.white54),
                                Expanded(child: Text("AI Değişikliği (Staging)", style: TextStyle(color: Colors.green.shade400, fontWeight: FontWeight.bold), textAlign: TextAlign.center)),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Row(
                              children: [
                                Expanded(child: SingleChildScrollView(padding: const EdgeInsets.all(16), child: HighlightView(selectedAiChange!.oldXml, language: 'xml', theme: vs2015Theme, textStyle: const TextStyle(fontFamily: 'monospace', fontSize: 13)))),
                                Container(width: 1, color: Colors.grey.withValues(alpha: 0.3)),
                                Expanded(child: SingleChildScrollView(padding: const EdgeInsets.all(16), child: HighlightView(selectedAiChange!.newXml, language: 'xml', theme: vs2015Theme, textStyle: const TextStyle(fontFamily: 'monospace', fontSize: 13)))),
                              ],
                            ),
                          ),
                          // ORTALANMIŞ BUTONLAR
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(border: Border(top: BorderSide(color: Colors.grey.withValues(alpha: 0.2)))),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center, // Butonlar Ortalandı
                              children: [
                                TextButton.icon(
                                  onPressed: () => setState(() { pendingApprovals.remove(selectedAiChange); selectedAiChange = null; }), 
                                  icon: const Icon(Icons.delete, color: Colors.redAccent),
                                  label: const Text("DEĞİŞİKLİĞİ REDDET", style: TextStyle(color: Colors.redAccent))
                                ),
                                const SizedBox(width: 24),
                                ElevatedButton.icon(
                                  onPressed: () => setState(() => _currentTab = 3),
                                  icon: const Icon(Icons.check_circle),
                                  label: const Text("ONAY MERKEZİNE GİT"),
                                  style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 18), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4))),
                                )
                              ],
                            ),
                          )
                        ],
                      ),
                    ),
              ),
              
              // ALT (FOOTER): YAPIŞKAN CHAT ALANI
              Container(
                decoration: BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: d365Border))),
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Ekli Dosyaların Görünümü
                    if (attachedFiles.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Wrap(
                          spacing: 8,
                          children: attachedFiles.map((f) => Chip(
                            label: Text(f.name, style: const TextStyle(fontSize: 11)),
                            deleteIcon: const Icon(Icons.close, size: 14),
                            onDeleted: () => setState(() => attachedFiles.remove(f)),
                            backgroundColor: d365Bg,
                          )).toList(),
                        ),
                      ),
                    
                    // Chat Input Bar
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Container(
                          margin: const EdgeInsets.only(bottom: 4, right: 12),
                          decoration: BoxDecoration(color: d365Bg, shape: BoxShape.circle),
                          child: IconButton(
                            icon: Icon(Icons.attach_file, color: d365TextDark),
                            tooltip: "Dosya veya Resim Yükle",
                            onPressed: _attachFileToPrompt, // Dosya seçici çalışıyor
                          ),
                        ),
                        Expanded(
                          child: TextField(
                            controller: _promptController,
                            maxLines: 4,
                            minLines: 1,
                            decoration: InputDecoration(
                              hintText: selectedObject != null 
                                ? "${selectedObject!.name} üzerinde ne yapmak istersin?" 
                                : "Yeni bir nesne adı verin veya tabloya alan ekletin...",
                              filled: true,
                              fillColor: d365Bg,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Container(
                          margin: const EdgeInsets.only(bottom: 4),
                          decoration: const BoxDecoration(color: Colors.purple, shape: BoxShape.circle),
                          child: IconButton(
                            icon: const Icon(Icons.arrow_upward, color: Colors.white),
                            tooltip: "Kodu Üret",
                            onPressed: _simulateAiGeneration,
                          ),
                        )
                      ],
                    ),
                  ],
                ),
              )
            ],
          ),
        )
      ],
    );
  }

  // --- SEKME 3: ONAY MERKEZİ ---
  Widget _buildApprovalTab() {
    if (pendingApprovals.isEmpty) {
      return const Center(child: Text("Bekleyen bir değişiklik yok.", style: TextStyle(color: Colors.grey, fontSize: 16)));
    }
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: d365Border))),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("Değişiklikleri Onayla ve Push Et", style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: d365TextDark)),
                  const SizedBox(height: 8),
                  Text("Diske yazılmayı bekleyen ${pendingApprovals.length} dosya var.", style: const TextStyle(color: Colors.grey)),
                ],
              ),
              ElevatedButton.icon(
                onPressed: _pushChangesToDisk,
                icon: const Icon(Icons.cloud_upload),
                label: const Text("TÜMÜNÜ DİSKE YAZ (PUSH)"),
                style: ElevatedButton.styleFrom(backgroundColor: d365Accent, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 20), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4))),
              )
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(40),
            itemCount: pendingApprovals.length,
            itemBuilder: (context, index) {
              var item = pendingApprovals[index];
              return Container(
                margin: const EdgeInsets.only(bottom: 24),
                decoration: BoxDecoration(color: Colors.white, border: Border.all(color: d365Border), borderRadius: BorderRadius.circular(4)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(color: d365Bg, border: Border(bottom: BorderSide(color: d365Border))),
                      child: Row(
                        children: [
                          Icon(item.isNew ? Icons.add_box : Icons.edit_note, color: item.isNew ? Colors.green : Colors.orange),
                          const SizedBox(width: 12),
                          Text(item.objectName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                          const Spacer(),
                          IconButton(icon: const Icon(Icons.delete_outline, color: Colors.red), onPressed: () => setState(() => pendingApprovals.removeAt(index)), tooltip: "Değişikliği İptal Et")
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text("Dosya Yolu: ${item.filePath}", style: const TextStyle(color: Colors.grey, fontSize: 12)),
                          const SizedBox(height: 12),
                          const Text("AI'a Verilen Komut:", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                          const SizedBox(height: 4),
                          Container(width: double.infinity, padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: Colors.purple.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(4)), child: Text(item.prompt, style: const TextStyle(color: Colors.purple, fontStyle: FontStyle.italic))),
                        ],
                      ),
                    )
                  ],
                ),
              );
            },
          ),
        )
      ],
    );
  }

  // --- ORTAK BİLEŞENLER ---
  Widget _buildSidebar({required bool isObjectsTab}) {
    return Container(
      width: 300, 
      decoration: BoxDecoration(color: d365Bg, border: Border(right: BorderSide(color: d365Border))),
      child: _buildSidebarObjectsOnly(isAITab: !isObjectsTab)
    );
  }

  // Sidebar Listesi (AI Tab ve Objects Tab için ortak)
  Widget _buildSidebarObjectsOnly({required bool isAITab}) {
    if (loadedObjects.isEmpty) return Container();
    Map<String, List<AotObject>> groups = {};
    for (var o in loadedObjects) { groups.putIfAbsent(o.type, () => []).add(o); }
    List<String> sortedKeys = groups.keys.toList();
    List<String> priority = ['TABLE', 'CLASS', 'FORM'];
    sortedKeys.sort((a, b) {
      int indexA = priority.indexOf(a), indexB = priority.indexOf(b);
      if (indexA != -1 && indexB != -1) return indexA.compareTo(indexB);
      if (indexA != -1) return -1;
      if (indexB != -1) return 1;
      return a.compareTo(b);
    });
    
    return ListView(
      children: sortedKeys.map((key) {
        var groupItems = groups[key]!;
        groupItems.sort((a, b) => a.name.compareTo(b.name));
        return ExpansionTile(
          initiallyExpanded: true, 
          collapsedBackgroundColor: d365Border.withValues(alpha: 0.2), 
          backgroundColor: Colors.transparent, 
          shape: const Border(), collapsedShape: const Border(),
          title: Text(key, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: d365Blue)),
          children: groupItems.map((o) {
            bool isSelected = isAITab ? selectedObject?.name == o.name : (selectedObject?.name == o.name || inspectionSelectedObject?.name == o.name);
            return ListTile(
              dense: true, 
              selected: isSelected, 
              selectedTileColor: d365Blue.withValues(alpha: 0.1),
              title: Text(o.name, style: const TextStyle(fontSize: 12), overflow: TextOverflow.ellipsis),
              onTap: () {
                setState(() {
                  if (isAITab) {
                    selectedObject = o; // AI tab'ında nesne seçimi
                  } else {
                    if (_currentTab == 0) selectedObject = o;
                    if (_currentTab == 1) inspectionSelectedObject = o;
                  }
                });
              },
            );
          }).toList(),
        );
      }).toList(),
    );
  }

  Widget _buildMainContent(AotObject? activeObj) {
    if (activeObj == null) return const Center(child: Text("Görüntülemek için soldan bir nesne seçin.", style: TextStyle(color: Colors.grey)));
    return SingleChildScrollView(
      padding: const EdgeInsets.all(40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(activeObj.name, style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900, color: d365TextDark)),
          const SizedBox(height: 8),
          Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: d365Blue.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(4)), child: Text(activeObj.type, style: TextStyle(color: d365Blue, fontSize: 10, fontWeight: FontWeight.bold))),
          const SizedBox(height: 32),
          DynamicRenderer(sections: activeObj.sections),
        ],
      ),
    );
  }

  Widget _buildFooter() {
    return Container(
      height: 32, decoration: BoxDecoration(color: d365Bg, border: Border(top: BorderSide(color: d365Border))),
      child: const Center(child: Text("DK - 'Çalışıyorsa dokunma; sistemin bir bildiği var.'", style: TextStyle(fontSize: 9, fontStyle: FontStyle.italic, color: Colors.grey))),
    );
  }
}