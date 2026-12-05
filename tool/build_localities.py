# Builds assets/data/tn_localities.json from the
# GeoNames Tunisia extract.
#
#   python -I tool/build_localities.py <TN.txt> <alternatenames TN.txt>
#
# Inputs (CC BY 4.0, https://www.geonames.org/, attribution in the app's
# licences page and in README.md):
#   https://download.geonames.org/export/dump/TN.zip                  → TN.txt
#   https://download.geonames.org/export/dump/alternatenames/TN.zip   → TN.txt
#
# GeoNames gives coordinates, governorate and population. Its names are
# uneven (Sukrah for La Soukra, Arabic for about a third of the towns), so
# the display names come from PLACES below: French as written on Tunisian
# road signs, Arabic as used in Tunisia. Each Arabic name is marked
# "geonames" when it matches GeoNames' Arabic name and "claude" otherwise;
# build/review/arabic_localities.md lists a sample for review.
#
# Ids: 'tn-<gov>' and 'tn-<gov>-<town>'; the 24 capitals keep the ids
# migration 0005's private.legacy_city gives old rides.

import json
import re
import sys
import unicodedata
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / 'assets' / 'data' / 'tn_localities.json'
REVIEW = ROOT / 'build' / 'review' / 'arabic_localities.md'

# GeoNames admin1 code → governorate slug, French, Arabic, English.
GOVS = {
    '36': ('tunis', 'Tunis', 'تونس', 'Tunis'),
    '38': ('ariana', 'Ariana', 'أريانة', 'Ariana'),
    '27': ('ben-arous', 'Ben Arous', 'بن عروس', 'Ben Arous'),
    '39': ('manouba', 'La Manouba', 'منوبة', 'Manouba'),
    '19': ('nabeul', 'Nabeul', 'نابل', 'Nabeul'),
    '37': ('zaghouan', 'Zaghouan', 'زغوان', 'Zaghouan'),
    '18': ('bizerte', 'Bizerte', 'بنزرت', 'Bizerte'),
    '17': ('beja', 'Béja', 'باجة', 'Beja'),
    '06': ('jendouba', 'Jendouba', 'جندوبة', 'Jendouba'),
    '14': ('kef', 'Le Kef', 'الكاف', 'El Kef'),
    '22': ('siliana', 'Siliana', 'سليانة', 'Siliana'),
    '23': ('sousse', 'Sousse', 'سوسة', 'Sousse'),
    '16': ('monastir', 'Monastir', 'المنستير', 'Monastir'),
    '15': ('mahdia', 'Mahdia', 'المهدية', 'Mahdia'),
    '32': ('sfax', 'Sfax', 'صفاقس', 'Sfax'),
    '03': ('kairouan', 'Kairouan', 'القيروان', 'Kairouan'),
    '02': ('kasserine', 'Kasserine', 'القصرين', 'Kasserine'),
    '33': ('sidi-bouzid', 'Sidi Bouzid', 'سيدي بوزيد', 'Sidi Bouzid'),
    '29': ('gabes', 'Gabès', 'قابس', 'Gabes'),
    '28': ('medenine', 'Médenine', 'مدنين', 'Medenine'),
    '34': ('tataouine', 'Tataouine', 'تطاوين', 'Tataouine'),
    '30': ('gafsa', 'Gafsa', 'قفصة', 'Gafsa'),
    '35': ('tozeur', 'Tozeur', 'توزر', 'Tozeur'),
    '31': ('kebili', 'Kébili', 'قبلي', 'Kebili'),
}

# The governorate capitals: GeoNames id → town slug (legacy ids, 0005).
CAPITALS = {
    '2464470': 'tunis', '2473247': 'ariana', '2472479': 'ben-arous',
    '2469274': 'manouba', '2468579': 'nabeul', '2464041': 'zaghouan',
    '2472706': 'bizerte', '2472774': 'beja', '2470088': 'jendouba',
    '2473634': 'kef', '2465030': 'siliana', '2464915': 'sousse',
    '2473493': 'monastir', '2473572': 'mahdia', '2467454': 'sfax',
    '2473449': 'kairouan', '2473457': 'kasserine', '2465840': 'sidi-bouzid',
    '2468369': 'gabes', '2469473': 'medenine', '2464701': 'tataouine',
    '2468353': 'gafsa', '2464648': 'tozeur', '2468018': 'kebili',
}

