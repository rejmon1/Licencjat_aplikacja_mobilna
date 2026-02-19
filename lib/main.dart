import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'firebase_options.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'model_ciala.dart';


void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.green),
      home: const SplashScreen(),
    );
  }
}

// --- 1. SPLASH SCREEN (EKRAN ŁADOWANIA - WERSJA JASNA) ---
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this, 
      duration: const Duration(milliseconds: 1500)
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(_controller);
    _controller.forward();

    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) {
        Navigator.pushReplacement(
          context, 
          MaterialPageRoute(builder: (context) => const AuthWrapper())
        );
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white, // Zmienione na białe tło
      body: FadeTransition(
        opacity: _fadeAnimation,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Twoja grafika z ogniem (na białym tle będzie wyglądać jak profesjonalne logo)
              ClipRRect(
                borderRadius: BorderRadius.circular(30),
                child: Image.asset(
                  'icon.png',
                  width: 160,
                  height: 160,
                  fit: BoxFit.cover,
                  // Zabezpieczenie na wypadek, gdyby plik się nie wczytał
                  errorBuilder: (context, error, stackTrace) => const Icon(
                    Icons.local_fire_department, 
                    size: 100, 
                    color: Colors.orange
                  ),
                ),
              ),
              const SizedBox(height: 40),
              const Text(
                "FIT-LICENCJAT",
                style: TextStyle(
                  fontSize: 26, 
                  fontWeight: FontWeight.w900, 
                  color: Colors.black, // Zmienione na czarny napis
                  letterSpacing: 3,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                "REGENERACJA • DIETA • WODA",
                style: TextStyle(
                  color: Colors.orange, 
                  fontSize: 10, 
                  letterSpacing: 1.5,
                  fontWeight: FontWeight.bold
                ),
              ),
              const SizedBox(height: 60),
              const SizedBox(
                width: 50,
                child: LinearProgressIndicator(
                  color: Colors.orange, 
                  backgroundColor: Colors.black12, // Delikatnie widoczny tor paska
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// --- 2. AUTH WRAPPER (DECYDUJE: LOGOWANIE CZY LISTA) ---
class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.hasData) return const ListaPosilkow();
        return const LogowanieEkran();
      },
    );
  }
}

// --- 3. EKRAN GŁÓWNY (LISTA I PODSUMOWANIE Z NOWYM KALENDARZEM) ---
class ListaPosilkow extends StatefulWidget {
  const ListaPosilkow({super.key});
  @override
  State<ListaPosilkow> createState() => _ListaPosilkowState();
}

class _ListaPosilkowState extends State<ListaPosilkow> {
  DateTime _wybranaData = DateTime.now();
  final ScrollController _scrollController = ScrollController();
  
  int _limitKcal = 2000;
  double _limB = 150, _limW = 250, _limT = 70;

