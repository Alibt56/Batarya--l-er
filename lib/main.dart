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
   