# GeoNames governorates (admin1) that are wrong: GeoNames id → admin1.
# Found by comparing each town with the 5 nearest delegations (ADM2/ADM3);
# Checked by hand (2026-11-23).
GOV_FIX = {
    '2469230': '27',  # Mégrine: GeoNames says Tunis; it is in Ben Arous
    '2473499': '27',  # La Mohammedia: GeoNames says Tunis; Ben Arous
}

DJERBA = 'Djerba;Jerba;Jarba;جربة'

# GeoNames id | French | Arabic | aliases (;) | English if not the French.
PLACES = """
2464470|Tunis|تونس
2467454|Sfax|صفاقس
2464915|Sousse|سوسة
2464960|La Soukra|سكرة|Soukra
2473449|Kairouan|القيروان|Kairaouan
2472706|Bizerte|بنزرت|Bizerta;Benzart
2473164|Sidi Hassine|سيدي حسين|Sijoumi;Sejoumi
2467243|Sakiet Eddaïer|ساقية الدائر|Sakiet ed Daier
11204413|El Mourouj|المروج|Mourouj
2473247|Ariana|أريانة|Aryanah
2468369|Gabès|قابس|Gabes
2473744|Hammamet|الحمامات
2467242|Sakiet Ezzit|ساقية الزيت|Sakiet ez Zit
2468353|Gafsa|قفصة
7870240|Raoued|رواد|Rawad
2473493|Monastir|المنستير
2473540|La Marsa|المرسى|Marsa
2469140|Msaken|مساكن|M'saken
2470384|Djerba Houmt Souk|جربة حومة السوق|Houmt Souk;Houmt Essouk;حومة السوق;""" + DJERBA + """
2472479|Ben Arous|بن عروس
2473626|Le Kram|الكرم|El Kram;Kram
2472431|Ben Gardane|بن قردان|Benguerdane;Ben Guerdane
2473457|Kasserine|القصرين
13132712|Ettadhamen|التضامن|Tadhamen
13132711|Douar Hicher|دوار هيشر
2470173|Zarzis|جرجيس
2471059|Fériana|فريانة|Feriana
2467815|Radès|رادس|Rades
2472675|Le Bardo|باردو|Bardo
2469473|Médenine|مدنين|Medenine
2468579|Nabeul|نابل
2464701|Tataouine|تطاوين
2473499|La Mohammedia|المحمدية|Mohamedia
2464168|Oued Ellil|وادي الليل|Oued Lill
2467920|Korba|قربة
2467246|Skanès|سقانص|Skanes
2473483|Kalâa Kebira|القلعة الكبرى|Kalaa Kebira;Kelaa Kebira
2467959|Kélibia|قليبية|Klibia;Kelibia
2473496|Moknine|المكنين
2472774|Béja|باجة|Beja
2469264|Menzel Bourguiba|منزل بورقيبة|Ferryville
13132710|Mnihla|المنيهلة
2468106|Ksar Hellal|قصر هلال
2470191|Jemmal|جمال|Djemmal
2473634|Le Kef|الكاف|El Kef;Kef|El Kef
2473572|Mahdia|المهدية
2470088|Jendouba|جندوبة
2465840|Sidi Bouzid|سيدي بوزيد
2473747|El Hamma|الحامة|Hamma
2470656|La Goulette|حلق الوادي|Halq el Oued
2471055|Fouchana|فوشانة
2464953|Soliman|سليمان
2473639|Jedeida|الجديدة|Djedeida
2473481|Kalâa Seghira|القلعة الصغرى|Kalaa Srira;Kalaa Sghira
2470588|Hammam-Lif|حمام الأنف|Hammam Lif
2473835|El Aïn|العين|El Ain
2470579|Hammam Sousse|حمام سوسة
2471637|Dar Chaâbane|دار شعبان|Dar Chabane;Dar Chaabane El Fehri
2464861|Teboulba|طبلبة
2473470|Gremda|قرمدة
12037507|Boumhel El Bassatine|بومهل البساتين|Bou Mhel;Boumhel
2473517|Métlaoui|المتلوي|Metlaoui
2469250|Menzel Temime|منزل تميم
2467856|Ksour Essef|قصور الساف|Ksour Essaf
2464648|Tozeur|توزر
2586370|Ezzahra|الزهراء|Ez Zahra
2471287|Douz|دوز
2473466|El Ksar|القصر
2467521|Mornag|مرناق|La Sebala du Mornag
2469088|Mateur|ماطر
2469274|Manouba|منوبة|La Manouba
2468925|Djerba Midoun|جربة ميدون|Midoun;ميدون;""" + DJERBA + """
6692494|Borj Cédria|برج السدرية|Borj Cedria
2467732|Ras Jebel|رأس الجبل|Rass el Djebel;Ras el Djebel
2465030|Siliana|سليانة
2471788|Dahmani|الدهماني
2464858|Tebourba|طبربة
2471012|Ghannouch|غنوش|Rhennouch
2467898|Grombalia|قرمبالية
2473913|Akouda|أكودة
2473257|Redeyef|الرديف|Ar Rudayyif
12037388|Den Den|دندان|Denden
2468018|Kébili|قبلي|Kebili
2469230|Mégrine|مقرين|Megrine
2468285|El Fahs|الفحص
2473937|Djerba Ajim|جربة أجيم|Ajim;أجيم;""" + DJERBA + """
2468245|Carthage|قرطاج
2464804|Takelsa|تاكلسة
2469386|Medjez el-Bab|مجاز الباب|Medjez el Bab;Mejez el Bab
2464979|Sbeïtla|سبيطلة|Sbeitla
7870039|Ouerdanine|الوردانين|Ouardanine
2473489|Mornaguia|المرناقية|La Mornaghia
2468561|Nefta|نفطة
2469256|Menzel Jemil|منزل جميل
2473229|Chebba|الشابة|La Chebba
2472722|Béni Khiar|بني خيار|Beni Khiar
2473654|El Jem|الجم|El Djem
2473190|Sahline|الساحلين
2464378|Moularès|أم العرائس|Moulares;Om Larayes
2464522|Tinja|تينجة|Tindja
2464855|Téboursouk|تبرسق|Teboursouk;Tabursuq
2463941|Zaouiet Sousse|زاوية سوسة
2464041|Zaghouan|زغوان
2473531|Métouia|المطوية|Metouia
2473826|Bekalta|البقالطة
2464871|Tabarka|طبرقة
2471003|Ghardimaou|غار الدماء
2464809|Tajerouine|تاجروين
2469268|Menzel Abderrahmane|منزل عبد الرحمان|Menzel Abderhaman
2469262|Menzel Bouzelfa|منزل بوزلفة|Menzel Bou Zelfa
2473876|El Alia|العالية
2464795|Thala|تالة
2468329|Kalâat el-Andalous|قلعة الأندلس|Kalaat el Andalous;Galaat el Andeless
2469174|Mareth|مارث
13132709|Chenini Nahal|شنني نحال|Chenini
2464860|Teboulbou|تبلبو
2472838|Zéramdine|زرمدين|Zeramdine
13132708|Bembla|بنبلة|Bembla et Mnara;Banbalah
2473570|Mahrès|المحرس|Mahres
2472724|Béni Khalled|بني خلاد|Beni Khalled
2473513|Meknassy|المكناسي|El Maknassi;Maknassy
2471956|Bou Salem|بوسالم|Bousalem
2467890|Ksibet el-Médiouni|قصيبة المديوني|Ksibet el Mediouni
2473738|Djerba Erriadh|جربة الرياض|Erriadh;Hara Sghira;""" + DJERBA + """
13132707|Bennane Bodheur|بنان بوضر|Bennane
2473454|El Guettar|القطار|El Guetar
2473538|Messaadine|مسعدين|Messadine
2473169|Sayada|صيادة|Seiada
2469341|Makthar|مكثر|Maktar
2464704|Testour|تستور
11862824|Souk Lahad|سوق الأحد|Souk el Ahad
2472261|Bou Arada|بوعرادة
13132706|Menzel Hayet|منزل حياة
2469766|Khniss|خنيس|Khunays;Knais
2473578|M'dhilla|المظيلة|Mdhilla
2471915|Bou Argoub|بوعرقوب|Bou Arkoub
2471944|Bouchemma|بوشمة|Bou Chemma
2473177|Le Sers|السرس|Sers;As Sars
2473161|Skhira|الصخيرة|La Skhira
2463988|Zriba|الزريبة|Zriba-Village
13132705|Menzel Ennour|منزل النور
2473859|Agareb|عقارب
2473258|Regueb|الرقاب|Er Regueb
2473274|Rejiche|رجيش
2465146|Sidi Thabet|سيدي ثابت|Sidi Tabet
2467889|Ksibet Sousse|قصيبة سوسة|Ksiba
2473358|Enfida|النفيضة|Enfidha
2585234|Hajeb El Ayoun|حاجب العيون|Hajeb el Aioun
2470996|Ghar El Melh|غار الملح|Rhar el Melah
2466034|Sidi Bou Ali|سيدي بوعلي
2468349|Gaâfour|قعفور|Gaafour;Gafour
2464179|Oudhref|وذرف|Wadhraf
2472213|Bouficha|بوفيشة|Bou Ficha
2473533|Metline|ماتلين|Al Matlin
2467813|Rafraf|رفراف
2470146|Jérissa|الجريصة|Djerissa;Jerissa
2472913|Aïn Draham|عين دراهم|Ain Draham
2470927|Ghomrassen|غمراسن
2473183|Sned|السند|As Sanad
2473716|El Haouaria|الهوارية|Haouaria
2464637|Tazarka|تازركة
11862748|Ben Aoun|بن عون
2470586|Hammam Ghezèze|حمام الغزاز|Hammam el Rhezez;Hammam Ghezaz
2473417|Oueslatia|الوسلاتية|Ousseltia
2472732|Béni Hassen|بني حسان|Beni Hassane
2470800|Haffouz|حفوز
2473608|Khledia|الخليدية
2466294|Sidi Ameur|سيدي عامر
2469255|Menzel Kamel|منزل كامل
2472375|Bir Mcherga|بئر مشارقة|Bir M'cherga
2468328|Kalaat Senan|قلعة سنان|Kalaat es Senam
2471454|Degache|دقاش
13132703|Amiret El Hojjaj|عميرة الحجاج|Amiret Hajjaj
2473558|El Maâmoura|المعمورة|El Maamoura
2473163|Sbikha|السبيخة
2468187|Bir Lahmar|بئر الأحمر
2473486|El Golâa|القلعة|El Golaa
2463951|Zaouiet Jedidi|زاوية الجديدي|Zaouiat Djedidi
2473628|Le Krib|الكريب|Krib
2471700|Foussana|فوسانة|Dar Ouled Khalifa
2465138|Sidi Alouane|سيدي علوان
2473742|El Hencha|الحنشة|Hencha
2473643|Djebibina|جبيبينة
11239116|Nouvelle Matmata|مطماطة الجديدة|Matmata Nouvelle
13132702|Kerker|كركر
2470483|Hergla|هرقلة|Harqalah
2473525|Mezzouna|المزونة
2464427|Touza|طوزة
2470189|Jemna|جمنة
2470260|Djebeniana|جبنيانة|Jebiniana
13132701|Menzel Bouzaiane|منزل بوزيان
2473172|Somâa|الصمعة|Es Somaa
2469321|Melloulèche|ملولش|Mellouleche
2464569|Thélepte|تلابت|Thelepte
2463945|Zaouiet Kontech|زاوية قنطش|Zaouiet Kountech
2584860|Borj El Amri|برج العامري
2467506|Sbiba|سبيبة
2472380|Bir El Hafey|بئر الحفي
2471992|Majel Bel Abbès|ماجل بلعباس|Borj Mejen Bel Abbes
2470578|El Hamma du Jérid|حامة الجريد|El-Hamma-Djerid
2473823|El Battan|البطان
2467239|Sakiet Sidi Youssef|ساقية سيدي يوسف
2467783|Remada|رمادة
13132700|Amiret Touazra|عميرة التوازرة
2472196|Bouhjar|بوحجر|Bou Hadjar
6355180|Port El Kantaoui|مرسى القنطاوي|El Kantaoui
2470120|Jilma|جلمة
2469571|Lamta|لمطة|Lemta
2467368|Sejnane|سجنان|Sejenane
2466897|Chorbane|شربان
2472837|Zarat|الزارات
2473439|El Ksour|القصور
2469258|Menzel Horr|منزل حر|Menzel Heurr
2464020|Souassi|السواسي
13132698|Amiret El Fhoul|عميرة الفحول
8335221|Aousja|العوسجة
7870038|Nasrallah|نصرالله
2466688|Sidi Bou Saïd|سيدي بوسعيد|Sidi Bou Said
2472379|Bir Ali Ben Khalifa|بئر علي بن خليفة
2473537|El Masdour|المصدور
7870035|Rouhia|الروحية
2473788|Fernana|فرنانة
2466075|Sidi Ben Nour|سيدي بنور
7870034|Jedelienne|جدليان
2472119|Boumerdes|بومرداس|Bou Merdes
2474031|Dhehiba|الذهيبة|Dehiba
2473514|El Mida|الميدة
2467980|Goubellat|قبلاط
2587782|Menzel Mehiri|منزل المهيري|Menzel M'heri
11821621|Kondar|كندار|Kondhar
2468459|Nebeur|نبر|Nibbar
2467914|Korbous|قربص
2467341|Salakta|سلقطة
2470789|Haïdra|حيدرة|Haidra
2473883|El Alâa|العلا|El Ala
2465879|Sidi Bou Rouis|سيدي بورويس
2473776|Ghraiba|الغريبة
2473803|El Borma|البرمة
13132695|Hebira|هبيرة
2472726|Béni Khedache|بني خداش|Beni Kheddache
2473851|El Aroussa|العروسة
2466499|Sidi El Héni|سيدي الهاني|Sidi el Hani
2464770|Tamerza|تمغزة|Tamaghzah
2469744|Kesra|كسرى
2470028|Kalâat Khasba|القلعة الخصباء|Kalaat Khasba
2464157|Oued Mliz|وادي مليز|Wadi Maliz
2463810|Matmata|مطماطة
2469251|Menzel Chaker|منزل شاكر
13132694|Touiref|الطويرف
2467077|Chebika|الشبيكة
2472888|Aïn Jeloula|عين جلولة|Ain Djeloula
2464050|Zaafrane|زعفران
2472439|Béni Mtir|بني مطير|Ben Metir
2473786|Fondouk Jedid|الفندق الجديد
2473270|Kerkennah Remla|قرقنة الرملة|Kerkennah;Kerkenna;Remla;قرقنة
12088202|Gammarth|قمرت
12277028|Les Berges du Lac|البحيرة|Lac;Berges du Lac|Lake of Tunis (Les Berges du Lac)
12013551|Ennasr|النصر|Cité Ennasr
12010637|El Menzah|المنزه|Menzah
"""


