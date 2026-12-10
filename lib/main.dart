import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() {
  runApp(const BataryaApp());
}

class BataryaApp extends StatelessWidget {
  const BataryaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Batarya Sıcaklık',
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF0D1117),
      ),
      home: const SicaklikEkrani(),
    );
  }
}

class SicaklikEkrani extends StatefulWidget {
  const SicaklikEkrani({super.key});

  @override
  State<SicaklikEkrani> createState() => _SicaklikEkraniState();
}

class _SicaklikEkraniState extends State<SicaklikEkrani> {
  static const EventChannel _sensorChannel = EventChannel('com.example.batarya/sensor');

  double _sicaklik = 0.0;
  int _voltaj = 0;
  int _seviye = 0;
  int _akimMa = 0;
  String _saglik = "-";

  @override
  void initState() {
    super.initState();
    _sensorChannel.receiveBroadcastStream().listen((dynamic event) {
      if (event is Map) {
        setState(() {
          _sicaklik = (event['temperature'] as num).toDouble();
          _voltaj = (event['voltage'] as num).toInt();
          _seviye = (event['level'] as num).toInt();
          _akimMa = (event['currentMa'] as num).toInt();
          _saglik = event['health'].toString();
        });
      }
    });
  }

  Color _sicaklikRengi(double temp) {
    if (temp >= 43.0) return Colors.redAccent;
    if (temp >= 38.0) return Colors.orangeAccent;
    return Colors.greenAccent;
  }

  String _durumMesaji(double temp) {
    if (temp >= 43.0) return "YÜKSEK SICAKLIK - SOĞUTUN";
    if (temp >= 38.0) return "ILIK / YÜK ALTINDA";
    return "NORMAL SICAKLIK";
  }

  @override
  Widget build(BuildContext context) {
    final renk = _sicaklikRengi(_sicaklik);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Anlık Batarya Monitörü', style: TextStyle(fontSize: 18)),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
              decoration: BoxDecoration(
                color: const Color(0xFF161B22),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: renk.withOpacity(0.5), width: 2),
              ),
              child: Column(
                children: [
                  Icon(Icons.thermostat, size: 48, color: renk),
                  const SizedBox(height: 12),
                  Text(
                    '${_sicaklik.toStringAsFixed(1)} °C',
                    style: TextStyle(
                      fontSize: 64,
                      fontWeight: FontWeight.bold,
                      color: renk,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _durumMesaji(_sicaklik),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1.2,
                      color: renk,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                _bilgiKarti('Şarj', '%$_seviye', Icons.battery_charging_full),
                const SizedBox(width: 12),
                _bilgiKarti('Voltaj', '$_voltaj mV', Icons.bolt),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _bilgiKarti('Akım', '$_akimMa mA', Icons.speed),
                const SizedBox(width: 12),
                _bilgiKarti('Sağlık', _saglik, Icons.favorite_border),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _bilgiKarti(String baslik, String deger, IconData ikon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF161B22),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(ikon, size: 18, color: Colors.grey),
                const SizedBox(width: 6),
                Text(baslik, style: const TextStyle(color: Colors.grey, fontSize: 13)),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              deger,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }
}
