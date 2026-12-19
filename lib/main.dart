import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'logo_data.dart';

// ============================================================
// WARNA & STYLE (ambil dari desain Figma Ponexa)
// ============================================================
const kPurple = Color(0xFF6D28D9);
const kLav = Color(0xFFEDE9FE);
const kLavSoft = Color(0xFFF5F3FF);
const kNavy = Color(0xFF1E1B3A);
const kInk = Color(0xFF0F0F1A);
const kGrey = Color(0xFF6B7280);
const kLine = Color(0xFFE5E7EB);
const kBlue = Color(0xFF2563EB);

TextStyle ts(double s,
        {FontWeight w = FontWeight.w400,
        Color c = kInk,
        double? h,
        double? ls,
        TextDecoration? d}) =>
    TextStyle(
        fontSize: s,
        fontWeight: w,
        color: c,
        height: h,
        letterSpacing: ls,
        decoration: d);

final ValueNotifier<int> tabNotifier = ValueNotifier<int>(0);
final ValueNotifier<String> searchNotifier = ValueNotifier<String>('');

void main() => runApp(const PonexaApp());

class PonexaApp extends StatelessWidget {
  const PonexaApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Ponexa - Your Phone, Your World',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: kPurple),
          scaffoldBackgroundColor: Colors.white,
          useMaterial3: true,
        ),
        builder: (context, child) => Container(
          color: const Color(0xFFE2E8F0),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: ClipRect(child: child),
            ),
          ),
        ),
        home: const OpeningScreen(),
      );
}

// ============================================================
// UTIL
// ============================================================
num _n(dynamic v) =>
    num.tryParse('${v ?? 0}'.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0;

String _s(dynamic v, [String d = '-']) =>
    (v == null || '$v'.isEmpty) ? d : '$v';

String rupiah(num v) {
  final s = v.round().toString().replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]}.');
  return 'Rp$s';
}

Color colorFromName(String n) {
  final s = n.toLowerCase();
  if (s.contains('black') || s.contains('hitam') || s.contains('midnight')) {
    return const Color(0xFF1F2937);
  }
  if (s.contains('blue') || s.contains('ice') || s.contains('biru')) {
    return const Color(0xFFBFD7EA);
  }
  if (s.contains('pink')) return const Color(0xFFF3C6CB);
  if (s.contains('green') || s.contains('hijau')) {
    return const Color(0xFFA7D7C5);
  }
  if (s.contains('purple') || s.contains('lavender') || s.contains('violet')) {
    return const Color(0xFFC4B5E8);
  }
  if (s.contains('white') || s.contains('putih')) {
    return const Color(0xFFF3F4F6);
  }
  return const Color(0xFF9CA3AF);
}

List<Color> brandColors(String b) {
  switch (b.toLowerCase()) {
    case 'apple':
      return [const Color(0xFF9DD3F0), const Color(0xFF3B82A0)];
    case 'samsung':
      return [const Color(0xFFBFE3F5), const Color(0xFFB4B8F0)];
    case 'xiaomi':
      return [const Color(0xFF8B5CF6), const Color(0xFF2563EB)];
    case 'oppo':
      return [const Color(0xFFA7D7C5), const Color(0xFF5EA58A)];
    default:
      return [const Color(0xFFD1D5DB), const Color(0xFF9CA3AF)];
  }
}

// ============================================================
// API (backend kelompok)
// ============================================================
class Api {
  static const String base = 'https://capstone-ponexa-backend.vercel.app/api';

  static Future<String?> token() async =>
      (await SharedPreferences.getInstance()).getString('token');

  static Future<Map<String, String>> _h({bool auth = false}) async {
    final h = <String, String>{'Content-Type': 'application/json'};
    if (auth) {
      final t = await token();
      if (t != null) h['Authorization'] = 'Bearer $t';
    }
    return h;
  }

  static String msg(Map<String, dynamic> res, String d) {
    final data = res['data'];
    if (data is Map && data['message'] != null) return '${data['message']}';
    return d;
  }

  static Future<Map<String, dynamic>> login(String email, String pass) async {
    try {
      final r = await http.post(Uri.parse('$base/auth/login'),
          headers: await _h(),
          body: jsonEncode({'email': email, 'password': pass}));
      final d = jsonDecode(r.body);
      dynamic t;
      if (d is Map) t = d['token'] ?? (d['data'] is Map ? d['data']['token'] : null);
      if (r.statusCode == 200 && t != null) {
        await (await SharedPreferences.getInstance()).setString('token', '$t');
      }
      return {'code': r.statusCode, 'data': d};
    } catch (_) {
      return {
        'code': 500,
        'data': {'message': 'Gagal terhubung ke server'}
      };
    }
  }

  static Future<Map<String, dynamic>> register(
      String name, String email, String pass) async {
    try {
      final r = await http.post(Uri.parse('$base/auth/register'),
          headers: await _h(),
          body: jsonEncode({'name': name, 'email': email, 'password': pass}));
      return {'code': r.statusCode, 'data': jsonDecode(r.body)};
    } catch (_) {
      return {
        'code': 500,
        'data': {'message': 'Gagal terhubung ke server'}
      };
    }
  }

  static Future<List<dynamic>> getProducts() async {
    try {
      final r = await http.get(Uri.parse('$base/products'));
      if (r.statusCode == 200) {
        final b = jsonDecode(r.body);
        if (b is List) return b;
        if (b is Map) {
          if (b['data'] is List) return b['data'];
          if (b['products'] is List) return b['products'];
          if (b['data'] is Map && b['data']['products'] is List) {
            return b['data']['products'];
          }
        }
      }
    } catch (_) {}
    return [];
  }

