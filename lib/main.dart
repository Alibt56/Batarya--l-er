import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() => runApp(const DonanimProApp());

class DonanimProApp extends StatelessWidget {
  const DonanimProApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(scaffoldBackgroundColor: const Color(0xFF0A0E14)),
      home: const AnaSayfa(),
    );
  }
}

class AkiciGrafik extends CustomPainter {
  final List veriler;
  final Color renk;
  final double maxDeger;
  final double esikDeger;
  AkiciGrafik(this.veriler, this.renk, this.maxDeger, this.esikDeger);

  @override
  void paint(Canvas canvas, Size size) {
    final bg = Paint()..color = const Color(0xFF161D29);
    canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(14)), bg);

    final esikY = size.height - ((esikDeger / maxDeger).clamp(0.0, 1.0) * (size.height - 20)) - 10;
    canvas.drawLine(Offset(0, esikY), Offset(size.width, esikY), Paint()..color = Colors.redAccent.withOpacity(0.45)..strokeWidth = 1.5);

    if (veriler.length < 2) return;
    final linePaint = Paint()..color = renk..strokeWidth = 3..strokeCap = StrokeCap.round..style = PaintingStyle.stroke;
    final path = Path();
    final stepX = size.width / (veriler.length - 1);

    for (int i = 0; i < veriler.length; i++) {
      final val = (veriler[i] as num).toDouble();
      final y = size.height - ((val / maxDeger).clamp(0.0, 1.0) * (size.height - 20)) - 10;
      if (i == 0) {
        path.moveTo(0, y);
      } else {
        final prevVal = (veriler[i - 1] as num).toDouble();
        final prevY = size.height - ((prevVal / maxDeger).clamp(0.0, 1.0) * (size.height - 20)) - 10;
        final midX = (i - 0.5) * stepX;
        path.quadraticBezierTo((i - 1) * stepX, prevY, midX, (prevY + y) / 2);
      }
    }
    canvas.drawPath(path, linePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
class AnaSayfa extends StatefulWidget {
  const AnaSayfa({super.key});
  @override
  State<AnaSayfa> createState() => _AnaSayfaState();
}

class _AnaSayfaState extends State<AnaSayfa> {
  static const _ch = MethodChannel('com.example.batarya/pro');
  Timer? _batTimer;
  int _sekme = 0;

  double _sicaklik = 0, _akimMa = 0;
  int _voltaj = 0, _seviye = 0;
  bool _sarjOluyor = false;
  final List _kayitlar = [];

  final _kapasiteCtrl = TextEditingController(text: "5000");
  double _bostaMa = 350.0, _girenMah = 0.0;
  int? _basYuzde;
  DateTime? _sonZaman;

  bool _ovTemp = true, _ovWatt = true, _ovFps = true, _ovEta = true, _ovAktif = false;

  @override
  void initState() {
    super.initState();
    _batOku(kaydet: true);
    _batTimer = Timer.periodic(const Duration(seconds: 7), (_) => _batOku(kaydet: true));
  }

  Future<void> _batOku({bool kaydet = false}) async {
    try {
      final res = await _ch.invokeMethod('getBattery');
      final now = DateTime.now();
      setState(() {
        _sicaklik = (res['temp'] as num).toDouble();
        _voltaj = (res['voltage'] as num).toInt();
        _seviye = (res['level'] as num).toInt();
        _sarjOluyor = res['isCharging'] as bool;
        _akimMa = (res['currentMa'] as num).toDouble();

        if (!_sarjOluyor && _akimMa.abs() > 50 && _akimMa.abs() < 2500) {
          _bostaMa = _akimMa.abs();
          _basYuzde = null;
          _girenMah = 0;
        }
        if (_sarjOluyor) {
          _basYuzde ??= _seviye;
          if (_sonZaman != null) {
            final saat = now.difference(_sonZaman!).inMilliseconds / 3600000.0;
            _girenMah += _akimMa.abs() * saat;
          }
        }
        _sonZaman = now;

        if (kaydet) {
          final z = "${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}";
          _kayitlar.insert(0, {'z': z, 't': _sicaklik});
          if (_kayitlar.length > 514) _kayitlar.removeLast();
        }
      });
    } catch (_) {}
  }

  Color _sicaklikRenk(double t) {
    if (t < 25.0) return Colors.lightBlueAccent;
    if (t >= 40.0) return Colors.redAccent;
    return Colors.greenAccent;
  }

  @override
  void dispose() { _batTimer?.cancel(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Donanım & Batarya Pro', style: TextStyle(fontSize: 16)), backgroundColor: const Color(0xFF121822)),
      body: IndexedStack(
        index: _sekme,
        children: [_sicaklikEkrani(), _sarjEkrani(), const SensorMenuEkrani(), const DonanimTestMenusu(), const ElektrikHesapEkrani()],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _sekme,
        type: BottomNavigationBarType.fixed,
        backgroundColor: const Color(0xFF121822),
        selectedItemColor: Colors.greenAccent,
        selectedFontSize: 11,
        unselectedFontSize: 10,
        onTap: (i) => setState(() => _sekme = i),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.thermostat), label: 'Sıcaklık'),
          BottomNavigationBarItem(icon: Icon(Icons.bolt), label: 'Şarj'),
          BottomNavigationBarItem(icon: Icon(Icons.sensors), label: 'Sensörler'),
          BottomNavigationBarItem(icon: Icon(Icons.build_circle), label: 'Test & Renk'),
          BottomNavigationBarItem(icon: Icon(Icons.calculate), label: 'W/V/A/Ω'),
        ],
      ),
    );
  }
    Widget _sicaklikEkrani() {
    final renk = _sicaklikRenk(_sicaklik);
    return Column(
      children: [
        Expanded(
          flex: 6,
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('${_sicaklik.toStringAsFixed(1)}°C', style: TextStyle(fontSize: 80, fontWeight: FontWeight.bold, color: renk, letterSpacing: -1.5)),
                const SizedBox(height: 10),
                ElevatedButton.icon(onPressed: () => _batOku(kaydet: true), icon: const Icon(Icons.refresh, size: 18), label: const Text('Şimdi Ölç ve Kaydet')),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Kayıtlar (${_kayitlar.length}/514)', style: const TextStyle(fontSize: 12, color: Colors.grey)),
              TextButton.icon(onPressed: () => setState(() => _kayitlar.clear()), icon: const Icon(Icons.delete_outline, size: 16, color: Colors.redAccent), label: const Text('Temizle', style: TextStyle(color: Colors.redAccent, fontSize: 12))),
            ],
          ),
        ),
        Expanded(
          flex: 3,
          child: ListView.builder(
            itemCount: _kayitlar.length,
            itemBuilder: (_, i) {
              final k = _kayitlar[i];
              return ListTile(dense: true, visualDensity: const VisualDensity(vertical: -4), title: Text(k['z'], style: const TextStyle(fontSize: 13)), trailing: Text('${k['t'].toStringAsFixed(1)} °C', style: TextStyle(color: _sicaklikRenk(k['t']), fontWeight: FontWeight.bold)));
            },
          ),
        ),
      ],
    );
  }

  Widget _sarjEkrani() {
    final volt = _voltaj / 1000.0;
    final netMa = _sarjOluyor ? _akimMa.abs() : 0.0;
    final netW = (volt * netMa) / 1000.0;
    final topW = _sarjOluyor ? ((volt * (netMa + _bostaMa)) / 1000.0) * 1.08 : 0.0;
    final fabMah = double.tryParse(_kapasiteCtrl.text) ?? 5000.0;
    final dolan = (_basYuzde != null && _seviye > _basYuzde!) ? (_seviye - _basYuzde!) : 0;
    final gercekMah = dolan >= 2 ? ((_girenMah * 0.94) / dolan) * 100 : 0.0;
    final saglik = gercekMah > 0 ? min(100.0, (gercekMah / fabMah) * 100) : 0.0;

    final kalanMah = fabMah * ((100 - _seviye) / 100.0);
    String sureMetni = "Şarjda değil";
    if (_sarjOluyor && netMa > 50) {
      final kalanDk = ((kalanMah / netMa) * 60).round();
      final bitis = DateTime.now().add(Duration(minutes: kalanDk));
      final saatStr = "${bitis.hour.toString().padLeft(2, '0')}:${bitis.minute.toString().padLeft(2, '0')}";
      sureMetni = _seviye >= 100 ? "Tam Dolu (%100)" : "~$kalanDk dk kaldı (Bitiş: $saatStr)";
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _kutu('Şarj Durumu ve Bitiş Tahmini', '${_sarjOluyor ? "ŞARJ OLUYOR" : "BOŞTA"} (%$_seviye) • $sureMetni', Colors.greenAccent),
        _kutu('Net Güç / Adaptör Gücü', 'Net: ${netW.toStringAsFixed(2)} W (${netMa.toInt()} mA)  |  Adaptör: ${topW.toStringAsFixed(2)} W', Colors.cyanAccent),
        const SizedBox(height: 8),
        TextField(controller: _kapasiteCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Fabrika Batarya Kapasitesi (mAh)', border: OutlineInputBorder())),
        const SizedBox(height: 8),
        _kutu('Batarya Sağlığı (Kayıplar Dahil)', dolan >= 2 ? '%${saglik.toStringAsFixed(1)} (${gercekMah.toInt()} / ${fabMah.toInt()} mAh)' : '${_girenMah.toStringAsFixed(1)} mAh birikti (Min %2 şarj edin)', Colors.purpleAccent),
        const Divider(height: 20),
        const Text('Şeffaf Yüzer Pencere (Overlay) İçeriği', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
        CheckboxListTile(dense: true, title: const Text('Sıcaklık (°C)'), value: _ovTemp, onChanged: (v) => setState(() => _ovTemp = v!)),
        CheckboxListTile(dense: true, title: const Text('Şarj Gücü (Watt)'), value: _ovWatt, onChanged: (v) => setState(() => _ovWatt = v!)),
        CheckboxListTile(dense: true, title: const Text('Şarj Bitiş Süresi (dk)'), value: _ovEta, onChanged: (v) => setState(() => _ovEta = v!)),
        CheckboxListTile(dense: true, title: const Text('Anlık Oyun FPS'), value: _ovFps, onChanged: (v) => setState(() => _ovFps = v!)),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(backgroundColor: _ovAktif ? Colors.redAccent : Colors.greenAccent, foregroundColor: Colors.black),
          onPressed: () async {
            if (_ovAktif) {
              await _ch.invokeMethod('stopOverlay');
              setState(() => _ovAktif = false);
            } else {
              final ok = await _ch.invokeMethod('startOverlay', {'temp': _ovTemp, 'watt': _ovWatt, 'fps': _ovFps, 'eta': _ovEta, 'cap': fabMah});
              if (ok == true) setState(() => _ovAktif = true);
            }
          },
          icon: Icon(_ovAktif ? Icons.close : Icons.picture_in_picture_alt),
          label: Text(_ovAktif ? 'Yüzer Pencereyi Kapat' : 'Yüzer Pencereyi Başlat'),
        ),
      ],
    );
  }

  Widget _kutu(String b, String d, Color c) => Card(
    color: const Color(0xFF161D29),
    child: ListTile(title: Text(b, style: const TextStyle(fontSize: 12, color: Colors.grey)), subtitle: Text(d, style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: c))),
  );
}
class SensorMenuEkrani extends StatelessWidget {
  const SensorMenuEkrani({super.key});
  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _kart(context, 'Rakım Ölçer', 'Barometre ve Çevrimdışı GPS', Icons.terrain, Colors.lightBlueAccent, 'rakim'),
        _kart(context, 'Desibel Ölçer (dB)', 'Akıcı Grafikli Ses Ölçümü', Icons.graphic_eq, Colors.orangeAccent, 'desibel'),
        _kart(context, 'Lümen / Işık Ölçer (Lux)', 'Akıcı Grafikli Işık Ölçümü', Icons.light_mode, Colors.yellowAccent, 'lumen'),
        _kart(context, 'Dijital Su Terazisi', '60 FPS Yüksek Hızlı Eğim Ölçer', Icons.straighten, Colors.greenAccent, 'terazi'),
      ],
    );
  }

  Widget _kart(BuildContext ctx, String t, String s, IconData i, Color c, String tip) => Card(
    color: const Color(0xFF161D29),
    margin: const EdgeInsets.only(bottom: 12),
    child: ListTile(leading: Icon(i, color: c, size: 32), title: Text(t, style: const TextStyle(fontWeight: FontWeight.bold)), subtitle: Text(s, style: const TextStyle(fontSize: 12)), trailing: const Icon(Icons.arrow_forward_ios, size: 16), onTap: () => Navigator.push(ctx, MaterialPageRoute(builder: (_) => TekSensorSayfasi(tip: tip)))),
  );
}