def slug(text):
    t = unicodedata.normalize('NFKD', text)
    t = ''.join(ch for ch in t if not unicodedata.combining(ch)).lower()
    return re.sub(r'[^a-z0-9]+', '-', t).strip('-')


_TASHKEEL = re.compile('[\u0610-\u061A\u064B-\u065F\u0670\u200E\u200F\u202A-\u202E]')


def norm_ar(text):
    t = _TASHKEEL.sub('', text).strip().strip(',')
    for a, b in (('أ', 'ا'), ('إ', 'ا'), ('آ', 'ا'), ('ة', 'ه'), ('ى', 'ي'),
                 ('ڤ', 'ق'), ('ڨ', 'ق'), (' ', '')):
        t = t.replace(a, b)
    return t


def main(main_path, alt_path):
    rows = {}
    for line in open(main_path, encoding='utf-8'):
        r = line.rstrip('\n').split('\t')
        rows[r[0]] = r
    alt = defaultdict(list)
    for line in open(alt_path, encoding='utf-8'):
        a = line.rstrip('\n').split('\t')
        if a[2] in ('ar', 'fr', 'en') and a[7] != '1':  # not historic
            alt[a[1]].append((a[2], a[3]))

    places, review, seen_ids = [], [], set()
    for line in PLACES.strip().splitlines():
        parts = line.split('|')
        gid, fr, ar = parts[0], parts[1], parts[2]
        aliases = [s for s in (parts[3].split(';') if len(parts) > 3 else [])
                   if s]
        en = parts[4] if len(parts) > 4 else fr
        r = rows[gid]
        gov_slug = GOVS[GOV_FIX.get(gid, r[10])][0]
        town = CAPITALS.get(gid) or slug(fr)
        pid = f'tn-{gov_slug}-{town}'
        assert pid not in seen_ids, pid
        seen_ids.add(pid)
        # Latin names GeoNames knows, as extra search keys.
        latin = {r[1], r[2]} | {n for lang, n in alt[gid] if lang in ('fr', 'en')}
        known = {slug(x) for x in [fr, en] + aliases}
        for n in sorted(latin):
            if n and slug(n) not in known and not re.search('[؀-ۿ]', n):
                aliases.append(n)
                known.add(slug(n))
        geonames_ar = {norm_ar(n) for lang, n in alt[gid] if lang == 'ar'}
        source = 'geonames' if norm_ar(ar) in geonames_ar else 'claude'
        place = {
            'id': pid,
            'gov': f'tn-{gov_slug}',
            'fr': fr,
            'ar': ar,
        }
        if en != fr:
            place['en'] = en
        if aliases:
            place['aka'] = aliases
        place['lat'] = round(float(r[4]), 4)
        place['lng'] = round(float(r[5]), 4)
        place['pop'] = int(r[14] or 0)
        places.append(place)
        review.append((place, source, sorted(geonames_ar)))

    missing = set(CAPITALS) - {l.split('|')[0] for l in PLACES.strip().splitlines()}
    assert not missing, missing

    places.sort(key=lambda p: -p['pop'])
    for i, p in enumerate(places):
        p['rank'] = i + 1
        del p['pop']

    govs = [
        {'id': f'tn-{s}', 'fr': fr, 'ar': ar, **({'en': en} if en != fr else {}),
         'capital': f'tn-{s}-{s}'}
        for s, fr, ar, en in sorted(GOVS.values(), key=lambda g: g[1])
    ]
    data = {
        'source': 'GeoNames (geonames.org), CC BY 4.0; names curated for SureSeat',
        'govs': govs,
        'places': places,
    }
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(json.dumps(data, ensure_ascii=False, separators=(',', ':')),
                   encoding='utf-8')

    write_review(review)
    by_source = defaultdict(int)
    for _, s, _ in review:
        by_source[s] += 1
    print(f'{len(places)} places, {len(govs)} governorates → {OUT}')
    print(f'Arabic names: {dict(by_source)}')


