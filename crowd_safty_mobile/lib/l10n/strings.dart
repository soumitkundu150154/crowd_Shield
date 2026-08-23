/// Minimal, dependency-free localization. Add a language by adding a key to
/// [supportedLanguages] and a matching map in [_strings]. Every screen reads
/// through [AppStrings.of(code)] so new languages need no other code change.
class AppLanguage {
  final String code; // e.g. 'en'
  final String label; // shown in the picker, in that language's own script
  const AppLanguage(this.code, this.label);
}

const List<AppLanguage> supportedLanguages = [
  AppLanguage('en', 'English'),
  AppLanguage('hi', 'हिन्दी'),
  AppLanguage('bn', 'বাংলা'),
  AppLanguage('ta', 'தமிழ்'),
  AppLanguage('es', 'Español'),
];

class AppStrings {
  final Map<String, String> _m;
  AppStrings._(this._m);

  static AppStrings of(String code) =>
      AppStrings._(_strings[code] ?? _strings['en']!);

  String get(String key) => _m[key] ?? _strings['en']![key] ?? key;

  // Convenience getters for the strings used across the app.
  String get chooseLanguage => get('choose_language');
  String get continueLabel => get('continue');
  String get liveMap => get('live_map');
  String get alerts => get('alerts');
  String get report => get('report');
  String get safetyInfo => get('safety_info');
  String get tapToSetLocation => get('tap_to_set_location');
  String get locationSet => get('location_set');
  String get riskLow => get('risk_low');
  String get riskMedium => get('risk_medium');
  String get riskHigh => get('risk_high');
  String get noAlertsYet => get('no_alerts_yet');
  String get reportIncident => get('report_incident');
  String get category => get('category');
  String get description => get('description');
  String get addPhotoOptional => get('add_photo_optional');
  String get submit => get('submit');
  String get submitted => get('submitted');
  String get submitFailed => get('submit_failed');
  String get catStampede => get('cat_stampede');
  String get catMedical => get('cat_medical');
  String get catLostPerson => get('cat_lost_person');
  String get catOther => get('cat_other');
  String get emergencyContacts => get('emergency_contacts');
  String get nearestExits => get('nearest_exits');
  String get connecting => get('connecting');
  String get reconnecting => get('reconnecting');
  String get live => get('live');
  String get noVenueYet => get('no_venue_yet');
  String get yourZone => get('your_zone');
  String get changeLanguage => get('change_language');
  String get setLocationFirst => get('set_location_first');
  String get useMyGps => get('use_my_gps');
  String get tapMapInstruction => get('tap_map_instruction');
}

