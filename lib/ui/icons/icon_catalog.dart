import 'package:flutter/material.dart';

/// A single icon offered to the user for a task or category.
///
/// [key] is a stable snake_case identifier stored in the database; it must
/// never change once released. [keywords] holds space-separated Arabic search
/// terms without diacritics.
class CatalogIcon {
  const CatalogIcon(this.key, this.icon, this.keywords);

  final String key;
  final IconData icon;
  final String keywords;
}

enum IconCategory {
  worship,
  education,
  reading,
  sport,
  programming,
  health,
  work,
  home,
  shopping,
  personal,
}

const Map<IconCategory, List<CatalogIcon>> iconCatalog = {
  IconCategory.worship: [
    CatalogIcon('mosque', Icons.mosque_rounded, 'مسجد صلاة جامع عبادة'),
    CatalogIcon('menu_book', Icons.menu_book_rounded, 'قران مصحف تلاوة كتاب'),
    CatalogIcon('nights_stay', Icons.nights_stay_rounded, 'قيام ليل تهجد وتر'),
    CatalogIcon('wb_twilight', Icons.wb_twilight_rounded, 'اذكار صباح فجر'),
    CatalogIcon('wb_sunny', Icons.wb_sunny_rounded, 'ضحى صلاة شروق'),
    CatalogIcon(
      'volunteer_activism',
      Icons.volunteer_activism_rounded,
      'صدقة زكاة تطوع عطاء',
    ),
    CatalogIcon('handshake', Icons.handshake_rounded, 'صلة رحم اخوة تراحم'),
    CatalogIcon('pan_tool', Icons.pan_tool_rounded, 'دعاء ادعية يد رفع'),
    CatalogIcon('water_drop', Icons.water_drop_rounded, 'وضوء طهارة غسل'),
    CatalogIcon('spa', Icons.spa_rounded, 'طهارة نظافة سكينة'),
    CatalogIcon(
      'record_voice_over',
      Icons.record_voice_over_rounded,
      'ذكر تسبيح استغفار',
    ),
    CatalogIcon('hearing', Icons.hearing_rounded, 'استماع تدبر قران'),
    CatalogIcon('groups', Icons.groups_rounded, 'جماعة جمعة مجتمع'),
    CatalogIcon('diversity_1', Icons.diversity_1_rounded, 'امة اسرة مجتمع'),
    CatalogIcon('stars', Icons.stars_rounded, 'تراويح رمضان نجوم'),
    CatalogIcon('shield', Icons.shield_rounded, 'رقية حماية حفظ'),
  ],
  IconCategory.education: [
    CatalogIcon('school', Icons.school_rounded, 'مدرسة دراسة تعليم'),
    CatalogIcon('science', Icons.science_rounded, 'علوم تجربة مختبر بحث'),
    CatalogIcon('calculate', Icons.calculate_rounded, 'حساب رياضيات ارقام'),
    CatalogIcon('functions', Icons.functions_rounded, 'رياضيات دالة معادلة'),
    CatalogIcon('language', Icons.language_rounded, 'لغة لغات مفردات'),
    CatalogIcon('translate', Icons.translate_rounded, 'ترجمة تحويل لغة'),
    CatalogIcon('history_edu', Icons.history_edu_rounded, 'تاريخ دروس حضارة'),
    CatalogIcon('biotech', Icons.biotech_rounded, 'احياء كيمياء بيولوجيا'),
    CatalogIcon(
      'architecture',
      Icons.architecture_rounded,
      'هندسة عمارة تصميم',
    ),
    CatalogIcon('draw', Icons.draw_rounded, 'رسم خط تخطيط'),
    CatalogIcon('quiz', Icons.quiz_rounded, 'اختبار امتحان سؤال'),
    CatalogIcon('assignment', Icons.assignment_rounded, 'واجب مهمة تكليف'),
    CatalogIcon('class', Icons.class_rounded, 'فصل حصة درس'),
    CatalogIcon('lightbulb', Icons.lightbulb_rounded, 'فكرة ابداع افكار'),
    CatalogIcon(
      'cast_for_education',
      Icons.cast_for_education_rounded,
      'تعليم محاضرة تدريب',
    ),
    CatalogIcon('edit_note', Icons.edit_note_rounded, 'ملاحظة تحرير كتابة'),
  ],
  IconCategory.reading: [
    CatalogIcon('auto_stories', Icons.auto_stories_rounded, 'قصة رواية حكاية'),
    CatalogIcon('book', Icons.book_rounded, 'كتاب قراءة مطالعة'),
    CatalogIcon(
      'library_books',
      Icons.library_books_rounded,
      'مكتبة كتب مراجع',
    ),
    CatalogIcon('bookmark', Icons.bookmark_rounded, 'علامة صفحة حفظ'),
    CatalogIcon('bookmarks', Icons.bookmarks_rounded, 'علامات مفضلة تصنيف'),
    CatalogIcon(
      'chrome_reader_mode',
      Icons.chrome_reader_mode_rounded,
      'مقال قراءة نص',
    ),
    CatalogIcon('article', Icons.article_rounded, 'مقال نص مدونة'),
    CatalogIcon('newspaper', Icons.newspaper_rounded, 'صحيفة جريدة اخبار'),
    CatalogIcon(
      'collections_bookmark',
      Icons.collections_bookmark_rounded,
      'مجموعة تجميع مكتبة',
    ),
    CatalogIcon(
      'import_contacts',
      Icons.import_contacts_rounded,
      'كتاب مرجع قراءة',
    ),
    CatalogIcon(
      'local_library',
      Icons.local_library_rounded,
      'مكتبة ثقافة كتب',
    ),
    CatalogIcon('format_quote', Icons.format_quote_rounded, 'اقتباس حكمة كلام'),
    CatalogIcon(
      'sticky_note_2',
      Icons.sticky_note_2_rounded,
      'ملاحظات تذكير ورقة',
    ),
    CatalogIcon('text_snippet', Icons.text_snippet_rounded, 'نص مقطع ملخص'),
    CatalogIcon('description', Icons.description_rounded, 'وثيقة ملف تقرير'),
    CatalogIcon('summarize', Icons.summarize_rounded, 'تلخيص خلاصة ملخص'),
  ],
  IconCategory.sport: [
    CatalogIcon(
      'fitness_center',
      Icons.fitness_center_rounded,
      'رياضة لياقة صالة تمرين',
    ),
    CatalogIcon(
      'directions_run',
      Icons.directions_run_rounded,
      'جري ركض رياضة',
    ),
    CatalogIcon(
      'directions_bike',
      Icons.directions_bike_rounded,
      'دراجة ركوب هواية',
    ),
    CatalogIcon('pool', Icons.pool_rounded, 'سباحة مسبح ماء'),
    CatalogIcon(
      'sports_soccer',
      Icons.sports_soccer_rounded,
      'كرة قدم مباراة فريق',
    ),
    CatalogIcon(
      'sports_basketball',
      Icons.sports_basketball_rounded,
      'كرة سلة فريق',
    ),
    CatalogIcon('sports_tennis', Icons.sports_tennis_rounded, 'تنس مضرب ملعب'),
    CatalogIcon(
      'sports_handball',
      Icons.sports_handball_rounded,
      'كرة يد فريق',
    ),
    CatalogIcon(
      'sports_gymnastics',
      Icons.sports_gymnastics_rounded,
      'جمباز مرونة حركات',
    ),
    CatalogIcon(
      'sports_martial_arts',
      Icons.sports_martial_arts_rounded,
      'قتال دفاع تدريب',
    ),
    CatalogIcon('hiking', Icons.hiking_rounded, 'مشي جبال طبيعة'),
    CatalogIcon('kayaking', Icons.kayaking_rounded, 'تجديف كاياك نهر'),
    CatalogIcon('skateboarding', Icons.skateboarding_rounded, 'تزلج لوح شارع'),
    CatalogIcon('rowing', Icons.rowing_rounded, 'تجديف قارب مجاذيف'),
    CatalogIcon(
      'sports_volleyball',
      Icons.sports_volleyball_rounded,
      'كرة طائرة فريق',
    ),
    CatalogIcon(
      'sports_cricket',
      Icons.sports_cricket_rounded,
      'كريكيت مضرب لعبة',
    ),
  ],
  IconCategory.programming: [
    CatalogIcon('code', Icons.code_rounded, 'برمجة كود تطوير'),
    CatalogIcon('terminal', Icons.terminal_rounded, 'طرفية اوامر سطر'),
    CatalogIcon(
      'developer_mode',
      Icons.developer_mode_rounded,
      'مطور وضع تطوير',
    ),
    CatalogIcon('data_object', Icons.data_object_rounded, 'بيانات كائن هيكل'),
    CatalogIcon('storage', Icons.storage_rounded, 'تخزين قاعدة بيانات'),
    CatalogIcon('memory', Icons.memory_rounded, 'ذاكرة معالج رام'),
    CatalogIcon('bug_report', Icons.bug_report_rounded, 'خطا عيب تصحيح'),
    CatalogIcon(
      'integration_instructions',
      Icons.integration_instructions_rounded,
      'تكامل تعليمات ربط',
    ),
    CatalogIcon('api', Icons.api_rounded, 'واجهة برمجة ربط'),
    CatalogIcon('dns', Icons.dns_rounded, 'خادم عنوان شبكة'),
    CatalogIcon('cloud', Icons.cloud_rounded, 'سحابة خادم مزامنة'),
    CatalogIcon('devices', Icons.devices_rounded, 'اجهزة شاشة تطبيق'),
    CatalogIcon('web', Icons.web_rounded, 'موقع ويب انترنت'),
    CatalogIcon(
      'phone_android',
      Icons.phone_android_rounded,
      'هاتف جوال تطبيق',
    ),
    CatalogIcon('laptop_mac', Icons.laptop_mac_rounded, 'حاسوب لابتوب جهاز'),
    CatalogIcon('keyboard', Icons.keyboard_rounded, 'لوحة مفاتيح كتابة'),
  ],
  IconCategory.health: [
    CatalogIcon('monitor_heart', Icons.monitor_heart_rounded, 'قلب نبض صحة'),
    CatalogIcon('medication', Icons.medication_rounded, 'دواء علاج صيدلية'),
    CatalogIcon(
      'local_hospital',
      Icons.local_hospital_rounded,
      'مستشفى علاج طبيب',
    ),
    CatalogIcon('healing', Icons.healing_rounded, 'شفاء علاج جرح'),
    CatalogIcon('vaccines', Icons.vaccines_rounded, 'تطعيم لقاح وقاية'),
    CatalogIcon('bloodtype', Icons.bloodtype_rounded, 'دم فحص تحليل'),
    CatalogIcon(
      'medical_services',
      Icons.medical_services_rounded,
      'طبي خدمات اسعاف',
    ),
    CatalogIcon(
      'health_and_safety',
      Icons.health_and_safety_rounded,
      'سلامة صحة وقاية',
    ),
    CatalogIcon(
      'monitor_weight',
      Icons.monitor_weight_rounded,
      'وزن رشاقة نحافة',
    ),
    CatalogIcon('local_drink', Icons.local_drink_rounded, 'شرب ماء ترطيب'),
    CatalogIcon('bedtime', Icons.bedtime_rounded, 'نوم سرير ليل'),
    CatalogIcon('air', Icons.air_rounded, 'تنفس هواء تمرين'),
    CatalogIcon('masks', Icons.masks_rounded, 'كمامة وقاية قناع'),
    CatalogIcon('sick', Icons.sick_rounded, 'مرض مريض الم'),
    CatalogIcon('thermostat', Icons.thermostat_rounded, 'حرارة جسم قياس'),
    CatalogIcon('lunch_dining', Icons.lunch_dining_rounded, 'غذاء وجبة طعام'),
  ],
  IconCategory.work: [
    CatalogIcon('work', Icons.work_rounded, 'عمل وظيفة مهنة'),
    CatalogIcon(
      'business_center',
      Icons.business_center_rounded,
      'اعمال مكتب مشروع',
    ),
    CatalogIcon('business', Icons.business_rounded, 'شركة مؤسسة عمل'),
    CatalogIcon('badge', Icons.badge_rounded, 'بطاقة هوية وظيفة'),
    CatalogIcon('computer', Icons.computer_rounded, 'حاسوب مكتب عمل'),
    CatalogIcon('event_note', Icons.event_note_rounded, 'موعد اجتماع جدول'),
    CatalogIcon('contacts', Icons.contacts_rounded, 'جهات اتصال مراسلة'),
    CatalogIcon(
      'account_balance',
      Icons.account_balance_rounded,
      'بنك حساب مالية',
    ),
    CatalogIcon(
      'receipt_long',
      Icons.receipt_long_rounded,
      'فاتورة حساب ايصال',
    ),
    CatalogIcon('inventory_2', Icons.inventory_2_rounded, 'مخزون صندوق مستودع'),
    CatalogIcon('handyman', Icons.handyman_rounded, 'صيانة ادوات اصلاح'),
    CatalogIcon('engineering', Icons.engineering_rounded, 'هندسة مهندس تقني'),
    CatalogIcon('campaign', Icons.campaign_rounded, 'حملة اعلان تسويق'),
    CatalogIcon('request_quote', Icons.request_quote_rounded, 'عرض سعر تسعيرة'),
    CatalogIcon('meeting_room', Icons.meeting_room_rounded, 'قاعة اجتماع غرفة'),
    CatalogIcon('pie_chart', Icons.pie_chart_rounded, 'تقرير احصاء رسم'),
  ],
  IconCategory.home: [
    CatalogIcon('home', Icons.home_rounded, 'منزل بيت سكن'),
    CatalogIcon('kitchen', Icons.kitchen_rounded, 'مطبخ طبخ طعام'),
    CatalogIcon('bed', Icons.bed_rounded, 'سرير نوم غرفة'),
    CatalogIcon('chair', Icons.chair_rounded, 'كرسي اثاث جلوس'),
    CatalogIcon(
      'cleaning_services',
      Icons.cleaning_services_rounded,
      'تنظيف نظافة منزل',
    ),
    CatalogIcon(
      'local_laundry_service',
      Icons.local_laundry_service_rounded,
      'غسيل ملابس كي',
    ),
    CatalogIcon('yard', Icons.yard_rounded, 'حديقة فناء ساحة'),
    CatalogIcon('plumbing', Icons.plumbing_rounded, 'سباكة ماء انابيب'),
    CatalogIcon('build', Icons.build_rounded, 'اصلاح ادوات تركيب'),
    CatalogIcon('construction', Icons.construction_rounded, 'بناء ترميم اعمال'),
    CatalogIcon(
      'dinner_dining',
      Icons.dinner_dining_rounded,
      'عشاء مائدة ضيوف',
    ),
    CatalogIcon('bathtub', Icons.bathtub_rounded, 'حمام استحمام ماء'),
    CatalogIcon('weekend', Icons.weekend_rounded, 'اريكة استرخاء عطلة'),
    CatalogIcon('door_front', Icons.door_front_door_rounded, 'باب مدخل بيت'),
    CatalogIcon('garage', Icons.garage_rounded, 'مرآب جراج سيارة'),
    CatalogIcon('microwave', Icons.microwave_rounded, 'تسخين اجهزة مطبخ'),
  ],
  IconCategory.shopping: [
    CatalogIcon('shopping_cart', Icons.shopping_cart_rounded, 'تسوق عربة سلة'),
    CatalogIcon('shopping_bag', Icons.shopping_bag_rounded, 'حقيبة تسوق شراء'),
    CatalogIcon(
      'local_grocery_store',
      Icons.local_grocery_store_rounded,
      'بقالة تموين سوبرماركت',
    ),
    CatalogIcon('storefront', Icons.storefront_rounded, 'متجر محل واجهة'),
    CatalogIcon('sell', Icons.sell_rounded, 'بيع سعر ثمن'),
    CatalogIcon('local_mall', Icons.local_mall_rounded, 'مول تسوق مركز'),
    CatalogIcon('receipt', Icons.receipt_rounded, 'فاتورة ايصال مشتريات'),
    CatalogIcon(
      'card_giftcard',
      Icons.card_giftcard_rounded,
      'هدية بطاقة هدايا',
    ),
    CatalogIcon('redeem', Icons.redeem_rounded, 'قسيمة استبدال عرض'),
    CatalogIcon('loyalty', Icons.loyalty_rounded, 'ولاء بطاقة عضوية'),
    CatalogIcon('local_offer', Icons.local_offer_rounded, 'خصم عرض عروض'),
    CatalogIcon('checkroom', Icons.checkroom_rounded, 'ملابس خزانة معطف'),
    CatalogIcon(
      'shopping_basket',
      Icons.shopping_basket_rounded,
      'سلة تسوق مشتريات',
    ),
    CatalogIcon('store', Icons.store_rounded, 'متجر دكان سوق'),
    CatalogIcon(
      'delivery_dining',
      Icons.delivery_dining_rounded,
      'توصيل طلب ايصال',
    ),
    CatalogIcon(
      'local_shipping',
      Icons.local_shipping_rounded,
      'شحن توصيل طرد',
    ),
  ],
  IconCategory.personal: [
    CatalogIcon('flight', Icons.flight_rounded, 'سفر طيران رحلة'),
    CatalogIcon('luggage', Icons.luggage_rounded, 'سفر حقيبة رحلة'),
    CatalogIcon(
      'family_restroom',
      Icons.family_restroom_rounded,
      'عائلة اسرة اطفال',
    ),
    CatalogIcon('photo_camera', Icons.photo_camera_rounded, 'تصوير كاميرا صور'),
    CatalogIcon('palette', Icons.palette_rounded, 'الوان فن لوحة'),
    CatalogIcon('brush', Icons.brush_rounded, 'رسم فن تلوين'),
    CatalogIcon('landscape', Icons.landscape_rounded, 'طبيعة منظر جبال'),
    CatalogIcon('park', Icons.park_rounded, 'حديقة نزهة شجر'),
    CatalogIcon('pets', Icons.pets_rounded, 'حيوان قطة كلب'),
    CatalogIcon('cake', Icons.cake_rounded, 'حلوى عيد ميلاد كعكة'),
    CatalogIcon('celebration', Icons.celebration_rounded, 'احتفال مناسبة فرح'),
    CatalogIcon('beach_access', Icons.beach_access_rounded, 'شاطئ بحر اجازة'),
    CatalogIcon(
      'directions_car',
      Icons.directions_car_rounded,
      'سيارة قيادة مشوار',
    ),
    CatalogIcon('local_florist', Icons.local_florist_rounded, 'زهور ورد هدية'),
    CatalogIcon(
      'nature_people',
      Icons.nature_people_rounded,
      'اصدقاء تواصل صداقة',
    ),
    CatalogIcon('sailing', Icons.sailing_rounded, 'قارب بحر ابحار'),
  ],
};