  static Future<bool> addToCart(int variantId, int qty) async {
    try {
      final r = await http.post(Uri.parse('$base/cart'),
          headers: await _h(auth: true),
          body: jsonEncode(
              {'variant_id': variantId, 'quantity': qty, 'is_selected': true}));
      return r.statusCode == 200 || r.statusCode == 201;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> checkout() async {
    try {
      final r = await http.post(Uri.parse('$base/orders/checkout'),
          headers: await _h(auth: true),
          body: jsonEncode({'discount_amount': 0}));
      return r.statusCode == 200 || r.statusCode == 201;
    } catch (_) {
      return false;
    }
  }

  static Future<Map<String, dynamic>?> getProfile() async {
    try {
      if (await token() == null) return null;
      final r = await http.get(Uri.parse('$base/auth/profile'),
          headers: await _h(auth: true));
      if (r.statusCode == 200) {
        final b = jsonDecode(r.body);
        final u = (b is Map) ? (b['data'] ?? b['user'] ?? b) : null;
        if (u is Map) return Map<String, dynamic>.from(u);
      }
    } catch (_) {}
    return null;
  }

  static Future<List<dynamic>> getOrders() async {
    try {
      final r = await http.get(Uri.parse('$base/orders'),
          headers: await _h(auth: true));
      if (r.statusCode == 200) {
        final b = jsonDecode(r.body);
        if (b is List) return b;
        if (b is Map) {
          if (b['data'] is List) return b['data'];
          if (b['orders'] is List) return b['orders'];
        }
      }
    } catch (_) {}
    return [];
  }

  static Future<void> logout() async =>
      (await SharedPreferences.getInstance()).remove('token');
}

// ============================================================
// MODEL
// ============================================================
class Variant {
  final dynamic id;
  final num price;
  final String storage, color;
  const Variant({this.id, this.price = 0, this.storage = '', this.color = ''});
}

class Phone {
  final dynamic id;
  final String slug, name, brand, image, desc, badge;
  final String ram, chip, screen, camera, battery, panel, refresh;
  final String ultrawide, tele, charging;
  final num price, oldPrice;
  final double rating;
  final List<Variant> variants;

  const Phone({
    this.id,
    this.slug = '',
    required this.name,
    required this.brand,
    this.image = '',
    this.desc = '',
    this.badge = '',
    this.ram = '-',
    this.chip = '-',
    this.screen = '-',
    this.camera = '-',
    this.battery = '-',
    this.panel = '-',
    this.refresh = '-',
    this.ultrawide = '-',
    this.tele = '-',
    this.charging = '-',
    this.price = 0,
    this.oldPrice = 0,
    this.rating = 4.9,
    this.variants = const [],
  });

  num priceOf(int vi) {
    if (variants.isNotEmpty && vi < variants.length && variants[vi].price > 0) {
      return variants[vi].price;
    }
    return price;
  }

  num get listPrice => oldPrice > price ? oldPrice : price;

  String specLine(int vi) {
    if (variants.isEmpty || vi >= variants.length) return '';
    final v = variants[vi];
    return [v.storage, v.color].where((e) => e.isNotEmpty).join(' · ');
  }

  String get storageLabel => variants.isNotEmpty ? variants.first.storage : '';

  String get asset => assetFor(name);

  // Isi data yang kosong dari API dengan data desain (supaya Bandingkan tidak kosong)
  Phone fillFrom(Phone d) {
    String f(String a, String b) => (a == '-' || a.isEmpty) ? b : a;
    List<Variant> vs;
    if (variants.isEmpty) {
      vs = d.variants
          .map((v) => Variant(
              id: null, price: v.price, storage: v.storage, color: v.color))
          .toList();
    } else {
      vs = [];
      for (var i = 0; i < variants.length; i++) {
        final v = variants[i];
        final dv = i < d.variants.length ? d.variants[i] : d.variants.first;
        vs.add(Variant(
            id: v.id,
            price: v.price,
            storage: v.storage.isEmpty ? dv.storage : v.storage,
            color: v.color.isEmpty ? dv.color : v.color));
      }
    }
    return Phone(
      id: id,
      slug: slug,
      name: name,
      brand: brand,
      image: image,
      desc: desc.isEmpty ? d.desc : desc,
      badge: badge.isEmpty ? d.badge : badge,
      ram: f(ram, d.ram),
      chip: f(chip, d.chip),
      screen: f(screen, d.screen),
      camera: f(camera, d.camera),
      battery: f(battery, d.battery),
      panel: f(panel, d.panel),
      refresh: f(refresh, d.refresh),
      ultrawide: f(ultrawide, d.ultrawide),
      tele: f(tele, d.tele),
      charging: f(charging, d.charging),
      price: price > 0 ? price : d.price,
      oldPrice: oldPrice > 0 ? oldPrice : d.oldPrice,
      rating: rating,
      variants: vs,
    );
  }

  static String _brandFrom(Map j) {
    final b = j['brand'];
    if (b is String && b.isNotEmpty) return b;
    if (b is Map && b['name'] != null) return '${b['name']}';
    final n = '${j['name'] ?? ''}'.toLowerCase();
    if (n.contains('iphone') || n.contains('apple')) return 'Apple';
    if (n.contains('samsung') || n.contains('galaxy')) return 'Samsung';
    if (n.contains('redmi') || n.contains('xiaomi') || n.contains('poco')) {
      return 'Xiaomi';
    }
    if (n.contains('oppo')) return 'OPPO';
    if (n.contains('vivo')) return 'Vivo';
    return 'Smartphone';
  }

  static String _imageFrom(Map j) {
    for (final k in ['image', 'image_url', 'thumbnail', 'photo']) {
      if (j[k] is String && '${j[k]}'.isNotEmpty) return '${j[k]}';
    }
    final imgs = j['images'];
    if (imgs is List && imgs.isNotEmpty) {
      final f = imgs[0];
      if (f is String) return f;
      if (f is Map) return '${f['url'] ?? f['image_url'] ?? ''}';
    }
    final vs = j['variants'];
    if (vs is List && vs.isNotEmpty && vs[0] is Map) {
      for (final k in ['image', 'image_url']) {
        if (vs[0][k] is String && '${vs[0][k]}'.isNotEmpty) return '${vs[0][k]}';
      }
    }
    return '';
  }

  factory Phone.fromJson(Map<String, dynamic> j) {
    final vs = <Variant>[];
    if (j['variants'] is List) {
      for (final v in j['variants']) {
        if (v is Map) {
          vs.add(Variant(
            id: v['id'],
            price: _n(v['price']),
            storage: '${v['storage'] ?? v['storage_size'] ?? ''}',
            color: '${v['color'] ?? v['colour'] ?? v['name'] ?? ''}',
          ));
        }
      }
    }
    final basePrice = (vs.isNotEmpty && vs.first.price > 0)
        ? vs.first.price
        : _n(j['price'] ?? j['base_price']);
    return Phone(
      id: j['id'] ?? j['_id'],
      slug: '${j['slug'] ?? ''}',
      name: '${j['name'] ?? j['title'] ?? 'Smartphone'}',
      brand: _brandFrom(j),
      image: _imageFrom(j),
      desc: '${j['description'] ?? ''}',
      badge: '${j['badge'] ?? ''}',
      ram: _s(j['ram']),
      chip: _s(j['chipset'] ?? j['chip']),
      screen: _s(j['screen_size'] ?? j['screen']),
      camera: _s(j['camera']),
      battery: _s(j['battery']),
      panel: _s(j['panel']),
      refresh: _s(j['refresh_rate']),
      ultrawide: _s(j['ultrawide']),
      tele: _s(j['telephoto']),
      charging: _s(j['charging']),
      price: basePrice,
      oldPrice: _n(j['old_price'] ?? j['original_price']),
      rating: double.tryParse('${j['rating'] ?? 4.9}') ?? 4.9,
      variants: vs,
    );
  }
}

// Data cadangan (sama persis dengan isi desain Figma) kalau API kosong
List<Phone> demoPhones() => const [
      Phone(
        id: 'd1',
        slug: 'apple-iphone-15',
        name: 'Apple iPhone 15',
        brand: 'Apple',
        badge: 'Pilihan populer',
        price: 11249000,
        oldPrice: 12499000,
        desc:
            'Dynamic Island, kamera utama 48 MP, dan chip A16 Bionic. Desain aluminium dengan layar Super Retina XDR 6,1 inci.',
        ram: '6 GB',
        chip: 'A16 Bionic',
        screen: '6,1 inci',
        camera: '48 MP · OIS',
        battery: '3.349 mAh',
        panel: 'Super Retina XDR OLED',
        refresh: '60 Hz',
        ultrawide: '12 MP',
        tele: 'Tidak tersedia',
        charging: 'Sekitar 20 W',
        variants: [
          Variant(id: 1, price: 11249000, storage: '128 GB', color: 'Black'),
          Variant(id: 2, price: 11249000, storage: '128 GB', color: 'Blue'),
          Variant(id: 3, price: 11249000, storage: '128 GB', color: 'Pink'),
        ],
      ),
      Phone(
        id: 'd2',
        slug: 'samsung-galaxy-a55-5g',
        name: 'Samsung Galaxy A55 5G',
        brand: 'Samsung',
        badge: 'Hemat Rp500 rb',
        price: 5499000,
        oldPrice: 5999000,
        desc:
            'Kamera utama 50 MP dengan OIS dan chip Exynos 1480. Layar Super AMOLED 6,6 inci, 120 Hz, untuk keseharianmu.',
        ram: '8 GB',
        chip: 'Exynos 1480',
        screen: '6,6 inci',
        camera: '50 MP · OIS',
        battery: '5.000 mAh',
        panel: 'Super AMOLED',
        refresh: '120 Hz',
        ultrawide: '12 MP',
        tele: 'Tidak tersedia',
        charging: '25 W',
        variants: [
          Variant(
              id: 4, price: 5499000, storage: '8/256 GB', color: 'Awesome Iceblue'),
          Variant(
              id: 5, price: 5499000, storage: '8/256 GB', color: 'Awesome Navy'),
          Variant(
              id: 6, price: 5499000, storage: '8/256 GB', color: 'Awesome Lilac'),
        ],
      ),
      Phone(
        id: 'd3',
        slug: 'redmi-note-13-pro-5g',
        name: 'Redmi Note 13 Pro 5G',
        brand: 'Xiaomi',
        badge: 'Harga spesial',
        price: 3799000,
        oldPrice: 4399000,
        desc:
            'Kamera utama 200 MP dengan OIS dan Snapdragon 7s Gen 2. Layar AMOLED 6,67 inci, 120 Hz, dengan detail yang tajam.',
        ram: '8 GB',
        chip: 'Snapdragon 7s Gen 2',
        screen: '6,67 inci',
        camera: '200 MP · OIS',
        battery: '5.100 mAh',
        panel: 'AMOLED',
        refresh: '120 Hz',
        ultrawide: '8 MP',
        tele: 'Tidak tersedia',
        charging: '67 W',
        variants: [
          Variant(
              id: 7, price: 3799000, storage: '8/256 GB', color: 'Midnight Black'),
          Variant(
              id: 8, price: 3799000, storage: '8/256 GB', color: 'Aurora Green'),
          Variant(
              id: 9, price: 3799000, storage: '8/256 GB', color: 'Aurora Purple'),
        ],
      ),
      Phone(
        id: 'd4',
        slug: 'oppo-reno11-5g',
        name: 'OPPO Reno11 5G',
        brand: 'OPPO',
        badge: 'Favorit baru',
        price: 5599000,
        oldPrice: 5999000,
        desc:
            'Kamera utama 50 MP dengan OIS dan chip Dimensity 7050. Layar AMOLED 6,7 inci, 120 Hz, dalam desain yang ramping.',
        ram: '8 GB',
        chip: 'Dimensity 7050',
        screen: '6,7 inci',
        camera: '50 MP · OIS',
        battery: '5.000 mAh',
        panel: 'AMOLED',
        refresh: '120 Hz',
        ultrawide: '8 MP',
        tele: '32 MP · 2x',
        charging: '67 W',
        variants: [
          Variant(
              id: 10, price: 5599000, storage: '8/256 GB', color: 'Wave Green'),
          Variant(
              id: 11, price: 5599000, storage: '8/256 GB', color: 'Rock Grey'),
        ],
      ),
    ];

// ============================================================
// STORE PRODUK & KERANJANG
// ============================================================
// Foto HP dimatikan: pakai gambar pengganti. Hanya logo yang pakai file gambar.
String assetFor(String name) => '';

Phone? demoMatch(String name) {
  final n = name.toLowerCase().replaceAll(' ', '');
  const keys = {'iphone15': 0, 'a55': 1, 'note13': 2, 'reno11': 3};
  for (final e in keys.entries) {
    if (n.contains(e.key)) return demoPhones()[e.value];
  }
  return null;
}

class Store {
  static List<Phone> phones = [];
  static bool loaded = false;
  static bool usingDemo = false;

  static Future<List<Phone>> load({bool force = false}) async {
    if (loaded && !force) return phones;
    final raw = await Api.getProducts();
    final list = raw.whereType<Map>().map((e) {
      final p = Phone.fromJson(Map<String, dynamic>.from(e));
      final d = demoMatch(p.name);
      return d == null ? p : p.fillFrom(d);
    }).toList();
    if (list.isEmpty) {
      phones = demoPhones();
      usingDemo = true;
    } else {
      phones = list;
      usingDemo = false;
    }
    loaded = true;
    return phones;
  }
}

class CartItem {
  final Phone phone;
  int vi;
  int qty;
  bool selected;
  CartItem(this.phone, this.vi, this.qty, this.selected);
  num get unit => phone.priceOf(vi);
}

class CartModel extends ChangeNotifier {
  final List<CartItem> items = [];

  void add(Phone p, int vi, int qty) {
    final i = items.indexWhere((e) => e.phone.id == p.id && e.vi == vi);
    if (i >= 0) {
      items[i].qty += qty;
    } else {
      items.add(CartItem(p, vi, qty, true));
    }
    notifyListeners();
  }

  void remove(CartItem c) {
    items.remove(c);
    notifyListeners();
  }

  void removeSelected() {
    items.removeWhere((e) => e.selected);
    notifyListeners();
  }

  void touch() => notifyListeners();

  int get count => items.fold(0, (a, e) => a + e.qty);
  List<CartItem> get selected => items.where((e) => e.selected).toList();
  num get total => selected.fold<num>(0, (a, e) => a + e.unit * e.qty);
  num get original =>
      selected.fold<num>(0, (a, e) => a + e.phone.listPrice * e.qty);
}

final CartModel cart = CartModel();

Future<void> addToCartEverywhere(
    BuildContext context, Phone p, int vi, int qty) async {
  cart.add(p, vi, qty);
  final t = await Api.token();
  if (t != null && p.variants.isNotEmpty) {
    final vid = int.tryParse('${p.variants[vi].id}');
    if (vid != null) await Api.addToCart(vid, qty);
  }
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Berhasil ditambahkan ke keranjang')));
  }
}

// ============================================================
// WIDGET KECIL
// ============================================================
// Cari gambar di assets/image/ dulu, kalau tidak ada coba assets/, kalau tidak ada pakai gambar pengganti
Widget smartAsset(String file,
    {double? width,
    double? height,
    BoxFit fit = BoxFit.contain,
    Alignment alignment = Alignment.center,
    required Widget Function() fallback}) {
  // Logo ditanam langsung di kode (tidak perlu folder assets / pubspec)
  if (file == 'Logo.png') {
    return Image.memory(kLogoBytes,
        width: width,
        height: height,
        fit: fit,
        alignment: alignment,
        errorBuilder: (_, __, ___) => fallback());
  }
  return Image.asset('assets/image/$file',
      width: width,
      height: height,
      fit: fit,
      alignment: alignment,
      errorBuilder: (_, __, ___) => Image.asset('assets/$file',
          width: width,
          height: height,
          fit: fit,
          alignment: alignment,
          errorBuilder: (_, __, ___) => fallback()));
}

class LogoMark extends StatelessWidget {
  final double size;
  final bool light;
  const LogoMark({super.key, this.size = 28, this.light = false});
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: light ? Colors.white : Colors.transparent,
          border: Border.all(color: light ? Colors.white : kInk, width: 2),
          borderRadius: BorderRadius.circular(size * 0.28),
        ),
        child: Text('P',
            style: TextStyle(
                color: kPurple,
                fontWeight: FontWeight.w900,
                fontSize: size * 0.6)),
      );
}

class LogoRow extends StatelessWidget {
  final double size;
  final bool light;
  final String? sub;
  const LogoRow({super.key, this.size = 26, this.light = false, this.sub});
  @override
  Widget build(BuildContext context) {
    final img = smartAsset('Logo.png',
        height: size * 1.9,
        fit: BoxFit.contain,
        alignment: Alignment.centerLeft,
        fallback: () => _OldLogoRow(size: size, light: light, sub: sub));
    if (!light) return img;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
          color: Colors.white, borderRadius: BorderRadius.circular(10)),
      child: img,
    );
  }
}

class _OldLogoRow extends StatelessWidget {
  final double size;
  final bool light;
  final String? sub;
  const _OldLogoRow({this.size = 26, this.light = false, this.sub});
  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          LogoMark(size: size, light: light),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Ponexa',
                  style: ts(size * 0.7,
                      w: FontWeight.w700, c: light ? Colors.white : kInk)),
              if (sub != null)
                Text(sub!,
                    style: ts(8, c: light ? Colors.white70 : kGrey)),
            ],
          ),
        ],
      );
}

class Pill extends StatelessWidget {
  final String text;
  final Color bg, fg;
  const Pill(this.text,
      {super.key, this.bg = kLav, this.fg = kPurple});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration:
            BoxDecoration(color: bg, borderRadius: BorderRadius.circular(5)),
        child: Text(text, style: ts(8.5, w: FontWeight.w600, c: fg)),
      );
}

Widget pBtn(String t, VoidCallback? onTap,
    {Color bg = kPurple,
    Color fg = Colors.white,
    double h = 44,
    bool outline = false,
    double fs = 13}) {
  return SizedBox(
    height: h,
    child: ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: outline ? Colors.white : bg,
        foregroundColor: outline ? bg : fg,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        side: outline ? BorderSide(color: bg) : null,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      onPressed: onTap,
      child: Text(t,
          style: TextStyle(fontSize: fs, fontWeight: FontWeight.w700)),
    ),
  );
}

Widget field(String label, String hint, TextEditingController c,
    {bool obscure = false, Widget? suffix, TextInputType? type}) {
  final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: const BorderSide(color: kLine));
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: ts(11, w: FontWeight.w600)),
      const SizedBox(height: 6),
      TextField(
        controller: c,
        obscureText: obscure,
        keyboardType: type,
        style: ts(13),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: ts(12, c: const Color(0xFF9CA3AF)),
          isDense: true,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
          suffixIcon: suffix,
          border: border,
          enabledBorder: border,
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: kPurple)),
        ),
      ),
    ],
  );
}