const Map<String, Map<String, String>> _strings = {
  'en': {
    'choose_language': 'Choose your language',
    'continue': 'Continue',
    'live_map': 'Live Map',
    'alerts': 'Alerts',
    'report': 'Report',
    'safety_info': 'Safety Info',
    'tap_to_set_location': 'Tap the map to set your location',
    'location_set': 'Location set',
    'risk_low': 'Low',
    'risk_medium': 'Medium',
    'risk_high': 'High',
    'no_alerts_yet': 'No alerts yet. You\'ll see them here as they happen.',
    'report_incident': 'Report an incident',
    'category': 'Category',
    'description': 'Description',
    'add_photo_optional': 'Add photo (optional)',
    'submit': 'Submit report',
    'submitted': 'Report submitted. Thank you.',
    'submit_failed': 'Could not submit. Check your connection and try again.',
    'cat_stampede': 'Stampede risk / overcrowding',
    'cat_medical': 'Medical emergency',
    'cat_lost_person': 'Lost person',
    'cat_other': 'Other',
    'emergency_contacts': 'Emergency contacts',
    'nearest_exits': 'Nearest exits',
    'connecting': 'Connecting…',
    'reconnecting': 'Reconnecting…',
    'live': 'Live',
    'no_venue_yet': 'The venue map isn\'t set up yet. Please check back shortly.',
    'your_zone': 'Your zone',
    'change_language': 'Change language',
    'set_location_first': 'Set your location on the map first',
    'use_my_gps': 'Use my GPS',
    'tap_map_instruction': 'Tap anywhere on the map below',
  },
  'hi': {
    'choose_language': 'अपनी भाषा चुनें',
    'continue': 'जारी रखें',
    'live_map': 'लाइव मैप',
    'alerts': 'अलर्ट',
    'report': 'रिपोर्ट',
    'safety_info': 'सुरक्षा जानकारी',
    'tap_to_set_location': 'अपना स्थान सेट करने के लिए मैप पर टैप करें',
    'location_set': 'स्थान सेट हो गया',
    'risk_low': 'कम',
    'risk_medium': 'मध्यम',
    'risk_high': 'उच्च',
    'no_alerts_yet': 'अभी कोई अलर्ट नहीं है। यहां दिखाई देंगे।',
    'report_incident': 'घटना की रिपोर्ट करें',
    'category': 'श्रेणी',
    'description': 'विवरण',
    'add_photo_optional': 'फोटो जोड़ें (वैकल्पिक)',
    'submit': 'रिपोर्ट भेजें',
    'submitted': 'रिपोर्ट भेज दी गई। धन्यवाद।',
    'submit_failed': 'भेजने में विफल। कनेक्शन जांचें और फिर से प्रयास करें।',
    'cat_stampede': 'भगदड़ का खतरा / भीड़',
    'cat_medical': 'चिकित्सा आपातकाल',
    'cat_lost_person': 'लापता व्यक्ति',
    'cat_other': 'अन्य',
    'emergency_contacts': 'आपातकालीन संपर्क',
    'nearest_exits': 'निकटतम निकास',
    'connecting': 'जुड़ रहा है…',
    'reconnecting': 'फिर से जुड़ रहा है…',
    'live': 'लाइव',
    'no_venue_yet': 'स्थल मैप अभी तैयार नहीं है। कृपया बाद में देखें।',
    'your_zone': 'आपका क्षेत्र',
    'change_language': 'भाषा बदलें',
    'set_location_first': 'पहले मैप पर अपना स्थान सेट करें',
    'use_my_gps': 'मेरा जीपीएस उपयोग करें',
    'tap_map_instruction': 'नीचे मैप पर कहीं भी टैप करें',
  },
  'bn': {
    'choose_language': 'আপনার ভাষা বেছে নিন',
    'continue': 'চালিয়ে যান',
    'live_map': 'লাইভ মানচিত্র',
    'alerts': 'সতর্কতা',
    'report': 'রিপোর্ট',
    'safety_info': 'সুরক্ষা তথ্য',
    'tap_to_set_location': 'আপনার অবস্থান সেট করতে মানচিত্রে ট্যাপ করুন',
    'location_set': 'অবস্থান নির্ধারিত হয়েছে',
    'risk_low': 'কম',
    'risk_medium': 'মাঝারি',
    'risk_high': 'উচ্চ',
    'no_alerts_yet': 'এখনও কোনো সতর্কতা নেই। ঘটলে এখানে দেখাবে।',
    'report_incident': 'ঘটনা রিপোর্ট করুন',
    'category': 'বিভাগ',
    'description': 'বিবরণ',
    'add_photo_optional': 'ছবি যোগ করুন (ঐচ্ছিক)',
    'submit': 'রিপোর্ট জমা দিন',
    'submitted': 'রিপোর্ট জমা হয়েছে। ধন্যবাদ।',
    'submit_failed': 'জমা দেওয়া যায়নি। সংযোগ পরীক্ষা করে আবার চেষ্টা করুন।',
    'cat_stampede': 'পদদলিত হওয়ার ঝুঁকি / ভিড়',
    'cat_medical': 'চিকিৎসা জরুরি অবস্থা',
    'cat_lost_person': 'নিখোঁজ ব্যক্তি',
    'cat_other': 'অন্যান্য',
    'emergency_contacts': 'জরুরি যোগাযোগ',
    'nearest_exits': 'নিকটতম প্রস্থান',
    'connecting': 'সংযোগ হচ্ছে…',
    'reconnecting': 'পুনরায় সংযোগ হচ্ছে…',
    'live': 'লাইভ',
    'no_venue_yet': 'ভেন্যু মানচিত্র এখনও প্রস্তুত নয়। শীঘ্রই আবার দেখুন।',
    'your_zone': 'আপনার অঞ্চল',
    'change_language': 'ভাষা পরিবর্তন করুন',
    'set_location_first': 'প্রথমে মানচিত্রে আপনার অবস্থান সেট করুন',
    'use_my_gps': 'আমার জিপিএস ব্যবহার করুন',
    'tap_map_instruction': 'নিচের মানচিত্রে যেকোনো জায়গায় ট্যাপ করুন',
  },
  'ta': {
    'choose_language': 'உங்கள் மொழியைத் தேர்ந்தெடுக்கவும்',
    'continue': 'தொடரவும்',
    'live_map': 'நேரடி வரைபடம்',
    'alerts': 'எச்சரிக்கைகள்',
    'report': 'புகார்',
    'safety_info': 'பாதுகாப்பு தகவல்',
    'tap_to_set_location': 'உங்கள் இருப்பிடத்தை அமைக்க வரைபடத்தில் தட்டவும்',
    'location_set': 'இருப்பிடம் அமைக்கப்பட்டது',
    'risk_low': 'குறைவு',
    'risk_medium': 'நடுத்தரம்',
    'risk_high': 'அதிகம்',
    'no_alerts_yet': 'இன்னும் எச்சரிக்கைகள் இல்லை.',
    'report_incident': 'சம்பவத்தை புகாரளிக்கவும்',
    'category': 'வகை',
    'description': 'விளக்கம்',
    'add_photo_optional': 'புகைப்படம் சேர்க்கவும் (விருப்பம்)',
    'submit': 'புகார் அனுப்பவும்',
    'submitted': 'புகார் அனுப்பப்பட்டது. நன்றி.',
    'submit_failed': 'அனுப்ப முடியவில்லை. இணைப்பை சரிபார்த்து மீண்டும் முயற்சிக்கவும்.',
    'cat_stampede': 'நெரிசல் ஆபத்து',
    'cat_medical': 'மருத்துவ அவசரநிலை',
    'cat_lost_person': 'காணாமல் போன நபர்',
    'cat_other': 'மற்றவை',
    'emergency_contacts': 'அவசர தொடர்புகள்',
    'nearest_exits': 'அருகிலுள்ள வெளியேறும் வழிகள்',
    'connecting': 'இணைக்கிறது…',
    'reconnecting': 'மீண்டும் இணைக்கிறது…',
    'live': 'நேரடி',
    'no_venue_yet': 'இட வரைபடம் இன்னும் அமைக்கப்படவில்லை.',
    'your_zone': 'உங்கள் மண்டலம்',
    'change_language': 'மொழியை மாற்று',
    'set_location_first': 'முதலில் வரைபடத்தில் உங்கள் இருப்பிடத்தை அமைக்கவும்',
    'use_my_gps': 'எனது ஜிபிஎஸ் பயன்படுத்தவும்',
    'tap_map_instruction': 'கீழே உள்ள வரைபடத்தில் எங்கும் தட்டவும்',
  },
  'es': {
    'choose_language': 'Elige tu idioma',
    'continue': 'Continuar',
    'live_map': 'Mapa en vivo',
    'alerts': 'Alertas',
    'report': 'Reportar',
    'safety_info': 'Información de seguridad',
    'tap_to_set_location': 'Toca el mapa para fijar tu ubicación',
    'location_set': 'Ubicación fijada',
    'risk_low': 'Bajo',
    'risk_medium': 'Medio',
    'risk_high': 'Alto',
    'no_alerts_yet': 'Aún no hay alertas. Aparecerán aquí.',
    'report_incident': 'Reportar un incidente',
    'category': 'Categoría',
    'description': 'Descripción',
    'add_photo_optional': 'Agregar foto (opcional)',
    'submit': 'Enviar reporte',
    'submitted': 'Reporte enviado. Gracias.',
    'submit_failed': 'No se pudo enviar. Revisa tu conexión e intenta de nuevo.',
    'cat_stampede': 'Riesgo de estampida / aglomeración',
    'cat_medical': 'Emergencia médica',
    'cat_lost_person': 'Persona perdida',
    'cat_other': 'Otro',
    'emergency_contacts': 'Contactos de emergencia',
    'nearest_exits': 'Salidas más cercanas',
    'connecting': 'Conectando…',
    'reconnecting': 'Reconectando…',
    'live': 'En vivo',
    'no_venue_yet': 'El mapa del recinto aún no está listo.',
    'your_zone': 'Tu zona',
    'change_language': 'Cambiar idioma',
    'set_location_first': 'Primero fija tu ubicación en el mapa',
    'use_my_gps': 'Usar mi GPS',
    'tap_map_instruction': 'Toca cualquier lugar del mapa de abajo',
  },
};