class TekSensorSayfasi extends StatefulWidget {
  final String tip;
  const TekSensorSayfasi({super.key, required this.tip});
  @override
  State<TekSensorSayfasi> createState() => _TekSensorSayfasiState();
}

class _TekSensorSayfasiState extends State<TekSensorSayfasi> {
  static const _ch = MethodChannel('com.example.batarya/pro');
  bool _calisiyor = false;
  Timer? _timer;
  double _deger = 0.0, _egimX = 0.0, _egimY = 0.0;
  String _durumNotu = "Çalıştırmak için butona basın";
  final List _grafikVeri = [];

  String _yorumla(double v) {
    if (widget.tip == 'desibel') {
      if (v < 45) return "Sessiz Ortam";
      if (v < 70) return "Normal Konuşma";
      return "⚠️ ÇOK GÜRÜLTÜLÜ!";
    }
    if (widget.tip == 'lumen') {
      if (v < 50) return "Karanlık / Loş";
      if (v < 400) return "Normal İç Mekan";
      return "☀️ ÇOK PARLAK IŞIK";
    }
    return "";
  }

  Future<void> _baslatDurdur() async {
    if (_calisiyor) { _durdur(); return; }
    await _ch.invokeMethod('requestPerms');
    if (widget.tip == 'lumen') await _ch.invokeMethod('setLight', {'enable': true});
    if (widget.tip == 'rakim') await _ch.invokeMethod('setBaro', {'enable': true});
    if (widget.tip == 'terazi') await _ch.invokeMethod('setAccel', {'enable': true});

    setState(() { _calisiyor = true; _grafikVeri.clear(); });

    // Terazi ve grafikler icin 33ms (~30-60 FPS) yuksek akicilik dongusu
    final aralik = widget.tip == 'desibel' ? 180 : 33;
    _timer = Timer.periodic(Duration(milliseconds: aralik), (_) async {
      if (!mounted || !_calisiyor) return;
      if (widget.tip == 'lumen') {
        final v = (await _ch.invokeMethod('getLight') as num).toDouble();
        setState(() {
          _deger = _deger + (v - _deger) * 0.35;
          _durumNotu = _yorumla(_deger);
          _grafikVeri.add(_deger);
          if (_grafikVeri.length > 60) _grafikVeri.removeAt(0);
        });
      } else if (widget.tip == 'desibel') {
        final v = (await _ch.invokeMethod('getDecibel') as num).toDouble();
        setState(() {
          final hedef = v < 0 ? 0.0 : v;
          _deger = _deger + (hedef - _deger) * 0.5;
          _durumNotu = v < 0 ? "Mikrofon İzni Gerekli" : _yorumla(_deger);
          _grafikVeri.add(_deger);
          if (_grafikVeri.length > 50) _grafikVeri.removeAt(0);
        });
      } else if (widget.tip == 'rakim') {
        final res = await _ch.invokeMethod('getAltitude');
        final alt = (res['alt'] as num).toDouble();
        setState(() { _deger = alt; _durumNotu = alt == -999.0 ? "GPS Bekleniyor" : (res['baro'] ? "Barometre Rakımı" : "GPS Rakımı"); });
      } else if (widget.tip == 'terazi') {
        final res = await _ch.invokeMethod('getLevel');
        final hedefX = (res['x'] as num).toDouble() * 9.0;
        final hedefY = (res['y'] as num).toDouble() * 9.0;
        setState(() {
          // Yumusak gecis filtresi (takilmayi onler)
          _egimX = _egimX + (hedefX - _egimX) * 0.28;
          _egimY = _egimY + (hedefY - _egimY) * 0.28;
          _durumNotu = (_egimX.abs() < 1.2 && _egimY.abs() < 1.2) ? "✅ TAM TERAZİDE" : "Eğimli Yüzey";
        });
      }
    });
  }