Widget miniPhone(double w, double h, List<Color> colors) => Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(w * 0.18),
        gradient: LinearGradient(
            begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors),
        border: Border.all(color: const Color(0xFF1F1B2E), width: 2),
        boxShadow: const [
          BoxShadow(color: Color(0x33000000), blurRadius: 8, offset: Offset(0, 4))
        ],
      ),
      alignment: Alignment.topLeft,
      padding: EdgeInsets.all(w * 0.1),
      child: Container(
        width: w * 0.22,
        height: w * 0.22,
        decoration: const BoxDecoration(
            color: Color(0xFF1F1B2E), shape: BoxShape.circle),
      ),
    );

class PhoneArt extends StatelessWidget {
  final Phone phone;
  final double height;
  final bool compact;
  const PhoneArt(this.phone,
      {super.key, this.height = 110, this.compact = false});

  Widget _two() {
    final c = brandColors(phone.brand);
    return Center(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          miniPhone(height * 0.3, height * 0.66, c),
          SizedBox(width: height * 0.05),
          miniPhone(height * 0.3, height * 0.66,
              [const Color(0xFF374151), const Color(0xFF111827)]),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (phone.asset.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: smartAsset(phone.asset,
            width: double.infinity,
            height: compact ? height : null,
            fit: BoxFit.cover,
            alignment: compact ? Alignment.centerRight : Alignment.center,
            fallback: () => SizedBox(height: height, child: _two())),
      );
    }
    return _plain(context);
  }

  Widget _plain(BuildContext context) => Container(
        height: height,
        width: double.infinity,
        decoration: BoxDecoration(
            color: const Color(0xFFF4F4F7),
            borderRadius: BorderRadius.circular(12)),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: phone.image.isNotEmpty
              ? Image.network(phone.image,
                  fit: BoxFit.contain, errorBuilder: (_, __, ___) => _two())
              : _two(),
        ),
      );
}

class ProductCard extends StatelessWidget {
  final Phone p;
  const ProductCard(this.p, {super.key});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: () => Navigator.push(
            context, MaterialPageRoute(builder: (_) => DetailScreen(p))),
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: kLine)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(children: [
                PhoneArt(p, height: 105),
                if (p.badge.isNotEmpty && p.asset.isEmpty)
                  Positioned(top: 6, left: 6, child: Pill(p.badge)),
              ]),
              const SizedBox(height: 8),
              Text(p.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: ts(11.5, w: FontWeight.w700)),
              Text(p.specLine(0), style: ts(9.5, c: kGrey)),
              const SizedBox(height: 4),
              if (p.listPrice > p.priceOf(0))
                Text(rupiah(p.listPrice),
                    style: ts(9.5, c: kGrey, d: TextDecoration.lineThrough)),
              Row(children: [
                Expanded(
                    child: Text(rupiah(p.priceOf(0)),
                        style: ts(13, w: FontWeight.w800))),
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                      color: kLav, borderRadius: BorderRadius.circular(6)),
                  child: const Icon(Icons.add, size: 15, color: kPurple),
                ),
              ]),
              const Spacer(),
              Text('★ ${p.rating} · Garansi resmi', style: ts(9, c: kGrey)),
            ],
          ),
        ),
      );
}

class PhonesBuilder extends StatelessWidget {
  final Widget Function(BuildContext, List<Phone>) builder;
  const PhonesBuilder({super.key, required this.builder});
  @override
  Widget build(BuildContext context) => FutureBuilder<List<Phone>>(
        future: Store.load(),
        builder: (c, s) {
          if (!s.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          return builder(c, s.data!);
        },
      );
}

// ============================================================
// 1. OPENING (splash + landing)
// ============================================================
class OpeningScreen extends StatefulWidget {
  const OpeningScreen({super.key});
  @override
  State<OpeningScreen> createState() => _OpeningScreenState();
}

class _OpeningScreenState extends State<OpeningScreen> {
  int step = 0;

  void _toShell() => Navigator.pushReplacement(
      context, MaterialPageRoute(builder: (_) => const Shell()));

  Widget _floatCard(String t, [String? s]) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          boxShadow: const [
            BoxShadow(color: Color(0x22000000), blurRadius: 10)
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(t, style: ts(11, w: FontWeight.w700)),
            if (s != null) Text(s, style: ts(8, c: kGrey)),
          ],
        ),
      );

  Widget _mock() => SizedBox(
        height: 400,
        child: Stack(children: [
          Positioned.fill(
              child: Container(
                  decoration: BoxDecoration(
                      color: kLav, borderRadius: BorderRadius.circular(22)))),
          Positioned(
              top: 14,
              left: 16,
              child: Text('TERHUBUNG DENGAN DUNIAMU',
                  style: ts(7, c: kGrey, ls: 0.6))),
          Positioned(
              top: 14, right: 16, child: Text('01 / PONEXA', style: ts(7, c: kGrey))),
          Center(
              child: Container(
                  width: 250,
                  height: 250,
                  decoration: const BoxDecoration(
                      color: Color(0xFF6B6880), shape: BoxShape.circle))),
          Center(
            child: Transform.rotate(
              angle: 0.08,
              child: Container(
                width: 150,
                height: 300,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(26),
                  gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF8B5CF6), Color(0xFF4C1D95)]),
                  border: Border.all(color: const Color(0xFF1F1B2E), width: 4),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                        child: Container(
                            width: 50,
                            height: 14,
                            decoration: BoxDecoration(
                                color: const Color(0xFF1F1B2E),
                                borderRadius: BorderRadius.circular(8)))),
                    const SizedBox(height: 22),
                    Text('Senin, 2 Desember',
                        style: ts(8, c: Colors.white70)),
                    Text('09:41',
                        style: ts(30, w: FontWeight.w300, c: Colors.white)),
                    const SizedBox(height: 18),
                    Text('Your Phone,\nYour world',
                        style: ts(15,
                            w: FontWeight.w800, c: Colors.white, h: 1.2)),
                  ],
                ),
              ),
            ),
          ),
          Positioned(top: 100, right: 12, child: _floatCard('100% duniamu.')),
          Positioned(
              bottom: 44,
              left: 12,
              child: _floatCard('Lebih dekat.', 'Dengan yang kamu suka.')),
          Positioned(
              bottom: 12,
              left: 16,
              child: Text('Dirancang untuk keseharianmu.',
                  style: ts(7, c: kGrey))),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    if (step == 0) {
      return Scaffold(
        body: SafeArea(
          child: Stack(children: [
            Align(
              alignment: Alignment.topRight,
              child: TextButton(
                  onPressed: () => setState(() => step = 1),
                  child: Text('Lanjut →', style: ts(12, c: kGrey))),
            ),
            Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  smartAsset('Logo.png',
                      width: 300, fallback: () => const LogoMark(size: 64)),
                ],
              ),
            ),
          ]),
        ),
      );
    }
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const LogoRow(size: 24),
                  SizedBox(
                    height: 32,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                          backgroundColor: kPurple,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(6))),
                      onPressed: () => Navigator.pushReplacement(
                          context,
                          MaterialPageRoute(
                              builder: (_) =>
                                  const AuthScreen(startLogin: false))),
                      child: Text('Mulai sekarang',
                          style: ts(10, w: FontWeight.w700, c: Colors.white)),
                    ),
                  ),
                ],
              ),
              const Divider(height: 28, color: kLine),
              const Pill('YOUR PHONE, YOUR WORLD', bg: kLavSoft),
              const SizedBox(height: 14),
              RichText(
                text: TextSpan(
                  style: ts(38, w: FontWeight.w800, h: 1.1),
                  children: const [
                    TextSpan(text: 'Duniamu, dalam\n'),
                    TextSpan(text: 'genggaman.', style: TextStyle(color: kPurple)),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                  'Selamat datang di Ponexa. Temukan inspirasi dan pilihan smartphone untuk menemani setiap sisi duniamu.',
                  style: ts(12, c: kGrey, h: 1.5)),
              const SizedBox(height: 18),
              pBtn('Jelajahi Ponexa ↗', _toShell, bg: Colors.black, h: 40, fs: 12),
              const SizedBox(height: 16),
              Row(children: [
                Container(width: 18, height: 2, color: kPurple),
                const SizedBox(width: 8),
                Text('Satu perangkat. Banyak kemungkinan.',
                    style: ts(9, c: kGrey)),
              ]),
              const SizedBox(height: 22),
              _mock(),
              const SizedBox(height: 18),
              const Divider(color: kLine),
              Row(children: [
                Text('Ponexa', style: ts(11, w: FontWeight.w700)),
                const SizedBox(width: 8),
                Text('Your Phone,Your world', style: ts(8, c: kGrey)),
                const Spacer(),
                Text('Temukan. Terhubung. Jadi dirimu.',
                    style: ts(8, c: kGrey)),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================
// 2. LOGIN & DAFTAR
// ============================================================
class AuthScreen extends StatefulWidget {
  final bool startLogin;
  const AuthScreen({super.key, this.startLogin = true});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  late bool isLogin = widget.startLogin;
  bool loading = false, hide = true, agree = false, remember = false;
  final nameC = TextEditingController();
  final emailC = TextEditingController();
  final passC = TextEditingController();

  void _toShell() => Navigator.pushReplacement(
      context, MaterialPageRoute(builder: (_) => const Shell()));

  void _snack(String t) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Future<void> _submit() async {
    if (!isLogin && !agree) {
      _snack('Setujui Syarat & Ketentuan dulu ya');
      return;
    }
    setState(() => loading = true);
    if (isLogin) {
      final r = await Api.login(emailC.text.trim(), passC.text);
      if (!mounted) return;
      setState(() => loading = false);
      if (r['code'] == 200) {
        _toShell();
      } else {
        _snack(Api.msg(r, 'Login gagal'));
      }
    } else {
      final r =
          await Api.register(nameC.text.trim(), emailC.text.trim(), passC.text);
      if (!mounted) return;
      setState(() => loading = false);
      if (r['code'] == 200 || r['code'] == 201) {
        setState(() => isLogin = true);
        _snack('Registrasi berhasil! Silakan login.');
      } else {
        _snack(Api.msg(r, 'Registrasi gagal'));
      }
    }
  }

  Widget _point(String n, String t, String s) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 26, child: Text(n, style: ts(9, c: Colors.white60))),
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t, style: ts(11, w: FontWeight.w700, c: Colors.white)),
                  Text(s, style: ts(9, c: Colors.white70)),
                ]),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SingleChildScrollView(
        child: Column(children: [
          Container(
            width: double.infinity,
            color: kPurple,
            padding: const EdgeInsets.fromLTRB(24, 48, 24, 26),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const LogoRow(light: true, sub: 'Your Phone,Your world'),
                const SizedBox(height: 30),
                Text('GADGET PILIHAN, DUNIAMU.',
                    style: ts(8, c: Colors.white70, ls: 0.6)),
                const SizedBox(height: 8),
                Text('Temukan gadget\nyang tepat\nuntukmu.',
                    style: ts(32, w: FontWeight.w800, c: Colors.white, h: 1.15)),
                const SizedBox(height: 12),
                Text(
                    'Mulai perjalananmu bersama Ponexa.\nLebih mudah memilih, lebih nyaman berbelanja.',
                    style: ts(11, c: Colors.white70, h: 1.4)),
                const SizedBox(height: 22),
                _point('01', 'Pilihan yang sesuai denganmu',
                    'Temukan gadget untuk setiap kebutuhan.'),
                _point('02', 'Simpan favoritmu',
                    'Kembali ke pilihan yang paling kamu suka.'),
                _point('03', 'Belanja lebih praktis',
                    'Kelola pesanan dalam satu akun.'),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: GestureDetector(
                    onTap: () => setState(() => isLogin = !isLogin),
                    child: RichText(
                      text: TextSpan(style: ts(10, c: kGrey), children: [
                        TextSpan(
                            text: isLogin ? 'Belum punya akun?  ' : 'Sudah punya akun?  '),
                        TextSpan(
                            text: isLogin ? 'Daftar sekarang' : 'Login',
                            style: ts(10, w: FontWeight.w600, c: kPurple)),
                      ]),
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                Text('AKUN PONEXA',
                    style: ts(8, w: FontWeight.w700, c: kPurple, ls: 0.6)),
                const SizedBox(height: 4),
                Text(isLogin ? 'Selamat datang kembali' : 'Buat akun baru',
                    style: ts(22, w: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(
                    isLogin
                        ? 'Login untuk melanjutkan perjalananmu di Ponexa.'
                        : 'Daftar dan temukan gadget favoritmu.',
                    style: ts(10.5, c: kGrey)),
                const SizedBox(height: 20),
                if (!isLogin) ...[
                  field('Nama lengkap', 'Masukkan nama lengkap', nameC),
                  const SizedBox(height: 14),
                ],
                field('Email', 'nama@email.com', emailC,
                    type: TextInputType.emailAddress),
                const SizedBox(height: 14),
                field(isLogin ? 'Kata sandi' : 'Kata sandi',
                    isLogin ? 'Masukkan kata sandi' : 'Buat kata sandi', passC,
                    obscure: hide,
                    suffix: TextButton(
                        onPressed: () => setState(() => hide = !hide),
                        child: Text(hide ? 'Lihat' : 'Tutup',
                            style: ts(10, w: FontWeight.w600, c: kPurple)))),
                if (!isLogin) ...[
                  const SizedBox(height: 4),
                  Text('Gunakan minimal 8 karakter.', style: ts(9, c: kGrey)),
                ],
                const SizedBox(height: 10),
                if (isLogin)
                  Row(children: [
                    SizedBox(
                      width: 22,
                      height: 22,
                      child: Checkbox(
                          value: remember,
                          visualDensity: VisualDensity.compact,
                          onChanged: (v) => setState(() => remember = v ?? false)),
                    ),
                    const SizedBox(width: 6),
                    Text('Ingat saya', style: ts(10, c: kGrey)),
                    const Spacer(),
                    Text('Lupa kata sandi?',
                        style: ts(10, w: FontWeight.w600, c: kPurple)),
                  ])
                else
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    SizedBox(
                      width: 22,
                      height: 22,
                      child: Checkbox(
                          value: agree,
                          visualDensity: VisualDensity.compact,
                          onChanged: (v) => setState(() => agree = v ?? false)),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: RichText(
                        text: TextSpan(style: ts(9.5, c: kGrey), children: [
                          const TextSpan(text: 'Saya menyetujui '),
                          TextSpan(text: 'Syarat & Ketentuan', style: ts(9.5, c: kPurple)),
                          const TextSpan(text: ' serta '),
                          TextSpan(text: 'Kebijakan Privasi', style: ts(9.5, c: kPurple)),
                          const TextSpan(text: ' Ponexa.'),
                        ]),
                      ),
                    ),
                  ]),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: pBtn(
                      loading
                          ? 'Memproses...'
                          : (isLogin ? 'Login' : 'Daftar sekarang'),
                      loading ? null : _submit,
                      h: 46),
                ),
                const SizedBox(height: 14),
                Center(
                  child: GestureDetector(
                    onTap: () => setState(() => isLogin = !isLogin),
                    child: RichText(
                      text: TextSpan(style: ts(10, c: kGrey), children: [
                        TextSpan(
                            text: isLogin ? 'Belum punya akun? ' : 'Sudah punya akun? '),
                        TextSpan(
                            text: isLogin ? 'Daftar' : 'Login',
                            style: ts(10, w: FontWeight.w600, c: kPurple)),
                      ]),
                    ),
                  ),
                ),
                Center(
                  child: TextButton(
                    onPressed: _toShell,
                    child: Text('Lewati, lihat produk dulu →',
                        style: ts(10, c: kGrey)),
                  ),
                ),
                const SizedBox(height: 10),
                Text('Butuh bantuan? Hubungi kami', style: ts(9, c: kGrey)),
              ],
            ),
          ),
        ]),
      ),
    );
  }
}