def write_review(review):
    """50 Arabic names for Adam: mostly ones GeoNames does not confirm."""
    review.sort(key=lambda x: x[0]['rank'])
    claude = [x for x in review if x[1] == 'claude']
    geo = [x for x in review if x[1] == 'geonames']
    sample = claude[::max(1, len(claude) // 40)][:40] + geo[::max(1, len(geo) // 10)][:10]
    sample.sort(key=lambda x: x[0]['rank'])
    govs = {f'tn-{v[0]}': v[1] for v in GOVS.values()}
    lines = [
        '# Arabic locality names to check',
        '',
        'A sample of 50 from `assets/data/tn_localities.json` (built by '
        '`tool/build_localities.py`). 40 are names GeoNames does not give in '
        'Arabic (written by Claude), 10 match GeoNames. Mark any wrong one; '
        'the fix is one line in `PLACES` in the script.',
        '',
        '| # | Français | العربية | Gouvernorat | Source |',
        '|---|---|---|---|---|',
    ]
    for i, (p, s, _) in enumerate(sample, 1):
        lines.append(f"| {i} | {p['fr']} | {p['ar']} | {govs[p['gov']]} | {s} |")
    REVIEW.parent.mkdir(parents=True, exist_ok=True)
    REVIEW.write_text('\n'.join(lines) + '\n', encoding='utf-8')


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