final Map<String, IconData> _iconsByKey = {
  for (final icons in iconCatalog.values)
    for (final icon in icons) icon.key: icon.icon,
};

/// Returns the icon registered under [key], or null when the key is unknown.
IconData? iconForKey(String? key) {
  if (key == null) return null;
  return _iconsByKey[key];
}

/// Normalizes Arabic text for search: removes diacritics and tatweel,
/// unifies alef forms, teh marbuta and alef maqsura, trims, collapses
/// whitespace and lowercases Latin letters.
String normalizeArabic(String text) {
  final buffer = StringBuffer();
  for (final rune in text.runes) {
    if (_isDiacritic(rune) || rune == _tatweel) continue;
    buffer.writeCharCode(_letterReplacements[rune] ?? rune);
  }
  return buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim().toLowerCase();
}

/// Returns catalog icons whose Arabic keywords or key contain [query].
/// A blank query returns an empty list.
List<CatalogIcon> searchIcons(String query) {
  final normalizedQuery = normalizeArabic(query);
  if (normalizedQuery.isEmpty) return const [];
  return [
    for (final icons in iconCatalog.values)
      for (final icon in icons)
        if (normalizeArabic(icon.keywords).contains(normalizedQuery) ||
            normalizeArabic(icon.key).contains(normalizedQuery))
          icon,
  ];
}

const int _tatweel = 0x0640;

const Map<int, int> _letterReplacements = {
  0x0622: 0x0627, // alef with madda above
  0x0623: 0x0627, // alef with hamza above
  0x0625: 0x0627, // alef with hamza below
  0x0629: 0x0647, // teh marbuta
  0x0649: 0x064A, // alef maksura
};

bool _isDiacritic(int rune) {
  return (rune >= 0x064B && rune <= 0x065F) ||
      rune == 0x0670 ||
      (rune >= 0x06D6 && rune <= 0x06ED);
}
