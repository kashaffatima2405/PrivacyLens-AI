import 'app_language.dart';
import 'explanation_language.dart';

/// Localized strings for the summaries, verdicts, and voice output.
///
/// Premium Edition: the primary chrome (tab names, Home, common
/// actions) is localized too, through [ui]. Every key MUST exist
/// in all three languages; [app_strings_test.dart] enforces that,
/// so a missing translation fails the build instead of showing
/// English silently.
///
/// Urdu is easy, everyday Urdu (Urdu script). Roman Urdu is the
/// same meaning in Latin letters.
class AppStrings {
  AppStrings._();

  static const Map<String, Map<ExplanationLanguage, String>> _strings = {
    'listen': {
      ExplanationLanguage.english: 'Listen',
      ExplanationLanguage.urdu: 'سنیں',
      ExplanationLanguage.romanUrdu: 'Sunein',
    },
    'listenEnglish': {
      ExplanationLanguage.english: 'Listen in English',
      ExplanationLanguage.urdu: 'انگریزی میں سنیں',
      ExplanationLanguage.romanUrdu: 'English mein sunein',
    },
    'listenUrdu': {
      ExplanationLanguage.english: 'Listen in Urdu',
      ExplanationLanguage.urdu: 'اردو میں سنیں',
      ExplanationLanguage.romanUrdu: 'Urdu mein sunein',
    },
    'listenDetailed': {
      ExplanationLanguage.english: 'Listen to detailed explanation',
      ExplanationLanguage.urdu: 'تفصیلی وضاحت سنیں',
      ExplanationLanguage.romanUrdu: 'Tafseeli wazahat sunein',
    },
    'stopListening': {
      ExplanationLanguage.english: 'Stop',
      ExplanationLanguage.urdu: 'روکیں',
      ExplanationLanguage.romanUrdu: 'Rokein',
    },
    'viewDetails': {
      ExplanationLanguage.english: 'View details',
      ExplanationLanguage.urdu: 'تفصیل دیکھیں',
      ExplanationLanguage.romanUrdu: 'Tafseel dekhein',
    },
    'advancedInfo': {
      ExplanationLanguage.english: 'Advanced info',
      ExplanationLanguage.urdu: 'مزید معلومات',
      ExplanationLanguage.romanUrdu: 'Mazeed maloomat',
    },
    'whyThisMatters': {
      ExplanationLanguage.english: 'Why this matters',
      ExplanationLanguage.urdu: 'یہ کیوں اہم ہے؟',
      ExplanationLanguage.romanUrdu: 'Ye kyun ahem hai?',
    },
    'aiSays': {
      ExplanationLanguage.english: 'AI says',
      ExplanationLanguage.urdu: 'اے آئی کا کہنا ہے',
      ExplanationLanguage.romanUrdu: 'AI ka kehna hai',
    },
    'aiQuickSummary': {
      ExplanationLanguage.english: 'AI quick summary',
      ExplanationLanguage.urdu: 'اے آئی کی مختصر وضاحت',
      ExplanationLanguage.romanUrdu: 'AI ki mukhtasar wazahat',
    },
    'riskLow': {
      ExplanationLanguage.english: 'Low',
      ExplanationLanguage.urdu: 'کم',
      ExplanationLanguage.romanUrdu: 'Kam',
    },
    'riskModerate': {
      ExplanationLanguage.english: 'Moderate',
      ExplanationLanguage.urdu: 'درمیانہ',
      ExplanationLanguage.romanUrdu: 'Darmiyana',
    },
    'riskHigh': {
      ExplanationLanguage.english: 'High',
      ExplanationLanguage.urdu: 'زیادہ',
      ExplanationLanguage.romanUrdu: 'Zyada',
    },
    'riskCritical': {
      ExplanationLanguage.english: 'Critical',
      ExplanationLanguage.urdu: 'بہت زیادہ',
      ExplanationLanguage.romanUrdu: 'Bohat zyada',
    },
    'verdictLow': {
      ExplanationLanguage.english:
          'Little access to private information right now.',
      ExplanationLanguage.urdu:
          'اس وقت آپ کی ذاتی معلومات تک بہت کم رسائی ہے۔',
      ExplanationLanguage.romanUrdu:
          'Is waqt aap ki zaati maloomat tak bohat kam rasai hai.',
    },
    'verdictModerate': {
      ExplanationLanguage.english:
          'Some access to private information. Worth a quick look.',
      ExplanationLanguage.urdu:
          'آپ کی کچھ ذاتی معلومات تک رسائی ہے۔ ایک نظر ڈال لیں۔',
      ExplanationLanguage.romanUrdu:
          'Aap ki kuch zaati maloomat tak rasai hai. Aik nazar daal lein.',
    },
    'verdictHigh': {
      ExplanationLanguage.english:
          'A lot of access to private information. Review it.',
      ExplanationLanguage.urdu:
          'آپ کی بہت سی ذاتی معلومات تک رسائی ہے۔ اسے ضرور دیکھیں۔',
      ExplanationLanguage.romanUrdu:
          'Aap ki bohat si zaati maloomat tak rasai hai. Ise zaroor dekhein.',
    },
    'verdictCritical': {
      ExplanationLanguage.english:
          'Very broad access to private information. Review it carefully.',
      ExplanationLanguage.urdu:
          'آپ کی ذاتی معلومات تک بہت زیادہ رسائی ہے۔ احتیاط سے جائزہ لیں۔',
      ExplanationLanguage.romanUrdu:
          'Aap ki zaati maloomat tak bohat zyada rasai hai. Ehtiyat se jaiza lein.',
    },
    'needsAttention': {
      ExplanationLanguage.english: 'Needs attention',
      ExplanationLanguage.urdu: 'توجہ چاہیے',
      ExplanationLanguage.romanUrdu: 'Tawajjo chahiye',
    },
    'potentialConcern': {
      ExplanationLanguage.english: 'Potential concern',
      ExplanationLanguage.urdu: 'ممکنہ تشویش',
      ExplanationLanguage.romanUrdu: 'Mumkina tashweesh',
    },
    'lowRisk': {
      ExplanationLanguage.english: 'Low risk',
      ExplanationLanguage.urdu: 'کم خطرہ',
      ExplanationLanguage.romanUrdu: 'Kam khatra',
    },
    'unknown': {
      ExplanationLanguage.english: 'Unknown',
      ExplanationLanguage.urdu: 'نامعلوم',
      ExplanationLanguage.romanUrdu: 'Na-maloom',
    },
    'whatsOkay': {
      ExplanationLanguage.english: 'What’s okay',
      ExplanationLanguage.urdu: 'کیا ٹھیک ہے؟',
      ExplanationLanguage.romanUrdu: 'Kya theek hai?',
    },
    'needsAction': {
      ExplanationLanguage.english: 'Needs action',
      ExplanationLanguage.urdu: 'عمل درکار ہے',
      ExplanationLanguage.romanUrdu: 'Amal darkaar hai',
    },
    'whatToDo': {
      ExplanationLanguage.english: 'What you should do',
      ExplanationLanguage.urdu: 'آپ کو کیا کرنا چاہیے؟',
      ExplanationLanguage.romanUrdu: 'Aap ko kya karna chahiye?',
    },
    'reviewPermissions': {
      ExplanationLanguage.english: 'Review permissions',
      ExplanationLanguage.urdu: 'اجازتیں دیکھیں',
      ExplanationLanguage.romanUrdu: 'Ijazatein dekhein',
    },
    'openAppSettings': {
      ExplanationLanguage.english: 'Open app settings',
      ExplanationLanguage.urdu: 'ایپ کی سیٹنگز کھولیں',
      ExplanationLanguage.romanUrdu: 'App ki settings kholein',
    },
    'readPrivacyPolicy': {
      ExplanationLanguage.english: 'Read privacy policy',
      ExplanationLanguage.urdu: 'پرائیویسی پالیسی پڑھیں',
      ExplanationLanguage.romanUrdu: 'Privacy policy parhein',
    },
    'rescan': {
      ExplanationLanguage.english: 'Re-scan',
      ExplanationLanguage.urdu: 'دوبارہ چیک کریں',
      ExplanationLanguage.romanUrdu: 'Dobara check karein',
    },
    'explainThisApp': {
      ExplanationLanguage.english: 'Explain this app',
      ExplanationLanguage.urdu: 'اس ایپ کی وضاحت کریں',
      ExplanationLanguage.romanUrdu: 'Is app ki wazahat karein',
    },
    'scanThisApp': {
      ExplanationLanguage.english: 'Scan this app',
      ExplanationLanguage.urdu: 'اس ایپ کو چیک کریں',
      ExplanationLanguage.romanUrdu: 'Is app ko check karein',
    },
    'openScanner': {
      ExplanationLanguage.english: 'Open scanner',
      ExplanationLanguage.urdu: 'اسکینر کھولیں',
      ExplanationLanguage.romanUrdu: 'Scanner kholein',
    },
    'readSummary': {
      ExplanationLanguage.english: 'Read summary',
      ExplanationLanguage.urdu: 'خلاصہ سنائیں',
      ExplanationLanguage.romanUrdu: 'Khulasa sunayein',
    },
    'categoryCamera': {
      ExplanationLanguage.english: 'Camera',
      ExplanationLanguage.urdu: 'کیمرہ',
      ExplanationLanguage.romanUrdu: 'Camera',
    },
    'categoryMicrophone': {
      ExplanationLanguage.english: 'Microphone',
      ExplanationLanguage.urdu: 'مائیکروفون',
      ExplanationLanguage.romanUrdu: 'Microphone',
    },
    'categoryLocation': {
      ExplanationLanguage.english: 'Location',
      ExplanationLanguage.urdu: 'مقام',
      ExplanationLanguage.romanUrdu: 'Location',
    },
    'categoryContacts': {
      ExplanationLanguage.english: 'Contacts',
      ExplanationLanguage.urdu: 'رابطے',
      ExplanationLanguage.romanUrdu: 'Contacts',
    },
    'categoryStorage': {
      ExplanationLanguage.english: 'Photos & files',
      ExplanationLanguage.urdu: 'تصاویر اور فائلیں',
      ExplanationLanguage.romanUrdu: 'Photos aur files',
    },
    'categoryNotifications': {
      ExplanationLanguage.english: 'Notifications',
      ExplanationLanguage.urdu: 'اطلاعات',
      ExplanationLanguage.romanUrdu: 'Notifications',
    },
    'categoryPhone': {
      ExplanationLanguage.english: 'Phone',
      ExplanationLanguage.urdu: 'فون',
      ExplanationLanguage.romanUrdu: 'Phone',
    },
    'categorySms': {
      ExplanationLanguage.english: 'Messages',
      ExplanationLanguage.urdu: 'پیغامات',
      ExplanationLanguage.romanUrdu: 'Messages',
    },
    'categoryCalendar': {
      ExplanationLanguage.english: 'Calendar',
      ExplanationLanguage.urdu: 'کیلنڈر',
      ExplanationLanguage.romanUrdu: 'Calendar',
    },
    'categorySensors': {
      ExplanationLanguage.english: 'Body sensors',
      ExplanationLanguage.urdu: 'جسمانی سینسر',
      ExplanationLanguage.romanUrdu: 'Body sensors',
    },
    'categoryNetwork': {
      ExplanationLanguage.english: 'Internet & network',
      ExplanationLanguage.urdu: 'انٹرنیٹ',
      ExplanationLanguage.romanUrdu: 'Internet',
    },
    'categoryForegroundService': {
      ExplanationLanguage.english: 'Foreground service',
      ExplanationLanguage.urdu: 'پس منظر سروس',
      ExplanationLanguage.romanUrdu: 'Background service',
    },
    'categoryOther': {
      ExplanationLanguage.english: 'Other',
      ExplanationLanguage.urdu: 'دیگر',
      ExplanationLanguage.romanUrdu: 'Digar',
    },
    // ---- Premium Edition: primary UI chrome ----
    'navHome': {
      ExplanationLanguage.english: 'Home',
      ExplanationLanguage.urdu: 'ہوم',
      ExplanationLanguage.romanUrdu: 'Home',
    },
    'navApps': {
      ExplanationLanguage.english: 'Apps',
      ExplanationLanguage.urdu: 'ایپس',
      ExplanationLanguage.romanUrdu: 'Apps',
    },
    'navScan': {
      ExplanationLanguage.english: 'Scan',
      ExplanationLanguage.urdu: 'اسکین',
      ExplanationLanguage.romanUrdu: 'Scan',
    },
    'navInsights': {
      ExplanationLanguage.english: 'Insights',
      ExplanationLanguage.urdu: 'جائزہ',
      ExplanationLanguage.romanUrdu: 'Jaiza',
    },
    'navSettings': {
      ExplanationLanguage.english: 'Settings',
      ExplanationLanguage.urdu: 'سیٹنگز',
      ExplanationLanguage.romanUrdu: 'Settings',
    },
    'tagline': {
      ExplanationLanguage.english: 'See the Risk. Hear the Truth. Stay in Control.',
      ExplanationLanguage.urdu: 'خطرہ دیکھیں۔ سچ سنیں۔ کنٹرول اپنے ہاتھ میں رکھیں۔',
      ExplanationLanguage.romanUrdu: 'Khatra dekhein. Sach sunein. Control apne haath mein rakhein.',
    },
    'startScan': {
      ExplanationLanguage.english: 'Start Privacy Scan',
      ExplanationLanguage.urdu: 'پرائیویسی اسکین شروع کریں',
      ExplanationLanguage.romanUrdu: 'Privacy scan shuru karein',
    },
    'privacyRadar': {
      ExplanationLanguage.english: 'Privacy Radar',
      ExplanationLanguage.urdu: 'پرائیویسی ریڈار',
      ExplanationLanguage.romanUrdu: 'Privacy Radar',
    },
    'scanDocument': {
      ExplanationLanguage.english: 'Scan Document',
      ExplanationLanguage.urdu: 'دستاویز اسکین کریں',
      ExplanationLanguage.romanUrdu: 'Document scan karein',
    },
    'askLens': {
      ExplanationLanguage.english: 'Ask Lens',
      ExplanationLanguage.urdu: 'لینز سے پوچھیں',
      ExplanationLanguage.romanUrdu: 'Lens se poochein',
    },
    'privacyReport': {
      ExplanationLanguage.english: 'Privacy Report',
      ExplanationLanguage.urdu: 'پرائیویسی رپورٹ',
      ExplanationLanguage.romanUrdu: 'Privacy report',
    },
    'installedApps': {
      ExplanationLanguage.english: 'Installed apps',
      ExplanationLanguage.urdu: 'انسٹال شدہ ایپس',
      ExplanationLanguage.romanUrdu: 'Install shuda apps',
    },
    'reviewedApps': {
      ExplanationLanguage.english: 'Reviewed',
      ExplanationLanguage.urdu: 'چیک کی گئیں',
      ExplanationLanguage.romanUrdu: 'Check ki gayin',
    },
    'recentScans': {
      ExplanationLanguage.english: 'Recent scans',
      ExplanationLanguage.urdu: 'حالیہ اسکین',
      ExplanationLanguage.romanUrdu: 'Haaliya scans',
    },
    'noScansYet': {
      ExplanationLanguage.english: 'No apps checked yet',
      ExplanationLanguage.urdu: 'ابھی کوئی ایپ چیک نہیں کی گئی',
      ExplanationLanguage.romanUrdu: 'Abhi koi app check nahi ki gayi',
    },
    'checkAnApp': {
      ExplanationLanguage.english: 'Check an app',
      ExplanationLanguage.urdu: 'ایک ایپ چیک کریں',
      ExplanationLanguage.romanUrdu: 'Aik app check karein',
    },
    'monitoringOn': {
      ExplanationLanguage.english: 'Monitoring on',
      ExplanationLanguage.urdu: 'نگرانی جاری ہے',
      ExplanationLanguage.romanUrdu: 'Nigrani jari hai',
    },
    'monitoringOff': {
      ExplanationLanguage.english: 'Monitoring off',
      ExplanationLanguage.urdu: 'نگرانی بند ہے',
      ExplanationLanguage.romanUrdu: 'Nigrani band hai',
    },
    'privacyOverview': {
      ExplanationLanguage.english: 'Privacy overview',
      ExplanationLanguage.urdu: 'پرائیویسی کا جائزہ',
      ExplanationLanguage.romanUrdu: 'Privacy ka jaiza',
    },
    'quickActions': {
      ExplanationLanguage.english: 'Quick actions',
      ExplanationLanguage.urdu: 'فوری اقدامات',
      ExplanationLanguage.romanUrdu: 'Fori iqdamat',
    },
    'lensListening': {
      ExplanationLanguage.english: 'Listening…',
      ExplanationLanguage.urdu: 'سن رہا ہوں…',
      ExplanationLanguage.romanUrdu: 'Sun raha hoon…',
    },
    'lensThinking': {
      ExplanationLanguage.english: 'Thinking…',
      ExplanationLanguage.urdu: 'سوچ رہا ہوں…',
      ExplanationLanguage.romanUrdu: 'Soch raha hoon…',
    },
    'lensSpeaking': {
      ExplanationLanguage.english: 'Speaking…',
      ExplanationLanguage.urdu: 'بول رہا ہوں…',
      ExplanationLanguage.romanUrdu: 'Bol raha hoon…',
    },
    'lensReady': {
      ExplanationLanguage.english: 'Lens is ready',
      ExplanationLanguage.urdu: 'لینز تیار ہے',
      ExplanationLanguage.romanUrdu: 'Lens tayyar hai',
    },
  };


  /// All keys — used by the test to prove no translation is missing.
  static Iterable<String> get keys => _strings.keys;

  /// Localised string for [key] in [language]. Falls back to
  /// English when a translation is missing (never crashes).
  static String get(String key, ExplanationLanguage language) {
    final entry = _strings[key];
    if (entry == null) return key;
    return entry[language] ?? entry[ExplanationLanguage.english] ?? key;
  }

  /// Primary UI chrome in the app's language mode. Roman Urdu
  /// uses the Roman Urdu strings; Urdu uses Urdu script.
  static String ui(String key, AppLanguage language) =>
      get(key, language.explanation);
}
