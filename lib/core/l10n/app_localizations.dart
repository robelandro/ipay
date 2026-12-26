import 'package:flutter/widgets.dart';

class AppLocalizations {
  const AppLocalizations(this.locale);

  final Locale locale;

  bool get isAmharic => locale.languageCode == 'am';

  static const supportedLocales = <Locale>[Locale('en'), Locale('am')];

  static const delegate = _AppLocalizationsDelegate();

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations) ??
        const AppLocalizations(Locale('en'));
  }

  // App / Brand / Splash
  String get appTitle => isAmharic ? 'አይፔይ ላይቭ' : 'iPay Live';
  String get brandTag => isAmharic ? 'አይፔይ  /  ላይቭ' : 'iPay  /  LIVE';
  String get splashTagline =>
      isAmharic ? 'ክፍያዎች በአንድ እይታ' : 'PAYMENTS AT A GLANCE';
  String get splashSubtitle =>
      isAmharic ? 'ለእያንዳንዱ ደንበኛ ግልጽ እይታ' : 'A clearer view for every customer';

  // Common statuses & actions
  String get listening => isAmharic ? 'በማዳመጥ ላይ' : 'Listening';
  String get paused => isAmharic ? 'ቆሟል' : 'Paused';
  String get setup => isAmharic ? 'ዝግጅት' : 'Setup';
  String get pause => isAmharic ? 'አቁም' : 'Pause';
  String get resume => isAmharic ? 'ቀጥል' : 'Resume';
  String get startLiveDisplay =>
      isAmharic ? 'ቀጥታ እይታ ጀምር' : 'Start live display';
  String get resumeLive => isAmharic ? 'ቀጥታ ቀጥል' : 'Resume live';
  String get starting => isAmharic ? 'በመጀመር ላይ…' : 'Starting…';
  String get newSession => isAmharic ? 'አዲስ ክፍለ ጊዜ' : 'New session';
  String get newShort => isAmharic ? 'አዲስ' : 'New';
  String get etb => isAmharic ? 'ብር' : 'ETB';
  String get english => 'English';
  String get amharic => 'አማርኛ';

  // Live display screen
  String get liveTransactions => isAmharic ? 'ቀጥታ ግብይቶች' : 'Live transactions';
  String get recentActivity => isAmharic ? 'የቅርብ እንቅስቃሴ' : 'Recent activity';
  String get pausedStillRecording =>
      isAmharic ? 'ቆሟል · መመዝገብ ይቀጥላል' : 'Paused · still recording';
  String get rotatesEvery6Sec =>
      isAmharic ? 'በየ 6 ሰከንድ ይቀየራል' : 'Rotates every 6 sec';
  String get newestFirst => isAmharic ? 'አዲሱ መጀመሪያ' : 'Newest first';
  String get receivedToday => isAmharic ? 'ዛሬ የተቀበሉት' : 'Received today';
  String get sessionReceived =>
      isAmharic ? 'በዚህ ክፍለ ጊዜ የተቀበሉት' : 'Session received';
  String get payments => isAmharic ? 'ክፍያዎች' : 'Payments';
  String get readyForNextPayment =>
      isAmharic ? 'ለቀጣዩ ክፍያ ዝግጁ ነው' : 'Ready for the next payment';
  String get emptyLiveSubtitle => isAmharic
      ? 'የታወቁ የክፍያ ኤስኤምኤስ መልዕክቶችን ለማሳየት ቀጥታ እይታውን ይጀምሩ።'
      : 'Start the live display to show recognized transfer SMS messages.';
  String get paymentReceived => isAmharic ? 'ክፍያ ደርሷል' : 'PAYMENT RECEIVED';
  String get transferSent => isAmharic ? 'ገንዘብ ተልኳል' : 'TRANSFER SENT';
  String get smsNoticeIncoming =>
      isAmharic ? 'የኤስኤምኤስ ማሳወቂያ · ገቢ' : 'SMS notice · Incoming';
  String get smsNoticeOutgoing =>
      isAmharic ? 'የኤስኤምኤስ ማሳወቂያ · ወጪ' : 'SMS notice · Outgoing';
  String get disclaimer => isAmharic
      ? 'የኤስኤምኤስ ማሳወቂያ ብቻ። አስፈላጊ ክፍያዎችን በባንክዎ ያረጋግጡ።'
      : 'SMS notice only. Verify important payments with your bank.';
  String get storageError => isAmharic
      ? 'የአካባቢው የግብይት ማከማቻ መክፈት አልተቻለም። እባክዎ አይፔይን ዘግተው እንደገና ይክፈቱ።'
      : 'Local transaction storage could not be opened. Please close and reopen iPay.';
  String get newSessionTooltip => isAmharic
      ? 'ታሪክን ሳያጠፋ አዲስ የቀጥታ ዝርዝር ይጀምራል'
      : 'Starts a fresh live feed and keeps history';
  String get enterFocusMode => isAmharic ? 'የትኩረት ሁነታ አብራ' : 'Enter focus mode';
  String get exitFocusMode => isAmharic ? 'የትኩረት ሁነታ አጥፋ' : 'Exit focus mode';
  String get analyzeSmsHistory =>
      isAmharic ? 'የኤስኤምኤስ ታሪክ መርምር' : 'Analyze SMS history';
  String get savedLiveSessions =>
      isAmharic ? 'የተቀመጡ የቀጥታ ክፍለ ጊዜዎች' : 'Saved live sessions';
  String get settings => isAmharic ? 'ቅንብሮች' : 'Settings';
  String get mutePaymentSound =>
      isAmharic ? 'የክፍያ ድምፅ አጥፋ' : 'Mute payment voice';
  String get enablePaymentSound =>
      isAmharic ? 'የክፍያ ድምፅ አብራ' : 'Read payments aloud';
  String get switchLanguageTooltip =>
      isAmharic ? 'Switch to English' : 'ወደ አማርኛ ቀይር';

  // Battery banner
  String get batteryUnrestricted => isAmharic
      ? 'የጀርባ ባትሪ ገደቦች ተሰናክለዋል።'
      : 'Background battery restrictions are disabled.';
  String get batteryRestricted => isAmharic
      ? 'የባትሪ ማመቻቸት የጀርባ ኤስኤምኤስን ሊያዘገይ ይችላል። ያልተገደበ አጠቃቀም ይፍቀዱ፤ በHuawei ላይ Auto-launch እና Run in background ያብሩ።'
      : 'Battery optimization may delay background SMS. Allow unrestricted use; on Huawei, also enable Auto-launch and Run in background.';
  String get allowBackgroundActivity =>
      isAmharic ? 'የጀርባ እንቅስቃሴ ፍቀድ' : 'Allow background activity';

  // Live display snackbars
  String get smsListenerDisconnected => isAmharic
      ? 'የኤስኤምኤስ አድማጭ ተቋርጧል። ለመቀጠል አይፔይ ላይቭን እንደገና ይክፈቱ።'
      : 'SMS listener disconnected. Reopen iPay Live to reconnect.';
  String get couldNotReadStatus => isAmharic
      ? 'የቀጥታ እይታ ሁኔታን ማንበብ አልተቻለም።'
      : 'Could not read live display status.';
  String get allowSmsAccess => isAmharic
      ? 'የቀጥታ ግብይት እይታን ለመጀመር የኤስኤምኤስ ፍቃድ ይስጡ።'
      : 'Allow SMS access to start the live transaction display.';
  String get couldNotStartListening => isAmharic
      ? 'አንድሮይድ የኤስኤምኤስ ማዳመጥን መጀመር አልቻለም።'
      : 'Android could not start SMS listening.';
  String get couldNotStartSession =>
      isAmharic ? 'አዲስ ክፍለ ጊዜ መጀመር አልተቻለም።' : 'Could not start a new session.';
  String get couldNotSavePauseSetting => isAmharic
      ? 'የማቆም ቅንብርን ማስቀመጥ አልተቻለም።'
      : 'Could not save the pause setting.';
  String get couldNotSaveFocusMode =>
      isAmharic ? 'የትኩረት ሁነታን ማስቀመጥ አልተቻለም።' : 'Could not save focus mode.';
  String get openBatterySettings => isAmharic
      ? 'የአንድሮይድ የባትሪ ቅንብሮችን ከፍተው የጀርባ እንቅስቃሴን ይፍቀዱ።'
      : 'Open Android battery settings and allow background activity.';

  // Settings screen
  String get language => isAmharic ? 'ቋንቋ' : 'Language';
  String get languageSubtitle => isAmharic
      ? 'የመተግበሪያውን ቋንቋ ይምረጡ።'
      : 'Choose the display language for the app.';
  String get focusMode => isAmharic ? 'የትኩረት ሁነታ' : 'Focus mode';
  String get focusModeSubtitle => isAmharic
      ? 'የቀጥታ ግብይቱን እና የክፍለ ጊዜ ድምሩን በቀላሉ ያሳዩ።'
      : 'Show the live transaction and session total with less detail.';
  String get paymentSound => isAmharic ? 'የክፍያ ድምፅ ማንበብ' : 'Read payment aloud';
  String get paymentSoundSubtitle => isAmharic
      ? 'አዲስ የቀጥታ ክፍያ ሲደርስ መጠኑን በድምፅ ያንብብ። በነባሪነት ጠፍቷል።'
      : 'Speak the payment amount out loud when a new live payment arrives. Disabled by default.';
  String get testSound => isAmharic ? 'ድምፅ ሞክር' : 'Test voice';
  String get samplePaymentAnnouncement => isAmharic
      ? '500 ብር በቴሌብር ደርሷል።'
      : 'Payment received. 500 birr via telebirr.';
  String get voiceEnabledAnnouncement =>
      isAmharic ? 'የክፍያ ድምፅ ማንበብ ነቅቷል።' : 'Payment voice alerts enabled.';

  String paymentAnnouncement({
    required bool incoming,
    required int amountMinor,
    required String provider,
  }) {
    final whole = amountMinor ~/ 100;
    final cents = amountMinor % 100;
    if (isAmharic) {
      final amount = cents == 0
          ? '$whole'
          : '$whole.${cents.toString().padLeft(2, '0')}';
      return incoming
          ? '$amount ብር በ$provider ደርሷል።'
          : '$amount ብር በ$provider ተልኳል።';
    }
    final amount = cents == 0
        ? '$whole birr'
        : '$whole birr and $cents ${cents == 1 ? 'cent' : 'cents'}';
    return incoming
        ? 'Payment received. $amount via $provider.'
        : 'Transfer sent. $amount via $provider.';
  }

  String get couldNotLoadSettings =>
      isAmharic ? 'የኤስኤምኤስ ቅንብሮችን መጫን አልተቻለም።' : 'Could not load SMS settings.';
  String get couldNotSaveProviderSettings => isAmharic
      ? 'የአቅራቢ ቅንብሮችን ማስቀመጥ አልተቻለም።'
      : 'Could not save provider settings.';
  String get couldNotSaveSoundSetting => isAmharic
      ? 'የክፍያ ድምፅ ቅንብርን ማስቀመጥ አልተቻለም።'
      : 'Could not save payment sound setting.';
  String get couldNotPlaySound =>
      isAmharic ? 'የክፍያ ድምፅ ማጫወት አልተቻለም።' : 'Could not play the payment sound.';
  String get smsProviders => isAmharic ? 'የኤስኤምኤስ አቅራቢዎች' : 'SMS providers';
  String get smsProvidersSubtitle => isAmharic
      ? 'ለእያንዳንዱ አቅራቢ ገቢ እና ወጪ ክትትልን ያብሩ ወይም ያጥፉ። የጠፉ አማራጮች በቀጥታ ማዳመጥና በታሪክ ምርመራ አይታዩም።'
      : 'Enable incoming and outgoing tracking per provider. Disabled cells are ignored by both live listening and inbox analysis.';
  String get enableAll => isAmharic ? 'ሁሉንም አብራ' : 'Enable all';
  String get disableAll => isAmharic ? 'ሁሉንም አጥፋ' : 'Disable all';
  String get providerColumn => isAmharic ? 'አቅራቢ' : 'Provider';
  String get incomingShort => isAmharic ? 'ገቢ' : 'In';
  String get outgoingShort => isAmharic ? 'ወጪ' : 'Out';
  String get toggleIncomingAll =>
      isAmharic ? 'ለሁሉም አቅራቢዎች ገቢን ቀይር' : 'Toggle incoming for all providers';
  String get toggleOutgoingAll =>
      isAmharic ? 'ለሁሉም አቅራቢዎች ወጪን ቀይር' : 'Toggle outgoing for all providers';
  String get settingsPrivacyNote => isAmharic
      ? 'ከእነዚህ ላኪዎች የተረጋገጡ የመልዕክት ቅርጾች ብቻ ይደገፋሉ። የኤስኤምኤስ ይዘት በዚህ ስልክ ላይ ብቻ ይተነተናል።'
      : 'Only verified message patterns from these senders are supported. SMS content is processed locally on this phone.';

  // SMS Analysis screen
  String get analyzeSmsInbox =>
      isAmharic ? 'የኤስኤምኤስ ሳጥን መርምር' : 'Analyze SMS inbox';
  String get chooseDateRange =>
      isAmharic ? 'የቀን ክልል ይምረጡ' : 'Choose a date range';
  String get chooseDateRangeSubtitle => isAmharic
      ? 'ከነቁ አቅራቢዎች የገቡ መልዕክቶችን መርምረው የታወቁ ዝውውሮችን በስልኩ ታሪክ ውስጥ ያስቀምጡ።'
      : 'Scan inbox messages from enabled providers and save recognized transfers to this phone’s local history.';
  String get fromLabel => isAmharic ? 'ከ' : 'From';
  String get toLabel => isAmharic ? 'እስከ' : 'To';
  String get chooseStartDate =>
      isAmharic ? 'የመጀመሪያ ቀን ይምረጡ' : 'Choose start date';
  String get chooseEndDate => isAmharic ? 'የመጨረሻ ቀን ይምረጡ' : 'Choose end date';
  String get endDateBeforeStart => isAmharic
      ? 'የመጨረሻው ቀን ከመጀመሪያው ቀን ጋር እኩል ወይም በኋላ መሆን አለበት።'
      : 'End date must be the same as or later than start date.';
  String get readSmsPermissionNeeded => isAmharic
      ? 'የገቢ መልዕክት ታሪክን ለመመርመር የኤስኤምኤስ ማንበብ ፍቃድ ያስፈልጋል።'
      : 'Read SMS permission is needed to analyze inbox history.';
  String get enableProviderFirst => isAmharic
      ? 'መጀመሪያ በቅንብሮች ውስጥ ቢያንስ አንድ የአቅራቢ አቅጣጫ ያብሩ።'
      : 'Enable at least one provider direction in Settings first.';
  String get noProvidersEnabledNote => isAmharic
      ? 'ምንም አቅራቢ አልነቃም። ከመመርመርዎ በፊት በቅንብሮች ውስጥ አቅራቢዎችን ይምረጡ።'
      : 'No providers are enabled. Choose providers in Settings before scanning.';
  String analysisScopeNote(int count, String directionNames) {
    if (isAmharic) {
      return '$count አቅራቢ${count == 1 ? '' : 'ዎች'} ነቅተዋል፤ $directionNames ዝውውሮች ይከታተላሉ። ምርመራው በዚህ የቀን ክልል እና በተዛማጅ ላኪዎች ብቻ የተወሰነ ነው። የመልዕክት ጽሑፎች በስልኩ ላይ ይተነተናሉ እና እንደ ጥሬ ጽሑፍ አይቀመጡም።';
    }
    return '$count provider${count == 1 ? '' : 's'} enabled; tracking $directionNames transfers. The scan is limited to this date range and matching sender IDs. Message bodies are parsed on-device and are not saved as raw text.';
  }

  String get incomingWord => isAmharic ? 'ገቢ' : 'incoming';
  String get outgoingWord => isAmharic ? 'ወጪ' : 'outgoing';
  String get andWord => isAmharic ? 'እና' : 'and';
  String get analyzeAndSave =>
      isAmharic ? 'መርምር እና በስልኩ አስቀምጥ' : 'Analyze and save locally';
  String get analyzing => isAmharic ? 'በመመርመር ላይ…' : 'Analyzing…';
  String get smsAccessDenied => isAmharic
      ? 'አንድሮይድ የተመረጡትን ኤስኤምኤስ መልዕክቶች መድረስ አልፈቀደም።'
      : 'Android denied access to the selected SMS.';
  String get couldNotAnalyze => isAmharic
      ? 'የተመረጠውን የኤስኤምኤስ ክልል መመርመር አልተቻለም።'
      : 'Could not analyze the selected SMS range.';
  String get analysisResult => isAmharic ? 'የምርመራ ውጤት' : 'Analysis result';
  String get scanned => isAmharic ? 'የተመረመሩ' : 'Scanned';
  String get recognized => isAmharic ? 'የታወቁ' : 'Recognized';
  String get newlySaved => isAmharic ? 'አዲስ የተቀመጡ' : 'Newly saved';
  String get alreadySaved => isAmharic ? 'ቀድሞ የተቀመጡ' : 'Already saved';
  String get notTracked => isAmharic ? 'ያልተከታተሉ' : 'Not tracked';
  String get incomingTotal => isAmharic ? 'ጠቅላላ ገቢ' : 'Incoming total';
  String get scanTruncatedNotice => isAmharic
      ? 'ምርመራው የ5,000 መልዕክት የደህንነት ገደብ ላይ ደርሷል። ቀሪዎቹን ለመመርመር የቀን ክልሉን ያጥብቡ።'
      : 'The scan reached the 5,000-message safety limit. Narrow the date range to analyze the remaining messages.';
  String get noSupportedTransfers => isAmharic
      ? 'በዚህ የቀን ክልል ውስጥ የሚደገፉ የዝውውር መልዕክቶች አልተገኙም።'
      : 'No supported transfer messages were found in this date range.';
  String get recognizedTransfers =>
      isAmharic ? 'የታወቁ ዝውውሮች' : 'Recognized transfers';
  String get showingFirst60 => isAmharic
      ? 'የመጀመሪያዎቹ 60 የታወቁ መልዕክቶች እየታዩ ነው።'
      : 'Showing the first 60 recognized messages.';

  // Session history screen
  String get sessions => isAmharic ? 'ክፍለ ጊዜዎች' : 'Sessions';
  String get refreshSessions =>
      isAmharic ? 'ክፍለ ጊዜዎችን አድስ' : 'Refresh sessions';
  String get couldNotLoadSessions => isAmharic
      ? 'የክፍለ ጊዜ ታሪክን መጫን አልተቻለም።'
      : 'Session history could not be loaded.';
  String get noSessionsYet => isAmharic
      ? 'እስካሁን ምንም ክፍለ ጊዜ የለም። የመጀመሪያውን ክፍለ ጊዜ ለመፍጠር ቀጥታ እይታውን ይጀምሩ።'
      : 'No sessions yet. Start the live display to create the first session.';
  String get sessionDetail => isAmharic ? 'የክፍለ ጊዜ ዝርዝር' : 'Session detail';
  String get sessionIdCopied =>
      isAmharic ? 'የክፍለ ጊዜ መለያ ተቀድቷል' : 'Session ID copied';
  String get copySessionId =>
      isAmharic ? 'ሙሉ የክፍለ ጊዜ መለያ ቅዳ' : 'Copy full session ID';
  String get couldNotOpenSession => isAmharic
      ? 'ይህን ክፍለ ጊዜ መክፈት አልተቻለም።'
      : 'This session could not be opened.';
  String get currentSession => isAmharic ? 'የአሁኑ ክፍለ ጊዜ' : 'Current session';
  String get savedSession => isAmharic ? 'የተቀመጠ ክፍለ ጊዜ' : 'Saved session';
  String get inProgress => isAmharic ? 'በሂደት ላይ' : 'In progress';
  String get complete => isAmharic ? 'ተጠናቋል' : 'Complete';
  String get now => isAmharic ? 'አሁን' : 'now';
  String get sessionIdLabel => isAmharic ? 'መለያ' : 'Session ID';
  String get transactionsLabel => isAmharic ? 'ግብይቶች' : 'Transactions';
  String get receivedLabel => isAmharic ? 'የደረሰ' : 'Received';
  String get sentLabel => isAmharic ? 'የተላከ' : 'Sent';
  String get transactionsInSession =>
      isAmharic ? 'በዚህ ክፍለ ጊዜ ያሉ ግብይቶች' : 'Transactions in this session';
  String get noTransactionsInSession => isAmharic
      ? 'በዚህ ክፍለ ጊዜ የተቀመጡ የታወቁ ግብይቶች የሉም።'
      : 'No recognized transactions were saved in this session.';

  // Dates
  String weekday(int weekday) {
    if (isAmharic) {
      return const ['ሰኞ', 'ማክሰኞ', 'ረቡዕ', 'ሐሙስ', 'ዓርብ', 'ቅዳሜ', 'እሁድ'][weekday -
          1];
    }
    return const [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ][weekday - 1];
  }

  String month(int month) {
    if (isAmharic) {
      return const [
        'ጃንዩወሪ',
        'ፌብሩወሪ',
        'ማርች',
        'ኤፕሪል',
        'ሜይ',
        'ጁን',
        'ጁላይ',
        'ኦገስት',
        'ሴፕቴምበር',
        'ኦክቶበር',
        'ኖቬምበር',
        'ዲሴምበር',
      ][month - 1];
    }
    return const [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ][month - 1];
  }
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) =>
      locale.languageCode == 'en' || locale.languageCode == 'am';

  @override
  Future<AppLocalizations> load(Locale locale) async =>
      AppLocalizations(Locale(locale.languageCode == 'am' ? 'am' : 'en'));

  @override
  bool shouldReload(covariant _AppLocalizationsDelegate old) => false;
}

extension AppLocalizationsContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}
