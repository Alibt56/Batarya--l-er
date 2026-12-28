import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Dil {
  static String get kod => ui.PlatformDispatcher.instance.locale.languageCode;
  static bool get tr => kod == 'tr';

  static String t(String trText, String enText) => tr ? trText : enText;
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const DonanimProApp());
  MobileAds.instance.initialize().catchError((_) {});
}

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

class DesibelKadranPainter extends CustomPainter {
  final double db;
  DesibelKadranPainter(this.db);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    canvas.drawCircle(center, radius, Paint()..color = const Color(0xFFD32F2F));
    canvas.drawCircle(center, radius - 10, Paint()..color = const Color(0xFF1A1C20));

    const startAngle = 135 * pi / 180;
    const sweepAngle = 270 * pi / 180;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius - 22),
      startAngle,
      sweepAngle,
      false,
      Paint()..color = Colors.white..strokeWidth = 5..style = PaintingStyle.stroke,
    );

    final textPainter = TextPainter(textDirection: TextDirection.ltr);
    for (int i = 0; i <= 120; i += 10) {
      final angle = startAngle + (i / 120) * sweepAngle;
      final isMajor = i % 20 == 0;
      final p1 = Offset(center.dx + cos(angle) * (radius - 22), center.dy + sin(angle) * (radius - 22));
      final p2 = Offset(center.dx + cos(angle) * (radius - (isMajor ? 36 : 30)), center.dy + sin(angle) * (radius - (isMajor ? 36 : 30)));
      canvas.drawLine(p1, p2, Paint()..color = Colors.white..strokeWidth = isMajor ? 3 : 1.5);

      if (isMajor) {
        textPainter.text = TextSpan(text: '$i', style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold));
        textPainter.layout();
        final tp = Offset(center.dx + cos(angle) * (radius - 52) - textPainter.width / 2, center.dy + sin(angle) * (radius - 52) - textPainter.height / 2);
        textPainter.paint(canvas, tp);
      }
    }

    final needleAngle = startAngle + (db.clamp(0.0, 120.0) / 120.0) * sweepAngle;
    final tip = Offset(center.dx + cos(needleAngle) * (radius - 26), center.dy + sin(needleAngle) * (radius - 26));
    final tail = Offset(center.dx - cos(needleAngle) * 24, center.dy - sin(needleAngle) * 24);
    canvas.drawLine(tail, tip, Paint()..color = const Color(0xFFFF3B30)..strokeWidth = 6..strokeCap = StrokeCap.round);
    canvas.drawCircle(center, 16, Paint()..color = const Color(0xFF2C2F36));
    canvas.drawCircle(center, 9, Paint()..color = const Color(0xFF121417));
  }

  @override
  bool shouldRepaint(covariant DesibelKadranPainter old) => old.db != db;
}

class DolguGrafikPainter extends CustomPainter {
  final List veriler;
  final Color renk;
  final double maxDeger;
  final List etiketler;
  DolguGrafikPainter(this.veriler, this.renk, this.maxDeger, this.etiketler);

  @override
  void paint(Canvas canvas, Size size) {
    final bg = Paint()..color = const Color(0xFF141820);
    canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(12)), bg);

    final tp = TextPainter(textDirection: TextDirection.ltr);
    for (var val in etiketler) {
      final d = (val as num).toDouble();
      final y = size.height - ((d / maxDeger).clamp(0.0, 1.0) * (size.height - 20)) - 10;
      canvas.drawLine(Offset(42, y), Offset(size.width, y), Paint()..color = Colors.white12..strokeWidth = 1);
      tp.text = TextSpan(text: '${d.toInt()}', style: const TextStyle(color: Colors.white54, fontSize: 10));
      tp.layout();
      tp.paint(canvas, Offset(6, y - tp.height / 2));
    }

    if (veriler.length < 2) return;
    final path = Path();
    final fillPath = Path();
    final usableW = size.width - 44;
    final stepX = usableW / (veriler.length - 1);

    for (int i = 0; i < veriler.length; i++) {
      final v = (veriler[i] as num).toDouble();
      final x = 44 + i * stepX;
      final y = size.height - ((v / maxDeger).clamp(0.0, 1.0) * (size.height - 20)) - 10;
      if (i == 0) {
        path.moveTo(x, y);
        fillPath.moveTo(x, size.height);
        fillPath.lineTo(x, y);
      } else {
        path.lineTo(x, y);
        fillPath.lineTo(x, y);
      }
    }
    fillPath.lineTo(44 + (veriler.length - 1) * stepX, size.height);
    fillPath.close();

    canvas.drawPath(fillPath, Paint()..color = renk.withOpacity(0.28)..style = PaintingStyle.fill);
    canvas.drawPath(path, Paint()..color = renk..strokeWidth = 2.5..style = PaintingStyle.stroke);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => true;
}

class AnaSayfa extends StatefulWidget {
  const AnaSayfa({super.key});
  @override
  State<AnaSayfa> createState() => _AnaSayfaState();
}

