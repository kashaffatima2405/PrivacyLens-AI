import '../l10n/app_strings.dart';
import '../l10n/explanation_language.dart';
import '../utils/permission_categorizer.dart';
import '../utils/risk_scorer.dart';

/// Builds the short, spoken privacy summary used by the Listen
/// buttons and by voice commands ("Read summary").
///
/// Rules, by design:
/// - Concise by default: one verdict, the enabled sensitive
///   categories, the policy line, one recommendation. Never more
///   than about 4 short sentences.
/// - Never claims a probability of hacking or theft — the score
///   is exposure, and the text says so.
/// - Never claims the user personally granted anything.
/// - The detailed version adds one short line per enabled
///   sensitive category (at most 3), using the category's plain
///   explanation.
String buildVoiceSummary({
  required String appName,
  required int score,
  required RiskLevel level,
  required List<PermissionCategory> grantedSensitiveCategories,
  required bool policyAvailable,
  required bool policyExplainsSensitive,
  required ExplanationLanguage language,
  bool detailed = false,
}) {
  final levelLabel = AppStrings.get(_levelKey(level), language);
  final categories =
      grantedSensitiveCategories.isEmpty
          ? _noneText(language)
          : grantedSensitiveCategories
              .map((c) => _categoryName(c, language))
              .join(_joiner(language));
  final policyLine =
      !policyAvailable
          ? _policyUnknown(language)
          : policyExplainsSensitive
          ? _policyExplains(language)
          : _policySilent(language);
  final recommendation = _recommendation(level, language);

  final text = _template(
    language,
    appName: appName,
    score: score,
    level: levelLabel,
    categories: categories,
    policyLine: policyLine,
    recommendation: recommendation,
  );
  if (!detailed) return text;
  final details =
      grantedSensitiveCategories
          .take(3)
          .map((c) => _categoryDetail(c, language))
          .join(' ');
  return details.isEmpty ? text : '$text $details';
}

String _levelKey(RiskLevel level) {
  switch (level) {
    case RiskLevel.low:
      return 'riskLow';
    case RiskLevel.moderate:
      return 'riskModerate';
    case RiskLevel.high:
      return 'riskHigh';
    case RiskLevel.critical:
      return 'riskCritical';
  }
}

String _categoryName(PermissionCategory c, ExplanationLanguage lang) {
  switch (c) {
    case PermissionCategory.camera:
      return AppStrings.get('categoryCamera', lang);
    case PermissionCategory.microphone:
      return AppStrings.get('categoryMicrophone', lang);
    case PermissionCategory.location:
      return AppStrings.get('categoryLocation', lang);
    case PermissionCategory.contacts:
      return AppStrings.get('categoryContacts', lang);
    case PermissionCategory.storage:
      return AppStrings.get('categoryStorage', lang);
    case PermissionCategory.notifications:
      return AppStrings.get('categoryNotifications', lang);
    case PermissionCategory.phone:
      return AppStrings.get('categoryPhone', lang);
    case PermissionCategory.sms:
      return AppStrings.get('categorySms', lang);
    case PermissionCategory.calendar:
      return AppStrings.get('categoryCalendar', lang);
    case PermissionCategory.sensors:
      return AppStrings.get('categorySensors', lang);
    case PermissionCategory.network:
      return AppStrings.get('categoryNetwork', lang);
    case PermissionCategory.foregroundService:
      return AppStrings.get('categoryForegroundService', lang);
    case PermissionCategory.other:
      return AppStrings.get('categoryOther', lang);
  }
}

String _noneText(ExplanationLanguage lang) {
  switch (lang) {
    case ExplanationLanguage.english:
      return 'no sensitive permissions';
    case ExplanationLanguage.urdu:
      return 'کوئی حساس اجازت نہیں';
    case ExplanationLanguage.romanUrdu:
      return 'koi sensitive permission nahi';
  }
}

String _joiner(ExplanationLanguage lang) {
  switch (lang) {
    case ExplanationLanguage.english:
      return ' and ';
    case ExplanationLanguage.urdu:
      return ' اور ';
    case ExplanationLanguage.romanUrdu:
      return ' aur ';
  }
}

String _policyUnknown(ExplanationLanguage lang) {
  switch (lang) {
    case ExplanationLanguage.english:
      return 'No privacy policy could be found to check, so some access is unknown.';
    case ExplanationLanguage.urdu:
      return 'اس ایپ کی پرائیویسی پالیسی نہیں ملی، اس لیے کچھ باتیں ابھی واضح نہیں ہیں۔';
    case ExplanationLanguage.romanUrdu:
      return 'Is ki privacy policy nahi mili, is liye kuch rasai na-maloom hai.';
  }
}

