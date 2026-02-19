import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

class ModelCialaEkran extends StatefulWidget {
  const ModelCialaEkran({super.key});

  @override
  State<ModelCialaEkran> createState() => _ModelCialaEkranState();
}

class _ModelCialaEkranState extends State<ModelCialaEkran> {
  Map<String, double> stanMiesni = {};
  Map<String, Map<String, dynamic>> historiaNotatek = {};
  bool widokPrzodu = true;
  String plecUsera = "mężczyzna";
  final TextEditingController _notatkaController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _pobierzDane();
  }

  Future<void> _pobierzDane() async {
    await _pobierzProfilIPlec();
    await _pobierzStan();
  }

  Future<void> _pobierzProfilIPlec() async {
    String uId = FirebaseAuth.instance.currentUser?.uid ?? "";
    try {
      var doc = await FirebaseFirestore.instance.collection('uzytkownicy').doc(uId).get();
      if (doc.exists && doc.data()!.containsKey('plec')) {
        String p = doc['plec'].toString().toLowerCase();
        if (mounted) {
          setState(() => plecUsera = (p.contains("kob") || p.contains("fem")) ? "kobieta" : "mężczyzna");
        }
      }
    } catch (e) {
      debugPrint("Błąd pobierania płci: $e");
    }
  }

  Future<void> _pobierzStan() async {
    String uId = FirebaseAuth.instance.currentUser?.uid ?? "";
    if (uId.isEmpty) return;

    try {
      var snap = await FirebaseFirestore.instance
          .collection('regeneracja')
          .where('userId', isEqualTo: uId)
          .orderBy('data', descending: true)
          .get();

      Map<String, double> noweDane = {};
      Map<String, Map<String, dynamic>> nowaHistoria = {};

      for (var doc in snap.docs) {
        String m = doc['miesien'];
        var dataRaw = doc.data()['data'];

        if (dataRaw != null && dataRaw is Timestamp) {
          DateTime dataT = dataRaw.toDate();
          int h = DateTime.now().difference(dataT).inHours;
          double moc = (48 - h) / 48;
          if (moc < 0) moc = 0;

          if (!nowaHistoria.containsKey(m)) {
            nowaHistoria[m] = {
              'tekst': doc.data()['notatka'] ?? "",
              'data': DateFormat('dd.MM (HH:mm)').format(dataT)
            };
            if (moc > 0) noweDane[m] = moc;
          }
        }
      }

      if (mounted) {
        setState(() {
          stanMiesni = noweDane;
          historiaNotatek = nowaHistoria;
        });
      }
    } catch (e) {
      debugPrint("BŁĄD FIREBASE: $e");
    }
  }

  void _trenujZNotatka(String m, String notatka) async {
    String uId = FirebaseAuth.instance.currentUser?.uid ?? "";
    
    setState(() {
      stanMiesni[m] = 1.0;
      historiaNotatek[m] = {
        'tekst': notatka,
        'data': "Przed chwilą"
      };
    });

    try {
      await FirebaseFirestore.instance.collection('regeneracja').add({
        'userId': uId,
        'miesien': m,
        'data': FieldValue.serverTimestamp(),
        'notatka': notatka,
      });
      
      await Future.delayed(const Duration(milliseconds: 800));
      _pobierzStan();
    } catch (e) {
      debugPrint("Błąd zapisu: $e");
    }
  }

  void _pokazDialogNotatki(String m) {
    String ostatnia = historiaNotatek[m]?['tekst'] ?? "Brak poprzednich notatek";
    String dataOstatnia = historiaNotatek[m]?['data'] ?? "-";

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text("NOTATKA: $m", style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("Nowy wpis:", style: TextStyle(color: Colors.orange, fontSize: 12, fontWeight: FontWeight.bold)),
            TextField(
              controller: _notatkaController,
              autofocus: true,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                hintText: "Co dzisiaj trenujemy?",
                hintStyle: TextStyle(color: Colors.white24),
                enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.orange)),
              ),
            ),
            const SizedBox(height: 25),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.black,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white10)
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text("OSTATNIO:", style: TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold)),
                      Text(dataOstatnia, style: const TextStyle(color: Colors.white38, fontSize: 10)),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(ostatnia.isEmpty ? "Zapisano bez notatki" : ostatnia, 
                    style: const TextStyle(color: Colors.white70, fontSize: 13, fontStyle: FontStyle.italic)),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () {
            _notatkaController.clear();
            Navigator.pop(context);
          }, child: const Text("ANULUJ", style: TextStyle(color: Colors.grey))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
            onPressed: () {
              _trenujZNotatka(m, _notatkaController.text);
              _notatkaController.clear();
              Navigator.pop(context);
            },
            child: const Text("ZAPISZ", style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      appBar: AppBar(
        title: const Text("MAPA REGENERACJI", style: TextStyle(fontWeight: FontWeight.w900, color: Colors.white, fontSize: 14)),
        backgroundColor: Colors.black,
        centerTitle: true,
        actions: [
          IconButton(
            icon: Icon(plecUsera == "mężczyzna" ? Icons.male : Icons.female, color: Colors.blueAccent),
            onPressed: () => setState(() => plecUsera = plecUsera == "mężczyzna" ? "kobieta" : "mężczyzna"),
          ),
          IconButton(
            icon: const Icon(Icons.flip_camera_android, color: Colors.orange),
            onPressed: () => setState(() => widokPrzodu = !widokPrzodu),
          )
        ],
      ),
      body: Column(
        children: [
          const SizedBox(height: 10),
          Text("${widokPrzodu ? 'PRZÓD' : 'TYŁ'} - ${plecUsera.toUpperCase()}", 
            style: const TextStyle(color: Colors.orange, letterSpacing: 2, fontWeight: FontWeight.bold, fontSize: 11)),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                // Skalowanie i pozycja środkowa
                double scale = constraints.maxHeight / 550; 
                double cx = constraints.maxWidth / 2;
                // POPRAWKA: Przesunięcie modelu do góry (z -10 na -45)
                double cy = constraints.maxHeight / 2 - (45 * scale); 

                return Stack(
                  children: [
                    Center(
                      child: CustomPaint(
                        size: Size(constraints.maxWidth, constraints.maxHeight),
                        painter: SilhouettePainter(
                          widokPrzodu: widokPrzodu, 
                          scale: scale, 
                          czyMezczyzna: plecUsera == "mężczyzna",
                          offsetY: cy // Przekazujemy środek do paintera
                        ),
                      ),
                    ),
                    ..._buildInteractivePoints(cx, cy, scale),
                  ],
                );
              },
            ),
          ),
          _buildLegend(),
        ],
      ),
    );
  }

  List<Widget> _buildInteractivePoints(double cx, double cy, double s) {
    bool isM = plecUsera == "mężczyzna";
    return widokPrzodu ? [
      _muscleNode("Klatka", cx, cy - (85 * s)),
      _muscleNode("Barki", cx - (isM ? 75 : 60) * s, cy - (110 * s)),
      _muscleNode("Barki", cx + (isM ? 75 : 60) * s, cy - (110 * s)),
      _muscleNode("Biceps", cx - (isM ? 115 : 95) * s, cy - (20 * s)),
      _muscleNode("Biceps", cx + (isM ? 115 : 95) * s, cy - (20 * s)),
      _muscleNode("Brzuch", cx, cy + (20 * s)),
      _muscleNode("Czwórki", cx - 45 * s, cy + (140 * s)),
      _muscleNode("Czwórki", cx + 45 * s, cy + (140 * s)),
    ] : [
      _muscleNode("Plecy", cx, cy - (75 * s)),
      _muscleNode("Triceps", cx - (isM ? 110 : 90) * s, cy - (30 * s)),
      _muscleNode("Triceps", cx + (isM ? 110 : 90) * s, cy - (30 * s)),
      _muscleNode("Pośladki", cx, cy + (65 * s)),
      _muscleNode("Dwójki", cx - 45 * s, cy + (170 * s)),
      _muscleNode("Dwójki", cx + 45 * s, cy + (170 * s)),
      _muscleNode("Łydki", cx, cy + (250 * s)),
    ];
  }

  Widget _muscleNode(String nazwa, double x, double y) {
    double val = stanMiesni[nazwa] ?? 0.0;
    Color color = Color.lerp(Colors.white.withOpacity(0.1), Colors.redAccent, val)!;
    return Positioned(
      left: x - 40, top: y - 35,
      child: GestureDetector(
        onTap: () {
          _trenujZNotatka(nazwa, "");
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Szybki zapis: $nazwa"), duration: const Duration(seconds: 1)));
        },
        onLongPress: () => _pokazDialogNotatki(nazwa),
        child: Container(
          width: 80, height: 70, color: Colors.transparent,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 24, height: 24,
                decoration: BoxDecoration(shape: BoxShape.circle, color: color, border: Border.all(color: val > 0 ? Colors.redAccent : Colors.white24, width: 2)),
                child: Center(child: Icon(val > 0 ? Icons.bolt : Icons.add, size: 14, color: val > 0 ? Colors.white : Colors.white10)),
              ),
              const SizedBox(height: 6),
              Text(nazwa.toUpperCase(), style: TextStyle(color: val > 0 ? Colors.white : Colors.white60, fontSize: 10, fontWeight: FontWeight.w900))
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLegend() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 20), color: Colors.black,
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
        _legItem("GOTOWY", Colors.white12),
        _legItem("REGENERACJA", Colors.orange),
        _legItem("ZMĘCZONY", Colors.redAccent),
      ]),
    );
  }

  Widget _legItem(String t, Color c) => Row(children: [CircleAvatar(radius: 4, backgroundColor: c), const SizedBox(width: 8), Text(t, style: const TextStyle(color: Colors.white38, fontSize: 10))]);
}