// ============================================================
// 3. SHELL (header + bottom nav)
// ============================================================
class Shell extends StatelessWidget {
  const Shell({super.key});

  Widget _page(int i) {
    switch (i) {
      case 0:
        return const BerandaTab();
      case 1:
        return const KatalogTab();
      case 2:
        return const CompareTab();
      case 3:
        return const CartTab();
      default:
        return const ProfileTab();
    }
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
        valueListenable: tabNotifier,
        builder: (c, idx, _) => Scaffold(
          body: SafeArea(
            child: Column(children: [
              const TopStrip(),
              const HeaderBar(),
              Expanded(child: _page(idx)),
            ]),
          ),
          bottomNavigationBar: BottomNavigationBar(
            currentIndex: idx,
            type: BottomNavigationBarType.fixed,
            selectedItemColor: kPurple,
            unselectedItemColor: kGrey,
            selectedFontSize: 10,
            unselectedFontSize: 10,
            onTap: (i) => tabNotifier.value = i,
            items: const [
              BottomNavigationBarItem(
                  icon: Icon(Icons.home_outlined), label: 'Beranda'),
              BottomNavigationBarItem(
                  icon: Icon(Icons.grid_view_rounded), label: 'Katalog'),
              BottomNavigationBarItem(
                  icon: Icon(Icons.compare_arrows_rounded), label: 'Bandingkan'),
              BottomNavigationBarItem(
                  icon: Icon(Icons.shopping_cart_outlined), label: 'Keranjang'),
              BottomNavigationBarItem(
                  icon: Icon(Icons.person_outline), label: 'Profil'),
            ],
          ),
        ),
      );
}

class TopStrip extends StatelessWidget {
  const TopStrip({super.key});
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        color: kNavy,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Row(children: [
          Expanded(
              child: Text('HP original. Garansi resmi. Siap menemani harimu.',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ts(8.5, c: Colors.white))),
          Text('Bantuan · Lacak pesanan', style: ts(8.5, c: Colors.white70)),
        ]),
      );
}

class HeaderBar extends StatelessWidget {
  const HeaderBar({super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
        child: Column(children: [
          Row(children: [
            const LogoRow(size: 26),
            const Spacer(),
            AnimatedBuilder(
              animation: cart,
              builder: (c, _) => GestureDetector(
                onTap: () => tabNotifier.value = 3,
                child: Row(children: [
                  Stack(clipBehavior: Clip.none, children: [
                    const Icon(Icons.shopping_cart_outlined, size: 20),
                    if (cart.count > 0)
                      Positioned(
                        right: -6,
                        top: -6,
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: const BoxDecoration(
                              color: kPurple, shape: BoxShape.circle),
                          child: Text('${cart.count}',
                              style: ts(8, c: Colors.white, w: FontWeight.w700)),
                        ),
                      ),
                  ]),
                  const SizedBox(width: 4),
                  Text('Keranjang', style: ts(10)),
                ]),
              ),
            ),
            const SizedBox(width: 14),
            GestureDetector(
                onTap: () => tabNotifier.value = 4,
                child: const Icon(Icons.person_outline, size: 22)),
          ]),
          const SizedBox(height: 10),
          SizedBox(
            height: 38,
            child: TextField(
              style: ts(12),
              onChanged: (v) => searchNotifier.value = v,
              onSubmitted: (_) => tabNotifier.value = 1,
              decoration: InputDecoration(
                hintText: 'Cari HP, merek, atau aksesori...',
                hintStyle: ts(11, c: kGrey),
                prefixIcon: const Icon(Icons.search, size: 18),
                filled: true,
                fillColor: const Color(0xFFF3F4F6),
                contentPadding: EdgeInsets.zero,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide.none),
              ),
            ),
          ),
        ]),
      );
}

// ============================================================
// 4. BERANDA
// ============================================================
class BerandaTab extends StatefulWidget {
  const BerandaTab({super.key});
  @override
  State<BerandaTab> createState() => _BerandaTabState();
}

class _BerandaTabState extends State<BerandaTab> {
  String brand = 'Semua';
  static const brands = ['Semua', 'Apple', 'Samsung', 'Xiaomi', 'OPPO'];

  Widget _hero() => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
            color: kLav, borderRadius: BorderRadius.circular(20)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Pill('PILIHAN BARU, CERITA BARU', bg: Colors.white),
            const SizedBox(height: 10),
            Text('Upgrade Your\nSmartphone Today',
                style: ts(30, w: FontWeight.w800, h: 1.1)),
            const SizedBox(height: 8),
            Text(
                'Temukan HP favorit untuk semua rencanamu. Pilihan lebih lengkap, harga lebih bersahabat.',
                style: ts(11, c: kGrey, h: 1.4)),
            const SizedBox(height: 14),
            pBtn('Jelajahi HP pilihan →', () => tabNotifier.value = 1,
                h: 36, fs: 11),
            const SizedBox(height: 8),
            Text('Cicilan 0% tersedia • Garansi resmi Indonesia',
                style: ts(8.5, c: kGrey)),
            const SizedBox(height: 16),
            SizedBox(
              height: 190,
              child: Stack(alignment: Alignment.center, children: [
                Positioned(
                    bottom: 10,
                    child: Container(
                        width: 230,
                        height: 34,
                        decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(40)))),
                Positioned(
                    left: 70,
                    child: Transform.rotate(
                        angle: -0.2,
                        child: miniPhone(78, 150,
                            [const Color(0xFFA78BFA), const Color(0xFF6D28D9)]))),
                Positioned(
                    right: 70,
                    child: Transform.rotate(
                        angle: 0.15,
                        child: miniPhone(78, 150,
                            [const Color(0xFFE5E7EB), const Color(0xFF9CA3AF)]))),
              ]),
            ),
          ],
        ),
      );

  Widget _benefit(IconData i, String t, String s) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
            color: const Color(0xFFF7F7FA),
            borderRadius: BorderRadius.circular(10)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                  color: kLav, borderRadius: BorderRadius.circular(8)),
              child: Icon(i, size: 15, color: kPurple),
            ),
            const SizedBox(height: 8),
            Text(t, style: ts(10.5, w: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(s, style: ts(8.5, c: kGrey, h: 1.35)),
          ],
        ),
      );

  Widget _col(String t, List<String> items) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t, style: ts(9, w: FontWeight.w700, c: Colors.white)),
          const SizedBox(height: 8),
          for (final e in items)
            Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(e, style: ts(8.5, c: Colors.white60))),
        ]),
      );

  Widget _footer() => Container(
        width: double.infinity,
        color: kNavy,
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Ponexa', style: ts(16, w: FontWeight.w700, c: Colors.white)),
            Text('Your Phone, Your World',
                style: ts(9, w: FontWeight.w600, c: Colors.white70)),
            const SizedBox(height: 8),
            Text('Temukan perangkat yang tepat untuk cerita, karya, dan keseharianmu.',
                style: ts(9, c: Colors.white60, h: 1.4)),
            const SizedBox(height: 6),
            Text('Terhubung dengan duniamu.', style: ts(8.5, c: Colors.white54)),
            const SizedBox(height: 20),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _col('Jelajahi',
                  ['Semua HP', 'Merek pilihan', 'Promo terbaru', 'Aksesori']),
              _col('Layanan pelanggan', [
                'Pusat bantuan',
                'Lacak pesanan',
                'Pengiriman & retur',
                'Garansi produk'
              ]),
              _col('Tentang kami', [
                'Tentang Ponexa',
                'Hubungi kami',
                'Tukar tambah',
                'Panduan belanja'
              ]),
            ]),
            const Divider(color: Colors.white12, height: 24),
            Text('Pembayaran mudah & aman', style: ts(8.5, c: Colors.white60)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              children: ['BCA', 'mandiri', 'VISA', 'GoPay']
                  .map((b) => Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                            color: Colors.white12,
                            borderRadius: BorderRadius.circular(4)),
                        child: Text(b,
                            style: ts(8.5, w: FontWeight.w700, c: Colors.white)),
                      ))
                  .toList(),
            ),
            const SizedBox(height: 10),
            Text('Belanja dengan tenang. Pilihanmu, prioritas kami.',
                style: ts(8.5, c: Colors.white54)),
            const Divider(color: Colors.white12, height: 24),
            Row(children: [
              Expanded(
                  child: Text('© 2026 Ponexa. Seluruh hak cipta dilindungi.',
                      style: ts(8, c: Colors.white38))),
              Text('Kebijakan privasi  ·  Syarat & ketentuan',
                  style: ts(8, c: Colors.white38)),
            ]),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) => PhonesBuilder(builder: (c, all) {
        final list = brand == 'Semua'
            ? all
            : all.where((p) => p.brand.toLowerCase() == brand.toLowerCase()).toList();
        return RefreshIndicator(
          onRefresh: () async {
            await Store.load(force: true);
            if (mounted) setState(() {});
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _hero(),
                    const SizedBox(height: 24),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Favorit untuk keseharianmu',
                                    style: ts(16, w: FontWeight.w700)),
                                const SizedBox(height: 2),
                                Text('Pilihan HP yang paling dicari. Mana yang paling kamu?',
                                    style: ts(9.5, c: kGrey)),
                              ]),
                        ),
                        GestureDetector(
                          onTap: () => tabNotifier.value = 1,
                          child: Text('Lihat semua HP →',
                              style: ts(9.5, w: FontWeight.w600, c: kPurple)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: brands.map((b) {
                          final sel = b == brand;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: GestureDetector(
                              onTap: () => setState(() => brand = b),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 7),
                                decoration: BoxDecoration(
                                  color: sel ? kPurple : Colors.white,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: sel ? kPurple : kLine),
                                ),
                                child: Text(b,
                                    style: ts(10,
                                        w: FontWeight.w600,
                                        c: sel ? Colors.white : kGrey)),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 14),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 12,
                          crossAxisSpacing: 12,
                          childAspectRatio: 0.62),
                      itemCount: list.length,
                      itemBuilder: (c, i) => ProductCard(list[i]),
                    ),
                    const SizedBox(height: 22),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                          color: Colors.black,
                          borderRadius: BorderRadius.circular(14)),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Bingung Pilih Yang Mana??',
                              style: ts(8, c: Colors.white70)),
                          const SizedBox(height: 6),
                          Text('Bandingkan HP Yang Ingin Kamu Beli.',
                              style: ts(17, w: FontWeight.w700, c: Colors.white)),
                          const SizedBox(height: 4),
                          Text('Cari Tau Perbedaan Produk',
                              style: ts(9, c: Colors.white70)),
                          const SizedBox(height: 14),
                          pBtn('Cek perbandingan →', () => tabNotifier.value = 2,
                              bg: Colors.white, fg: kInk, h: 34, fs: 10),
                        ],
                      ),
                    ),
                    const SizedBox(height: 26),
                    Text('Belanja nyaman, tanpa ragu.',
                        style: ts(16, w: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text('Dari memilih sampai tiba di tanganmu, Ponexa siap menemani.',
                        style: ts(9.5, c: kGrey)),
                    const SizedBox(height: 12),
                    GridView.count(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisCount: 2,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      childAspectRatio: 1.35,
                      children: [
                        _benefit(Icons.verified_user_outlined,
                            'Garansi resmi Indonesia',
                            'Produk 100% original dengan garansi resmi dari masing-masing merek.'),
                        _benefit(Icons.local_shipping_outlined, 'Pengiriman aman',
                            'Dikemas dengan perlindungan ekstra agar HP tiba dengan aman.'),
                        _benefit(Icons.credit_card_outlined, 'Pembayaran fleksibel',
                            'Pilih transfer, e-wallet, atau cicilan sesuai kebutuhanmu.'),
                        _benefit(Icons.headset_mic_outlined, 'Bantuan dari ahlinya',
                            'Butuh rekomendasi? Tim kami siap membantu mencari HP yang tepat.'),
                      ],
                    ),
                    const Divider(height: 36, color: kLine),
                    Text('TEMUKAN MEREK FAVORITMU',
                        style: ts(8, c: kGrey, ls: 0.6, w: FontWeight.w600)),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Apple', style: ts(13, w: FontWeight.w600, c: kGrey)),
                        Text('SAMSUNG', style: ts(13, w: FontWeight.w700, c: kGrey)),
                        Text('Xiaomi', style: ts(13, w: FontWeight.w600, c: kGrey)),
                        Text('oppo', style: ts(13, w: FontWeight.w700, c: kGrey)),
                        Text('vivo', style: ts(13, w: FontWeight.w600, c: kGrey)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text('Pilihan lengkap untuk gaya dan kebutuhan yang berbeda.',
                        style: ts(8.5, c: kGrey)),
                    const SizedBox(height: 26),
                  ],
                ),
              ),
              _footer(),
            ]),
          ),
        );
      });
}