  @override
  void initState() {
    super.initState();
    _wczytajLimity();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToToday();
    });
  }

  void _scrollToToday() {
    double screenWidth = MediaQuery.of(context).size.width;
    _scrollController.jumpTo((15 * 70) - (screenWidth / 2) + 35);
  }

  Future<void> _wczytajLimity() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _limitKcal = prefs.getInt('limitKalorii') ?? 2000;
      _limB = prefs.getDouble('limitBialko') ?? 150;
      _limW = prefs.getDouble('limitWegle') ?? 250;
      _limT = prefs.getDouble('limitTluszcz') ?? 70;
    });
  }

  void _zmienWode(int nowaIlosc) async {
    String dId = "${_wybranaData.year}-${_wybranaData.month}-${_wybranaData.day}";
    String uId = FirebaseAuth.instance.currentUser?.uid ?? "";
    await FirebaseFirestore.instance.collection('woda').doc("${uId}_$dId").set({
      'ilosc': nowaIlosc,
      'userId': uId,
      'data': DateTime(_wybranaData.year, _wybranaData.month, _wybranaData.day),
    });
  }

  String _dzienTygodnia(int day) {
    switch (day) {
      case 1: return 'Pn';
      case 2: return 'Wt';
      case 3: return 'Śr';
      case 4: return 'Cz';
      case 5: return 'Pt';
      case 6: return 'Sb';
      case 7: return 'Nd';
      default: return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    DateTime start = DateTime(_wybranaData.year, _wybranaData.month, _wybranaData.day);
    DateTime end = start.add(const Duration(days: 1));

    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        elevation: 0, 
        backgroundColor: Colors.white, 
        foregroundColor: Colors.black,
        title: const Text("Twój Dziennik", style: TextStyle(fontWeight: FontWeight.w900, color: Colors.green)),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.settings_outlined), 
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const ProfilEkran())).then((_) => _wczytajLimity())
        ),
        actions: [
          IconButton(icon: const Icon(Icons.exit_to_app), onPressed: () => FirebaseAuth.instance.signOut()),
        ],
      ),
      body: Column(
        children: [
          // KALENDARZ
          Container(
            height: 85,
            color: Colors.white,
            child: ListView.builder(
              controller: _scrollController,
              scrollDirection: Axis.horizontal,
              itemCount: 30,
              itemBuilder: (context, index) {
                DateTime dzisiaj = DateTime.now();
                DateTime dataPaska = DateTime(dzisiaj.year, dzisiaj.month, dzisiaj.day).add(Duration(days: index - 15));
                bool isSelected = dataPaska.year == _wybranaData.year && dataPaska.month == _wybranaData.month && dataPaska.day == _wybranaData.day;
                bool isToday = dataPaska.year == dzisiaj.year && dataPaska.month == dzisiaj.month && dataPaska.day == dzisiaj.day;

                return GestureDetector(
                  onTap: () => setState(() => _wybranaData = dataPaska),
                  child: Container(
                    width: 60,
                    margin: const EdgeInsets.symmetric(horizontal: 5, vertical: 10),
                    decoration: BoxDecoration(
                      color: isSelected ? Colors.green : (isToday ? Colors.green.withOpacity(0.1) : Colors.white),
                      borderRadius: BorderRadius.circular(16),
                      border: isSelected ? null : Border.all(color: Colors.grey.shade200),
                      boxShadow: isSelected ? [BoxShadow(color: Colors.green.withOpacity(0.4), blurRadius: 8, offset: const Offset(0, 4))] : null,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(_dzienTygodnia(dataPaska.weekday), style: TextStyle(fontSize: 12, color: isSelected ? Colors.white : Colors.grey)),
                        const SizedBox(height: 4),
                        Text("${dataPaska.day}", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: isSelected ? Colors.white : Colors.black)),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          
          Expanded(
            child: StreamBuilder(
              stream: FirebaseFirestore.instance.collection('posilki')
                  .where('userId', isEqualTo: FirebaseAuth.instance.currentUser?.uid)
                  .where('data', isGreaterThanOrEqualTo: start)
                  .where('data', isLessThan: end)
                  .snapshots(),
              builder: (context, AsyncSnapshot<QuerySnapshot> snapshot) {
                if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

                int sKcal = 0;
                double sB = 0, sW = 0, sT = 0;
                for (var d in snapshot.data!.docs) {
                  var m = d.data() as Map<String, dynamic>;
                  sKcal += (m['kalorie'] as int? ?? 0);
                  sB += (m['bialko'] as num? ?? 0).toDouble();
                  sW += (m['wegle'] as num? ?? 0).toDouble();
                  sT += (m['tluszcz'] as num? ?? 0).toDouble();
                }

                return SingleChildScrollView(
                  child: Column(
                    children: [
                      // DASHBOARD
                      Container(
                        margin: const EdgeInsets.only(top: 10, left: 15, right: 15),
                        padding: const EdgeInsets.symmetric(vertical: 25, horizontal: 10),
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.all(Radius.circular(30)),
                          boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 10, offset: Offset(0, 5))],
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            _buildSideMacro("Białko", sB, _limB, Colors.blue),
                            Stack(alignment: Alignment.center, children: [
                              SizedBox(width: 130, height: 130, child: CircularProgressIndicator(value: _limitKcal > 0 ? sKcal / _limitKcal : 0, strokeWidth: 12, color: Colors.green, backgroundColor: Colors.grey.shade100)),
                              Column(children: [
                                const Text("KCAL", style: TextStyle(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.bold)),
                                Text("$sKcal", style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
                                Text("z $_limitKcal", style: const TextStyle(fontSize: 12, color: Colors.grey)),
                              ])
                            ]),
                            _buildSideMacro("Węgle", sW, _limW, Colors.orange),
                            _buildSideMacro("Tłuszcz", sT, _limT, Colors.red),
                          ],
                        ),
                      ),
                      
                      const SizedBox(height: 10),

                      // LISTA POSIŁKÓW
                      ListView(
                        shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
                        children: ["Śniadanie", "2. Śniadanie", "Obiad", "Podwieczorek", "Kolacja", "Inne"].map((kat) {
                          var docs = snapshot.data!.docs.where((d) => (d.data() as Map)['kategoria'] == kat).toList();
                          if (docs.isEmpty) return const SizedBox.shrink();
                          int katKcal = docs.fold(0, (sum, d) => sum + ((d.data() as Map)['kalorie'] as int? ?? 0));
                          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Padding(padding: const EdgeInsets.fromLTRB(20, 20, 20, 10), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                              Text(kat.toUpperCase(), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: Colors.green, letterSpacing: 1.2)),
                              Text("$katKcal kcal", style: const TextStyle(fontWeight: FontWeight.bold)),
                            ])),
                            ...docs.map((d) {
                              var m = d.data() as Map<String, dynamic>;
                              return Container(
                                margin: const EdgeInsets.symmetric(horizontal: 15, vertical: 5),
                                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(15), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 5)]),
                                child: ListTile(
                                  title: Text(m['nazwa'] ?? "Produkt", style: const TextStyle(fontWeight: FontWeight.bold)),
                                  subtitle: Wrap(
                                    spacing: 6, 
                                    runSpacing: 4, // Dodatkowe miejsce, gdyby się nie mieściło w jednej linii
                                    children: [
                                      _miniTag("${m['kalorie']} kcal", Colors.grey.shade700, Colors.grey.shade100),
                                      _miniTag("B: ${m['bialko']}g", Colors.blue, Colors.blue.shade50),
                                      _miniTag("W: ${m['wegle']}g", Colors.orange, Colors.orange.shade50),
                                      _miniTag("T: ${m['tluszcz']}g", Colors.red, Colors.red.shade50),
                                    ],
                                  ),
                                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => DodajPosilek(wybranaData: _wybranaData, docId: d.id, daneEdycji: m))),
                                  trailing: IconButton(icon: const Icon(Icons.remove_circle_outline, color: Colors.redAccent), onPressed: () => d.reference.delete()),
                                ),
                              );
                            }).toList(),
                          ]);
                        }).toList(),
                      ),

                      // KAFELEK TRENINGU
                      Container(
                        margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10)],
                        ),
                        child: ListTile(
                          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => TreningEkran(wybranaDataNaStart: _wybranaData,))),
                          leading: const CircleAvatar(
                            backgroundColor: Colors.orange,
                            child: Icon(Icons.directions_run, color: Colors.white),
                          ),
                          title: const Text("TRENING I BIEGANIE", style: TextStyle(fontWeight: FontWeight.w900, color: Colors.orange)),
                          subtitle: const Text("Zanotuj bieg i sprawdź pogodę"),
                          trailing: const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.orange),
                        ),
                      ),

                      // KAFELEK MAPY REGENERACJI (POZYCJA)
                      _buildMuscleMapCard(),

                      const SizedBox(height: 10),

                      // WODA
                      StreamBuilder(
                          stream: FirebaseFirestore.instance.collection('woda').doc("${FirebaseAuth.instance.currentUser?.uid}_${_wybranaData.year}-${_wybranaData.month}-${_wybranaData.day}").snapshots(),
                          builder: (context, AsyncSnapshot<DocumentSnapshot> wodaSnap) {
                            int szklanki = 0;
                            if (wodaSnap.hasData && wodaSnap.data != null && wodaSnap.data!.exists) {
                              var data = wodaSnap.data!.data() as Map<String, dynamic>;
                              szklanki = (data['ilosc'] ?? 0).toInt();
                            }
                            return Container(
                              margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 5), 
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: Colors.white, 
                                borderRadius: BorderRadius.circular(20), 
                                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10)],
                              ),
                              child: Column(
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween, 
                                    children: [
                                      const Text("WODA", style: TextStyle(fontWeight: FontWeight.w900, color: Colors.blue)), 
                                      Text("$szklanki / 12", style: const TextStyle(fontWeight: FontWeight.bold)),
                                    ],
                                  ),
                                  const SizedBox(height: 15),
                                  Wrap(
                                    spacing: 12, 
                                    runSpacing: 12, 
                                    children: List.generate(12, (index) => GestureDetector(
                                      onTap: () => _zmienWode(index + 1 == szklanki ? index : index + 1), 
                                      child: Icon(
                                        index < szklanki ? Icons.local_drink : Icons.local_drink_outlined, 
                                        color: index < szklanki ? Colors.blue : Colors.blue.withOpacity(0.2), 
                                        size: 30,
                                      ),
                                    )),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      const SizedBox(height: 120),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: Colors.green,
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => DodajPosilek(wybranaData: _wybranaData))),
        label: const Text("DODAJ PRODUKT", style: TextStyle(fontWeight: FontWeight.bold)),
        icon: const Icon(Icons.add),
      ),
    );
  }

  // FUNKCJA BUDUJĄCA KAFELEK MAPY REGENERACJI
  Widget _buildMuscleMapCard() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 5),
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10)],
      ),
      child: ListTile(
        onTap: () => Navigator.push(
          context, 
          MaterialPageRoute(builder: (context) => const ModelCialaEkran())
        ),
        leading: const CircleAvatar(
          backgroundColor: Colors.redAccent,
          child: Icon(Icons.accessibility_new, color: Colors.white),
        ),
        title: const Text("MAPA REGENERACJI", style: TextStyle(fontWeight: FontWeight.w900, color: Colors.redAccent)),
        subtitle: const Text("Sprawdź, które mięśnie odpoczęły"),
        trailing: const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.redAccent),
      ),
    );
  }

  Widget _buildSideMacro(String label, double val, double max, Color color) {
    double progress = (max > 0) ? (val / max).clamp(0.0, 1.0) : 0.0;
    return Column(children: [
      Text(label[0].toUpperCase(), style: TextStyle(fontWeight: FontWeight.bold, color: color)),
      const SizedBox(height: 5),
      Container(width: 8, height: 60, decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(10)), child: Stack(alignment: Alignment.bottomCenter, children: [FractionallySizedBox(heightFactor: progress, child: Container(decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(10))))])),
      const SizedBox(height: 5),
      Text("${val.toInt()}g", style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
    ]);
  }

  Widget _miniTag(String text, Color color, Color bg) => Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(6)), child: Text(text, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold)));
}
// --- 4. EKRAN DODAWANIA (SKANER + API + FORMULARZ + ROZWIJANA HISTORIA) ---
class DodajPosilek extends StatefulWidget {
  final DateTime wybranaData;
  final String? docId;
  final Map<String, dynamic>? daneEdycji;