class SilhouettePainter extends CustomPainter {
  final bool widokPrzodu;
  final double scale;
  final bool czyMezczyzna;
  final double offsetY; // Nowe pole

  SilhouettePainter({
    required this.widokPrzodu, 
    required this.scale, 
    required this.czyMezczyzna,
    required this.offsetY
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0xFF222222)..style = PaintingStyle.fill;
    final stroke = Paint()..color = Colors.white.withOpacity(0.15)..style = PaintingStyle.stroke..strokeWidth = 1.5;
    
    double cx = size.width / 2;
    double cy = offsetY; // Korzystamy z przesuniętego środka

    // GŁOWA
    canvas.drawCircle(Offset(cx, cy - (155 * scale)), 26 * scale, paint);
    canvas.drawCircle(Offset(cx, cy - (155 * scale)), 26 * scale, stroke);

    // TUŁÓW
    var torso = Path();
    if (czyMezczyzna) {
      torso.moveTo(cx - 80 * scale, cy - 120 * scale);
      torso.lineTo(cx + 80 * scale, cy - 120 * scale);
      torso.lineTo(cx + 45 * scale, cy + 50 * scale);
      torso.lineTo(cx - 45 * scale, cy + 50 * scale);
    } else {
      torso.moveTo(cx - 60 * scale, cy - 120 * scale);
      torso.lineTo(cx + 60 * scale, cy - 120 * scale);
      torso.quadraticBezierTo(cx + 30 * scale, cy - 20 * scale, cx + 35 * scale, cy + 10 * scale);
      torso.lineTo(cx + 65 * scale, cy + 60 * scale);
      torso.lineTo(cx - 65 * scale, cy + 60 * scale);
      torso.lineTo(cx - 35 * scale, cy + 10 * scale);
      torso.quadraticBezierTo(cx - 30 * scale, cy - 20 * scale, cx - 60 * scale, cy - 120 * scale);
    }
    torso.close();
    canvas.drawPath(torso, paint);
    canvas.drawPath(torso, stroke);

    // RĘCE I NOGI
    canvas.drawRRect(RRect.fromLTRBR(cx - 130 * scale, cy - 110 * scale, cx - 85 * scale, cy + 50 * scale, Radius.circular(15 * scale)), paint);
    canvas.drawRRect(RRect.fromLTRBR(cx + 85 * scale, cy - 110 * scale, cx + 130 * scale, cy + 50 * scale, Radius.circular(15 * scale)), paint);
    canvas.drawRRect(RRect.fromLTRBR(cx - 55 * scale, cy + 70 * scale, cx - 12 * scale, cy + 310 * scale, Radius.circular(20 * scale)), paint);
    canvas.drawRRect(RRect.fromLTRBR(cx + 12 * scale, cy + 70 * scale, cx + 55 * scale, cy + 310 * scale, Radius.circular(20 * scale)), paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}