// ============================================================
// 5. KATALOG
// ============================================================
class KatalogTab extends StatefulWidget {
  const KatalogTab({super.key});
  @override
  State<KatalogTab> createState() => _KatalogTabState();
}

class _KatalogTabState extends State<KatalogTab> {
  final selBrands = <String>{'Apple', 'Samsung', 'Xiaomi', 'OPPO'};
  String storage = 'Semua';
  String sort = 'Rekomendasi';
  final minC = TextEditingController(text: '0');
  final maxC = TextEditingController(text: '15000000');

  void _reset() => setState(() {
        selBrands
          ..clear()
          ..addAll(['Apple', 'Samsung', 'Xiaomi', 'OPPO']);
        storage = 'Semua';
        minC.text = '0';
        maxC.text = '15000000';
      });

  @override
  Widget build(BuildContext context) => PhonesBuilder(builder: (c, all) {
        return ValueListenableBuilder<String>(
          valueListenable: searchNotifier,
          builder: (c, q, _) {
            final minP = _n(minC.text);
            final maxP = _n(maxC.text) == 0 ? 999999999 : _n(maxC.text);
            var list = all.where((p) {
              final b = selBrands.any((e) => e.toLowerCase() == p.brand.toLowerCase());
              final inPrice = p.priceOf(0) >= minP && p.priceOf(0) <= maxP;
              final st = storage == 'Semua' ||
                  p.variants.any((v) => v.storage.contains(storage.replaceAll(' GB', '')));
              final qq = q.isEmpty ||
                  p.name.toLowerCase().contains(q.toLowerCase()) ||
                  p.brand.toLowerCase().contains(q.toLowerCase());
              return b && inPrice && st && qq;
            }).toList();
            if (sort == 'Harga terendah') {
              list.sort((a, b) => a.priceOf(0).compareTo(b.priceOf(0)));
            } else if (sort == 'Harga tertinggi') {
              list.sort((a, b) => b.priceOf(0).compareTo(a.priceOf(0)));
            }
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Beranda  /  Katalog Produk', style: ts(8.5, c: kGrey)),
                  const SizedBox(height: 10),
                  Text('Temukan HP pilihanmu.', style: ts(22, w: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text('Pilihan HP original dengan garansi resmi, untuk semua rencanamu.',
                      style: ts(10, c: kGrey)),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(
                        child: Text('Menampilkan ${list.length} produk',
                            style: ts(9.5, c: kGrey))),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                          border: Border.all(color: kLine),
                          borderRadius: BorderRadius.circular(8)),
                      child: DropdownButton<String>(
                        value: sort,
                        underline: const SizedBox(),
                        isDense: true,
                        style: ts(10),
                        items: ['Rekomendasi', 'Harga terendah', 'Harga tertinggi']
                            .map((e) => DropdownMenuItem(
                                value: e, child: Text('Urutkan: $e')))
                            .toList(),
                        onChanged: (v) => setState(() => sort = v ?? sort),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  Container(
                    decoration: BoxDecoration(
                        border: Border.all(color: kLine),
                        borderRadius: BorderRadius.circular(12)),
                    child: Theme(
                      data: Theme.of(context)
                          .copyWith(dividerColor: Colors.transparent),
                      child: ExpansionTile(
                        title: Text('Filter', style: ts(12, w: FontWeight.w700)),
                        trailing: GestureDetector(
                            onTap: _reset,
                            child: Text('Reset',
                                style: ts(10, w: FontWeight.w600, c: kPurple))),
                        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                        expandedCrossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Merek', style: ts(10, w: FontWeight.w700)),
                          for (final b in ['Apple', 'Samsung', 'Xiaomi', 'OPPO'])
                            SizedBox(
                              height: 30,
                              child: Row(children: [
                                SizedBox(
                                  width: 24,
                                  child: Checkbox(
                                    value: selBrands.contains(b),
                                    visualDensity: VisualDensity.compact,
                                    onChanged: (v) => setState(() {
                                      if (v == true) {
                                        selBrands.add(b);
                                      } else {
                                        selBrands.remove(b);
                                      }
                                    }),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(b, style: ts(10.5)),
                                const Spacer(),
                                Text(
                                    '${all.where((p) => p.brand.toLowerCase() == b.toLowerCase()).length}',
                                    style: ts(9, c: kGrey)),
                              ]),
                            ),
                          const SizedBox(height: 12),
                          Text('Rentang harga', style: ts(10, w: FontWeight.w700)),
                          const SizedBox(height: 6),
                          Row(children: [
                            Expanded(
                                child: field('Minimum', 'Rp0', minC,
                                    type: TextInputType.number)),
                            const SizedBox(width: 10),
                            Expanded(
                                child: field('Maksimum', 'Rp15000000', maxC,
                                    type: TextInputType.number)),
                          ]),
                          const SizedBox(height: 12),
                          Text('Penyimpanan', style: ts(10, w: FontWeight.w700)),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            children: ['Semua', '128 GB', '256 GB'].map((s) {
                              final sel = storage == s;
                              return GestureDetector(
                                onTap: () => setState(() => storage = s),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                      color: sel ? kPurple : kLavSoft,
                                      borderRadius: BorderRadius.circular(6)),
                                  child: Text(s,
                                      style: ts(9.5,
                                          w: FontWeight.w600,
                                          c: sel ? Colors.white : kGrey)),
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (list.isEmpty)
                    Padding(
                        padding: const EdgeInsets.all(30),
                        child: Center(
                            child: Text('Produk tidak ditemukan.',
                                style: ts(12, c: kGrey))))
                  else
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 12,
                          crossAxisSpacing: 12,
                          childAspectRatio: 0.62),
                      itemCount: list.length,
                      itemBuilder: (c, i) => ProductCard(list[i]),
                    ),
                ],
              ),
            );
          },
        );
      });
}

// ============================================================
// 6. DETAIL PRODUK
// ============================================================
class DetailScreen extends StatefulWidget {
  final Phone p;
  const DetailScreen(this.p, {super.key});
  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  int vi = 0, qty = 1, tab = 0;

  Phone get p => widget.p;

  @override
  Widget build(BuildContext context) {
    final vs = p.variants;
    final cur = vs.isNotEmpty ? vs[vi] : const Variant();
    final storages = vs.map((e) => e.storage).toSet().toList();
    final sameStorage = <int>[];
    for (var i = 0; i < vs.length; i++) {
      if (vs[i].storage == cur.storage) sameStorage.add(i);
    }
    final price = p.priceOf(vi);
    final save = p.listPrice - price;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        titleSpacing: 0,
        title: const LogoRow(size: 24),
        actions: [
          TextButton(
              onPressed: () {
                tabNotifier.value = 2;
                Navigator.pop(context);
              },
              child: Text('Cek perbandingan →',
                  style: ts(10, w: FontWeight.w700))),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Beranda  /  Katalog Produk  /  ${p.name}',
                style: ts(8.5, c: kGrey)),
            const SizedBox(height: 12),
            Stack(children: [
              PhoneArt(p, height: 230),
              if (p.badge.isNotEmpty && p.asset.isEmpty)
                Positioned(top: 10, left: 10, child: Pill(p.badge)),
            ]),
            const SizedBox(height: 8),
            Text('${p.name} · ${p.specLine(vi)}', style: ts(10, w: FontWeight.w600)),
            Text('Foto produk', style: ts(8.5, c: kGrey)),
            const SizedBox(height: 4),
            Text('100% original · Garansi resmi Indonesia',
                style: ts(9, c: kGrey)),
            const SizedBox(height: 16),
            Text(p.brand.toUpperCase(),
                style: ts(9, w: FontWeight.w700, c: kPurple)),
            const SizedBox(height: 2),
            Text(p.name, style: ts(26, w: FontWeight.w800, h: 1.15)),
            const SizedBox(height: 4),
            Text('★ ${p.rating}  ·  Garansi resmi Indonesia',
                style: ts(10, c: kGrey)),
            const SizedBox(height: 10),
            Text(rupiah(price), style: ts(26, w: FontWeight.w800)),
            if (save > 0)
              Row(children: [
                Text(rupiah(p.listPrice),
                    style: ts(10, c: kGrey, d: TextDecoration.lineThrough)),
                const SizedBox(width: 8),
                Pill(save >= 1000000
                    ? 'Hemat ${(save / 1000000).toStringAsFixed(1)} jt'
                    : 'Hemat Rp${(save / 1000).round()} rb'),
              ]),
            const Divider(height: 28, color: kLine),
            if (vs.isNotEmpty) ...[
              Text('Penyimpanan', style: ts(10, w: FontWeight.w700)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: storages.map((s) {
                  final sel = s == cur.storage;
                  return GestureDetector(
                    onTap: () =>
                        setState(() => vi = vs.indexWhere((e) => e.storage == s)),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 7),
                      decoration: BoxDecoration(
                          color: sel ? kLavSoft : Colors.white,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: sel ? kPurple : kLine)),
                      child: Text(s,
                          style: ts(10,
                              w: FontWeight.w700, c: sel ? kPurple : kGrey)),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              Text('Warna: ${cur.color}', style: ts(10, w: FontWeight.w700)),
              const SizedBox(height: 8),
              Row(
                children: sameStorage.map((i) {
                  final sel = i == vi;
                  return GestureDetector(
                    onTap: () => setState(() => vi = i),
                    child: Container(
                      margin: const EdgeInsets.only(right: 10),
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                              color: sel ? kPurple : Colors.transparent,
                              width: 1.5)),
                      child: Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                            color: colorFromName(vs[i].color),
                            shape: BoxShape.circle,
                            border: Border.all(color: kLine)),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
            ],
            Row(children: [
              Text('Jumlah', style: ts(10, w: FontWeight.w700)),
              const SizedBox(width: 14),
              Container(
                decoration: BoxDecoration(
                    border: Border.all(color: kLine),
                    borderRadius: BorderRadius.circular(8)),
                child: Row(children: [
                  IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.remove, size: 14),
                      onPressed: () =>
                          setState(() => qty = qty > 1 ? qty - 1 : 1)),
                  Text('$qty', style: ts(11)),
                  IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.add, size: 14),
                      onPressed: () => setState(() => qty++)),
                ]),
              ),
            ]),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(
                  child: pBtn('Tambah ke keranjang',
                      () => addToCartEverywhere(context, p, vi, qty),
                      outline: true, h: 44, fs: 11)),
              const SizedBox(width: 10),
              Expanded(
                  child: pBtn('Beli sekarang', () async {
                await addToCartEverywhere(context, p, vi, qty);
                tabNotifier.value = 3;
                if (context.mounted) Navigator.pop(context);
              }, h: 44, fs: 11)),
            ]),
            const Divider(height: 34, color: kLine),
            Row(children: [
              for (final e in [
                MapEntry(0, 'Deskripsi produk'),
                MapEntry(1, 'Spesifikasi'),
                MapEntry(2, 'Ulasan (${p.rating})'),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 20),
                  child: GestureDetector(
                    onTap: () => setState(() => tab = e.key),
                    child: Container(
                      padding: const EdgeInsets.only(bottom: 6),
                      decoration: BoxDecoration(
                          border: Border(
                              bottom: BorderSide(
                                  color: tab == e.key ? kPurple : Colors.transparent,
                                  width: 2))),
                      child: Text(e.value,
                          style: ts(10.5,
                              w: FontWeight.w600,
                              c: tab == e.key ? kPurple : kGrey)),
                    ),
                  ),
                ),
            ]),
            const SizedBox(height: 12),
            if (tab == 0) ...[
              Text('Kenali ${p.name} lebih dekat.',
                  style: ts(14, w: FontWeight.w700)),
              const SizedBox(height: 6),
              Text(
                  p.desc.isNotEmpty
                      ? p.desc
                      : 'Smartphone resmi dengan performa tinggi dan garansi resmi.',
                  style: ts(10.5, c: kGrey, h: 1.5)),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                    color: const Color(0xFFF7F7FA),
                    borderRadius: BorderRadius.circular(10)),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _spec('LAYAR', p.screen),
                    _spec('CHIP', p.chip),
                    _spec('KAMERA', p.camera),
                  ],
                ),
              ),
            ] else if (tab == 1) ...[
              for (final e in [
                MapEntry('RAM', p.ram),
                MapEntry('Chipset', p.chip),
                MapEntry('Layar', p.screen),
                MapEntry('Kamera utama', p.camera),
                MapEntry('Baterai', p.battery),
                MapEntry('Pengisian', p.charging),
              ])
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(children: [
                    SizedBox(
                        width: 110,
                        child: Text(e.key, style: ts(10.5, c: kGrey))),
                    Expanded(child: Text(e.value, style: ts(10.5, w: FontWeight.w600))),
                  ]),
                ),
            ] else
              Text('★ ${p.rating} dari 128 ulasan pembeli. Garansi resmi Indonesia.',
                  style: ts(10.5, c: kGrey)),
          ],
        ),
      ),
    );
  }

  Widget _spec(String l, String v) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l, style: ts(7.5, c: kGrey, ls: 0.5)),
          const SizedBox(height: 3),
          Text(v, style: ts(10.5, w: FontWeight.w700)),
        ]),
      );
}