  void _durdur() {
    _timer?.cancel();
    if (widget.tip == 'lumen') _ch.invokeMethod('setLight', {'enable': false});
    if (widget.tip == 'rakim') _ch.invokeMethod('setBaro', {'enable': false});
    if (widget.tip == 'terazi') _ch.invokeMethod('setAccel', {'enable': false});
    if (mounted) setState(() => _calisiyor = false);
  }

  @override
  void dispose() { _durdur(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final grafikVar = widget.tip == 'lumen' || widget.tip == 'desibel';
    final birim = widget.tip == 'lumen' ? 'Lux' : (widget.tip == 'desibel' ? 'dB' : 'm');
    final renk = widget.tip == 'lumen' ? Colors.yellowAccent : (widget.tip == 'desibel' ? Colors.orangeAccent : Colors.lightBlueAccent);

    return Scaffold(
      appBar: AppBar(title: Text(widget.tip.toUpperCase()), backgroundColor: const Color(0xFF121822)),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (widget.tip == 'terazi') ...[
              Container(
                width: 200, height: 200,
                decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF161D29), border: Border.all(color: Colors.greenAccent, width: 2)),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(width: 44, height: 44, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white38))),
                    Transform.translate(
                      offset: Offset((_egimX * 1.6).clamp(-72.0, 72.0), (_egimY * 1.6).clamp(-72.0, 72.0)),
                      child: Container(width: 28, height: 28, decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.greenAccent)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text('X: ${_egimX.toStringAsFixed(1)}°   |   Y: ${_egimY.toStringAsFixed(1)}°', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            ] else ...[
              Text(_deger == -999.0 ? '--' : '${_deger.toStringAsFixed(1)} $birim', style: TextStyle(fontSize: 48, fontWeight: FontWeight.bold, color: renk)),
            ],
            const SizedBox(height: 8),
            Text(_durumNotu, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Colors.white70)),
            const SizedBox(height: 20),
            if (grafikVar)
              SizedBox(height: 160, width: double.infinity, child: CustomPaint(painter: AkiciGrafik(_grafikVeri, renk, widget.tip == 'lumen' ? 1000.0 : 100.0, widget.tip == 'lumen' ? 400.0 : 70.0))),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity, height: 50,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: _calisiyor ? Colors.redAccent : Colors.greenAccent, foregroundColor: Colors.black),
                onPressed: _baslatDurdur,
                icon: Icon(_calisiyor ? Icons.stop : Icons.play_arrow),
                label: Text(_calisiyor ? 'Durdur ve Kapat' : 'Çalıştır', style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
class DonanimTestMenusu extends StatelessWidget {
  const DonanimTestMenusu({super.key});
  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _item(context, 'Hoparlör Temizleme', '165-800 Hz Ses Dalgası ile Toz/Su Atma', Icons.volume_up, Colors.cyanAccent, const HoparlorTemizleEkrani()),
        _item(context, 'Ölü Piksel & Ekran Testi', 'Tam Ekran Renk ve Yanık Kontrolü', Icons.monitor, Colors.pinkAccent, const OluPikselEkrani()),
        _item(context, 'Çoklu Dokunmatik (Multi-Touch)', 'Aynı Anda Parmak Algılama Testi', Icons.touch_app, Colors.amberAccent, const MultiTouchEkrani()),
        _item(context, 'Ekran Renk Ayarları (Kalibrasyon)', 'Tüm Ekrana RGB Ton ve Sıcaklık Filtresi', Icons.palette, Colors.greenAccent, const EkranRenkAyarEkrani()),
      ],
    );
  }

  Widget _item(BuildContext ctx, String t, String s, IconData i, Color c, Widget sayfa) => Card(
    color: const Color(0xFF161D29),
    margin: const EdgeInsets.only(bottom: 12),
    child: ListTile(leading: Icon(i, color: c, size: 30), title: Text(t, style: const TextStyle(fontWeight: FontWeight.bold)), subtitle: Text(s, style: const TextStyle(fontSize: 12)), trailing: const Icon(Icons.arrow_forward_ios, size: 16), onTap: () => Navigator.push(ctx, MaterialPageRoute(builder: (_) => sayfa))),
  );
}