class _AnaSayfaState extends State<AnaSayfa> {
  static const _ch = MethodChannel('com.alibt.donanimpro/pro');
  static const String _proUrunId = 'pro_yuzer_pencere';
  static const String _bannerId = 'ca-app-pub-9131432932452934/9091894409';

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

  bool _ovTemp = true, _ovWatt = true, _ovFps = true, _ovEta = true, _ovDrain = true, _ovAktif = false;

  BannerAd? _bannerAd;
  bool _bannerYuklendi = false;
  bool _isPro = false;
  ProductDetails? _proUrun;
  StreamSubscription<List<PurchaseDetails>>? _iapSub;

  @override
  void initState() {
    super.initState();
    _batOku(kaydet: true);
    _batTimer = Timer.periodic(const Duration(seconds: 7), (_) => _batOku(kaydet: true));
    _proDurumYukle();
    _iapBaslat();
  }

  Future<void> _proDurumYukle() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final pro = prefs.getBool('is_pro') ?? false;
      if (mounted) {
        setState(() => _isPro = pro);
        if (!pro) _bannerOlustur();
      }
    } catch (_) {}
  }

  void _bannerOlustur() {
    try {
      _bannerAd = BannerAd(
        adUnitId: _bannerId,
        size: AdSize.banner,
        request: const AdRequest(),
        listener: BannerAdListener(
          onAdLoaded: (_) {
            if (mounted) setState(() => _bannerYuklendi = true);
          },
          onAdFailedToLoad: (ad, _) => ad.dispose(),
        ),
      )..load();
    } catch (_) {}
  }

  Future<void> _iapBaslat() async {
    try {
      final iap = InAppPurchase.instance;
      final available = await iap.isAvailable();
      if (!available) return;

      _iapSub = iap.purchaseStream.listen((purchases) async {
        for (final p in purchases) {
          if (p.status == PurchaseStatus.purchased || p.status == PurchaseStatus.restored) {
            final prefs = await SharedPreferences.getInstance();
            await prefs.setBool('is_pro', true);
            if (mounted) {
              setState(() {
                _isPro = true;
                _bannerAd?.dispose();
                _bannerAd = null;
                _bannerYuklendi = false;
              });
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(Dil.t(
                    'Pro aktif edildi! Yüzer pencere açıldı ve reklamlar kaldırıldı.',
                    'Pro activated! Floating window unlocked and ads removed.',
                  )),
                  backgroundColor: Colors.green,
                ),
              );
            }
          }
          if (p.pendingCompletePurchase) {
            await iap.completePurchase(p);
          }
        }
      });

      final resp = await iap.queryProductDetails({_proUrunId});
      if (resp.productDetails.isNotEmpty && mounted) {
        setState(() => _proUrun = resp.productDetails.first);
      }
    } catch (_) {}
  }

  Future<void> _proSatinAl() async {
    if (_proUrun == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(Dil.t(
            'Google Play mağaza ürünü henüz yüklenemedi. Play Console üzerinden "pro_yuzer_pencere" ürününü oluşturduğunuzdan emin olun.',
            'Google Play store product could not be loaded yet. Make sure "pro_yuzer_pencere" is created in Play Console.',
          )),
        ),
      );
      return;
    }
    final param = PurchaseParam(productDetails: _proUrun!);
    await InAppPurchase.instance.buyNonConsumable(purchaseParam: param);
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
  void dispose() {
    _batTimer?.cancel();
    _bannerAd?.dispose();
    _iapSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(Dil.t('Donanım & Batarya Pro', 'Hardware & Battery Pro'), style: const TextStyle(fontSize: 16)), backgroundColor: const Color(0xFF121822)),
      body: IndexedStack(
        index: _sekme,
        children: [_sicaklikEkrani(), _sarjEkrani(), const SensorMenuEkrani(), const DonanimTestMenusu(), const ElektrikHesapEkrani()],
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!_isPro && _bannerYuklendi && _bannerAd != null)
            Container(
              color: const Color(0xFF0A0E14),
              width: _bannerAd!.size.width.toDouble(),
              height: _bannerAd!.size.height.toDouble(),
              child: AdWidget(ad: _bannerAd!),
            ),
          BottomNavigationBar(
            currentIndex: _sekme,
            type: BottomNavigationBarType.fixed,
            backgroundColor: const Color(0xFF121822),
            selectedItemColor: Colors.greenAccent,
            selectedFontSize: 11,
            unselectedFontSize: 10,
            onTap: (i) => setState(() => _sekme = i),
            items: [
              BottomNavigationBarItem(icon: const Icon(Icons.thermostat), label: Dil.t('Sıcaklık', 'Temp')),
              BottomNavigationBarItem(icon: const Icon(Icons.bolt), label: Dil.t('Şarj', 'Charging')),
              BottomNavigationBarItem(icon: const Icon(Icons.sensors), label: Dil.t('Sensörler', 'Sensors')),
              BottomNavigationBarItem(icon: const Icon(Icons.build_circle), label: Dil.t('Testler', 'Tests')),
              const BottomNavigationBarItem(icon: Icon(Icons.calculate), label: 'W/V/A/Ω'),
            ],
          ),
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
                ElevatedButton.icon(onPressed: () => _batOku(kaydet: true), icon: const Icon(Icons.refresh, size: 18), label: Text(Dil.t('Şimdi Ölç ve Kaydet', 'Measure & Log Now'))),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('${Dil.t('Kayıtlar', 'Logs')} (${_kayitlar.length}/514)', style: const TextStyle(fontSize: 12, color: Colors.grey)),
              TextButton.icon(onPressed: () => setState(() => _kayitlar.clear()), icon: const Icon(Icons.delete_outline, size: 16, color: Colors.redAccent), label: Text(Dil.t('Temizle', 'Clear'), style: const TextStyle(color: Colors.redAccent, fontSize: 12))),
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
    final netMa = _akimMa.abs();
    final netW = (volt * netMa) / 1000.0;
    final adaptorW = _sarjOluyor ? ((volt * (netMa + _bostaMa)) / 1000.0) * 1.08 : 0.0;
    final fabMah = double.tryParse(_kapasiteCtrl.text) ?? 5000.0;
    final dolan = (_basYuzde != null && _seviye > _basYuzde!) ? (_seviye - _basYuzde!) : 0;
    final gercekMah = dolan >= 2 ? ((_girenMah * 0.94) / dolan) * 100 : 0.0;
    final saglik = gercekMah > 0 ? min(100.0, (gercekMah / fabMah) * 100) : 0.0;

    String sureMetni = Dil.t("Hesaplanıyor...", "Calculating...");
    if (_sarjOluyor && netMa > 50) {
      final kalanMah = fabMah * ((100 - _seviye) / 100.0);
      final kalanDk = ((kalanMah / netMa) * 60).round();
      sureMetni = _seviye >= 100
          ? Dil.t("Tam Dolu (%100)", "Fully Charged (100%)")
          : Dil.t("Doluma ~$kalanDk dk kaldı", "~$kalanDk min to full");
    } else if (!_sarjOluyor && netMa > 50) {
      final mevcutMah = fabMah * (_seviye / 100.0);
      final kalanDk = ((mevcutMah / netMa) * 60).round();
      sureMetni = Dil.t(
        "Mevcut tüketimle ~${kalanDk ~/ 60} sa ${kalanDk % 60} dk çalışır",
        "~${kalanDk ~/ 60}h ${kalanDk % 60}m left at current usage",
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _kutu(
          Dil.t('Durum ve Süre Tahmini', 'Status & Time Estimate'),
          '${_sarjOluyor ? Dil.t("ŞARJ OLUYOR", "CHARGING") : Dil.t("KULLANIMDA", "DISCHARGING")} (%$_seviye) • $sureMetni',
          Colors.greenAccent,
        ),
        _kutu(
          Dil.t('Adaptörden Gelen Şarj Gücü', 'Charger Input Power'),
          _sarjOluyor
              ? Dil.t('Adaptör: ${adaptorW.toStringAsFixed(2)} W  (Bataryaya Net: ${netW.toStringAsFixed(2)} W)', 'Adapter: ${adaptorW.toStringAsFixed(2)} W  (Net Battery: ${netW.toStringAsFixed(2)} W)')
              : Dil.t('Şarjda değil (Cihaz Tüketimi: ${netW.toStringAsFixed(2)} W)', 'Not charging (Power Draw: ${netW.toStringAsFixed(2)} W)'),
          Colors.cyanAccent,
        ),
        const SizedBox(height: 8),
        TextField(controller: _kapasiteCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: Dil.t('Fabrika Batarya Kapasitesi (mAh)', 'Rated Battery Capacity (mAh)'), border: const OutlineInputBorder())),
        const SizedBox(height: 8),
        _kutu(
          Dil.t('Batarya Sağlığı (Kayıplar Dahil)', 'Battery Health (Incl. Loss)'),
          dolan >= 2
              ? '%${saglik.toStringAsFixed(1)} (${gercekMah.toInt()} / ${fabMah.toInt()} mAh)'
              : Dil.t('${_girenMah.toStringAsFixed(1)} mAh birikti (Min %2 şarj edin)', '${_girenMah.toStringAsFixed(1)} mAh logged (Charge min 2%)'),
          Colors.purpleAccent,
        ),
        const Divider(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(Dil.t('Şeffaf Yüzer Pencere (Overlay)', 'Floating Overlay Window'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: _isPro ? Colors.green.withOpacity(0.2) : Colors.amber.withOpacity(0.2), borderRadius: BorderRadius.circular(8)),
              child: Text(_isPro ? Dil.t('PRO AKTİF', 'PRO ACTIVE') : Dil.t('PRO ÖZELLİK', 'PRO FEATURE'), style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: _isPro ? Colors.greenAccent : Colors.amberAccent)),
            ),
          ],
        ),
        CheckboxListTile(dense: true, title: Text(Dil.t('Sıcaklık (°C)', 'Temperature (°C)')), value: _ovTemp, onChanged: _isPro ? (v) => setState(() => _ovTemp = v!) : null),
        CheckboxListTile(dense: true, title: Text(Dil.t('Adaptörden Gelen Güç (Watt)', 'Adapter Power (Watt)')), value: _ovWatt, onChanged: _isPro ? (v) => setState(() => _ovWatt = v!) : null),
        CheckboxListTile(dense: true, title: Text(Dil.t('Şarj Bitiş Süresi (dk)', 'Time to Full Charge (min)')), value: _ovEta, onChanged: _isPro ? (v) => setState(() => _ovEta = v!) : null),
        CheckboxListTile(dense: true, title: Text(Dil.t('Kalan Çalışma Süresi (Boşta/Oyunda)', 'Estimated Time Left (Idle/Gaming)')), value: _ovDrain, onChanged: _isPro ? (v) => setState(() => _ovDrain = v!) : null),
        CheckboxListTile(dense: true, title: Text(Dil.t('Anlık Oyun FPS', 'Live FPS')), value: _ovFps, onChanged: _isPro ? (v) => setState(() => _ovFps = v!) : null),
        const SizedBox(height: 6),
        if (_isPro)
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(backgroundColor: _ovAktif ? Colors.redAccent : Colors.greenAccent, foregroundColor: Colors.black, padding: const EdgeInsets.symmetric(vertical: 12)),
            onPressed: () async {
              if (_ovAktif) {
                await _ch.invokeMethod('stopOverlay');
                setState(() => _ovAktif = false);
              } else {
                final ok = await _ch.invokeMethod('startOverlay', {'temp': _ovTemp, 'watt': _ovWatt, 'fps': _ovFps, 'eta': _ovEta, 'drain': _ovDrain, 'cap': fabMah, 'idle': _bostaMa});
                if (ok == true) setState(() => _ovAktif = true);
              }
            },
            icon: Icon(_ovAktif ? Icons.close : Icons.picture_in_picture_alt),
            label: Text(_ovAktif ? Dil.t('Yüzer Pencereyi Kapat', 'Stop Floating Window') : Dil.t('Yüzer Pencereyi Başlat', 'Start Floating Window'), style: const TextStyle(fontWeight: FontWeight.bold)),
          )
        else ...[
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.amberAccent, foregroundColor: Colors.black, padding: const EdgeInsets.symmetric(vertical: 12)),
            onPressed: _proSatinAl,
            icon: const Icon(Icons.lock_open),
            label: Text(
              _proUrun != null
                  ? Dil.t('Yüzer Pencereyi Aç & Reklamsız (${_proUrun!.price})', 'Unlock Overlay & No Ads (${_proUrun!.price})')
                  : Dil.t('Yüzer Pencereyi Aç & Reklamları Kaldır (Pro)', 'Unlock Overlay & Remove Ads (Pro)'),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          TextButton(
            onPressed: () => InAppPurchase.instance.restorePurchases(),
            child: Text(Dil.t('Daha önce satın aldıysanız Geri Yükle', 'Restore previous purchase'), style: const TextStyle(fontSize: 12, color: Colors.white60)),
          ),
        ],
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
        _kart(context, Dil.t('Ses Ölçer (Desibel)', 'Sound Meter (Decibel)'), Dil.t('Kadranlı Gösterge, MIN/AVG/MAX ve Grafik', 'Gauge, MIN/AVG/MAX and Graph'), Icons.speed, Colors.redAccent, 'desibel'),
        _kart(context, Dil.t('Dijital Su Terazisi', 'Digital Bubble Level'), Dil.t('Yüzey, Yatay ve Dikey Düzlem Kontrolü', 'Surface, Horizontal & Vertical Plane'), Icons.straighten, Colors.greenAccent, 'terazi'),
        _kart(context, Dil.t('Lümen / Işık Ölçer (Lux)', 'Light Meter (Lux)'), Dil.t('Hassas Lux Değeri ve Alan Grafiği', 'Precise Lux Reading & Area Chart'), Icons.light_mode, Colors.yellowAccent, 'lumen'),
        _kart(context, Dil.t('Rakım Ölçer', 'Altimeter'), Dil.t('Barometre ve Çevrimdışı GPS', 'Barometer & Offline GPS'), Icons.terrain, Colors.lightBlueAccent, 'rakim'),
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
  static const _ch = MethodChannel('com.alibt.donanimpro/pro');
  bool _calisiyor = false;
  Timer? _timer;
  double _deger = 0.0, _minDb = 999.0, _maxDb = 0.0, _topDb = 0.0;
  int _ornekSayisi = 0;
  double _egimX = 0.0, _egimY = 0.0;
  String _teraziMod = 'yuzey';
  String _durumNotu = Dil.t("Çalıştırmak için butona basın", "Tap the button to start");
  final List _grafikVeri = [];

  Future<void> _baslatDurdur() async {
    if (_calisiyor) {
      _durdur();
      return;
    }
    await _ch.invokeMethod('requestPerms');
    if (widget.tip == 'lumen') await _ch.invokeMethod('setLight', {'enable': true});
    if (widget.tip == 'rakim') await _ch.invokeMethod('setBaro', {'enable': true});
    if (widget.tip == 'terazi') await _ch.invokeMethod('setAccel', {'enable': true});

    setState(() {
      _calisiyor = true;
      _grafikVeri.clear();
      _minDb = 999.0;
      _maxDb = 0.0;
      _topDb = 0.0;
      _ornekSayisi = 0;
    });

    final aralik = widget.tip == 'desibel' ? 120 : 30;
    _timer = Timer.periodic(Duration(milliseconds: aralik), (_) async {
      if (!mounted || !_calisiyor) return;
      if (widget.tip == 'lumen') {
        final v = (await _ch.invokeMethod('getLight') as num).toDouble();
        setState(() {
          _deger = _deger + (v - _deger) * 0.4;
          _durumNotu = _deger < 50
              ? Dil.t("Loş / Karanlık Ortam", "Dim / Dark Environment")
              : (_deger < 450 ? Dil.t("Normal İç Mekan Işığı", "Normal Indoor Lighting") : Dil.t("Yüksek Parlaklık / Güneş", "High Brightness / Sunlight"));
          _grafikVeri.add(_deger);
          if (_grafikVeri.length > 60) _grafikVeri.removeAt(0);
        });
      } else if (widget.tip == 'desibel') {
        final v = (await _ch.invokeMethod('getDecibel') as num).toDouble();
        if (v >= 0) {
          setState(() {
            _deger = _deger + (v - _deger) * 0.55;
            if (_deger < _minDb) _minDb = _deger;
            if (_deger > _maxDb) _maxDb = _deger;
            _topDb += _deger;
            _ornekSayisi++;
            _grafikVeri.add(_deger);
            if (_grafikVeri.length > 60) _grafikVeri.removeAt(0);
          });
        }
      } else if (widget.tip == 'rakim') {
        final res = await _ch.invokeMethod('getAltitude');
        final alt = (res['alt'] as num).toDouble();
        setState(() {
          _deger = alt;
          _durumNotu = alt == -999.0
              ? Dil.t("GPS Bekleniyor", "Waiting for GPS")
              : (res['baro'] ? Dil.t("Barometre Rakımı", "Barometer Altitude") : Dil.t("GPS Rakımı", "GPS Altitude"));
        });
      } else if (widget.tip == 'terazi') {
        final res = await _ch.invokeMethod('getLevel');
        final hx = (res['x'] as num).toDouble() * 9.0;
        final hy = (res['y'] as num).toDouble() * 9.0;
        setState(() {
          _egimX = _egimX + (hx - _egimX) * 0.35;
          _egimY = _egimY + (hy - _egimY) * 0.35;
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
  void dispose() {
    _durdur();
    super.dispose();
  }

  Color _teraziRenk(double sapma) {
    if (sapma <= 0.8) return Colors.greenAccent;
    if (sapma <= 3.5) return Colors.lightBlueAccent;
    return Colors.redAccent;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.tip == 'desibel') {
      final avg = _ornekSayisi > 0 ? (_topDb / _ornekSayisi) : 0.0;
      return Scaffold(
        backgroundColor: const Color(0xFF0A0C10),
        appBar: AppBar(title: Text(Dil.t('Ses Ölçer', 'Sound Meter')), backgroundColor: const Color(0xFF14171F), actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: () => setState(() { _minDb = 999; _maxDb = 0; _topDb = 0; _ornekSayisi = 0; _grafikVeri.clear(); })),
        ]),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                Text('${_deger.toInt()}', style: const TextStyle(fontSize: 64, fontWeight: FontWeight.bold, color: Colors.white)),
                const SizedBox(width: 6),
                const Text('dB', style: TextStyle(fontSize: 24, color: Colors.white70)),
              ]),
              const SizedBox(height: 10),
              SizedBox(width: 230, height: 230, child: CustomPaint(painter: DesibelKadranPainter(_deger))),
              const SizedBox(height: 16),
              Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                _stat('MIN', _minDb == 999 ? 0 : _minDb.toInt()),
                _stat('AVG', avg.toInt()),
                _stat('MAX', _maxDb.toInt()),
              ]),
              const SizedBox(height: 14),
              Expanded(child: SizedBox(width: double.infinity, child: CustomPaint(painter: DolguGrafikPainter(_grafikVeri, const Color(0xFFEF5350), 120.0, [20, 40, 60, 80, 100])))),
              const SizedBox(height: 12),
              SizedBox(width: double.infinity, height: 48, child: ElevatedButton.icon(style: ElevatedButton.styleFrom(backgroundColor: _calisiyor ? Colors.grey[800] : const Color(0xFFD32F2F), foregroundColor: Colors.white), onPressed: _baslatDurdur, icon: Icon(_calisiyor ? Icons.stop : Icons.mic), label: Text(_calisiyor ? Dil.t('Durdur', 'Stop') : Dil.t('Ölçümü Başlat', 'Start Measuring')))),
            ],
          ),
        ),
      );
    }

    if (widget.tip == 'terazi') {
      double sapma = _teraziMod == 'yatay' ? _egimX.abs() : (_teraziMod == 'dikey' ? _egimY.abs() : sqrt(_egimX * _egimX + _egimY * _egimY));
      final tRenk = _teraziRenk(sapma);
      final durum = sapma <= 0.8
          ? Dil.t('✅ TAM DÜZ', '✅ PERFECTLY LEVEL')
          : (sapma <= 3.5 ? Dil.t('🔵 DÜZE ÇOK YAKIN', '🔵 ALMOST LEVEL') : Dil.t('🔴 EĞİMLİ (UZAK)', '🔴 TILTED'));

      return Scaffold(
        appBar: AppBar(title: Text(Dil.t('Dijital Su Terazisi', 'Digital Bubble Level')), backgroundColor: const Color(0xFF121822)),
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                ChoiceChip(label: Text(Dil.t('Yüzey', 'Surface')), selected: _teraziMod == 'yuzey', onSelected: (_) => setState(() => _teraziMod = 'yuzey')),
                ChoiceChip(label: Text(Dil.t('Yatay', 'Horizontal')), selected: _teraziMod == 'yatay', onSelected: (_) => setState(() => _teraziMod = 'yatay')),
                ChoiceChip(label: Text(Dil.t('Dikey', 'Vertical')), selected: _teraziMod == 'dikey', onSelected: (_) => setState(() => _teraziMod = 'dikey')),
              ]),
              const Spacer(),
              Container(
                width: _teraziMod == 'dikey' ? 90 : 220,
                height: _teraziMod == 'yatay' ? 90 : 220,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(_teraziMod == 'yuzey' ? 110 : 45),
                  color: const Color(0xFF161D29),
                  border: Border.all(color: tRenk, width: 3),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(width: 44, height: 44, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white38))),
                    Transform.translate(
                      offset: Offset(
                        _teraziMod == 'dikey' ? 0 : (_egimX * 2.2).clamp(-75.0, 75.0),
                        _teraziMod == 'yatay' ? 0 : (_egimY * 2.2).clamp(-75.0, 75.0),
                      ),
                      child: Container(width: 30, height: 30, decoration: BoxDecoration(shape: BoxShape.circle, color: tRenk)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Text(durum, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: tRenk)),
              Text('${Dil.t('Sapma', 'Tilt')}: ${sapma.toStringAsFixed(1)}°  (X: ${_egimX.toStringAsFixed(1)}° | Y: ${_egimY.toStringAsFixed(1)}°)', style: const TextStyle(color: Colors.grey)),
              const Spacer(),
              SizedBox(width: double.infinity, height: 50, child: ElevatedButton.icon(style: ElevatedButton.styleFrom(backgroundColor: _calisiyor ? Colors.redAccent : Colors.greenAccent, foregroundColor: Colors.black), onPressed: _baslatDurdur, icon: Icon(_calisiyor ? Icons.stop : Icons.play_arrow), label: Text(_calisiyor ? Dil.t('Durdur', 'Stop') : Dil.t('Teraziyi Çalıştır', 'Start Level'), style: const TextStyle(fontWeight: FontWeight.bold)))),
            ],
          ),
        ),
      );
    }

    final isLumen = widget.tip == 'lumen';
    return Scaffold(
      appBar: AppBar(title: Text(isLumen ? Dil.t('Lümen / Işık Ölçer', 'Light Meter') : Dil.t('Rakım Ölçer', 'Altimeter')), backgroundColor: const Color(0xFF121822)),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(_deger == -999.0 ? '--' : '${_deger.toStringAsFixed(1)} ${isLumen ? "Lux" : "m"}', style: TextStyle(fontSize: 52, fontWeight: FontWeight.bold, color: isLumen ? Colors.yellowAccent : Colors.lightBlueAccent)),
            const SizedBox(height: 8),
            Text(_durumNotu, style: const TextStyle(fontSize: 15, color: Colors.white70)),
            const SizedBox(height: 20),
            if (isLumen)
              SizedBox(height: 180, width: double.infinity, child: CustomPaint(painter: DolguGrafikPainter(_grafikVeri, Colors.yellowAccent, 1000.0, [50, 250, 500, 800, 1000]))),
            const SizedBox(height: 24),
            SizedBox(width: double.infinity, height: 50, child: ElevatedButton.icon(style: ElevatedButton.styleFrom(backgroundColor: _calisiyor ? Colors.redAccent : Colors.greenAccent, foregroundColor: Colors.black), onPressed: _baslatDurdur, icon: Icon(_calisiyor ? Icons.stop : Icons.play_arrow), label: Text(_calisiyor ? Dil.t('Durdur ve Kapat', 'Stop & Close') : Dil.t('Çalıştır', 'Start'), style: const TextStyle(fontWeight: FontWeight.bold)))),
          ],
        ),
      ),
    );
  }

  Widget _stat(String label, int val) => Column(children: [
        Text(label, style: const TextStyle(color: Colors.white54, fontSize: 12)),
        Text('$val dB', style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
      ]);
}