String _policyExplains(ExplanationLanguage lang) {
  switch (lang) {
    case ExplanationLanguage.english:
      return 'The privacy policy does mention this kind of access.';
    case ExplanationLanguage.urdu:
      return 'پالیسی میں اس رسائی کا ذکر ہے۔';
    case ExplanationLanguage.romanUrdu:
      return 'Privacy policy mein is rasai ka zikr maujood hai.';
  }
}

String _policySilent(ExplanationLanguage lang) {
  switch (lang) {
    case ExplanationLanguage.english:
      return 'The privacy policy does not clearly explain some sensitive access.';
    case ExplanationLanguage.urdu:
      return 'پالیسی میں یہ واضح نہیں کہ یہ رسائی کیوں چاہیے۔';
    case ExplanationLanguage.romanUrdu:
      return 'Privacy policy mein kuch sensitive rasai ki wazahat clear nahi hai.';
  }
}

String _recommendation(RiskLevel level, ExplanationLanguage lang) {
  final review =
      level == RiskLevel.low
          ? _reviewLow(lang)
          : _reviewHigh(lang);
  return review;
}

String _reviewLow(ExplanationLanguage lang) {
  switch (lang) {
    case ExplanationLanguage.english:
      return 'No urgent action is needed, but you can review the permissions any time.';
    case ExplanationLanguage.urdu:
      return 'فوری کوئی کارروائی ضروری نہیں، لیکن آپ کسی بھی وقت اجازتیں دیکھ سکتے ہیں۔';
    case ExplanationLanguage.romanUrdu:
      return 'Fori koi karwai zaroori nahi, lekin aap kisi bhi waqt permissions dekh sakte hain.';
  }
}

String _reviewHigh(ExplanationLanguage lang) {
  switch (lang) {
    case ExplanationLanguage.english:
      return 'We recommend reviewing the permissions in the app settings.';
    case ExplanationLanguage.urdu:
      return 'اگر آپ کو ان اجازتوں کی ضرورت نہیں، تو انہیں موبائل کی سیٹنگز سے بند کر دیں۔';
    case ExplanationLanguage.romanUrdu:
      return 'Behtar hoga ke aap app ki settings mein permissions dekhein.';
  }
}

String _template(
  ExplanationLanguage lang, {
  required String appName,
  required int score,
  required String level,
  required String categories,
  required String policyLine,
  required String recommendation,
}) {
  switch (lang) {
    case ExplanationLanguage.english:
      return '$appName has $level privacy exposure, $score out of 100. '
          '$categories permissions are enabled. $policyLine $recommendation';
    case ExplanationLanguage.urdu:
      return '$appName کی پرائیویسی نمائش $level ہے، 100 میں سے $score۔ '
          'اس ایپ کو $categories تک رسائی حاصل ہے۔ $policyLine $recommendation';
    case ExplanationLanguage.romanUrdu:
      return '$appName ka privacy risk $level hai, 100 mein se $score. '
          '$categories permissions on hain. $policyLine $recommendation';
  }
}

String _categoryDetail(PermissionCategory c, ExplanationLanguage lang) {
  final name = _categoryName(c, lang);
  switch (lang) {
    case ExplanationLanguage.english:
      return '$name: ${c.explanation}';
    case ExplanationLanguage.urdu:
      return '$name: ${_urduExplanation(c)}';
    case ExplanationLanguage.romanUrdu:
      return '$name: ${_romanExplanation(c)}';
  }
}