  const DodajPosilek({super.key, required this.wybranaData, this.docId, this.daneEdycji});

  @override
  State<DodajPosilek> createState() => _DodajPosilekState();
}

class _DodajPosilekState extends State<DodajPosilek> {
  late TextEditingController _nazwaC, _kcalC, _bialkoC, _wegleC, _tluszczC;
  final _wagaC = TextEditingController(text: "100");
  final FocusNode _nazwaFocus = FocusNode(); 
  final LayerLink _layerLink = LayerLink(); 
  
  String _wybranaKategoria = "Śniadanie";
  bool _isLoading = false;
  bool _showHistory = false;
  double _baseKcal = 0, _baseB = 0, _baseW = 0, _baseT = 0;
  List<Map<String, dynamic>> _historia = [];

  final List<String> _kategorie = ["Śniadanie", "2. Śniadanie", "Obiad", "Podwieczorek", "Kolacja"];

  @override
  void initState() {
    super.initState();
    _nazwaC = TextEditingController(text: widget.daneEdycji?['nazwa'] ?? "");
    _kcalC = TextEditingController(text: widget.daneEdycji?['kalorie']?.toString() ?? "");
    _bialkoC = TextEditingController(text: widget.daneEdycji?['bialko']?.toString() ?? "");
    _wegleC = TextEditingController(text: widget.daneEdycji?['wegle']?.toString() ?? "");
    _tluszczC = TextEditingController(text: widget.daneEdycji?['tluszcz']?.toString() ?? "");
    _wybranaKategoria = widget.daneEdycji?['kategoria'] ?? "Śniadanie";

    if (widget.daneEdycji != null) {
      _baseKcal = (widget.daneEdycji?['kalorie'] as num).toDouble();
      _baseB = (widget.daneEdycji?['bialko'] as num).toDouble();
      _baseW = (widget.daneEdycji?['wegle'] as num).toDouble();
      _baseT = (widget.daneEdycji?['tluszcz'] as num).toDouble();
    }

    _wczytajHistorie();

    _nazwaFocus.addListener(() {
      setState(() {
        _showHistory = _nazwaFocus.hasFocus && _historia.isNotEmpty;
      });
    });
  }

  @override
  void dispose() {
    _nazwaFocus.dispose();
    _nazwaC.dispose();
    _kcalC.dispose();
    _bialkoC.dispose();
    _wegleC.dispose();
    _tluszczC.dispose();
    super.dispose();
  }