class HoparlorTemizleEkrani extends StatefulWidget {
  const HoparlorTemizleEkrani({super.key});
  @override
  State<HoparlorTemizleEkrani> createState() => _HoparlorTemizleEkraniState();
}

class _HoparlorTemizleEkraniState extends State<HoparlorTemizleEkrani> {
  static const _ch = MethodChannel('com.example.batarya/pro');
  double _hz = 165.0;
  bool _caliyor = false;

  @override
  void dispose() { _ch.invokeMethod('playCleanTone', {'start': false}); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Hoparlör Temizleme'), backgroundColor: const Color(0xFF121822)),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('${_hz.toInt()} Hz', style: const TextStyle(fontSize: 52, fontWeight: FontWeight.bold, color: Colors.cyanAccent)),
            const Text('Sesi en yükseğe açıp hoparlörü aşağı tutun', style: TextStyle(color: Colors.grey)),
            Slider(value: _hz, min: 100, max: 800, onChanged: (v) => setState(() => _hz = v)),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: _caliyor ? Colors.redAccent : Colors.cyanAccent, foregroundColor: Colors.black, minimumSize: const Size(double.infinity, 50)),
              onPressed: () async {
                final yeni = !_caliyor;
                await _ch.invokeMethod('playCleanTone', {'hz': _hz, 'start': yeni});
                setState(() => _caliyor = yeni);
              },
              icon: Icon(_caliyor ? Icons.stop : Icons.waves),
              label: Text(_caliyor ? 'Durdur' : 'Temizleme Sesini Başlat', style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }
}