class DonanimTestMenusu extends StatelessWidget {
  const DonanimTestMenusu({super.key});
  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _item(context, Dil.t('Otomatik Hoparlör Temizleme', 'Auto Speaker Cleaner'), Dil.t('15 Sn Otomatik Frekans Taraması (165-650 Hz)', '15s Auto Frequency Sweep (165-650 Hz)'), Icons.volume_up, Colors.cyanAccent, const HoparlorTemizleEkrani()),
        _item(context, Dil.t('Tam Ekran Çoklu Dokunmatik', 'Fullscreen Multi-Touch Test'), Dil.t('Kenardan Kenara Tam Ekran Parmak Testi', 'Edge-to-edge touch point verification'), Icons.touch_app, Colors.amberAccent, const MultiTouchEkrani()),
        _item(context, Dil.t('Ölü Piksel & Ekran Testi', 'Dead Pixel & Screen Test'), Dil.t('Tam Ekran Renk ve Yanık Kontrolü', 'Fullscreen color & burn-in check'), Icons.monitor, Colors.pinkAccent, const OluPikselEkrani()),
        _item(context, Dil.t('Gizlilik Politikası & Hakkında', 'Privacy Policy & About'), Dil.t('Google Play Store Veri & Reklam Beyanı', 'Google Play data & ad disclosure'), Icons.privacy_tip, Colors.greenAccent, const GizlilikPolitikasiEkrani()),
      ],
    );
  }

  Widget _item(BuildContext ctx, String t, String s, IconData i, Color c, Widget sayfa) => Card(
        color: const Color(0xFF161D29),
        margin: const EdgeInsets.only(bottom: 12),
        child: ListTile(leading: Icon(i, color: c, size: 30), title: Text(t, style: const TextStyle(fontWeight: FontWeight.bold)), subtitle: Text(s, style: const TextStyle(fontSize: 12)), trailing: const Icon(Icons.arrow_forward_ios, size: 16), onTap: () => Navigator.push(ctx, MaterialPageRoute(builder: (_) => sayfa))),
      );
}