  // Wczytywanie i sortowanie (ulubione na górze)
  Future<void> _wczytajHistorie() async {
    final prefs = await SharedPreferences.getInstance();
    String? raw = prefs.getString('historia_skanowania');
    if (raw != null) {
      List<Map<String, dynamic>> lista = List<Map<String, dynamic>>.from(json.decode(raw));
      // Sortowanie: ulubione najpierw
      lista.sort((a, b) {
        bool favA = a['fav'] ?? false;
        bool favB = b['fav'] ?? false;
        if (favA == favB) return 0;
        return favA ? -1 : 1;
      });
      setState(() { _historia = lista; });
    }
  }

  // Zapis całej listy do pamięci
  Future<void> _zapiszListeDoPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('historia_skanowania', json.encode(_historia));
  }

  // Nowy element w historii - zachowuje status 'fav' jeśli już istniał
  Future<void> _zapiszDoHistorii(String nazwa, double k, double b, double w, double t) async {
    if (nazwa.isEmpty) return;
    
    // Sprawdź czy już jest w historii i czy ma serduszko
    bool wasFav = false;
    try {
      var existing = _historia.firstWhere((item) => item['nazwa'].toLowerCase() == nazwa.toLowerCase());
      wasFav = existing['fav'] ?? false;
    } catch (_) {}

    _historia.removeWhere((item) => item['nazwa'].toLowerCase() == nazwa.toLowerCase());
    _historia.insert(0, {'nazwa': nazwa, 'kcal': k, 'b': b, 'w': w, 't': t, 'fav': wasFav});
    
    if (_historia.length > 25) _historia = _historia.sublist(0, 25);
    await _zapiszListeDoPrefs();
  }

  // Przełączanie serduszka
  void _toggleFavorite(int index) {
    setState(() {
      _historia[index]['fav'] = !(_historia[index]['fav'] ?? false);
    });
    _zapiszListeDoPrefs();
    _wczytajHistorie(); // Przeładuj, żeby zadziałało sortowanie
  }

  void _przepiszWartosci() {
    double waga = double.tryParse(_wagaC.text) ?? 100;
    double mnoznik = waga / 100;
    setState(() {
      _kcalC.text = (_baseKcal * mnoznik).round().toString();
      _bialkoC.text = (_baseB * mnoznik).toStringAsFixed(1);
      _wegleC.text = (_baseW * mnoznik).toStringAsFixed(1);
      _tluszczC.text = (_baseT * mnoznik).toStringAsFixed(1);
    });
  }

  Future<void> _pokazPropozycje(String query) async {
    if (query.isEmpty) return;
    setState(() => _isLoading = true);
    final url = Uri.parse('https://world.openfoodfacts.org/cgi/search.pl?search_terms=$query&search_simple=1&action=process&json=1&page_size=20');
    try {
      final res = await http.get(url);
      final data = json.decode(res.body);
      List products = data['products'] ?? [];
      if (products.isEmpty) {
        if(mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Brak wyników")));
        return;
      }
      if(mounted) {
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          builder: (context) => DraggableScrollableSheet(
            initialChildSize: 0.7,
            expand: false,
            builder: (context, scrollController) => ListView.builder(
              controller: scrollController,
              itemCount: products.length,
              itemBuilder: (context, index) {
                var p = products[index];
                var n = p['nutriments'] ?? {};
                String name = p['product_name'] ?? "Nieznany produkt";
                return ListTile(
                  title: Text(name),
                  subtitle: Text(p['brands'] ?? ""),
                  trailing: Text("${(n['energy-kcal_100g'] ?? 0).round()} kcal"),
                  onTap: () {
                    setState(() {
                      _nazwaC.text = name;
                      _baseKcal = (n['energy-kcal_100g'] ?? 0).toDouble();
                      _baseB = (n['proteins_100g'] ?? 0).toDouble();
                      _baseW = (n['carbohydrates_100g'] ?? 0).toDouble();
                      _baseT = (n['fat_100g'] ?? 0).toDouble();
                      _przepiszWartosci();
                    });
                    Navigator.pop(context);
                  },
                );
              },
            ),
          ),
        );
      }
    } catch (e) { print(e); } finally { setState(() => _isLoading = false); }
  }

  Future<bool> _szukajPoKodzie(String code) async {
    setState(() => _isLoading = true);
    final url = Uri.parse('https://world.openfoodfacts.org/api/v2/product/$code.json');
    try {
      final res = await http.get(url);
      final data = json.decode(res.body);
      if (data['status'] == 1 && data['product'] != null) {
        var p = data['product'];
        var n = p['nutriments'];
        double k = (n['energy-kcal_100g'] ?? 0).toDouble();
        double b = (n['proteins_100g'] ?? 0).toDouble();
        double w = (n['carbohydrates_100g'] ?? 0).toDouble();
        double t = (n['fat_100g'] ?? 0).toDouble();
        setState(() {
          _nazwaC.text = p['product_name'] ?? "Produkt";
          _baseKcal = k; _baseB = b; _baseW = w; _baseT = t;
          _przepiszWartosci();
        });
        await _zapiszDoHistorii(_nazwaC.text, k, b, w, t);
        return true;
      } else { return false; }
    } catch (e) { return false; } finally { setState(() => _isLoading = false); }
  }

  void _skanuj() async {
    bool isScanned = false;
    await Navigator.push(context, MaterialPageRoute(builder: (context) => Scaffold(
      appBar: AppBar(title: const Text("Ustaw kod w ramce")),
      body: MobileScanner(
        controller: MobileScannerController(detectionSpeed: DetectionSpeed.normal, facing: CameraFacing.back),
        onDetect: (capture) async {
          if (isScanned) return;
          final barcode = capture.barcodes.first.rawValue;
          if (barcode != null && barcode.isNotEmpty) {
            isScanned = true;
            bool sukces = await _szukajPoKodzie(barcode);
            if (sukces) {
              if (mounted) Navigator.pop(context);
            } else {
              isScanned = false;
              if(mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Produkt nieznany")));
            }
          }
        },
      ),
    )));
  }

  void _zapisz() async {
    await _zapiszDoHistorii(_nazwaC.text, _baseKcal, _baseB, _baseW, _baseT);
    final dane = {
      'nazwa': _nazwaC.text,
      'kategoria': _wybranaKategoria,
      'kalorie': int.tryParse(_kcalC.text) ?? 0,
      'bialko': double.tryParse(_bialkoC.text) ?? 0,
      'wegle': double.tryParse(_wegleC.text) ?? 0,
      'tluszcz': double.tryParse(_tluszczC.text) ?? 0,
      'userId': FirebaseAuth.instance.currentUser?.uid,
      'data': widget.wybranaData,
    };
    if (widget.docId != null) {
      await FirebaseFirestore.instance.collection('posilki').doc(widget.docId).update(dane);
    } else {
      await FirebaseFirestore.instance.collection('posilki').add(dane);
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.docId != null ? "Edytuj" : "Dodaj")),
      body: GestureDetector(
        onTap: () {
           _nazwaFocus.unfocus();
           setState(() => _showHistory = false);
        },
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(children: [
            if (_isLoading) const LinearProgressIndicator(),
            DropdownButtonFormField<String>(
              value: _wybranaKategoria,
              decoration: const InputDecoration(labelText: "Kategoria"),
              items: _kategorie.map((k) => DropdownMenuItem(value: k, child: Text(k))).toList(),
              onChanged: (v) => setState(() => _wybranaKategoria = v!),
            ),
            const SizedBox(height: 10),
            
            CompositedTransformTarget(
              link: _layerLink,
              child: TextField(
                controller: _nazwaC,
                focusNode: _nazwaFocus,
                decoration: InputDecoration(
                  labelText: "Wpisz produkt",
                  suffixIcon: Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(icon: const Icon(Icons.search), onPressed: () => _pokazPropozycje(_nazwaC.text)),
                    IconButton(icon: const Icon(Icons.qr_code_scanner), onPressed: _skanuj),
                  ]),
                ),
              ),
            ),

            if (_showHistory)
              CompositedTransformFollower(
                link: _layerLink,
                showWhenUnlinked: false,
                offset: const Offset(0, 60),
                child: Material(
                  elevation: 15,
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: MediaQuery.of(context).size.width - 40,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    constraints: const BoxConstraints(maxHeight: 250),
                    child: ListView.separated(
                      padding: EdgeInsets.zero,
                      shrinkWrap: true,
                      itemCount: _historia.length,
                      separatorBuilder: (context, index) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final item = _historia[index];
                        bool isFav = item['fav'] ?? false;
                        return ListTile(
                          leading: Icon(isFav ? Icons.favorite : Icons.history, color: isFav ? Colors.red : Colors.green),
                          title: Text(item['nazwa']),
                          subtitle: Text("${item['kcal'].toInt()} kcal | B:${item['b']} W:${item['w']} T:${item['t']}"),
                          trailing: IconButton(
                            icon: Icon(isFav ? Icons.favorite : Icons.favorite_border, color: isFav ? Colors.red : Colors.grey),
                            onPressed: () => _toggleFavorite(index),
                          ),
                          onTap: () {
                            setState(() {
                              _nazwaC.text = item['nazwa'];
                              _baseKcal = (item['kcal'] as num).toDouble();
                              _baseB = (item['b'] as num).toDouble();
                              _baseW = (item['w'] as num).toDouble();
                              _baseT = (item['t'] as num).toDouble();
                              _przepiszWartosci();
                              _showHistory = false;
                              _nazwaFocus.unfocus();
                            });
                          },
                        );
                      },
                    ),
                  ),
                ),
              ),

            const SizedBox(height: 15),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: Colors.green.withOpacity(0.05), borderRadius: BorderRadius.circular(10)),
              child: TextField(
                controller: _wagaC, 
                decoration: const InputDecoration(labelText: "Waga (g)", border: InputBorder.none, icon: Icon(Icons.scale)), 
                keyboardType: TextInputType.number, 
                onChanged: (v) => _przepiszWartosci()
              ),
            ),
            TextField(controller: _kcalC, decoration: const InputDecoration(labelText: "Kcal"), keyboardType: TextInputType.number),
            TextField(controller: _bialkoC, decoration: const InputDecoration(labelText: "Białko (g)"), keyboardType: TextInputType.number),
            TextField(controller: _wegleC, decoration: const InputDecoration(labelText: "Węgle (g)"), keyboardType: TextInputType.number),
            TextField(controller: _tluszczC, decoration: const InputDecoration(labelText: "Tłuszcz (g)"), keyboardType: TextInputType.number),
            const SizedBox(height: 25),
            SizedBox(
              width: double.infinity, 
              height: 55, 
              child: ElevatedButton(
                onPressed: _zapisz, 
                style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))), 
                child: const Text("ZAPISZ PRODUKT", style: TextStyle(fontWeight: FontWeight.bold))
              )
            ),
          ]),
        ),
      ),
    );
  }
}