// ============================================================
// 7. BANDINGKAN
// ============================================================
class _CmpRow {
  final String label;
  final String Function(Phone) get;
  const _CmpRow(this.label, this.get);
}

class CompareTab extends StatefulWidget {
  const CompareTab({super.key});
  @override
  State<CompareTab> createState() => _CompareTabState();
}

class _CompareTabState extends State<CompareTab> {
  List<int> picks = [];

  Future<void> _pick(List<Phone> all, int? replaceAt) async {
    final i = await showModalBottomSheet<int>(
      context: context,
      builder: (c) => ListView(
        children: [
          for (var k = 0; k < all.length; k++)
            ListTile(
              title: Text(all[k].name, style: ts(12, w: FontWeight.w600)),
              subtitle: Text(rupiah(all[k].priceOf(0)), style: ts(10, c: kGrey)),
              onTap: () => Navigator.pop(c, k),
            ),
        ],
      ),
    );
    if (i == null) return;
    setState(() {
      if (replaceAt != null) {
        picks[replaceAt] = i;
      } else {
        picks.add(i);
      }
    });
  }

  Widget _card(List<Phone> all, int slot) {
    final p = all[picks[slot]];
    return Container(
      width: 150,
      margin: const EdgeInsets.only(right: 10),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
          border: Border.all(color: kLine),
          borderRadius: BorderRadius.circular(12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
              child: Text(p.brand.toUpperCase(), style: ts(7.5, c: kGrey))),
          GestureDetector(
              onTap: () => setState(() => picks.removeAt(slot)),
              child: const Icon(Icons.close, size: 13, color: kGrey)),
        ]),
        if (p.badge.isNotEmpty && p.asset.isEmpty) Pill(p.badge),
        const SizedBox(height: 4),
        PhoneArt(p, height: 80),
        const SizedBox(height: 6),
        Text(p.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: ts(10.5, w: FontWeight.w700)),
        Text(p.specLine(0), style: ts(8, c: kGrey)),
        const SizedBox(height: 4),
        Text(rupiah(p.priceOf(0)), style: ts(13, w: FontWeight.w800)),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: pBtn('Ganti perangkat', () => _pick(all, slot),
              bg: kBlue, outline: slot != 0, h: 30, fs: 9),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => PhonesBuilder(builder: (c, all) {
        if (picks.isEmpty) {
          picks = List.generate(all.length < 3 ? all.length : 3, (i) => i);
        }
        picks = picks.where((e) => e < all.length).toList();
        final chosen = picks.map((i) => all[i]).toList();
        final sections = <String, List<_CmpRow>>{
          'Layar': [
            _CmpRow('Ukuran layar', (p) => p.screen),
            _CmpRow('Teknologi panel', (p) => p.panel),
            _CmpRow('Refresh rate', (p) => p.refresh),
          ],
          'Performa & penyimpanan': [
            _CmpRow('Chipset', (p) => p.chip),
            _CmpRow('RAM', (p) => p.ram),
            _CmpRow('Penyimpanan dipilih',
                (p) => p.variants.isNotEmpty ? p.variants.first.storage : '-'),
          ],
          'Kamera belakang': [
            _CmpRow('Kamera utama', (p) => p.camera),
            _CmpRow('Ultrawide', (p) => p.ultrawide),
            _CmpRow('Telefoto optik', (p) => p.tele),
          ],
          'Baterai & pengisian': [
            _CmpRow('Kapasitas baterai', (p) => p.battery),
            _CmpRow('Pengisian kabel maks.', (p) => p.charging),
          ],
        };
        const lw = 110.0, cw = 120.0;
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Tiga kandidat.\nSatu pilihan.',
                  style: ts(24, w: FontWeight.w800, h: 1.15)),
              const SizedBox(height: 6),
              Text(
                  'Lihat yang benar-benar penting, dari performa hingga daya tahan. Tanpa bolak-balik tab.',
                  style: ts(10, c: kGrey, h: 1.4)),
              const SizedBox(height: 14),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (var i = 0; i < chosen.length; i++) _card(all, i),
                  if (picks.length < 4)
                    GestureDetector(
                      onTap: () => _pick(all, null),
                      child: Container(
                        width: 150,
                        height: 250,
                        decoration: BoxDecoration(
                            border: Border.all(color: kLine),
                            borderRadius: BorderRadius.circular(12)),
                        child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                width: 54,
                                height: 54,
                                decoration: BoxDecoration(
                                    color: const Color(0xFFF4F4F7),
                                    borderRadius: BorderRadius.circular(12)),
                                child: const Icon(Icons.add, color: kGrey),
                              ),
                              const SizedBox(height: 14),
                              Text('Cari Perangkat',
                                  style: ts(10, w: FontWeight.w600)),
                            ]),
                      ),
                    ),
                ]),
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    color: kLavSoft, borderRadius: BorderRadius.circular(10)),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Pilih dengan lebih yakin',
                          style: ts(11, w: FontWeight.w700, c: kPurple)),
                      const SizedBox(height: 4),
                      Text(
                          'Angka tertinggi belum tentu paling cocok. Sesuaikan dengan kebutuhan dan anggaranmu.',
                          style: ts(9.5, c: kGrey, h: 1.4)),
                    ]),
              ),
              const SizedBox(height: 16),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Container(
                  width: lw + cw * chosen.length,
                  decoration: BoxDecoration(
                      border: Border.all(color: kLine),
                      borderRadius: BorderRadius.circular(10)),
                  child: Column(children: [
                    Row(children: [
                      SizedBox(
                          width: lw,
                          child: Padding(
                              padding: const EdgeInsets.all(10),
                              child: Text('Spesifikasi',
                                  style: ts(10, w: FontWeight.w700)))),
                      for (final p in chosen)
                        SizedBox(
                            width: cw,
                            child: Padding(
                                padding: const EdgeInsets.all(10),
                                child: Text(p.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: ts(10, w: FontWeight.w700)))),
                    ]),
                    for (final s in sections.entries) ...[
                      Container(
                        width: double.infinity,
                        color: const Color(0xFFF3F4F6),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        child: Text(s.key,
                            style: ts(9, w: FontWeight.w700, c: kGrey)),
                      ),
                      for (final r in s.value)
                        Container(
                          decoration: const BoxDecoration(
                              border: Border(top: BorderSide(color: kLine))),
                          child: Row(children: [
                            SizedBox(
                                width: lw,
                                child: Padding(
                                    padding: const EdgeInsets.all(10),
                                    child: Text(r.label,
                                        style: ts(9, c: kGrey)))),
                            for (final p in chosen)
                              SizedBox(
                                  width: cw,
                                  child: Padding(
                                      padding: const EdgeInsets.all(10),
                                      child: Text(r.get(p),
                                          style: ts(9.5, w: FontWeight.w600)))),
                          ]),
                        ),
                    ],
                  ]),
                ),
              ),
            ],
          ),
        );
      });
}

// ============================================================
// 8. KERANJANG
// ============================================================
class CartTab extends StatefulWidget {
  const CartTab({super.key});
  @override
  State<CartTab> createState() => _CartTabState();
}

class _CartTabState extends State<CartTab> {
  bool busy = false;