class GizlilikPolitikasiEkrani extends StatelessWidget {
  const GizlilikPolitikasiEkrani({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(Dil.t('Gizlilik Politikası', 'Privacy Policy')), backgroundColor: const Color(0xFF121822)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(Dil.t('Gizlilik Politikası ve İzin Beyanı', 'Privacy Policy & Permissions'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.greenAccent)),
          const SizedBox(height: 12),
          Text(
            Dil.t(
              '1. Sensör ve Donanım Verileri:\nÖlçülen batarya, sıcaklık, ses, ışık ve rakım verileri yalnızca cihazınızda işlenir, hiçbir sunucuya gönderilmez.\n\n2. Reklamlar ve Satın Almalar:\nUygulama reklam gösterimi için Google AdMob ve Pro sürüm satın alımları için Google Play Faturalandırma hizmetlerini kullanır.\n\n3. İzinlerin Amacı:\n• Mikrofon: Yalnızca Desibel Ölçer açıkken anlık ses ölçümü yapar; kayıt tutmaz.\n• Konum: Barometresi olmayan cihazlarda GPS rakımını okur.\n• Üstte Gösterme: Pro sürümde yüzer pencereyi göstermek için kullanılır.',
              '1. Sensor & Hardware Data:\nAll battery, temperature, sound, light, and altitude readings are processed locally on your device and are never sent to any server.\n\n2. Ads & In-App Purchases:\nThe app uses Google AdMob for ads and Google Play Billing for Pro purchases.\n\n3. Permissions:\n• Microphone: Used only while the Sound Meter is active; no audio is recorded or saved.\n• Location: Used to read GPS altitude on devices without a barometer.\n• Display Over Other Apps: Used to show the floating overlay in the Pro version.',
            ),
            style: const TextStyle(height: 1.5, color: Colors.white70),
          ),
        ],
      ),
    );
  }
}