// --- 5. EKRAN PROFILU (OBLICZENIA) ---
class ProfilEkran extends StatefulWidget {
  const ProfilEkran({super.key});
  @override
  State<ProfilEkran> createState() => _ProfilEkranState();
}

class _ProfilEkranState extends State<ProfilEkran> {
  final _wagaC = TextEditingController();
  final _wzrostC = TextEditingController();
  final _wiekC = TextEditingController();
  
  String _plec = "Mężczyzna";
  String _cel = "Utrzymanie";
  List<Map<String, dynamic>> _historiaWagi = [];

  @override
  void initState() {
    super.initState();
    _wczytajDane();
  }

  void _wczytajDane() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _wagaC.text = (prefs.getDouble('waga') ?? 70.0).toString();
      _wzrostC.text = (prefs.getDouble('wzrost') ?? 175.0).toString();
      _wiekC.text = (prefs.getInt('wiek') ?? 25).toString();
      _plec = prefs.getString('plec') ?? "Mężczyzna";
      _cel = prefs.getString('cel') ?? "Utrzymanie";
      
      String? hist = prefs.getString('historia_wagi_json');
      if (hist != null) {
        _historiaWagi = List<Map<String, dynamic>>.from(json.decode(hist));
        // Sortowanie po pełnej dacie i czasie, żeby wykres się nie psuł
        _historiaWagi.sort((a, b) => a['dataFull'].compareTo(b['dataFull']));
      }
    });
  }

  void _zapiszIOblicz() async {
    double? w = double.tryParse(_wagaC.text.replaceAll(',', '.'));
    double? h = double.tryParse(_wzrostC.text.replaceAll(',', '.'));
    int? a = int.tryParse(_wiekC.text);

    if (w != null && h != null && a != null) {
      // Obliczenia BMR
      double bmr = _plec == "Mężczyzna" 
          ? (10 * w) + (6.25 * h) - (5 * a) + 5 
          : (10 * w) + (6.25 * h) - (5 * a) - 161;
      
      int kcal = (bmr * 1.4).round(); 
      if (_cel == "Schudnąć") kcal -= 400;
      if (_cel == "Przybrać masy") kcal += 400;

      double b = w * 2.0; 
      double t = w * 1.0; 
      double we = (kcal - (b * 4) - (t * 9)) / 4;

      final prefs = await SharedPreferences.getInstance();
      
      // LOGIKA TESTOWA: Każdy zapis to nowy punkt z godziną
      DateTime teraz = DateTime.now();
      String etykietaCzasu = DateFormat('HH:mm').format(teraz);
      String kluczUnikalny = DateFormat('yyyyMMdd_HHmmss').format(teraz);
      
      setState(() {
        _historiaWagi.add({
          'data': etykietaCzasu, // To widać na dole wykresu
          'dataFull': kluczUnikalny, // Do sortowania
          'waga': w
        });
        if (_historiaWagi.length > 15) _historiaWagi.removeAt(0);
      });

      await prefs.setInt('limitKalorii', kcal);
      await prefs.setDouble('limitBialko', b);
      await prefs.setDouble('limitWegle', we);
      await prefs.setDouble('limitTluszcz', t);
      await prefs.setDouble('waga', w);
      await prefs.setDouble('wzrost', h);
      await prefs.setInt('wiek', a);
      await prefs.setString('plec', _plec);
      await prefs.setString('cel', _cel);
      await prefs.setString('historia_wagi_json', json.encode(_historiaWagi));

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Zapisano! Wykres zaktualizowany."))
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Profil i Postępy")),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Card(
              elevation: 4,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
              child: Padding(
                padding: const EdgeInsets.all(15),
                child: Column(
                  children: [
                    const Text("Twoje Dane", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 15),
                    DropdownButtonFormField(
                      value: _plec, 
                      decoration: const InputDecoration(labelText: "Płeć"),
                      items: ["Mężczyzna", "Kobieta"].map((s)=>DropdownMenuItem(value: s, child: Text(s))).toList(), 
                      onChanged: (v)=>setState(()=>_plec=v!)
                    ),
                    Row(
                      children: [
                        Expanded(child: TextField(controller: _wiekC, decoration: const InputDecoration(labelText: "Wiek"), keyboardType: TextInputType.number)),
                        const SizedBox(width: 10),
                        Expanded(child: TextField(controller: _wzrostC, decoration: const InputDecoration(labelText: "Wzrost"), keyboardType: TextInputType.number)),
                      ],
                    ),
                    TextField(controller: _wagaC, decoration: const InputDecoration(labelText: "Waga (kg)"), keyboardType: TextInputType.number),
                    DropdownButtonFormField(
                      value: _cel, 
                      decoration: const InputDecoration(labelText: "Cel"),
                      items: ["Schudnąć", "Utrzymanie", "Przybrać masy"].map((s)=>DropdownMenuItem(value: s, child: Text(s))).toList(), 
                      onChanged: (v)=>setState(()=>_cel=v!)
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: _zapiszIOblicz,
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
                      child: const Text("ZAPISZ I AKTUALIZUJ WYKRES"),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 30),
            const Text("Wykres zmian wagi", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            Container(
              height: 250,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(15), border: Border.all(color: Colors.grey.shade200)),
              child: _historiaWagi.length < 2 
                ? const Center(child: Text("Dodaj min. 2 wpisy (zmień wagę i kliknij zapisz)"))
                : LineChart(
                    LineChartData(
                      gridData: const FlGridData(show: false),
                      titlesData: FlTitlesData(
                        rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            interval: 1,
                            getTitlesWidget: (value, meta) {
                              int i = value.toInt();
                              if (i >= 0 && i < _historiaWagi.length) {
                                return SideTitleWidget(axisSide: meta.axisSide, child: Text(_historiaWagi[i]['data'], style: const TextStyle(fontSize: 9)));
                              }
                              return const SizedBox();
                            },
                          ),
                        ),
                      ),
                      lineBarsData: [
                        LineChartBarData(
                          spots: _historiaWagi.asMap().entries.map((e) => FlSpot(e.key.toDouble(), (e.value['waga'] as num).toDouble())).toList(),
                          isCurved: true,
                          color: Colors.green,
                          barWidth: 3,
                          dotData: const FlDotData(show: true),
                        ),
                      ],
                    ),
                  ),
            ),
            const SizedBox(height: 10),
            TextButton.icon(
              onPressed: () async {
                final prefs = await SharedPreferences.getInstance();
                await prefs.remove('historia_wagi_json');
                setState(() => _historiaWagi = []);
              },
              icon: const Icon(Icons.delete_sweep, color: Colors.red),
              label: const Text("Resetuj historię", style: TextStyle(color: Colors.red)),
            )
          ],
        ),
      ),
    );
  }
}