class OluPikselEkrani extends StatefulWidget {
  const OluPikselEkrani({super.key});
  @override
  State<OluPikselEkrani> createState() => _OluPikselEkraniState();
}

class _OluPikselEkraniState extends State<OluPikselEkrani> {
  final List _renkler = [Colors.red, Colors.green, Colors.blue, Colors.white, Colors.black, Colors.grey];
  int _idx = 0;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => setState(() => _idx = (_idx + 1) % _renkler.length),
      onLongPress: () => Navigator.pop(context),
      child: Scaffold(
        backgroundColor: _renkler[_idx],
        body: Center(
          child: Container(
            padding: const EdgeInsets.all(10),
            color: Colors.black45,
            child: const Text('Renk değiştirmek için dokunun\nÇıkmak için basılı tutun', textAlign: TextAlign.center, style: TextStyle(color: Colors.white)),
          ),
        ),
      ),
    );
  }
}

class MultiTouchEkrani extends StatefulWidget {
  const MultiTouchEkrani({super.key});
  @override
  State<MultiTouchEkrani> createState() => _MultiTouchEkraniState();
}

class _MultiTouchEkraniState extends State<MultiTouchEkrani> {
  final Map _noktalar = {};

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Dokunmatik Test (${_noktalar.length} Parmak)'), backgroundColor: const Color(0xFF121822)),
      body: Listener(
        onPointerDown: (e) => setState(() => _noktalar[e.pointer] = e.localPosition),
        onPointerMove: (e) => setState(() => _noktalar[e.pointer] = e.localPosition),
        onPointerUp: (e) => setState(() => _noktalar.remove(e.pointer)),
        onPointerCancel: (e) => setState(() => _noktalar.remove(e.pointer)),
        child: Container(
          color: const Color(0xFF0A0E14),
          width: double.infinity, height: double.infinity,
          child: Stack(
            children: _noktalar.entries.map((entry) {
              final pos = entry.value as Offset;
              return Positioned(
                left: pos.dx - 35, top: pos.dy - 35,
                child: Container(width: 70, height: 70, decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.amberAccent.withOpacity(0.5), border: Border.all(color: Colors.amberAccent, width: 2))),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }
}

class EkranRenkAyarEkrani extends StatefulWidget {
  const EkranRenkAyarEkrani({super.key});
  @override
  State<EkranRenkAyarEkrani> createState() => _EkranRenkAyarEkraniState();
}

class _EkranRenkAyarEkraniState extends State<EkranRenkAyarEkrani> {
  static const _ch = MethodChannel('com.example.batarya/pro');
  double _r = 255, _g = 210, _b = 180, _yogunluk = 0;

  Future<void> _guncelle() async {
    await _ch.invokeMethod('setColorFilter', {'r': _r.toInt(), 'g': _g.toInt(), 'b': _b.toInt(), 'a': _yogunluk.toInt()});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ekran Renk Ayarları'), backgroundColor: const Color(0xFF121822)),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            const Text('Ekran paneli renk dengesini (Kırmızı / Yeşil / Mavi) ve filtre yoğunluğunu ayarlayın:', style: TextStyle(color: Colors.grey)),
            const SizedBox(height: 16),
            Text('Filtre Yoğunluğu: %${((_yogunluk / 150) * 100).toInt()}'),
            Slider(value: _yogunluk, min: 0, max: 150, onChanged: (v) { setState(() => _yogunluk = v); _guncelle(); }),
            Text('Kırmızı Ton (R): ${_r.toInt()}', style: const TextStyle(color: Colors.redAccent)),
            Slider(value: _r, min: 0, max: 255, activeColor: Colors.redAccent, onChanged: (v) { setState(() => _r = v); _guncelle(); }),
            Text('Yeşil Ton (G): ${_g.toInt()}', style: const TextStyle(color: Colors.greenAccent)),
            Slider(value: _g, min: 0, max: 255, activeColor: Colors.greenAccent, onChanged: (v) { setState(() => _g = v); _guncelle(); }),
            Text('Mavi Ton (B): ${_b.toInt()}', style: const TextStyle(color: Colors.blueAccent)),
            Slider(value: _b, min: 0, max: 255, activeColor: Colors.blueAccent, onChanged: (v) { setState(() => _b = v); _guncelle(); }),
            const SizedBox(height: 16),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
              onPressed: () { setState(() => _yogunluk = 0); _guncelle(); },
              child: const Text('Renk Filtresini Sıfırla (Kapat)'),
            ),
          ],
        ),
      ),
    );
  }
}