class HoparlorTemizleEkrani extends StatefulWidget {
  const HoparlorTemizleEkrani({super.key});
  @override
  State<HoparlorTemizleEkrani> createState() => _HoparlorTemizleEkraniState();
}

class _HoparlorTemizleEkraniState extends State<HoparlorTemizleEkrani> {
  static const _ch = MethodChannel('com.alibt.donanimpro/pro');
  bool _caliyor = false;
  int _kalanSn = 15;
  Timer? _sayac;

  void _baslat() async {
    await _ch.invokeMethod('startAutoClean', {'start': true});
    setState(() {
      _caliyor = true;
      _kalanSn = 15;
    });
    _sayac = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_kalanSn <= 1) {
        _durdur();
      } else {
        setState(() => _kalanSn--);
      }
    });
  }

  void _durdur() {
    _sayac?.cancel();
    _ch.invokeMethod('startAutoClean', {'start': false});
    if (mounted) {
      setState(() {
        _caliyor = false;
        _kalanSn = 15;
      });
    }
  }

  @override
  void dispose() {
    _durdur();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(Dil.t('Hoparlör Temizleme', 'Speaker Cleaner')), backgroundColor: const Color(0xFF121822)),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.waves, size: 72, color: _caliyor ? Colors.cyanAccent : Colors.grey),
            const SizedBox(height: 16),
            Text(_caliyor ? '$_kalanSn ${Dil.t('sn', 's')}' : Dil.t('Hazır', 'Ready'), style: const TextStyle(fontSize: 48, fontWeight: FontWeight.bold, color: Colors.cyanAccent)),
            const SizedBox(height: 8),
            Text(
              Dil.t(
                'Başlattığınızda 15 saniye boyunca otomatik dalga frekansı uygulanır. Sesi en sona açıp telefonu aşağı eğin.',
                'Plays an automatic 15-second wave frequency sweep. Turn volume to max and tilt the phone downward.',
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 28),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: _caliyor ? Colors.redAccent : Colors.cyanAccent, foregroundColor: Colors.black, minimumSize: const Size(double.infinity, 52)),
              onPressed: _caliyor ? _durdur : _baslat,
              icon: Icon(_caliyor ? Icons.stop : Icons.play_arrow),
              label: Text(_caliyor ? Dil.t('Durdur', 'Stop') : Dil.t('Otomatik Temizlemeyi Başlat', 'Start Auto Cleaning'), style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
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
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Listener(
        onPointerDown: (e) => setState(() => _noktalar[e.pointer] = e.localPosition),
        onPointerMove: (e) => setState(() => _noktalar[e.pointer] = e.localPosition),
        onPointerUp: (e) => setState(() => _noktalar.remove(e.pointer)),
        onPointerCancel: (e) => setState(() => _noktalar.remove(e.pointer)),
        child: Stack(
          children: [
            Center(
              child: Text(
                Dil.t(
                  '${_noktalar.length} Parmak Algılandı\n(Çıkmak için sağ üstteki X butonuna basın)',
                  '${_noktalar.length} Finger(s) Detected\n(Tap the X button in top-right to exit)',
                ),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white54),
              ),
            ),
            ..._noktalar.entries.map((entry) {
              final pos = entry.value as Offset;
              return Positioned(left: pos.dx - 38, top: pos.dy - 38, child: Container(width: 76, height: 76, decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.amberAccent.withOpacity(0.45), border: Border.all(color: Colors.amberAccent, width: 2.5))));
            }),
            Positioned(top: 32, right: 16, child: IconButton(icon: const Icon(Icons.close, color: Colors.white, size: 30), onPressed: () => Navigator.pop(context))),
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
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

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
            child: Text(
              Dil.t('Renk değiştirmek için dokunun\nÇıkmak için basılı tutun', 'Tap to change color\nLong press to exit'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white),
            ),
          ),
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
  String _sonuc = Dil.t("Herhangi 2 değeri girip Hesapla'ya basın.", "Enter any 2 values and tap Calculate.");

  void _hesapla() {
    double? w = double.tryParse(_wCtrl.text.replaceAll(',', '.'));
    double? v = double.tryParse(_vCtrl.text.replaceAll(',', '.'));
    double? a = double.tryParse(_aCtrl.text.replaceAll(',', '.'));
    double? r = double.tryParse(_rCtrl.text.replaceAll(',', '.'));

    if ([w, v, a, r].where((e) => e != null && e > 0).length < 2) {
      setState(() => _sonuc = Dil.t("⚠️ Eksik bilgi! En az 2 değer girmelisiniz.", "⚠️ Missing input! Enter at least 2 values."));
      return;
    }

    if (v != null && a != null) {
      w = v * a;
      r = v / a;
    } else if (v != null && r != null) {
      a = v / r;
      w = v * a;
    } else if (a != null && r != null) {
      v = a * r;
      w = v * a;
    } else if (w != null && v != null) {
      a = w / v;
      r = v / a;
    } else if (w != null && a != null) {
      v = w / a;
      r = v / a;
    } else if (w != null && r != null) {
      v = sqrt(w * r);
      a = sqrt(w / r);
    }

    setState(() {
      _sonuc = Dil.t(
        "Watt (Güç): ${w!.toStringAsFixed(2)} W\nVolt (Gerilim): ${v!.toStringAsFixed(2)} V\nAmper (Akım): ${a!.toStringAsFixed(3)} A\nOhm (Direnç): ${r!.toStringAsFixed(2)} Ω",
        "Watt (Power): ${w!.toStringAsFixed(2)} W\nVolt (Voltage): ${v!.toStringAsFixed(2)} V\nAmp (Current): ${a!.toStringAsFixed(3)} A\nOhm (Resistance): ${r!.toStringAsFixed(2)} Ω",
      );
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
          Expanded(child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: Colors.greenAccent, foregroundColor: Colors.black, padding: const EdgeInsets.symmetric(vertical: 14)), onPressed: _hesapla, child: Text(Dil.t('Hesapla', 'Calculate'), style: const TextStyle(fontWeight: FontWeight.bold)))),
          const SizedBox(width: 10),
          OutlinedButton(onPressed: () { _wCtrl.clear(); _vCtrl.clear(); _aCtrl.clear(); _rCtrl.clear(); setState(() => _sonuc = Dil.t("Temizlendi.", "Cleared.")); }, child: Text(Dil.t('Temizle', 'Clear'))),
        ]),
        const SizedBox(height: 16),
        Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: const Color(0xFF161D29), borderRadius: BorderRadius.circular(12)), child: Text(_sonuc, style: const TextStyle(fontSize: 16, height: 1.5, fontWeight: FontWeight.w600))),
      ],
    );
  }
}