// --- 6. EKRAN LOGOWANIA ---
class LogowanieEkran extends StatefulWidget {
  const LogowanieEkran({super.key});
  @override
  State<LogowanieEkran> createState() => _LogowanieEkranState();
}

class _LogowanieEkranState extends State<LogowanieEkran> {
  final _eC = TextEditingController(), _hC = TextEditingController();
  bool _isLog = true;

  void _auth() async {
    try {
      if (_isLog) {
        await FirebaseAuth.instance.signInWithEmailAndPassword(email: _eC.text.trim(), password: _hC.text.trim());
      } else {
        await FirebaseAuth.instance.createUserWithEmailAndPassword(email: _eC.text.trim(), password: _hC.text.trim());
      }
    } catch (e) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()))); }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Padding(padding: const EdgeInsets.all(30), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Icon(Icons.lock, size: 70, color: Colors.green),
        TextField(controller: _eC, decoration: const InputDecoration(labelText: "Email")),
        TextField(controller: _hC, decoration: const InputDecoration(labelText: "Hasło"), obscureText: true),
        const SizedBox(height: 20),
        ElevatedButton(onPressed: _auth, child: Text(_isLog ? "ZALOGUJ" : "ZAREJESTRUJ")),
        TextButton(onPressed: ()=>setState(()=>_isLog=!_isLog), child: Text(_isLog ? "Stwórz konto" : "Mam konto"))
      ])),
    );
  }
}
class TreningEkran extends StatefulWidget {
  final DateTime wybranaDataNaStart;
  const TreningEkran({super.key, required this.wybranaDataNaStart});

