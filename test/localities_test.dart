// The localities file and its search.
import 'package:flutter_test/flutter_test.dart';
import 'package:sure_seat/data/localities.dart';

void main() {
  late Localities data;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    data = (await Localities.load())!;
  });

  List<String> ids(String query) => [for (final m in data.search(query)) m.id];

  test('the file: ~260 towns, 24 governorates, every town in one', () {
    expect(data.places.length, inInclusiveRange(250, 320));
    expect(data.governorates, hasLength(24));
    final govIds = {for (final g in data.governorates) g.id};
    for (final p in data.places) {
      expect(govIds, contains(p.gov), reason: p.id);
      expect(p.id, startsWith('${p.gov}-'), reason: p.id);
      expect(p.ar, isNotEmpty, reason: p.id);
      // Inside Tunisia.
      expect(p.lat, inInclusiveRange(30.2, 37.6), reason: p.id);
      expect(p.lng, inInclusiveRange(7.5, 11.7), reason: p.id);
    }
    expect({for (final p in data.places) p.id}, hasLength(data.places.length));
  });

  test("the 24 capitals keep migration 0005's ids", () {
    // private.legacy_city: the old app's 24 city names → these ids.
    const legacy = [
      'tn-ariana-ariana',
      'tn-ben-arous-ben-arous',
      'tn-bizerte-bizerte',
      'tn-beja-beja',
      'tn-gabes-gabes',
      'tn-gafsa-gafsa',
      'tn-jendouba-jendouba',
      'tn-kairouan-kairouan',
      'tn-kasserine-kasserine',
      'tn-kebili-kebili',
      'tn-manouba-manouba',
      'tn-kef-kef',
      'tn-mahdia-mahdia',
      'tn-monastir-monastir',
      'tn-medenine-medenine',
      'tn-nabeul-nabeul',
      'tn-sfax-sfax',
      'tn-sidi-bouzid-sidi-bouzid',
      'tn-siliana-siliana',
      'tn-sousse-sousse',
      'tn-tataouine-tataouine',
      'tn-tozeur-tozeur',
      'tn-tunis-tunis',
      'tn-zaghouan-zaghouan',
    ];
    for (final id in legacy) {
      expect(data.place(id), isNotNull, reason: id);
    }
    for (final g in data.governorates) {
      expect(legacy, contains(g.capital));
    }
  });

  test('"jerba", "Djerba" and "جربة" all find Djerba', () {
    for (final q in ['jerba', 'Djerba', 'DJERBA', 'جربة', 'djerba ']) {
      expect(ids(q).first, 'tn-medenine-djerba-houmt-souk', reason: q);
      expect(ids(q), contains('tn-medenine-djerba-midoun'), reason: q);
    }
  });

  test('accents, case, articles and Arabic variants are ignored', () {
    expect(ids('gabes').first, 'tn-gabes'); // the governorate first
    expect(ids('gabes'), contains('tn-gabes-gabes'));
    expect(ids('Gabès'), contains('tn-gabes-gabes'));
    expect(ids('kef').first, 'tn-kef');
    expect(ids('El Kef'), contains('tn-kef-kef'));
    expect(ids('le kef'), contains('tn-kef-kef'));
    expect(ids('الكاف'), contains('tn-kef-kef'));
    expect(ids('كاف'), contains('tn-kef-kef'));
    expect(ids('hammamet').first, 'tn-nabeul-hammamet');
    expect(ids('الحمامات').first, 'tn-nabeul-hammamet');
    expect(ids('حمامات').first, 'tn-nabeul-hammamet');
    // أ / ا and ة / ه
    expect(ids('اريانه'), contains('tn-ariana-ariana'));
    expect(ids('msaken').first, 'tn-sousse-msaken');
    expect(ids("M'saken").first, 'tn-sousse-msaken');
    expect(ids('marsa').first, 'tn-tunis-la-marsa');
  });

  test('typing a prefix finds the town; nonsense finds nothing', () {
    expect(ids('sou'), contains('tn-sousse-sousse'));
    expect(ids('سوس'), contains('tn-sousse-sousse'));
    expect(ids('zzqx'), isEmpty);
    expect(ids('  '), isEmpty);
  });

  test('names in each language', () {
    final kef = data.place('tn-kef-kef')!;
    expect(kef.name('fr'), 'Le Kef');
    expect(kef.name('en'), 'El Kef');
    expect(kef.name('ar'), 'الكاف');
    expect(data.nameOf('tn-sousse', 'ar'), 'سوسة');
    expect(data.nameOf('tn-unknown-x', 'fr'), isNull);
  });

  test('distance on the phone: Tunis–Sousse is about 115 km in a line', () {
    final km = data.distanceKm('tn-tunis-tunis', 'tn-sousse-sousse')!;
    expect(km, inInclusiveRange(105, 125));
  });

  test('normalizePlaceName', () {
    expect(normalizePlaceName('  Kélibia '), 'kelibia');
    expect(normalizePlaceName('Hammam-Lif'), 'hammam lif');
    expect(normalizePlaceName('El-Hamma du Jérid'), 'hamma du jerid');
    expect(normalizePlaceName('القَيْرَوان'), 'قيروان');
    expect(normalizePlaceName('سوسة'), 'سوسه');
  });
}