String _urduExplanation(PermissionCategory c) {
  switch (c) {
    case PermissionCategory.camera:
      return 'یہ تصاویر لے سکتا ہے اور ویڈیو بنا سکتا ہے۔';
    case PermissionCategory.microphone:
      return 'یہ آواز ریکارڈ کر سکتا ہے۔';
    case PermissionCategory.location:
      return 'یہ آپ کا مقام دیکھ سکتا ہے۔';
    case PermissionCategory.contacts:
      return 'یہ آپ کے رابطے دیکھ سکتا ہے۔';
    case PermissionCategory.storage:
      return 'یہ آپ کی تصاویر اور فائلیں دیکھ سکتا ہے۔';
    case PermissionCategory.notifications:
      return 'آپ کی سکرین پر اطلاعات دکھا سکتا ہے۔';
    case PermissionCategory.phone:
      return 'یہ فون کالز کی معلومات دیکھ سکتا ہے۔';
    case PermissionCategory.sms:
      return 'یہ پیغامات پڑھ سکتا ہے۔';
    case PermissionCategory.calendar:
      return 'یہ کیلنڈر کے ایونٹس دیکھ سکتا ہے۔';
    case PermissionCategory.sensors:
      return 'جسمانی سینسر کی معلومات پڑھ سکتا ہے۔';
    case PermissionCategory.network:
      return 'انٹرنیٹ سے جڑ سکتا ہے۔';
    case PermissionCategory.foregroundService:
      return 'پس منظر میں چل سکتا ہے۔ یہ اکیلے مائیکروفون یا مقام تک رسائی نہیں دیتا۔';
    case PermissionCategory.other:
      return 'فون کی دیگر خصوصیات استعمال کر سکتا ہے۔';
  }
}

String _romanExplanation(PermissionCategory c) {
  switch (c) {
    case PermissionCategory.camera:
      return 'Photos le sakta hai aur video bana sakta hai.';
    case PermissionCategory.microphone:
      return 'Awaaz record kar sakta hai.';
    case PermissionCategory.location:
      return 'Aap ka location dekh sakta hai.';
    case PermissionCategory.contacts:
      return 'Aap ke contacts dekh sakta hai.';
    case PermissionCategory.storage:
      return 'Aap ki photos aur files dekh sakta hai.';
    case PermissionCategory.notifications:
      return 'Aap ki screen par notifications dikha sakta hai.';
    case PermissionCategory.phone:
      return 'Phone calls ki maloomat dekh sakta hai.';
    case PermissionCategory.sms:
      return 'Messages parh sakta hai.';
    case PermissionCategory.calendar:
      return 'Calendar ke events dekh sakta hai.';
    case PermissionCategory.sensors:
      return 'Body sensors ki maloomat parh sakta hai.';
    case PermissionCategory.network:
      return 'Internet se jur sakta hai.';
    case PermissionCategory.foregroundService:
      return 'Background mein chal sakta hai. Ye akele microphone ya location tak rasai nahi deta.';
    case PermissionCategory.other:
      return 'Phone ki digar khusoosiyat istemal kar sakta hai.';
  }
}

/// Short spoken overview of the whole phone, used by the Home
/// Listen button and by the "Read summary" voice command.
/// Same content in all three languages; never more than two
/// sentences.
String buildOverviewVoiceSummary({
  required int totalApps,
  required int scannedCount,
  required int averageScore,
  required int needsAttentionCount,
  required ExplanationLanguage language,
}) {
  if (scannedCount == 0) {
    switch (language) {
      case ExplanationLanguage.english:
        return 'You have $totalApps apps on your phone. No app has been checked yet. Pick an app from the Apps tab to see what it can access.';
      case ExplanationLanguage.urdu:
        return 'آپ کے فون میں $totalApps ایپس ہیں۔ ابھی کوئی ایپ چیک نہیں کی گئی۔ ایپس کی فہرست سے کوئی ایپ چنیں اور دیکھیں کہ وہ کیا دیکھ سکتی ہے۔';
      case ExplanationLanguage.romanUrdu:
        return 'Aap ke phone mein $totalApps apps hain. Abhi koi app check nahi ki gayi. Apps ki list se koi app chunein aur dekhein ke wo kya dekh sakti hai.';
    }
  }
  final level =
      averageScore <= 24
          ? RiskLevel.low
          : averageScore <= 49
          ? RiskLevel.moderate
          : averageScore <= 74
          ? RiskLevel.high
          : RiskLevel.critical;
  final levelLabel = AppStrings.get(_levelKey(level), language);
  switch (language) {
    case ExplanationLanguage.english:
      return '$scannedCount apps checked. Average privacy exposure is $levelLabel, $averageScore out of 100. $needsAttentionCount apps need attention.';
    case ExplanationLanguage.urdu:
      return '$scannedCount ایپس چیک ہو چکی ہیں۔ اوسط نمائش $levelLabel ہے، 100 میں سے $averageScore۔ $needsAttentionCount ایپس پر نظر ڈالنی چاہیے۔';
    case ExplanationLanguage.romanUrdu:
      return '$scannedCount apps check ki gayin. Average privacy risk $levelLabel hai, 100 mein se $averageScore. $needsAttentionCount apps ko tawajjo chahiye.';
  }
}