  @override
  State<TreningEkran> createState() => _TreningEkranState();
}

class _TreningEkranState extends State<TreningEkran> {
  late DateTime _wybranaData;
  final ScrollController _scrollController = ScrollController();
  final _distC = TextEditingController();
  final _timeC = TextEditingController();
  final _kcalC = TextEditingController();
  
  Map<String, dynamic> _prognozaPogody = {};

  @override
  void initState() {
    super.initState();
    _wybranaData = widget.wybranaDataNaStart;
    _fetchWeather();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToToday());
  }

  void _scrollToToday() {
    double screenWidth = MediaQuery.of(context).size.width;
    // 65 (szerokość) + 10 (marginesy) = 75
    _scrollController.jumpTo((15 * 75) - (screenWidth / 2) + 37.5);
  }

  Future<void> _fetchWeather() async {
    try {
      final res = await http.get(Uri.parse(
          'https://api.open-meteo.com/v1/forecast?latitude=52.2297&longitude=21.0122&daily=temperature_2m_max,temperature_2m_min,precipitation_probability_max,weathercode,wind_speed_10m_max,sunrise,sunset&timezone=Europe%2FWarsaw'));
      final data = json.decode(res.body);
      setState(() {
        _prognozaPogody = data['daily'];
      });
    } catch (e) {
      debugPrint("Błąd pogody: $e");
    }
  }

  IconData _pobierzIkone(int? code) {
    if (code == null) return Icons.help_outline;
    if (code == 0) return Icons.wb_sunny;
    if (code < 3) return Icons.wb_cloudy;
    if (code < 70) return Icons.umbrella;
    return Icons.ac_unit;
  }

  void _saveRun() async {
    if (_distC.text.isEmpty || _timeC.text.isEmpty) return;

    double dist = double.parse(_distC.text.replaceAll(',', '.'));
    double time = double.parse(_timeC.text.replaceAll(',', '.'));
    
    double paceDecimal = time / dist;
    int paceMin = paceDecimal.floor();
    int paceSec = ((paceDecimal - paceMin) * 60).round();
    String formattedPace = "$paceMin:${paceSec.toString().padLeft(2, '0')}";

    await FirebaseFirestore.instance.collection('treningi').add({
      'userId': FirebaseAuth.instance.currentUser?.uid,
      'dystans': dist,
      'czas': time,
      'kcal': int.tryParse(_kcalC.text) ?? 0,
      'tempo': formattedPace,
      'data': DateTime(_wybranaData.year, _wybranaData.month, _wybranaData.day),
    });

    _distC.clear(); _timeC.clear(); _kcalC.clear();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Bieg zapisany w kalendarzu!")));
    }
  }

  String _dzienTygodnia(int day) {
    switch (day) {
      case 1: return 'Pn';
      case 2: return 'Wt';
      case 3: return 'Śr';
      case 4: return 'Cz';
      case 5: return 'Pt';
      case 6: return 'Sb';
      case 7: return 'Nd';
      default: return '';
    }
  }

  Widget _weatherInfoItem(IconData icon, String value, String label) {
    return Column(
      children: [
        Icon(icon, color: Colors.white, size: 24),
        const SizedBox(height: 5),
        Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 10)),
      ],
    );
  }

  Widget _buildWeatherDetails(int diff) {
    if (_prognozaPogody.isEmpty || diff < 0 || diff >= 7) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: Colors.grey.shade200, borderRadius: BorderRadius.circular(20)),
        child: const Text("Prognoza szczegółowa dostępna tylko na 7 dni w przód.", textAlign: TextAlign.center),
      );
    }

    var d = _prognozaPogody;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 10),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [Colors.orange.shade400, Colors.orange.shade700]),
        borderRadius: BorderRadius.circular(25),
        boxShadow: [BoxShadow(color: Colors.orange.withOpacity(0.3), blurRadius: 10, offset: const Offset(0, 5))],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text("POGODA NA BIEGANIE", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              Text(DateFormat('dd.MM').format(_wybranaData), style: const TextStyle(color: Colors.white70)),
            ],
          ),
          const Divider(color: Colors.white24, height: 25),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _weatherInfoItem(Icons.umbrella, "${d['precipitation_probability_max'][diff]}%", "Opady"),
              _weatherInfoItem(Icons.air, "${d['wind_speed_10m_max'][diff].round()} km/h", "Wiatr"),
              _weatherInfoItem(Icons.thermostat, "${d['temperature_2m_max'][diff].round()}°C", "Max Temp"),
            ],
          ),
          const SizedBox(height: 15),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _weatherInfoItem(Icons.wb_twilight, (d['sunrise'][diff] as String).substring(11, 16), "Wschód"),
              _weatherInfoItem(Icons.wb_sunny_outlined, (d['sunset'][diff] as String).substring(11, 16), "Zachód"),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    DateTime startDnia = DateTime(_wybranaData.year, _wybranaData.month, _wybranaData.day);
    DateTime koniecDnia = startDnia.add(const Duration(days: 1));
    int diff = _wybranaData.difference(DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day)).inDays;

    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: const Text("TRENING", style: TextStyle(fontWeight: FontWeight.w900, color: Colors.orange)),
        centerTitle: true, backgroundColor: Colors.white, elevation: 0, foregroundColor: Colors.black,
      ),
      body: Column(
        children: [
          // KALENDARZ Z MINI POGODĄ
          Container(
            height: 100,
            color: Colors.white,
            child: ListView.builder(
              controller: _scrollController,
              scrollDirection: Axis.horizontal,
              itemCount: 30,
              itemBuilder: (context, index) {
                DateTime dzisiaj = DateTime.now();
                DateTime dataPaska = DateTime(dzisiaj.year, dzisiaj.month, dzisiaj.day).add(Duration(days: index - 15));
                bool isSelected = dataPaska.day == _wybranaData.day && dataPaska.month == _wybranaData.month;
                
                String? tempInfo;
                int? weatherCode;
                if (_prognozaPogody.isNotEmpty) {
                  int pDiff = dataPaska.difference(DateTime(dzisiaj.year, dzisiaj.month, dzisiaj.day)).inDays;
                  if (pDiff >= 0 && pDiff < 7) {
                    tempInfo = "${_prognozaPogody['temperature_2m_max'][pDiff].round()}°";
                    weatherCode = _prognozaPogody['weathercode'][pDiff];
                  }
                }

                return GestureDetector(
                  onTap: () => setState(() => _wybranaData = dataPaska),
                  child: Container(
                    width: 65,
                    margin: const EdgeInsets.symmetric(horizontal: 5, vertical: 8),
                    decoration: BoxDecoration(
                      color: isSelected ? Colors.orange : Colors.white,
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(color: isSelected ? Colors.orange : Colors.grey.shade200),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(_dzienTygodnia(dataPaska.weekday), style: TextStyle(fontSize: 10, color: isSelected ? Colors.white70 : Colors.grey)),
                        Text("${dataPaska.day}", style: TextStyle(fontWeight: FontWeight.bold, color: isSelected ? Colors.white : Colors.black)),
                        if (tempInfo != null) ...[
                          Icon(_pobierzIkone(weatherCode), size: 14, color: isSelected ? Colors.white : Colors.orange),
                          Text(tempInfo, style: TextStyle(fontSize: 10, color: isSelected ? Colors.white : Colors.black54)),
                        ]
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  _buildWeatherDetails(diff),
                  const SizedBox(height: 10),
                  
                  // FORMULARZ
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10)]),
                    child: Column(
                      children: [
                        const Text("DODAJ BIEG", style: TextStyle(fontWeight: FontWeight.w900, color: Colors.orange)),
                        TextField(controller: _distC, decoration: const InputDecoration(labelText: "Dystans (km)", icon: Icon(Icons.straighten)), keyboardType: TextInputType.number),
                        TextField(controller: _timeC, decoration: const InputDecoration(labelText: "Czas (min)", icon: Icon(Icons.timer)), keyboardType: TextInputType.number),
                        TextField(controller: _kcalC, decoration: const InputDecoration(labelText: "Kalorie", icon: Icon(Icons.local_fire_department)), keyboardType: TextInputType.number),
                        const SizedBox(height: 20),
                        ElevatedButton(
                          onPressed: _saveRun,
                          style: ElevatedButton.styleFrom(backgroundColor: Colors.orange, foregroundColor: Colors.white, minimumSize: const Size(double.infinity, 50), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))),
                          child: const Text("ZAPISZ TRENING", style: TextStyle(fontWeight: FontWeight.bold)),
                        )
                      ],
                    ),
                  ),

                  const SizedBox(height: 25),
                  const Align(alignment: Alignment.centerLeft, child: Text(" TWOJA HISTORIA W TYM DNIU", style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: Colors.grey))),
                  const SizedBox(height: 10),
                  
                  StreamBuilder(
                    stream: FirebaseFirestore.instance
                        .collection('treningi')
                        .where('userId', isEqualTo: FirebaseAuth.instance.currentUser?.uid)
                        .where('data', isGreaterThanOrEqualTo: startDnia)
                        .where('data', isLessThan: koniecDnia)
                        .snapshots(),
                    builder: (context, AsyncSnapshot<QuerySnapshot> snapshot) {
                      if (!snapshot.hasData) return const CircularProgressIndicator();
                      if (snapshot.data!.docs.isEmpty) return const Text("Brak zapisanych biegów.");
                      
                      return ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: snapshot.data!.docs.length,
                        itemBuilder: (context, index) {
                          var run = snapshot.data!.docs[index];
                          return Container(
                            margin: const EdgeInsets.symmetric(vertical: 5),
                            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(15)),
                            child: ListTile(
                              leading: const CircleAvatar(backgroundColor: Colors.orange, child: Icon(Icons.directions_run, color: Colors.white, size: 20)),
                              title: Text("${run['dystans']} km", style: const TextStyle(fontWeight: FontWeight.bold)),
                              subtitle: Text("Tempo: ${run['tempo']} min/km | ${run['kcal']} kcal"),
                              trailing: IconButton(icon: const Icon(Icons.delete_outline, color: Colors.red), onPressed: () => run.reference.delete()),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}