  Future<void> _checkout() async {
    final t = await Api.token();
    if (!mounted) return;
    if (t == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Silakan login dulu di menu Profil')));
      tabNotifier.value = 4;
      return;
    }
    setState(() => busy = true);
    final ok = await Api.checkout();
    if (!mounted) return;
    setState(() => busy = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(ok ? 'Checkout berhasil!' : 'Checkout gagal, coba lagi')));
    if (ok) cart.removeSelected();
  }

  Widget _info(String t, String s) => Expanded(
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
              color: const Color(0xFFF7F7FA),
              borderRadius: BorderRadius.circular(8)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t, style: ts(9, w: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(s, style: ts(7.5, c: kGrey, h: 1.3)),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: cart,
        builder: (c, _) {
          final items = cart.items;
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Beranda  /  Keranjang', style: ts(8.5, c: kGrey)),
                const SizedBox(height: 10),
                Text('Keranjang belanjamu', style: ts(22, w: FontWeight.w800)),
                Text('${items.length} pilihan terbaik, siap jadi milikmu.',
                    style: ts(10, c: kGrey)),
                const SizedBox(height: 14),
                if (items.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 40),
                    decoration: BoxDecoration(
                        border: Border.all(color: kLine),
                        borderRadius: BorderRadius.circular(12)),
                    child: Column(children: [
                      const Icon(Icons.shopping_cart_outlined,
                          size: 36, color: kGrey),
                      const SizedBox(height: 10),
                      Text('Keranjang masih kosong', style: ts(12, c: kGrey)),
                      const SizedBox(height: 12),
                      pBtn('Mulai belanja', () => tabNotifier.value = 1,
                          h: 36, fs: 11),
                    ]),
                  )
                else ...[
                  Row(children: [
                    SizedBox(
                      width: 24,
                      child: Checkbox(
                        value: items.every((e) => e.selected),
                        visualDensity: VisualDensity.compact,
                        onChanged: (v) {
                          for (final e in items) {
                            e.selected = v ?? false;
                          }
                          cart.touch();
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text('Pilih semua (${items.length} produk)',
                        style: ts(10, w: FontWeight.w600)),
                    const Spacer(),
                    GestureDetector(
                        onTap: cart.removeSelected,
                        child: Text('Hapus pilihan', style: ts(9.5, c: kGrey))),
                  ]),
                  const SizedBox(height: 10),
                  for (final it in items)
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                          border: Border.all(color: kLine),
                          borderRadius: BorderRadius.circular(12)),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        SizedBox(
                          width: 24,
                          child: Checkbox(
                              value: it.selected,
                              visualDensity: VisualDensity.compact,
                              onChanged: (v) {
                                it.selected = v ?? false;
                                cart.touch();
                              }),
                        ),
                        SizedBox(
                            width: 78,
                            child: PhoneArt(it.phone, height: 64, compact: true)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(it.phone.name,
                                    style: ts(11, w: FontWeight.w700)),
                                Text(it.phone.specLine(it.vi),
                                    style: ts(8.5, c: kGrey)),
                                Text('Garansi resmi Indonesia',
                                    style: ts(8.5, c: kGrey)),
                                const SizedBox(height: 6),
                                Row(children: [
                                  Container(
                                    decoration: BoxDecoration(
                                        border: Border.all(color: kLine),
                                        borderRadius: BorderRadius.circular(6)),
                                    child: Row(children: [
                                      InkWell(
                                          onTap: () {
                                            if (it.qty > 1) it.qty--;
                                            cart.touch();
                                          },
                                          child: const Padding(
                                              padding: EdgeInsets.all(5),
                                              child: Icon(Icons.remove, size: 12))),
                                      Text('${it.qty}', style: ts(10)),
                                      InkWell(
                                          onTap: () {
                                            it.qty++;
                                            cart.touch();
                                          },
                                          child: const Padding(
                                              padding: EdgeInsets.all(5),
                                              child: Icon(Icons.add, size: 12))),
                                    ]),
                                  ),
                                  const SizedBox(width: 10),
                                  GestureDetector(
                                      onTap: () => cart.remove(it),
                                      child: Text('Hapus',
                                          style: ts(9, c: kGrey))),
                                ]),
                              ]),
                        ),
                        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                          Text(rupiah(it.unit),
                              style: ts(11, w: FontWeight.w800)),
                          if (it.phone.listPrice > it.unit)
                            Text(rupiah(it.phone.listPrice),
                                style: ts(8, c: kGrey, d: TextDecoration.lineThrough)),
                        ]),
                      ]),
                    ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                        border: Border.all(color: kLine),
                        borderRadius: BorderRadius.circular(12)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Ringkasan belanja',
                            style: ts(13, w: FontWeight.w700)),
                        const Divider(height: 22, color: kLine),
                        Row(children: [
                          Text('Harga awal (${cart.selected.length} produk)',
                              style: ts(9.5, c: kGrey)),
                          const Spacer(),
                          Text(rupiah(cart.original), style: ts(9.5)),
                        ]),
                        const SizedBox(height: 6),
                        Row(children: [
                          Text('Hemat belanja', style: ts(9.5, c: kGrey)),
                          const Spacer(),
                          Text('-${rupiah(cart.original - cart.total)}',
                              style: ts(9.5, c: kPurple)),
                        ]),
                        const Divider(height: 22, color: kLine),
                        Row(children: [
                          Text('Total belanja', style: ts(10, w: FontWeight.w700)),
                          const Spacer(),
                          Text(rupiah(cart.total),
                              style: ts(18, w: FontWeight.w800)),
                        ]),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                              color: const Color(0xFFF3F4F6),
                              borderRadius: BorderRadius.circular(6)),
                          child: Text(
                              'Ongkir dihitung saat checkout, sesuai alamat dan layanan pengiriman.',
                              style: ts(8, c: kGrey)),
                        ),
                        const SizedBox(height: 10),
                        Row(children: [
                          Expanded(
                            child: SizedBox(
                              height: 34,
                              child: TextField(
                                style: ts(10),
                                decoration: InputDecoration(
                                  hintText: 'Masukkan kode promo',
                                  hintStyle: ts(9, c: kGrey),
                                  isDense: true,
                                  border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(6),
                                      borderSide:
                                          const BorderSide(color: kLine)),
                                ),
                              ),
                            ),
                          ),
                          TextButton(
                              onPressed: () {},
                              child: Text('Terapkan',
                                  style: ts(10, w: FontWeight.w700, c: kPurple))),
                        ]),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: pBtn(
                              busy
                                  ? 'Memproses...'
                                  : 'Lanjut ke checkout (${cart.selected.length})',
                              (busy || cart.selected.isEmpty) ? null : _checkout,
                              h: 44,
                              fs: 11),
                        ),
                        const SizedBox(height: 8),
                        Text('Pastikan produk dan jumlah sudah sesuai.',
                            style: ts(8, c: kGrey)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(children: [
                    _info('Garansi resmi',
                        'Produk original dengan garansi resmi Indonesia.'),
                    const SizedBox(width: 8),
                    _info('Pengiriman aman',
                        'Dikemas dengan perlindungan ekstra untuk perjalanan.'),
                    const SizedBox(width: 8),
                    _info('Pembayaran fleksibel',
                        'Pilihan metode pembayaran tersedia saat checkout.'),
                  ]),
                  const SizedBox(height: 14),
                  GestureDetector(
                      onTap: () => tabNotifier.value = 1,
                      child: Text('← Lanjut belanja',
                          style: ts(10, w: FontWeight.w600, c: kPurple))),
                ],
              ],
            ),
          );
        },
      );
}

// ============================================================
// 9. PROFIL
// ============================================================
class ProfileTab extends StatefulWidget {
  const ProfileTab({super.key});
  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  int menu = 0;
  late Future<Map<String, dynamic>?> fut = Api.getProfile();
  final nameC = TextEditingController();
  final nickC = TextEditingController();
  final emailC = TextEditingController();
  final phoneC = TextEditingController();
  final birthC = TextEditingController();
  final genderC = TextEditingController();
  bool filled = false;

  Widget _menuItem(int i, String t, {bool red = false}) => GestureDetector(
        onTap: () => setState(() => menu = i),
        child: Container(
          margin: const EdgeInsets.only(right: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
              color: menu == i ? kLav : Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: menu == i ? kLav : kLine)),
          child: Text(t,
              style: ts(10,
                  w: FontWeight.w600,
                  c: red ? Colors.red : (menu == i ? kPurple : kInk))),
        ),
      );

  @override
  Widget build(BuildContext context) =>
      FutureBuilder<Map<String, dynamic>?>(
        future: fut,
        builder: (c, s) {
          if (s.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final u = s.data;
          if (u == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(30),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  smartAsset('Logo.png',
                      width: 170, fallback: () => const LogoMark(size: 48)),
                  const SizedBox(height: 14),
                  Text('Masuk ke akun Ponexa',
                      style: ts(16, w: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text('Login untuk melihat profil dan pesananmu.',
                      style: ts(10, c: kGrey)),
                  const SizedBox(height: 16),
                  pBtn('Login / Daftar', () => Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(builder: (_) => const AuthScreen()))),
                ]),
              ),
            );
          }
          if (!filled) {
            filled = true;
            nameC.text = '${u['name'] ?? ''}';
            emailC.text = '${u['email'] ?? ''}';
            nickC.text = '${u['name'] ?? ''}'.split(' ').first;
            phoneC.text = '${u['phone'] ?? ''}';
          }
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Expanded(
                      child: Text('Beranda  /  Akun saya  /  Profil',
                          style: ts(8.5, c: kGrey))),
                  GestureDetector(
                    onTap: () => Navigator.push(context,
                        MaterialPageRoute(builder: (_) => const AdminScreen())),
                    child: Text('Admin', style: ts(9, c: kPurple)),
                  ),
                ]),
                const SizedBox(height: 10),
                Text('Profil saya', style: ts(22, w: FontWeight.w800)),
                Text('Kelola informasi pribadimu untuk pengalaman belanja yang lebih nyaman.',
                    style: ts(10, c: kGrey)),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                      border: Border.all(color: kLine),
                      borderRadius: BorderRadius.circular(12)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('AKUN PONEXA', style: ts(7.5, c: kGrey, ls: 0.6)),
                    const SizedBox(height: 4),
                    Text('${u['name'] ?? 'Pengguna Ponexa'}',
                        style: ts(16, w: FontWeight.w800)),
                    Text('Member sejak November 2026',
                        style: ts(8.5, c: kGrey)),
                  ]),
                ),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: [
                    _menuItem(0, 'Profil saya'),
                    _menuItem(1, 'Pesanan saya'),
                    _menuItem(2, 'Alamat pengiriman'),
                    _menuItem(3, 'Wishlist'),
                    _menuItem(4, 'Keamanan akun'),
                  ]),
                ),
                const SizedBox(height: 14),
                if (menu == 0) _info(u) else if (menu == 1) _orders() else
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(30),
                    decoration: BoxDecoration(
                        border: Border.all(color: kLine),
                        borderRadius: BorderRadius.circular(12)),
                    child: Center(
                        child: Text('Segera hadir', style: ts(11, c: kGrey))),
                  ),
                const SizedBox(height: 16),
                GestureDetector(
                  onTap: () async {
                    await Api.logout();
                    if (!context.mounted) return;
                    Navigator.pushReplacement(context,
                        MaterialPageRoute(builder: (_) => const AuthScreen()));
                  },
                  child: Text('Keluar dari akun',
                      style: ts(11, w: FontWeight.w600, c: Colors.red)),
                ),
                const SizedBox(height: 10),
                Text('Data pribadimu hanya digunakan untuk kebutuhan akun dan pesanan.',
                    style: ts(8.5, c: kGrey)),
              ],
            ),
          );
        },
      );

  Widget _info(Map<String, dynamic> u) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            border: Border.all(color: kLine),
            borderRadius: BorderRadius.circular(12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
                child: Text('Informasi pribadi',
                    style: ts(14, w: FontWeight.w700))),
            const Pill('Akun aktif'),
          ]),
          const SizedBox(height: 2),
          Text('Pastikan data di bawah ini sudah sesuai.',
              style: ts(9, c: kGrey)),
          const SizedBox(height: 14),
          field('Nama lengkap', 'Nama lengkap', nameC),
          const SizedBox(height: 12),
          field('Nama panggilan', 'Nama panggilan', nickC),
          const SizedBox(height: 12),
          field('Email', 'email@contoh.com', emailC),
          const SizedBox(height: 4),
          Text('Email digunakan untuk menerima informasi pesanan.',
              style: ts(8, c: kGrey)),
          const SizedBox(height: 12),
          field('Nomor handphone', '0812 3456 7890', phoneC,
              type: TextInputType.phone),
          const SizedBox(height: 12),
          field('Tanggal lahir', '12 Agustus 1998', birthC),
          const SizedBox(height: 12),
          field('Jenis kelamin', 'Laki-laki / Perempuan', genderC),
          const Divider(height: 28, color: kLine),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            pBtn('Batal', () {}, bg: kInk, outline: true, h: 36, fs: 10),
            const SizedBox(width: 8),
            pBtn('Simpan perubahan', () {
              ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Perubahan disimpan')));
            }, h: 36, fs: 10),
          ]),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
                color: const Color(0xFFF7F7FA),
                borderRadius: BorderRadius.circular(8)),
            child: Row(children: [
              Expanded(
                  child: Text('Jaga keamanan akunmu. Perbarui kata sandi secara berkala.',
                      style: ts(8.5, c: kGrey))),
              Text('Ubah kata sandi',
                  style: ts(8.5, w: FontWeight.w700, c: kPurple)),
            ]),
          ),
        ]),
      );

  Widget _orders() => FutureBuilder<List<dynamic>>(
        future: Api.getOrders(),
        builder: (c, s) {
          if (!s.hasData) {
            return const Padding(
                padding: EdgeInsets.all(20),
                child: Center(child: CircularProgressIndicator()));
          }
          final o = s.data!;
          if (o.isEmpty) {
            return Container(
              width: double.infinity,
              padding: const EdgeInsets.all(30),
              decoration: BoxDecoration(
                  border: Border.all(color: kLine),
                  borderRadius: BorderRadius.circular(12)),
              child: Center(
                  child: Text('Belum ada riwayat pesanan.',
                      style: ts(11, c: kGrey))),
            );
          }
          return Column(
            children: o.map((e) {
              final m = e is Map ? e : {};
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    border: Border.all(color: kLine),
                    borderRadius: BorderRadius.circular(10)),
                child: Row(children: [
                  Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Order #${m['id'] ?? '-'}',
                              style: ts(11, w: FontWeight.w700)),
                          Text('Status: ${m['status'] ?? 'Diproses'}',
                              style: ts(9, c: kGrey)),
                        ]),
                  ),
                  Text(rupiah(_n(m['total_amount'] ?? m['total'] ?? 0)),
                      style: ts(11, w: FontWeight.w800, c: kPurple)),
                ]),
              );
            }).toList(),
          );
        },
      );
}

