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

class SicaklikKaydi {
  final String saat;
  final double derece;
  SicaklikKaydi(this.saat, this.derece);
}

class AnaSayfa extends StatefulWidget {
  const AnaSayfa({super.key});
  @override
  State<AnaSayfa> createState() => _AnaSayfaState();
}

class _AnaSayfaState extends State<AnaSayfa> {
  static const _channel = MethodChannel('com.example.batarya/pro');
  Timer? _timer;
  int _sekmeIndex = 0;

  double _sicaklik = 0, _akimMa = 0, _lux = 0, _rakim = 0, _desibel = 0;
  int _voltaj = 0, _seviye = 0;
  bool _sarjOluyor = false, _barometreVar = false;

  // 7 sn arayla max 1 saatlik kayit (3600 / 7 = ~514 kayit)
  final List<SicaklikKaydi> _gecmis = [];

  // Sarj ve Saglik Hesaplama Degiskenleri
  final TextEditingController _kapasiteCtrl = TextEditingController(text: "5000");
  double _bostaTuketimMa = 350.0; // Telefonun sarjsiz ortalama tuketimi
  double _toplamGirenMah = 0.0;
  int? _baslangicYuzde;
  DateTime? _sonOlcumZamani;

  @override
  void initState() {
    super.initState();
    _channel.invokeMethod('requestPermissions');
    _veriCek(kaydet: true);
    _timer = Timer.periodic(const Duration(seconds: 7), (_) => _veriCek(kaydet: true));
  }
    Future<void> _veriCek({bool kaydet = false}) async {
    try {
      final Map<dynamic, dynamic> res = await _channel.invokeMethod('getAllData');
      final now = DateTime.now();

      setState(() {
        _sicaklik = (res['temp'] as num).toDouble();
        _voltaj = (res['voltage'] as num).toInt();
        _seviye = (res['level'] as num).toInt();
        _sarjOluyor = res['isCharging'] as bool;
        _akimMa = (res['currentMa'] as num).toDouble();
        _lux = (res['lux'] as num).toDouble();
        _rakim = (res['altitude'] as num).toDouble();
        _barometreVar = res['hasBarometer'] as bool;
        _desibel = (res['decibel'] as num).toDouble();

        // Sarjsizken telefonun kendi harcadigi akimi ogren
        if (!_sarjOluyor && _akimMa.abs() > 50 && _akimMa.abs() < 2500) {
          _bostaTuketimMa = _akimMa.abs();
          _baslangicYuzde = null;
          _toplamGirenMah = 0;
        }

        // Sarj olurken giren mAh ve Saglik Hesabi
        if (_sarjOluyor) {
          _baslangicYuzde ??= _seviye;
          if (_sonOlcumZamani != null) {
            final gecenSaat = now.difference(_sonOlcumZamani!).inMilliseconds / 3600000.0;
            final netGirenMa = _akimMa.abs();
            _toplamGirenMah += netGirenMa * gecenSaat;
          }
        }
        _sonOlcumZamani = now;

        if (kaydet) {
          final saatStr = "${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}";
          _gecmis.insert(0, SicaklikKaydi(saatStr, _sicaklik));
          if (_gecmis.length > 514) _gecmis.removeLast(); // Max 1 saat
        }
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Donanım & Batarya Pro', style: TextStyle(fontSize: 17)),
        backgroundColor: const Color(0xFF121822),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: () => _veriCek(kaydet: false)),
        ],
      ),
      body: IndexedStack(
        index: _sekmeIndex,
        children: [
          _sicaklikSekmesi(),
          _sarjVeSaglikSekmesi(),
          _sensorlerSekmesi(),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _sekmeIndex,
        backgroundColor: const Color(0xFF121822),
        selectedItemColor: Colors.greenAccent,
        onTap: (i) => setState(() => _sekmeIndex = i),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.thermostat), label: 'Sıcaklık'),
          BottomNavigationBarItem(icon: Icon(Icons.bolt), label: 'Şarj & Sağlık'),
          BottomNavigationBarItem(icon: Icon(Icons.explore), label: 'Sensörler'),
        ],
      ),
    );
  }
    Widget _sicaklikSekmesi() {
    final renk = _sicaklik >= 42 ? Colors.redAccent : (_sicaklik >= 38 ? Colors.orangeAccent : Colors.greenAccent);
    return Column(
      children: [
        Container(
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.all(24),
          width: double.infinity,
          decoration: BoxDecoration(
            color: const Color(0xFF161D29),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: renk.withOpacity(0.5), width: 2),
          ),
          child: Column(
            children: [
              Text('${_sicaklik.toStringAsFixed(1)} °C', style: TextStyle(fontSize: 54, fontWeight: FontWeight.bold, color: renk)),
              Text('7 sn arayla güncelleniyor • Kayıt: ${_gecmis.length}/514 (Max 1 Saat)', style: const TextStyle(color: Colors.grey, fontSize: 12)),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Align(alignment: Alignment.centerLeft, child: Text('Zaman ve Sıcaklık Geçmişi', style: TextStyle(fontWeight: FontWeight.bold))),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: _gecmis.length,
            itemBuilder: (ctx, i) {
              final item = _gecmis[i];
              return ListTile(
                dense: true,
                leading: const Icon(Icons.access_time, size: 18, color: Colors.grey),
                title: Text(item.saat, style: const TextStyle(fontWeight: FontWeight.w600)),
                trailing: Text('${item.derece.toStringAsFixed(1)} °C', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: item.derece >= 40 ? Colors.orangeAccent : Colors.greenAccent)),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _sarjVeSaglikSekmesi() {
    final volt = _voltaj / 1000.0;
    final netAkimMa = _sarjOluyor ? _akimMa.abs() : 0.0;
    // Telefon harcamasi HARIC (Bataryaya net giren guc)
    final netWatt = (volt * netAkimMa) / 1000.0;
    // Telefon harcamasi DAHIL (Adaptorden cekilen tahmini guc + %8 isi kaybi)
    final toplamWatt = _sarjOluyor ? ((volt * (netAkimMa + _bostaTuketimMa)) / 1000.0) * 1.08 : 0.0;

    final fabrikaMah = double.tryParse(_kapasiteCtrl.text) ?? 5000.0;
    final dolanYuzde = (_baslangicYuzde != null && _seviye > _baslangicYuzde!) ? (_seviye - _baslangicYuzde!) : 0;
    // Kayiplar (%6 isi/kimyasal kayip) dusuldukten sonra gercek kapasite tahmini
    final tahminiGercekMah = dolanYuzde >= 2 ? ((_toplamGirenMah * 0.94) / dolanYuzde) * 100 : 0.0;
    final saglikYuzde = tahminiGercekMah > 0 ? min(100.0, (tahminiGercekMah / fabrikaMah) * 100) : 0.0;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          _kart('Şarj Durumu', _sarjOluyor ? 'ŞARJ OLUYOR (%$_seviye)' : 'ŞARJDA DEĞİL (%$_seviye)', _sarjOluyor ? Colors.greenAccent : Colors.grey),
          const SizedBox(height: 12),
          _kart('Bataryaya Giren Net Güç (Tüketim Hariç)', '${netWatt.toStringAsFixed(2)} W  (${netAkimMa.toInt()} mA)', Colors.cyanAccent),
          const SizedBox(height: 12),
          _kart('Adaptörden Çekilen Güç (Tüketim Dahil)', '${toplamWatt.toStringAsFixed(2)} W  (Sistem: ~${_bostaTuketimMa.toInt()} mA)', Colors.amberAccent),
          const SizedBox(height: 16),
          TextField(
            controller: _kapasiteCtrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Telefonun Orijinal Fabrika Bataryası (mAh)',
              border: OutlineInputBorder(),
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 16),
          _kart('Bu Şarjda Depolanan Enerji', '${_toplamGirenMah.toStringAsFixed(1)} mAh  (+%$dolanYuzde dolum)', Colors.purpleAccent),
          const SizedBox(height: 12),
          _kart(
            'Tahmini Batarya Sağlığı (Kayıplar Dahil)',
            dolanYuzde >= 2 ? '%${saglikYuzde.toStringAsFixed(1)}  (${tahminiGercekMah.toInt()} / ${fabrikaMah.toInt()} mAh)' : 'Hesaplamak için en az %2 şarj edin',
            Colors.greenAccent,
          ),
        ],
      ),
    );
  }

  Widget _sensorlerSekmesi() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          _kart(
            _barometreVar ? 'Rakım (Barometre Sensörü)' : 'Rakım (Çevrimdışı GPS)',
            _rakim == -999.0 ? 'GPS Sinyali Bekleniyor (Açık Alana Çıkın)' : '${_rakim.toStringAsFixed(1)} Metre',
            Colors.lightBlueAccent,
          ),
          const SizedBox(height: 12),
          _kart('Ortam Sesi (Desibel Ölçer)', '${_desibel.toStringAsFixed(1)} dB', Colors.orangeAccent),
          const SizedBox(height: 12),
          _kart('Işık Şiddeti (Lümen / Lux)', '${_lux.toStringAsFixed(0)} Lux', Colors.yellowAccent),
        ],
      ),
    );
  }

  Widget _kart(String baslik, String deger, Color renk) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: const Color(0xFF161D29), borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(baslik, style: const TextStyle(color: Colors.grey, fontSize: 13)),
          const SizedBox(height: 6),
          Text(deger, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: renk)),
        ],
      ),
    );
  }
}