class ElektrikHesapEkrani extends StatefulWidget {
  const ElektrikHesapEkrani({super.key});
  @override
  State<ElektrikHesapEkrani> createState() => _ElektrikHesapEkraniState();
}

class _ElektrikHesapEkraniState extends State<ElektrikHesapEkrani> {
  final _wCtrl = TextEditingController();
  final _vCtrl = TextEditingController();
  final _aCtrl = TextEditingController();
  final _rCtrl = TextEditingController();
  String _sonuc = "Herhangi 2 değeri girip Hesapla'ya basın.";

  void _hesapla() {
    double? w = double.tryParse(_wCtrl.text.replaceAll(',', '.'));
    double? v = double.tryParse(_vCtrl.text.replaceAll(',', '.'));
    double? a = double.tryParse(_aCtrl.text.replaceAll(',', '.'));
    double? r = double.tryParse(_rCtrl.text.replaceAll(',', '.'));

    if ([w, v, a, r].where((e) => e != null && e > 0).length < 2) {
      setState(() => _sonuc = "⚠️ Eksik bilgi! En az 2 değer girmelisiniz.");
      return;
    }

    if (v != null && a != null) { w = v * a; r = v / a; }
    else if (v != null && r != null) { a = v / r; w = v * a; }
    else if (a != null && r != null) { v = a * r; w = v * a; }
    else if (w != null && v != null) { a = w / v; r = v / a; }
    else if (w != null && a != null) { v = w / a; r = v / a; }
    else if (w != null && r != null) { v = sqrt(w * r); a = sqrt(w / r); }

    setState(() {
      _sonuc = "Watt (Güç): ${w!.toStringAsFixed(2)} W\nVolt (Gerilim): ${v!.toStringAsFixed(2)} V\nAmper (Akım): ${a!.toStringAsFixed(3)} A\nOhm (Direnç): ${r!.toStringAsFixed(2)} Ω";
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(controller: _wCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Watt (W)', border: OutlineInputBorder())),
        const SizedBox(height: 10),
        TextField(controller: _vCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Volt (V)', border: OutlineInputBorder())),
        const SizedBox(height: 10),
        TextField(controller: _aCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Amper (A)', border: OutlineInputBorder())),
        const SizedBox(height: 10),
        TextField(controller: _rCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Ohm (Ω)', border: OutlineInputBorder())),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: Colors.greenAccent, foregroundColor: Colors.black, padding: const EdgeInsets.symmetric(vertical: 14)), onPressed: _hesapla, child: const Text('Hesapla', style: TextStyle(fontWeight: FontWeight.bold)))),
          const SizedBox(width: 10),
          OutlinedButton(onPressed: () { _wCtrl.clear(); _vCtrl.clear(); _aCtrl.clear(); _rCtrl.clear(); setState(() => _sonuc = "Temizlendi."); }, child: const Text('Temizle')),
        ]),
        const SizedBox(height: 16),
        Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: const Color(0xFF161D29), borderRadius: BorderRadius.circular(12)), child: Text(_sonuc, style: const TextStyle(fontSize: 16, height: 1.5, fontWeight: FontWeight.w600))),
      ],
    );
  }
}