// ============================================================
// 10. ADMIN (tampilan sesuai desain, data contoh)
// ============================================================
class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});
  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  int tab = 0;

  Widget _stat(String l, String v, {bool dark = false, String? note}) =>
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: dark ? kPurple : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: dark ? kPurple : kLine)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l, style: ts(9, c: dark ? Colors.white70 : kGrey)),
          const SizedBox(height: 6),
          Text(v,
              style: ts(dark ? 17 : 20,
                  w: FontWeight.w800, c: dark ? Colors.white : kInk)),
          if (note != null)
            Text(note, style: ts(8, c: dark ? Colors.white70 : kGrey)),
        ]),
      );

  Widget _status(String s) {
    final m = {
      'Diproses': [const Color(0xFFEDE9FE), kPurple],
      'Dikirim': [const Color(0xFFDBEAFE), kBlue],
      'Selesai': [const Color(0xFFD1FAE5), const Color(0xFF047857)],
      'Menunggu bayar': [const Color(0xFFFEF3C7), const Color(0xFFB45309)],
    };
    final c = m[s] ?? [kLav, kPurple];
    return Pill(s, bg: c[0], fg: c[1]);
  }

  @override
  Widget build(BuildContext context) {
    final orders = const [
      ['#PX-1048', 'Nadia Putri', 'Apple iPhone 15', '7 Jun 2025', 'Rp11.249.000', 'Diproses'],
      ['#PX-1047', 'Rizky Pratama', 'Samsung Galaxy A55 5G', '7 Jun 2025', 'Rp5.499.000', 'Dikirim'],
      ['#PX-1046', 'Ayu Lestari', 'Redmi Note 13 Pro 5G', '6 Jun 2025', 'Rp3.799.000', 'Selesai'],
      ['#PX-1045', 'Dimas Saputra', 'Apple iPhone 15', '6 Jun 2025', 'Rp11.249.000', 'Menunggu bayar'],
    ];
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        titleSpacing: 0,
        title: const LogoRow(size: 24, sub: 'ADMIN TOKO'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            for (final e in ['Ringkasan', 'Pesanan', 'Produk'].asMap().entries)
              GestureDetector(
                onTap: () => setState(() => tab = e.key),
                child: Container(
                  margin: const EdgeInsets.only(right: 8),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                  decoration: BoxDecoration(
                      color: tab == e.key ? kLav : Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: tab == e.key ? kLav : kLine)),
                  child: Text(e.value,
                      style: ts(10,
                          w: FontWeight.w600,
                          c: tab == e.key ? kPurple : kGrey)),
                ),
              ),
          ]),
          const SizedBox(height: 14),
          if (tab == 0) ...[
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.7,
              children: [
                _stat('Pendapatan bersih', 'Rp128.450.000',
                    dark: true, note: '+12,8% vs. pekan lalu'),
                _stat('Pesanan masuk', '248', note: '+8,2% vs. pekan lalu'),
                _stat('Unit terjual', '312', note: '+11,6% vs. pekan lalu'),
                _stat('Produk stok menipis', '3', note: 'Perlu restok'),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                  border: Border.all(color: kLine),
                  borderRadius: BorderRadius.circular(12)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Tren penjualan', style: ts(12, w: FontWeight.w700)),
                Text('Pendapatan bersih per hari', style: ts(8.5, c: kGrey)),
                const SizedBox(height: 10),
                SizedBox(
                  height: 120,
                  width: double.infinity,
                  child: CustomPaint(painter: _LinePainter()),
                ),
              ]),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                  border: Border.all(color: kLine),
                  borderRadius: BorderRadius.circular(12)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text('Stok menipis', style: ts(12, w: FontWeight.w700))),
                  const Pill('3 produk', bg: Color(0xFFFEF3C7), fg: Color(0xFFB45309)),
                ]),
                const SizedBox(height: 8),
                for (final e in [
                  ['Apple iPhone 15', '2 unit'],
                  ['Samsung Galaxy A55 5G', '2 unit'],
                  ['Redmi Note 13 Pro 5G', '5 unit'],
                ])
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(children: [
                      Expanded(child: Text(e[0], style: ts(10, w: FontWeight.w600))),
                      Pill(e[1], bg: const Color(0xFFFEE2E2), fg: Colors.red),
                    ]),
                  ),
                const SizedBox(height: 6),
                GestureDetector(
                  onTap: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const StockScreen())),
                  child: Text('Kelola stok →',
                      style: ts(10, w: FontWeight.w700, c: kPurple)),
                ),
              ]),
            ),
          ] else if (tab == 1) ...[
            Text('Pesanan', style: ts(20, w: FontWeight.w800)),
            const SizedBox(height: 8),
            Text('Pesanan terbaru', style: ts(12, w: FontWeight.w700)),
            Text('Empat pesanan terakhir dalam periode ini.',
                style: ts(9, c: kGrey)),
            const SizedBox(height: 10),
            for (final o in orders)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    border: Border.all(color: kLine),
                    borderRadius: BorderRadius.circular(10)),
                child: Row(children: [
                  Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${o[0]}  ·  ${o[1]}',
                              style: ts(10, w: FontWeight.w700)),
                          Text('${o[2]}', style: ts(9, c: kGrey)),
                          Text('${o[3]}', style: ts(8.5, c: kGrey)),
                        ]),
                  ),
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text(o[4], style: ts(10.5, w: FontWeight.w800)),
                    const SizedBox(height: 4),
                    _status(o[5]),
                  ]),
                ]),
              ),
          ] else ...[
            Text('Produk', style: ts(20, w: FontWeight.w800)),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: _stat('Save Products', '178+')),
              const SizedBox(width: 10),
              Expanded(child: _stat('Stock Products', '20+')),
              const SizedBox(width: 10),
              Expanded(child: _stat('Produk terjual', '190+')),
            ]),
            const SizedBox(height: 14),
            pBtn('Kelola stok →', () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const StockScreen())),
                h: 40, fs: 11),
          ],
        ]),
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final pts = [0.7, 0.55, 0.6, 0.4, 0.5, 0.45, 0.2];
    final path = Path();
    final fill = Path();
    for (var i = 0; i < pts.length; i++) {
      final x = size.width * i / (pts.length - 1);
      final y = size.height * pts[i];
      if (i == 0) {
        path.moveTo(x, y);
        fill.moveTo(x, size.height);
        fill.lineTo(x, y);
      } else {
        path.lineTo(x, y);
        fill.lineTo(x, y);
      }
    }
    fill.lineTo(size.width, size.height);
    fill.close();
    canvas.drawPath(fill, Paint()..color = kLav.withOpacity(0.7));
    canvas.drawPath(
        path,
        Paint()
          ..color = kPurple
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

class StockScreen extends StatelessWidget {
  const StockScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          elevation: 0,
          titleSpacing: 0,
          title: const LogoRow(size: 24, sub: 'ADMIN TOKO'),
        ),
        body: PhonesBuilder(builder: (c, all) {
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('← Kembali ke dashboard',
                    style: ts(9, w: FontWeight.w600, c: kPurple)),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(child: Text('Kelola Stok', style: ts(24, w: FontWeight.w800))),
                  pBtn('+ Tambah Produk', () {}, h: 34, fs: 10),
                ]),
                const SizedBox(height: 14),
                Row(children: [
                  for (final e in [
                    ['Sisa produk', '8'],
                    ['Unit terjual', '312'],
                    ['Rata-rata rating', '4,5']
                  ])
                    Expanded(
                      child: Container(
                        margin: const EdgeInsets.only(right: 8),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                            border: Border.all(color: kLine),
                            borderRadius: BorderRadius.circular(10)),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(e[0], style: ts(8, c: kGrey)),
                              Text(e[1], style: ts(18, w: FontWeight.w800)),
                            ]),
                      ),
                    ),
                ]),
                const SizedBox(height: 16),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Container(
                    width: 520,
                    decoration: BoxDecoration(
                        border: Border.all(color: kLine),
                        borderRadius: BorderRadius.circular(10)),
                    child: Column(children: [
                      Container(
                        color: const Color(0xFFE5E7EB),
                        padding: const EdgeInsets.all(10),
                        child: Row(children: [
                          Expanded(flex: 4, child: Text('Produk', style: ts(9, w: FontWeight.w700, c: kGrey))),
                          Expanded(flex: 3, child: Text('Harga', style: ts(9, w: FontWeight.w700, c: kGrey))),
                          Expanded(flex: 1, child: Text('Stok', style: ts(9, w: FontWeight.w700, c: kGrey))),
                          Expanded(flex: 2, child: Text('Rating', style: ts(9, w: FontWeight.w700, c: kGrey))),
                          Expanded(flex: 2, child: Text('Aksi', style: ts(9, w: FontWeight.w700, c: kGrey))),
                        ]),
                      ),
                      for (final p in all)
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: const BoxDecoration(
                              border: Border(top: BorderSide(color: kLine))),
                          child: Row(children: [
                            Expanded(
                                flex: 4,
                                child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(p.name, style: ts(9.5, w: FontWeight.w700)),
                                      Text(p.specLine(0), style: ts(8, c: kGrey)),
                                    ])),
                            Expanded(flex: 3, child: Text(rupiah(p.priceOf(0)), style: ts(9.5))),
                            Expanded(flex: 1, child: Text('2', style: ts(9.5))),
                            Expanded(flex: 2, child: Text('★ 4.5', style: ts(9.5))),
                            Expanded(
                                flex: 2,
                                child: Row(children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                        border: Border.all(color: kLine),
                                        borderRadius: BorderRadius.circular(4)),
                                    child: Text('Edit', style: ts(8)),
                                  ),
                                  const SizedBox(width: 4),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                        color: Colors.red,
                                        borderRadius: BorderRadius.circular(4)),
                                    child: Text('Hapus', style: ts(8, c: Colors.white)),
                                  ),
                                ])),
                          ]),
                        ),
                    ]),
                  ),
                ),
              ],
            ),
          );
        }),
      );
}