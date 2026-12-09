import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_de.dart';
import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_fr.dart';
import 'app_localizations_it.dart';
import 'app_localizations_pt.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppL10n
/// returned by `AppL10n.of(context)`.
///
/// Applications need to include `AppL10n.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppL10n.localizationsDelegates,
///   supportedLocales: AppL10n.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppL10n.supportedLocales
/// property.
abstract class AppL10n {
  AppL10n(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppL10n of(BuildContext context) {
    return Localizations.of<AppL10n>(context, AppL10n)!;
  }

  static const LocalizationsDelegate<AppL10n> delegate = _AppL10nDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('de'),
    Locale('en'),
    Locale('es'),
    Locale('fr'),
    Locale('it'),
    Locale('pt'),
    Locale('zh'),
    Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
  ];

  /// No description provided for @appName.
  ///
  /// In en, this message translates to:
  /// **'Reachly'**
  String get appName;

  /// No description provided for @welcomeHeadline.
  ///
  /// In en, this message translates to:
  /// **'Stay close to who matters'**
  String get welcomeHeadline;

  /// No description provided for @welcomeGetStarted.
  ///
  /// In en, this message translates to:
  /// **'Get started'**
  String get welcomeGetStarted;

  /// No description provided for @welcomeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Made for real conversations, not endless feeds.'**
  String get welcomeSubtitle;

  /// No description provided for @welcomeF1Title.
  ///
  /// In en, this message translates to:
  /// **'Daily quests'**
  String get welcomeF1Title;

  /// No description provided for @welcomeF1Body.
  ///
  /// In en, this message translates to:
  /// **'One small call a day keeps the bond alive'**
  String get welcomeF1Body;

  /// No description provided for @welcomeF2Title.
  ///
  /// In en, this message translates to:
  /// **'One-tap calls'**
  String get welcomeF2Title;

  /// No description provided for @welcomeF2Body.
  ///
  /// In en, this message translates to:
  /// **'Video or voice, no scheduling back-and-forth'**
  String get welcomeF2Body;

  /// No description provided for @welcomeF3Title.
  ///
  /// In en, this message translates to:
  /// **'Earn together'**
  String get welcomeF3Title;

  /// No description provided for @welcomeF3Body.
  ///
  /// In en, this message translates to:
  /// **'Collect Ember, XP and badges as you talk'**
  String get welcomeF3Body;

  /// No description provided for @navToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get navToday;

  /// No description provided for @navFriends.
  ///
  /// In en, this message translates to:
  /// **'Friends'**
  String get navFriends;

  /// No description provided for @navCalls.
  ///
  /// In en, this message translates to:
  /// **'Calls'**
  String get navCalls;

  /// No description provided for @navBadges.
  ///
  /// In en, this message translates to:
  /// **'Badges'**
  String get navBadges;

  /// No description provided for @navProfile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get navProfile;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @settingsProfileSection.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get settingsProfileSection;

  /// No description provided for @settingsEditProfile.
  ///
  /// In en, this message translates to:
  /// **'Edit profile'**
  String get settingsEditProfile;

  /// No description provided for @settingsPreferences.
  ///
  /// In en, this message translates to:
  /// **'Preferences'**
  String get settingsPreferences;

  /// No description provided for @settingsAvailability.
  ///
  /// In en, this message translates to:
  /// **'Availability'**
  String get settingsAvailability;

  /// No description provided for @settingsAvailabilityNotSet.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get settingsAvailabilityNotSet;

  /// No description provided for @settingsBlocked.
  ///
  /// In en, this message translates to:
  /// **'Blocked accounts'**
  String get settingsBlocked;

  /// No description provided for @settingsPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Privacy & Data'**
  String get settingsPrivacy;

  /// No description provided for @settingsPrivacyVisible.
  ///
  /// In en, this message translates to:
  /// **'Visible online'**
  String get settingsPrivacyVisible;

  /// No description provided for @settingsPrivacyHidden.
  ///
  /// In en, this message translates to:
  /// **'Hidden'**
  String get settingsPrivacyHidden;

  /// No description provided for @settingsCalls.
  ///
  /// In en, this message translates to:
  /// **'Calls'**
  String get settingsCalls;

  /// No description provided for @settingsCallDiagnostics.
  ///
  /// In en, this message translates to:
  /// **'Call diagnostics'**
  String get settingsCallDiagnostics;

  /// No description provided for @settingsLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingsLanguage;

  /// No description provided for @settingsLanguageSystem.
  ///
  /// In en, this message translates to:
  /// **'Follow system'**
  String get settingsLanguageSystem;

  /// No description provided for @languageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @languageTraditionalChinese.
  ///
  /// In en, this message translates to:
  /// **'繁體中文'**
  String get languageTraditionalChinese;

  /// No description provided for @languageSpanish.
  ///
  /// In en, this message translates to:
  /// **'Español (LatAm)'**
  String get languageSpanish;

  /// No description provided for @languagePortuguese.
  ///
  /// In en, this message translates to:
  /// **'Português (Brasil)'**
  String get languagePortuguese;

  /// No description provided for @languageFrench.
  ///
  /// In en, this message translates to:
  /// **'Français'**
  String get languageFrench;

  /// No description provided for @languageGerman.
  ///
  /// In en, this message translates to:
  /// **'Deutsch'**
  String get languageGerman;

  /// No description provided for @languageItalian.
  ///
  /// In en, this message translates to:
  /// **'Italiano'**
  String get languageItalian;

  /// No description provided for @languageJapanese.
  ///
  /// In en, this message translates to:
  /// **'日本語'**
  String get languageJapanese;

  /// No description provided for @languageKorean.
  ///
  /// In en, this message translates to:
  /// **'한국어'**
  String get languageKorean;

  /// No description provided for @languageVietnamese.
  ///
  /// In en, this message translates to:
  /// **'Tiếng Việt'**
  String get languageVietnamese;

  /// No description provided for @languageTurkish.
  ///
  /// In en, this message translates to:
  /// **'Türkçe'**
  String get languageTurkish;

  /// No description provided for @languageHindi.
  ///
  /// In en, this message translates to:
  /// **'हिन्दी'**
  String get languageHindi;

  /// No description provided for @commonBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get commonBack;

  /// No description provided for @ageGateTitle.
  ///
  /// In en, this message translates to:
  /// **'How old are you?'**
  String get ageGateTitle;

  /// No description provided for @ageGateBody.
  ///
  /// In en, this message translates to:
  /// **'Reachly is for people 13 and older. We ask once, and we never show this to anyone else.'**
  String get ageGateBody;

  /// No description provided for @ageGateOver13.
  ///
  /// In en, this message translates to:
  /// **'I am 13 or older'**
  String get ageGateOver13;

  /// No description provided for @ageGateOver13Sub.
  ///
  /// In en, this message translates to:
  /// **'Continue setting up your account'**
  String get ageGateOver13Sub;

  /// No description provided for @ageGateUnder13.
  ///
  /// In en, this message translates to:
  /// **'I am under 13'**
  String get ageGateUnder13;

  /// No description provided for @ageGateUnder13Sub.
  ///
  /// In en, this message translates to:
  /// **'Reachly is not available for you yet'**
  String get ageGateUnder13Sub;

  /// No description provided for @ageGateContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get ageGateContinue;

  /// No description provided for @ageGateStorageNote.
  ///
  /// In en, this message translates to:
  /// **'We store your age confirmation on this device only.'**
  String get ageGateStorageNote;

  /// No description provided for @ageGatePrivacyLink.
  ///
  /// In en, this message translates to:
  /// **'Read our Privacy Policy'**
  String get ageGatePrivacyLink;

  /// No description provided for @ageGateBlockedTitle.
  ///
  /// In en, this message translates to:
  /// **'You\'re not eligible yet'**
  String get ageGateBlockedTitle;

  /// No description provided for @ageGateBlockedBody.
  ///
  /// In en, this message translates to:
  /// **'Reachly is designed for people 13 and older, so we can\'t set up an account for you right now. Come back when you are old enough — we will be here.'**
  String get ageGateBlockedBody;

  /// No description provided for @ageGateBackToSignIn.
  ///
  /// In en, this message translates to:
  /// **'Back to sign in'**
  String get ageGateBackToSignIn;

  /// No description provided for @permTitle.
  ///
  /// In en, this message translates to:
  /// **'A few permissions'**
  String get permTitle;

  /// No description provided for @permBody.
  ///
  /// In en, this message translates to:
  /// **'Reachly only asks for what a call actually needs. Nothing is recorded or uploaded.'**
  String get permBody;

  /// No description provided for @permCamera.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get permCamera;

  /// No description provided for @permCameraSub.
  ///
  /// In en, this message translates to:
  /// **'Required for video calls'**
  String get permCameraSub;

  /// No description provided for @permMic.
  ///
  /// In en, this message translates to:
  /// **'Microphone'**
  String get permMic;

  /// No description provided for @permMicSub.
  ///
  /// In en, this message translates to:
  /// **'Required for any call'**
  String get permMicSub;

  /// No description provided for @permNotifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get permNotifications;

  /// No description provided for @permNotifSub.
  ///
  /// In en, this message translates to:
  /// **'At most 2 reminders a day'**
  String get permNotifSub;

  /// No description provided for @permNeedBoth.
  ///
  /// In en, this message translates to:
  /// **'Camera and microphone are needed before your first call.'**
  String get permNeedBoth;

  /// No description provided for @permContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get permContinue;

  /// No description provided for @permNotNow.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get permNotNow;

  /// No description provided for @permRequired.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get permRequired;

  /// No description provided for @permDenied.
  ///
  /// In en, this message translates to:
  /// **'Denied — enable it in system settings'**
  String get permDenied;

  /// No description provided for @permOpenSettings.
  ///
  /// In en, this message translates to:
  /// **'Open system settings'**
  String get permOpenSettings;

  /// No description provided for @permAllow.
  ///
  /// In en, this message translates to:
  /// **'Allow'**
  String get permAllow;

  /// No description provided for @signInWelcome.
  ///
  /// In en, this message translates to:
  /// **'Welcome'**
  String get signInWelcome;

  /// No description provided for @signInTagline.
  ///
  /// In en, this message translates to:
  /// **'Turn \"we should catch up\" into\nan actual call.'**
  String get signInTagline;

  /// No description provided for @signInApple.
  ///
  /// In en, this message translates to:
  /// **'Continue with Apple'**
  String get signInApple;

  /// No description provided for @signInEmail.
  ///
  /// In en, this message translates to:
  /// **'Sign in with email'**
  String get signInEmail;

  /// No description provided for @signInAgeNote.
  ///
  /// In en, this message translates to:
  /// **'Reachly is intended for people 13 and older.'**
  String get signInAgeNote;

  /// No description provided for @signInAgreeError.
  ///
  /// In en, this message translates to:
  /// **'Please agree to the Terms of Service and Privacy Policy first.'**
  String get signInAgreeError;

  /// No description provided for @signInAgreeInline.
  ///
  /// In en, this message translates to:
  /// **'Please agree before continuing.'**
  String get signInAgreeInline;

  /// No description provided for @signInAgreeA11y.
  ///
  /// In en, this message translates to:
  /// **'Agree to the Terms of Service and Privacy Policy'**
  String get signInAgreeA11y;

  /// No description provided for @consentAgreePrefix.
  ///
  /// In en, this message translates to:
  /// **'I agree to the '**
  String get consentAgreePrefix;

  /// No description provided for @consentTerms.
  ///
  /// In en, this message translates to:
  /// **'Terms of Service'**
  String get consentTerms;

  /// No description provided for @consentAnd.
  ///
  /// In en, this message translates to:
  /// **' and '**
  String get consentAnd;

  /// No description provided for @consentPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Privacy Policy'**
  String get consentPrivacy;

  /// No description provided for @consentPeriod.
  ///
  /// In en, this message translates to:
  /// **'.'**
  String get consentPeriod;

  /// No description provided for @emailEnterAddress.
  ///
  /// In en, this message translates to:
  /// **'Enter an email address'**
  String get emailEnterAddress;

  /// No description provided for @emailWeakPassword.
  ///
  /// In en, this message translates to:
  /// **'Password needs at least 6 characters'**
  String get emailWeakPassword;

  /// No description provided for @emailCreateTestAccount.
  ///
  /// In en, this message translates to:
  /// **'Create a test account'**
  String get emailCreateTestAccount;

  /// No description provided for @emailTwoDeviceNote.
  ///
  /// In en, this message translates to:
  /// **'For two-device testing only. Use a different email on each device.'**
  String get emailTwoDeviceNote;

  /// No description provided for @emailDisplayName.
  ///
  /// In en, this message translates to:
  /// **'Display name'**
  String get emailDisplayName;

  /// No description provided for @emailNameHint.
  ///
  /// In en, this message translates to:
  /// **'Alex'**
  String get emailNameHint;

  /// No description provided for @emailLabel.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get emailLabel;

  /// No description provided for @emailPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get emailPassword;

  /// No description provided for @emailPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'At least 6 characters'**
  String get emailPasswordHint;

  /// No description provided for @emailShowPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get emailShowPassword;

  /// No description provided for @emailHidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get emailHidePassword;

  /// No description provided for @emailWaiting.
  ///
  /// In en, this message translates to:
  /// **'Please wait…'**
  String get emailWaiting;

  /// No description provided for @emailCreateAccount.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get emailCreateAccount;

  /// No description provided for @emailSignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get emailSignIn;

  /// No description provided for @emailHaveAccount.
  ///
  /// In en, this message translates to:
  /// **'I already have an account'**
  String get emailHaveAccount;

  /// No description provided for @emailSwitchToCreate.
  ///
  /// In en, this message translates to:
  /// **'Create a new account instead'**
  String get emailSwitchToCreate;

  /// No description provided for @todayLoadErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load your day'**
  String get todayLoadErrorTitle;

  /// No description provided for @todayLoadErrorBody.
  ///
  /// In en, this message translates to:
  /// **'Check your connection and try again.'**
  String get todayLoadErrorBody;

  /// No description provided for @todayGreetingMorning.
  ///
  /// In en, this message translates to:
  /// **'Good morning'**
  String get todayGreetingMorning;

  /// No description provided for @todayGreetingAfternoon.
  ///
  /// In en, this message translates to:
  /// **'Good afternoon'**
  String get todayGreetingAfternoon;

  /// No description provided for @todayGreetingEvening.
  ///
  /// In en, this message translates to:
  /// **'Good evening'**
  String get todayGreetingEvening;

  /// No description provided for @todayCallNow.
  ///
  /// In en, this message translates to:
  /// **'Call now'**
  String get todayCallNow;

  /// No description provided for @todayTalkAboutNext.
  ///
  /// In en, this message translates to:
  /// **'Talk about next'**
  String get todayTalkAboutNext;

  /// No description provided for @todayAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get todayAdd;

  /// No description provided for @todayFull.
  ///
  /// In en, this message translates to:
  /// **'Full'**
  String get todayFull;

  /// No description provided for @todayJotTopic.
  ///
  /// In en, this message translates to:
  /// **'Jot a topic for your next call.'**
  String get todayJotTopic;

  /// No description provided for @todayAddSomething.
  ///
  /// In en, this message translates to:
  /// **'Add something you want to remember next time.'**
  String get todayAddSomething;

  /// No description provided for @todayAFriend.
  ///
  /// In en, this message translates to:
  /// **'A friend'**
  String get todayAFriend;

  /// No description provided for @todayRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get todayRemove;

  /// No description provided for @todayLimitReached.
  ///
  /// In en, this message translates to:
  /// **'You can keep up to 8 topics on Today.'**
  String get todayLimitReached;

  /// No description provided for @todayAddTopic.
  ///
  /// In en, this message translates to:
  /// **'Add a topic'**
  String get todayAddTopic;

  /// No description provided for @todayEditTopic.
  ///
  /// In en, this message translates to:
  /// **'Edit topic'**
  String get todayEditTopic;

  /// No description provided for @todayTopicPrompt.
  ///
  /// In en, this message translates to:
  /// **'What do you want to talk about next time?'**
  String get todayTopicPrompt;

  /// No description provided for @todayForOptional.
  ///
  /// In en, this message translates to:
  /// **'For (optional)'**
  String get todayForOptional;

  /// No description provided for @todayAnyone.
  ///
  /// In en, this message translates to:
  /// **'Anyone'**
  String get todayAnyone;

  /// No description provided for @todaySave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get todaySave;

  /// No description provided for @todayUpdate.
  ///
  /// In en, this message translates to:
  /// **'Update'**
  String get todayUpdate;

  /// No description provided for @todayFriendsToCall.
  ///
  /// In en, this message translates to:
  /// **'Friends to call'**
  String get todayFriendsToCall;

  /// No description provided for @todaySeeAll.
  ///
  /// In en, this message translates to:
  /// **'See all'**
  String get todaySeeAll;

  /// No description provided for @todayAddFriendEmpty.
  ///
  /// In en, this message translates to:
  /// **'Add a friend to start your first call.'**
  String get todayAddFriendEmpty;

  /// No description provided for @todayAllClear.
  ///
  /// In en, this message translates to:
  /// **'All clear for today'**
  String get todayAllClear;

  /// No description provided for @todayQuestsRefresh.
  ///
  /// In en, this message translates to:
  /// **'Quests refresh at midnight'**
  String get todayQuestsRefresh;

  /// No description provided for @todayWeeklyProgress.
  ///
  /// In en, this message translates to:
  /// **'Weekly Progress'**
  String get todayWeeklyProgress;

  /// No description provided for @todayMonthlyChallenge.
  ///
  /// In en, this message translates to:
  /// **'Monthly challenge'**
  String get todayMonthlyChallenge;

  /// No description provided for @todayMonthlyPrefix.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get todayMonthlyPrefix;

  /// No description provided for @friendsTitle.
  ///
  /// In en, this message translates to:
  /// **'Friends'**
  String get friendsTitle;

  /// No description provided for @friendsEmptyAll.
  ///
  /// In en, this message translates to:
  /// **'No friends here yet'**
  String get friendsEmptyAll;

  /// No description provided for @friendsEmptyFamily.
  ///
  /// In en, this message translates to:
  /// **'No family here yet'**
  String get friendsEmptyFamily;

  /// No description provided for @friendsEmptySub.
  ///
  /// In en, this message translates to:
  /// **'Invite someone you miss'**
  String get friendsEmptySub;

  /// No description provided for @friendsInviteCta.
  ///
  /// In en, this message translates to:
  /// **'Invite a friend'**
  String get friendsInviteCta;

  /// No description provided for @friendsTabAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get friendsTabAll;

  /// No description provided for @friendsTabClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get friendsTabClose;

  /// No description provided for @friendsTabFamily.
  ///
  /// In en, this message translates to:
  /// **'Family'**
  String get friendsTabFamily;

  /// No description provided for @friendsTabOnline.
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get friendsTabOnline;

  /// No description provided for @friendsConnError.
  ///
  /// In en, this message translates to:
  /// **'Check your connection and try again.'**
  String get friendsConnError;

  /// No description provided for @friendsLoadError.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load friends'**
  String get friendsLoadError;

  /// No description provided for @settingsAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get settingsAccount;

  /// No description provided for @settingsLegal.
  ///
  /// In en, this message translates to:
  /// **'Legal'**
  String get settingsLegal;

  /// No description provided for @settingsNotSet.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get settingsNotSet;

  /// No description provided for @settingsVisibleOnline.
  ///
  /// In en, this message translates to:
  /// **'Visible online'**
  String get settingsVisibleOnline;

  /// No description provided for @settingsHidden.
  ///
  /// In en, this message translates to:
  /// **'Hidden'**
  String get settingsHidden;

  /// No description provided for @settingsDiagnosticsSub.
  ///
  /// In en, this message translates to:
  /// **'Overlay on the call screen. Off by default.'**
  String get settingsDiagnosticsSub;

  /// No description provided for @settingsHelp.
  ///
  /// In en, this message translates to:
  /// **'Help & support'**
  String get settingsHelp;

  /// No description provided for @settingsDeleteAccount.
  ///
  /// In en, this message translates to:
  /// **'Delete my account'**
  String get settingsDeleteAccount;

  /// No description provided for @settingsTerms.
  ///
  /// In en, this message translates to:
  /// **'Terms of Service'**
  String get settingsTerms;

  /// No description provided for @settingsPrivacyPolicy.
  ///
  /// In en, this message translates to:
  /// **'Privacy Policy'**
  String get settingsPrivacyPolicy;

  /// No description provided for @settingsSignOut.
  ///
  /// In en, this message translates to:
  /// **'Sign Out'**
  String get settingsSignOut;

  /// No description provided for @settingsVersion.
  ///
  /// In en, this message translates to:
  /// **'Reachly 1.0.0 (MVP)'**
  String get settingsVersion;

  /// No description provided for @callNow.
  ///
  /// In en, this message translates to:
  /// **'Call now'**
  String get callNow;

  /// No description provided for @profileTitle.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profileTitle;

  /// No description provided for @profileLevel.
  ///
  /// In en, this message translates to:
  /// **'Level'**
  String get profileLevel;

  /// No description provided for @profileBronze.
  ///
  /// In en, this message translates to:
  /// **'Bronze'**
  String get profileBronze;

  /// No description provided for @profileEmberBalance.
  ///
  /// In en, this message translates to:
  /// **'Ember Balance'**
  String get profileEmberBalance;

  /// No description provided for @profileRecentBadges.
  ///
  /// In en, this message translates to:
  /// **'Recent Badges'**
  String get profileRecentBadges;

  /// No description provided for @profileBadgesEmpty.
  ///
  /// In en, this message translates to:
  /// **'Complete a quest to unlock your first badge.'**
  String get profileBadgesEmpty;

  /// No description provided for @profileTotalCalls.
  ///
  /// In en, this message translates to:
  /// **'Total calls'**
  String get profileTotalCalls;

  /// No description provided for @profileStreak.
  ///
  /// In en, this message translates to:
  /// **'Streak'**
  String get profileStreak;

  /// No description provided for @profileFriends.
  ///
  /// In en, this message translates to:
  /// **'Friends'**
  String get profileFriends;

  /// No description provided for @profileEditProfile.
  ///
  /// In en, this message translates to:
  /// **'Edit profile'**
  String get profileEditProfile;

  /// No description provided for @profilePhotoName.
  ///
  /// In en, this message translates to:
  /// **'Photo & name'**
  String get profilePhotoName;

  /// No description provided for @profileSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get profileSettings;

  /// No description provided for @profileSignOut.
  ///
  /// In en, this message translates to:
  /// **'Sign Out'**
  String get profileSignOut;

  /// No description provided for @profileConnError.
  ///
  /// In en, this message translates to:
  /// **'Check your connection and try again.'**
  String get profileConnError;

  /// No description provided for @profileFriend.
  ///
  /// In en, this message translates to:
  /// **'Friend'**
  String get profileFriend;

  /// No description provided for @callsLoadError.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load calls'**
  String get callsLoadError;

  /// No description provided for @callsTitle.
  ///
  /// In en, this message translates to:
  /// **'Calls'**
  String get callsTitle;

  /// No description provided for @callsVideo.
  ///
  /// In en, this message translates to:
  /// **'Video call'**
  String get callsVideo;

  /// No description provided for @callsVoice.
  ///
  /// In en, this message translates to:
  /// **'Voice call'**
  String get callsVoice;

  /// No description provided for @callsRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get callsRecent;

  /// No description provided for @callsHistoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'Your call history will show up here.'**
  String get callsHistoryEmpty;

  /// No description provided for @rewardNothingToClaim.
  ///
  /// In en, this message translates to:
  /// **'Nothing to claim'**
  String get rewardNothingToClaim;

  /// No description provided for @rewardClaimHint.
  ///
  /// In en, this message translates to:
  /// **'Complete a quest to earn Ember and XP.'**
  String get rewardClaimHint;

  /// No description provided for @rewardBackToToday.
  ///
  /// In en, this message translates to:
  /// **'Back to Today'**
  String get rewardBackToToday;

  /// No description provided for @rewardBalance.
  ///
  /// In en, this message translates to:
  /// **'Balance'**
  String get rewardBalance;

  /// No description provided for @rewardNewBadge.
  ///
  /// In en, this message translates to:
  /// **'New badge unlocked! Tap to see'**
  String get rewardNewBadge;

  /// No description provided for @rewardAwesome.
  ///
  /// In en, this message translates to:
  /// **'Awesome! 🎉'**
  String get rewardAwesome;

  /// No description provided for @rewardBonusApplied.
  ///
  /// In en, this message translates to:
  /// **'Bonus applied to today\'s reward'**
  String get rewardBonusApplied;

  /// No description provided for @rewardBonusEmber.
  ///
  /// In en, this message translates to:
  /// **'Bonus Ember'**
  String get rewardBonusEmber;

  /// No description provided for @onlineLoadError.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load who\'s online'**
  String get onlineLoadError;

  /// No description provided for @onlineConnHint.
  ///
  /// In en, this message translates to:
  /// **'Check your connection, then pull to refresh.'**
  String get onlineConnHint;

  /// No description provided for @onlineNobody.
  ///
  /// In en, this message translates to:
  /// **'Nobody else is on right now'**
  String get onlineNobody;

  /// No description provided for @onlineNobodySub.
  ///
  /// In en, this message translates to:
  /// **'People show up here while they have Reachly open.'**
  String get onlineNobodySub;

  /// No description provided for @onlineAddFriendFirst.
  ///
  /// In en, this message translates to:
  /// **'Add them as a friend before calling.'**
  String get onlineAddFriendFirst;

  /// No description provided for @onlineNow.
  ///
  /// In en, this message translates to:
  /// **'Online now'**
  String get onlineNow;

  /// No description provided for @editProfileTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit profile'**
  String get editProfileTitle;

  /// No description provided for @editDisplayName.
  ///
  /// In en, this message translates to:
  /// **'Display name'**
  String get editDisplayName;

  /// No description provided for @editTapPhoto.
  ///
  /// In en, this message translates to:
  /// **'Tap the photo to change it'**
  String get editTapPhoto;

  /// No description provided for @editTakePhoto.
  ///
  /// In en, this message translates to:
  /// **'Take a photo'**
  String get editTakePhoto;

  /// No description provided for @editChooseLibrary.
  ///
  /// In en, this message translates to:
  /// **'Choose from library'**
  String get editChooseLibrary;

  /// No description provided for @editRemovePhoto.
  ///
  /// In en, this message translates to:
  /// **'Remove photo'**
  String get editRemovePhoto;

  /// No description provided for @editSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get editSave;

  /// No description provided for @editSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved.'**
  String get editSaved;

  /// No description provided for @editNothingToSave.
  ///
  /// In en, this message translates to:
  /// **'Nothing to save yet.'**
  String get editNothingToSave;

  /// No description provided for @editPhotoTooLarge.
  ///
  /// In en, this message translates to:
  /// **'That photo is larger than {mb} MB. Try a smaller one.'**
  String editPhotoTooLarge(int mb);

  /// No description provided for @editPhotoOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open your photos. Try again.'**
  String get editPhotoOpenFailed;

  /// No description provided for @editPhotoReadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t read that photo. Try another one.'**
  String get editPhotoReadFailed;

  /// No description provided for @editNothingSaved.
  ///
  /// In en, this message translates to:
  /// **'Nothing could be saved. Check your connection.'**
  String get editNothingSaved;

  /// No description provided for @editNameSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Your name couldn\'t be saved. Try again.'**
  String get editNameSaveFailed;

  /// No description provided for @editPhotoSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Your photo couldn\'t be saved. Try again.'**
  String get editPhotoSaveFailed;

  /// No description provided for @blockedTitle.
  ///
  /// In en, this message translates to:
  /// **'Blocked accounts'**
  String get blockedTitle;

  /// No description provided for @blockedEmpty.
  ///
  /// In en, this message translates to:
  /// **'No blocked accounts'**
  String get blockedEmpty;

  /// No description provided for @blockedUnblock.
  ///
  /// In en, this message translates to:
  /// **'Unblock'**
  String get blockedUnblock;

  /// No description provided for @blockedEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Anyone you block will show up here. They will not be able to call you.'**
  String get blockedEmptyBody;

  /// No description provided for @blockedNote.
  ///
  /// In en, this message translates to:
  /// **'Calls from blocked people are turned away before your phone rings, and they are not told that you blocked them. Unblocking lets them reach you again.'**
  String get blockedNote;

  /// No description provided for @onlineActiveMinutes.
  ///
  /// In en, this message translates to:
  /// **'Active {minutes} min ago'**
  String onlineActiveMinutes(int minutes);

  /// No description provided for @quest_daily_hello_title.
  ///
  /// In en, this message translates to:
  /// **'Daily Hello'**
  String get quest_daily_hello_title;

  /// No description provided for @quest_daily_hello_desc.
  ///
  /// In en, this message translates to:
  /// **'Have a 5-minute video call with any friend'**
  String get quest_daily_hello_desc;

  /// No description provided for @quest_daily_chat_title.
  ///
  /// In en, this message translates to:
  /// **'Daily Chat'**
  String get quest_daily_chat_title;

  /// No description provided for @quest_daily_chat_desc.
  ///
  /// In en, this message translates to:
  /// **'Catch up with a friend for 10 minutes on video'**
  String get quest_daily_chat_desc;

  /// No description provided for @quest_morning_sunrise_title.
  ///
  /// In en, this message translates to:
  /// **'Morning Sunrise'**
  String get quest_morning_sunrise_title;

  /// No description provided for @quest_morning_sunrise_desc.
  ///
  /// In en, this message translates to:
  /// **'Start the day with a 5-minute call between 6-9am'**
  String get quest_morning_sunrise_desc;

  /// No description provided for @quest_night_wind_down_title.
  ///
  /// In en, this message translates to:
  /// **'Wind Down'**
  String get quest_night_wind_down_title;

  /// No description provided for @quest_night_wind_down_desc.
  ///
  /// In en, this message translates to:
  /// **'Say goodnight with a 10-minute call after 9pm'**
  String get quest_night_wind_down_desc;

  /// No description provided for @quest_weekly_reconnect_title.
  ///
  /// In en, this message translates to:
  /// **'Reconnect'**
  String get quest_weekly_reconnect_title;

  /// No description provided for @quest_weekly_reconnect_desc.
  ///
  /// In en, this message translates to:
  /// **'Call a friend you haven not talked to in 7+ days for 10 minutes'**
  String get quest_weekly_reconnect_desc;

  /// No description provided for @quest_weekly_icebreaker_title.
  ///
  /// In en, this message translates to:
  /// **'Icebreaker'**
  String get quest_weekly_icebreaker_title;

  /// No description provided for @quest_weekly_icebreaker_desc.
  ///
  /// In en, this message translates to:
  /// **'Make your very first call to a new friend (5 minutes)'**
  String get quest_weekly_icebreaker_desc;

  /// No description provided for @quest_weekly_weekend_title.
  ///
  /// In en, this message translates to:
  /// **'Weekend Adventure'**
  String get quest_weekly_weekend_title;

  /// No description provided for @quest_weekly_weekend_desc.
  ///
  /// In en, this message translates to:
  /// **'Have a deep 20-minute video call with a close friend this weekend'**
  String get quest_weekly_weekend_desc;

  /// No description provided for @quest_weekly_family_title.
  ///
  /// In en, this message translates to:
  /// **'Family Time'**
  String get quest_weekly_family_title;

  /// No description provided for @quest_weekly_family_desc.
  ///
  /// In en, this message translates to:
  /// **'Spend 15 minutes on a call with a family member'**
  String get quest_weekly_family_desc;

  /// No description provided for @quest_monthly_bond_title.
  ///
  /// In en, this message translates to:
  /// **'Bond Builder'**
  String get quest_monthly_bond_title;

  /// No description provided for @quest_monthly_bond_desc.
  ///
  /// In en, this message translates to:
  /// **'Accumulate 60 minutes of calls with the same friend this month'**
  String get quest_monthly_bond_desc;

  /// No description provided for @quest_monthly_network_title.
  ///
  /// In en, this message translates to:
  /// **'People Person'**
  String get quest_monthly_network_title;

  /// No description provided for @quest_monthly_network_desc.
  ///
  /// In en, this message translates to:
  /// **'Complete 8 calls with any friends this month'**
  String get quest_monthly_network_desc;

  /// No description provided for @questMinUnit.
  ///
  /// In en, this message translates to:
  /// **'min'**
  String get questMinUnit;

  /// No description provided for @questTargetAny.
  ///
  /// In en, this message translates to:
  /// **'Any friend'**
  String get questTargetAny;

  /// No description provided for @questTargetClose.
  ///
  /// In en, this message translates to:
  /// **'close friend'**
  String get questTargetClose;

  /// No description provided for @questTargetNew.
  ///
  /// In en, this message translates to:
  /// **'new friend'**
  String get questTargetNew;

  /// No description provided for @questTargetOld.
  ///
  /// In en, this message translates to:
  /// **'friend 7+ days'**
  String get questTargetOld;

  /// No description provided for @questTargetFamily.
  ///
  /// In en, this message translates to:
  /// **'family'**
  String get questTargetFamily;

  /// No description provided for @quest_month_duration.
  ///
  /// In en, this message translates to:
  /// **'{n} min of calls this month'**
  String quest_month_duration(int n);

  /// No description provided for @quest_month_count.
  ///
  /// In en, this message translates to:
  /// **'{n} calls this month'**
  String quest_month_count(int n);

  /// No description provided for @deleteHeader.
  ///
  /// In en, this message translates to:
  /// **'Delete account'**
  String get deleteHeader;

  /// No description provided for @deleteCannotUndo.
  ///
  /// In en, this message translates to:
  /// **'This cannot be undone'**
  String get deleteCannotUndo;

  /// No description provided for @deleteBody.
  ///
  /// In en, this message translates to:
  /// **'Deleting your account permanently removes everything Reachly knows about you. Your friends will no longer see you in their list.'**
  String get deleteBody;

  /// No description provided for @deleteWhatGetsDeleted.
  ///
  /// In en, this message translates to:
  /// **'What gets deleted'**
  String get deleteWhatGetsDeleted;

  /// No description provided for @deleteUnderstand.
  ///
  /// In en, this message translates to:
  /// **'I understand my account, history and rewards will be permanently deleted.'**
  String get deleteUnderstand;

  /// No description provided for @deleteBusy.
  ///
  /// In en, this message translates to:
  /// **'Deleting…'**
  String get deleteBusy;

  /// No description provided for @deleteKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep my account'**
  String get deleteKeep;

  /// No description provided for @deleteItemBadges.
  ///
  /// In en, this message translates to:
  /// **'Badges & Ember'**
  String get deleteItemBadges;

  /// No description provided for @deleteItemHistory.
  ///
  /// In en, this message translates to:
  /// **'Call history'**
  String get deleteItemHistory;

  /// No description provided for @deleteItemFriends.
  ///
  /// In en, this message translates to:
  /// **'Friends & bonds'**
  String get deleteItemFriends;

  /// No description provided for @availBody.
  ///
  /// In en, this message translates to:
  /// **'When are you usually free to talk? Your friends see this next to your name.'**
  String get availBody;

  /// No description provided for @availEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing selected. Friends will only see when you are online.'**
  String get availEmpty;

  /// No description provided for @achievementsTitle.
  ///
  /// In en, this message translates to:
  /// **'Achievements'**
  String get achievementsTitle;

  /// No description provided for @achievementsLoadError.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load badges'**
  String get achievementsLoadError;

  /// No description provided for @achievementsHiddenBadge.
  ///
  /// In en, this message translates to:
  /// **'Hidden badge'**
  String get achievementsHiddenBadge;

  /// No description provided for @badgeHowToEarn.
  ///
  /// In en, this message translates to:
  /// **'How to earn it'**
  String get badgeHowToEarn;

  /// No description provided for @badgeProgress.
  ///
  /// In en, this message translates to:
  /// **'Progress'**
  String get badgeProgress;

  /// No description provided for @badgeReward.
  ///
  /// In en, this message translates to:
  /// **'Reward'**
  String get badgeReward;

  /// No description provided for @badgeLocked.
  ///
  /// In en, this message translates to:
  /// **'Locked'**
  String get badgeLocked;

  /// No description provided for @badgeNotFound.
  ///
  /// In en, this message translates to:
  /// **'Badge not found'**
  String get badgeNotFound;

  /// No description provided for @badgeUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This badge is no longer available.'**
  String get badgeUnavailable;

  /// No description provided for @badgeLuminescent.
  ///
  /// In en, this message translates to:
  /// **'Luminescent'**
  String get badgeLuminescent;

  /// No description provided for @catAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get catAll;

  /// No description provided for @catStreak.
  ///
  /// In en, this message translates to:
  /// **'Streak'**
  String get catStreak;

  /// No description provided for @catDeep.
  ///
  /// In en, this message translates to:
  /// **'Deep'**
  String get catDeep;

  /// No description provided for @catBond.
  ///
  /// In en, this message translates to:
  /// **'Bond'**
  String get catBond;

  /// No description provided for @catSocial.
  ///
  /// In en, this message translates to:
  /// **'Social'**
  String get catSocial;

  /// No description provided for @badge_first_call_title.
  ///
  /// In en, this message translates to:
  /// **'First Light'**
  String get badge_first_call_title;

  /// No description provided for @badge_first_call_desc.
  ///
  /// In en, this message translates to:
  /// **'Complete your very first video call'**
  String get badge_first_call_desc;

  /// No description provided for @badge_streak_3_title.
  ///
  /// In en, this message translates to:
  /// **'Warm-Up'**
  String get badge_streak_3_title;

  /// No description provided for @badge_streak_3_desc.
  ///
  /// In en, this message translates to:
  /// **'Complete daily quests 3 days in a row'**
  String get badge_streak_3_desc;

  /// No description provided for @badge_streak_7_title.
  ///
  /// In en, this message translates to:
  /// **'7-Day Flame'**
  String get badge_streak_7_title;

  /// No description provided for @badge_streak_7_desc.
  ///
  /// In en, this message translates to:
  /// **'Complete daily quests 7 days in a row'**
  String get badge_streak_7_desc;

  /// No description provided for @badge_streak_14_title.
  ///
  /// In en, this message translates to:
  /// **'Fortnight Fire'**
  String get badge_streak_14_title;

  /// No description provided for @badge_streak_14_desc.
  ///
  /// In en, this message translates to:
  /// **'Complete daily quests 14 days in a row'**
  String get badge_streak_14_desc;

  /// No description provided for @badge_streak_30_title.
  ///
  /// In en, this message translates to:
  /// **'Monthly Ember'**
  String get badge_streak_30_title;

  /// No description provided for @badge_streak_30_desc.
  ///
  /// In en, this message translates to:
  /// **'Complete daily quests 30 days in a row'**
  String get badge_streak_30_desc;

  /// No description provided for @badge_streak_60_title.
  ///
  /// In en, this message translates to:
  /// **'Two-Month Torch'**
  String get badge_streak_60_title;

  /// No description provided for @badge_streak_60_desc.
  ///
  /// In en, this message translates to:
  /// **'Complete daily quests 60 days in a row'**
  String get badge_streak_60_desc;

  /// No description provided for @badge_streak_100_title.
  ///
  /// In en, this message translates to:
  /// **'Century Bond'**
  String get badge_streak_100_title;

  /// No description provided for @badge_streak_100_desc.
  ///
  /// In en, this message translates to:
  /// **'Complete daily quests 100 days in a row'**
  String get badge_streak_100_desc;

  /// No description provided for @badge_deep_1h_title.
  ///
  /// In en, this message translates to:
  /// **'Getting Real'**
  String get badge_deep_1h_title;

  /// No description provided for @badge_deep_1h_desc.
  ///
  /// In en, this message translates to:
  /// **'Accumulate 1 hour of real conversations'**
  String get badge_deep_1h_desc;

  /// No description provided for @badge_deep_10h_title.
  ///
  /// In en, this message translates to:
  /// **'Deep Talker'**
  String get badge_deep_10h_title;

  /// No description provided for @badge_deep_10h_desc.
  ///
  /// In en, this message translates to:
  /// **'Accumulate 10 hours of real conversations'**
  String get badge_deep_10h_desc;

  /// No description provided for @badge_deep_50h_title.
  ///
  /// In en, this message translates to:
  /// **'Marathon Speaker'**
  String get badge_deep_50h_title;

  /// No description provided for @badge_deep_50h_desc.
  ///
  /// In en, this message translates to:
  /// **'Accumulate 50 hours of real conversations'**
  String get badge_deep_50h_desc;

  /// No description provided for @badge_deep_100h_title.
  ///
  /// In en, this message translates to:
  /// **'100-Hour Club'**
  String get badge_deep_100h_title;

  /// No description provided for @badge_deep_100h_desc.
  ///
  /// In en, this message translates to:
  /// **'Accumulate 100 hours of real conversations'**
  String get badge_deep_100h_desc;

  /// No description provided for @badge_deep_500h_title.
  ///
  /// In en, this message translates to:
  /// **'Lifetime Voice'**
  String get badge_deep_500h_title;

  /// No description provided for @badge_deep_500h_desc.
  ///
  /// In en, this message translates to:
  /// **'Accumulate 500 hours of real conversations'**
  String get badge_deep_500h_desc;

  /// No description provided for @badge_bond_10_title.
  ///
  /// In en, this message translates to:
  /// **'Getting Closer'**
  String get badge_bond_10_title;

  /// No description provided for @badge_bond_10_desc.
  ///
  /// In en, this message translates to:
  /// **'Complete 10 calls with the same friend'**
  String get badge_bond_10_desc;

  /// No description provided for @badge_bond_50_title.
  ///
  /// In en, this message translates to:
  /// **'Ride or Die'**
  String get badge_bond_50_title;

  /// No description provided for @badge_bond_50_desc.
  ///
  /// In en, this message translates to:
  /// **'Complete 50 calls with the same friend'**
  String get badge_bond_50_desc;

  /// No description provided for @badge_bond_100_title.
  ///
  /// In en, this message translates to:
  /// **'Soul Bond'**
  String get badge_bond_100_title;

  /// No description provided for @badge_bond_100_desc.
  ///
  /// In en, this message translates to:
  /// **'Complete 100 calls with the same friend'**
  String get badge_bond_100_desc;

  /// No description provided for @badge_connector_5_title.
  ///
  /// In en, this message translates to:
  /// **'Social Starter'**
  String get badge_connector_5_title;

  /// No description provided for @badge_connector_5_desc.
  ///
  /// In en, this message translates to:
  /// **'Call 5 different friends'**
  String get badge_connector_5_desc;

  /// No description provided for @badge_connector_10_title.
  ///
  /// In en, this message translates to:
  /// **'People Person'**
  String get badge_connector_10_title;

  /// No description provided for @badge_connector_10_desc.
  ///
  /// In en, this message translates to:
  /// **'Call 10 different friends'**
  String get badge_connector_10_desc;

  /// No description provided for @badge_connector_25_title.
  ///
  /// In en, this message translates to:
  /// **'Social Butterfly'**
  String get badge_connector_25_title;

  /// No description provided for @badge_connector_25_desc.
  ///
  /// In en, this message translates to:
  /// **'Call 25 different friends'**
  String get badge_connector_25_desc;

  /// No description provided for @badge_connector_50_title.
  ///
  /// In en, this message translates to:
  /// **'Connector'**
  String get badge_connector_50_title;

  /// No description provided for @badge_connector_50_desc.
  ///
  /// In en, this message translates to:
  /// **'Call 50 different friends'**
  String get badge_connector_50_desc;

  /// No description provided for @badge_early_bird_title.
  ///
  /// In en, this message translates to:
  /// **'Early Bird'**
  String get badge_early_bird_title;

  /// No description provided for @badge_early_bird_desc.
  ///
  /// In en, this message translates to:
  /// **'Have a call that starts before 7am'**
  String get badge_early_bird_desc;

  /// No description provided for @badge_night_owl_title.
  ///
  /// In en, this message translates to:
  /// **'Night Owl'**
  String get badge_night_owl_title;

  /// No description provided for @badge_night_owl_desc.
  ///
  /// In en, this message translates to:
  /// **'Have a call that starts at or after 11pm'**
  String get badge_night_owl_desc;

  /// No description provided for @badge_lucky_7_title.
  ///
  /// In en, this message translates to:
  /// **'Lucky Saturdays'**
  String get badge_lucky_7_title;

  /// No description provided for @badge_lucky_7_desc.
  ///
  /// In en, this message translates to:
  /// **'Call the same friend every Saturday for 7 consecutive weeks'**
  String get badge_lucky_7_desc;

  /// No description provided for @achievementsUnlocked.
  ///
  /// In en, this message translates to:
  /// **'{n}/{total} unlocked'**
  String achievementsUnlocked(int n, int total);

  /// No description provided for @badgeGlowGoal.
  ///
  /// In en, this message translates to:
  /// **'Reach {goal} to make this badge glow.'**
  String badgeGlowGoal(int goal);

  /// No description provided for @supportQuestsTitle.
  ///
  /// In en, this message translates to:
  /// **'How quests work'**
  String get supportQuestsTitle;

  /// No description provided for @supportQuestsSub.
  ///
  /// In en, this message translates to:
  /// **'Why a call counts, and why it sometimes does not'**
  String get supportQuestsSub;

  /// No description provided for @supportQuestsBody.
  ///
  /// In en, this message translates to:
  /// **'A call counts toward a quest once both people have been in it for at least the required time, on the required media type. Calls under that length still show in your history — they just do not advance the quest. Each friend counts once per day.'**
  String get supportQuestsBody;

  /// No description provided for @supportSafetyTitle.
  ///
  /// In en, this message translates to:
  /// **'Safety & reporting'**
  String get supportSafetyTitle;

  /// No description provided for @supportSafetySub.
  ///
  /// In en, this message translates to:
  /// **'Block, report, or leave a call you are uncomfortable in'**
  String get supportSafetySub;

  /// No description provided for @supportSafetyBody.
  ///
  /// In en, this message translates to:
  /// **'You can leave any call at any time by tapping the red button. To block or report someone, long-press them in your friend list and choose the option you want. Blocked people cannot call you and disappear from your list immediately.'**
  String get supportSafetyBody;

  /// No description provided for @supportPrivacyTitle.
  ///
  /// In en, this message translates to:
  /// **'Privacy & data'**
  String get supportPrivacyTitle;

  /// No description provided for @supportPrivacySub.
  ///
  /// In en, this message translates to:
  /// **'What Reachly stores on your device and what it never sees'**
  String get supportPrivacySub;

  /// No description provided for @supportBadgesTitle.
  ///
  /// In en, this message translates to:
  /// **'Badges & Ember'**
  String get supportBadgesTitle;

  /// No description provided for @supportBadgesSub.
  ///
  /// In en, this message translates to:
  /// **'How to unlock badges and what Ember can be used for'**
  String get supportBadgesSub;

  /// No description provided for @supportBadgesBody.
  ///
  /// In en, this message translates to:
  /// **'Badges unlock automatically as your totals grow — total calls, streaks, and how many different friends you have called. Ember is the score you earn from those same activities. Open the Achievements tab to see what you are closest to.'**
  String get supportBadgesBody;

  /// No description provided for @supportCommon.
  ///
  /// In en, this message translates to:
  /// **'Common questions'**
  String get supportCommon;

  /// No description provided for @supportStillStuck.
  ///
  /// In en, this message translates to:
  /// **'Still stuck'**
  String get supportStillStuck;

  /// No description provided for @supportEmailUs.
  ///
  /// In en, this message translates to:
  /// **'Email us'**
  String get supportEmailUs;

  /// No description provided for @supportEmailBody.
  ///
  /// In en, this message translates to:
  /// **'We read every message and usually reply within two business days. Include your device model and app version so we can help faster.'**
  String get supportEmailBody;

  /// No description provided for @catMoments.
  ///
  /// In en, this message translates to:
  /// **'Moments'**
  String get catMoments;

  /// No description provided for @questsTitle.
  ///
  /// In en, this message translates to:
  /// **'Quests'**
  String get questsTitle;

  /// No description provided for @questsToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get questsToday;

  /// No description provided for @questsThisWeek.
  ///
  /// In en, this message translates to:
  /// **'This week'**
  String get questsThisWeek;

  /// No description provided for @questsMonthlyChallenge.
  ///
  /// In en, this message translates to:
  /// **'Monthly challenge'**
  String get questsMonthlyChallenge;

  /// No description provided for @questsNoMonthly.
  ///
  /// In en, this message translates to:
  /// **'No monthly challenge yet.'**
  String get questsNoMonthly;

  /// No description provided for @inviteTitle.
  ///
  /// In en, this message translates to:
  /// **'Add a friend'**
  String get inviteTitle;

  /// No description provided for @inviteAdded.
  ///
  /// In en, this message translates to:
  /// **'Added — they’re in your friends list'**
  String get inviteAdded;

  /// No description provided for @inviteCodeCopied.
  ///
  /// In en, this message translates to:
  /// **'Code copied'**
  String get inviteCodeCopied;

  /// No description provided for @inviteCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get inviteCopied;

  /// No description provided for @inviteCopyCode.
  ///
  /// In en, this message translates to:
  /// **'Copy code'**
  String get inviteCopyCode;

  /// No description provided for @inviteCopyLink.
  ///
  /// In en, this message translates to:
  /// **'Copy invite link'**
  String get inviteCopyLink;

  /// No description provided for @inviteLinkCopied.
  ///
  /// In en, this message translates to:
  /// **'Link copied'**
  String get inviteLinkCopied;

  /// No description provided for @inviteAddFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t add them. Try again.'**
  String get inviteAddFailed;

  /// No description provided for @inviteCodeLength.
  ///
  /// In en, this message translates to:
  /// **'Invite codes are {n} characters'**
  String inviteCodeLength(int n);

  /// No description provided for @inviteShareBody.
  ///
  /// In en, this message translates to:
  /// **'Share your code with them. Once they add you back, you both show up in each other’s friends list.'**
  String get inviteShareBody;

  /// No description provided for @invitePrivacyNote.
  ///
  /// In en, this message translates to:
  /// **'Your code only reveals the name you chose. It never exposes your email or phone number.'**
  String get invitePrivacyNote;

  /// No description provided for @inviteSignInAgain.
  ///
  /// In en, this message translates to:
  /// **'Sign in again to add friends'**
  String get inviteSignInAgain;

  /// No description provided for @inviteBadCode.
  ///
  /// In en, this message translates to:
  /// **'That code doesn’t look right'**
  String get inviteBadCode;

  /// No description provided for @inviteOwnCode.
  ///
  /// In en, this message translates to:
  /// **'That’s your own code'**
  String get inviteOwnCode;

  /// No description provided for @inviteNoMatch.
  ///
  /// In en, this message translates to:
  /// **'No one has that code'**
  String get inviteNoMatch;

  /// No description provided for @inviteOrAddByCode.
  ///
  /// In en, this message translates to:
  /// **'Or add by code'**
  String get inviteOrAddByCode;

  /// No description provided for @summaryNoResult.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t work out the results for this call.'**
  String get summaryNoResult;

  /// No description provided for @summaryAlmost.
  ///
  /// In en, this message translates to:
  /// **'Almost there!'**
  String get summaryAlmost;

  /// No description provided for @summaryCallEnded.
  ///
  /// In en, this message translates to:
  /// **'Call ended'**
  String get summaryCallEnded;

  /// No description provided for @summaryDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get summaryDone;

  /// No description provided for @summaryDuration.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get summaryDuration;

  /// No description provided for @summaryGreatConnection.
  ///
  /// In en, this message translates to:
  /// **'Great connection'**
  String get summaryGreatConnection;

  /// No description provided for @summaryNoCall.
  ///
  /// In en, this message translates to:
  /// **'No call to review'**
  String get summaryNoCall;

  /// No description provided for @summaryQuestCheck.
  ///
  /// In en, this message translates to:
  /// **'Quest check'**
  String get summaryQuestCheck;

  /// No description provided for @summaryQuestCompleted.
  ///
  /// In en, this message translates to:
  /// **'Quest completed!'**
  String get summaryQuestCompleted;

  /// No description provided for @friendLoadError.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load this friend'**
  String get friendLoadError;

  /// No description provided for @friendBondProgress.
  ///
  /// In en, this message translates to:
  /// **'Bond progress'**
  String get friendBondProgress;

  /// No description provided for @friendCallsTogether.
  ///
  /// In en, this message translates to:
  /// **'Calls together'**
  String get friendCallsTogether;

  /// No description provided for @friendInvite.
  ///
  /// In en, this message translates to:
  /// **'Invite to Reachly'**
  String get friendInvite;

  /// No description provided for @friendLastCall.
  ///
  /// In en, this message translates to:
  /// **'Last call'**
  String get friendLastCall;

  /// No description provided for @friendMaxLevel.
  ///
  /// In en, this message translates to:
  /// **'Max level'**
  String get friendMaxLevel;

  /// No description provided for @friendNoCalls.
  ///
  /// In en, this message translates to:
  /// **'No calls yet. Be the first to reach out.'**
  String get friendNoCalls;

  /// No description provided for @friendRecentCalls.
  ///
  /// In en, this message translates to:
  /// **'Recent calls'**
  String get friendRecentCalls;

  /// No description provided for @friendReport.
  ///
  /// In en, this message translates to:
  /// **'Report'**
  String get friendReport;

  /// No description provided for @unlockHeader.
  ///
  /// In en, this message translates to:
  /// **'ACHIEVEMENT UNLOCKED'**
  String get unlockHeader;

  /// No description provided for @unlockNoBadges.
  ///
  /// In en, this message translates to:
  /// **'No badges yet'**
  String get unlockNoBadges;

  /// No description provided for @unlockEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Complete your first quest to unlock one.'**
  String get unlockEmptyHint;

  /// No description provided for @unlockRewardEarned.
  ///
  /// In en, this message translates to:
  /// **'Reward earned'**
  String get unlockRewardEarned;

  /// No description provided for @reportTitle.
  ///
  /// In en, this message translates to:
  /// **'Report'**
  String get reportTitle;

  /// No description provided for @reportAlsoBlock.
  ///
  /// In en, this message translates to:
  /// **'Also block this person'**
  String get reportAlsoBlock;

  /// No description provided for @reportAnonymousNote.
  ///
  /// In en, this message translates to:
  /// **'Reports are anonymous. We never tell the other person who reported them.'**
  String get reportAnonymousNote;

  /// No description provided for @reportSubmit.
  ///
  /// In en, this message translates to:
  /// **'Submit report'**
  String get reportSubmit;

  /// No description provided for @reportSubmitting.
  ///
  /// In en, this message translates to:
  /// **'Submitting…'**
  String get reportSubmitting;

  /// No description provided for @reportThanks.
  ///
  /// In en, this message translates to:
  /// **'Thanks for telling us'**
  String get reportThanks;

  /// No description provided for @reportBlockedNote.
  ///
  /// In en, this message translates to:
  /// **'They have been blocked. They can no longer call you, and they are not told that you blocked them.'**
  String get reportBlockedNote;

  /// No description provided for @reportWillNotCall.
  ///
  /// In en, this message translates to:
  /// **'They will not be able to call you'**
  String get reportWillNotCall;

  /// No description provided for @summaryWorking.
  ///
  /// In en, this message translates to:
  /// **'Working out your results…'**
  String get summaryWorking;

  /// No description provided for @summaryUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Your last call summary is no longer available.'**
  String get summaryUnavailable;

  /// No description provided for @summaryWith.
  ///
  /// In en, this message translates to:
  /// **'With'**
  String get summaryWith;

  /// No description provided for @summaryType.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get summaryType;

  /// No description provided for @summaryBothStayed.
  ///
  /// In en, this message translates to:
  /// **'You both stayed'**
  String get summaryBothStayed;

  /// No description provided for @summaryShaky.
  ///
  /// In en, this message translates to:
  /// **'Shaky connection'**
  String get summaryShaky;

  /// No description provided for @pvCollect.
  ///
  /// In en, this message translates to:
  /// **'What we collect'**
  String get pvCollect;

  /// No description provided for @pvNever.
  ///
  /// In en, this message translates to:
  /// **'What we never do'**
  String get pvNever;

  /// No description provided for @pvWhoHelps.
  ///
  /// In en, this message translates to:
  /// **'Who helps us run Reachly'**
  String get pvWhoHelps;

  /// No description provided for @pvControls.
  ///
  /// In en, this message translates to:
  /// **'Your controls'**
  String get pvControls;

  /// No description provided for @pvFullDocs.
  ///
  /// In en, this message translates to:
  /// **'The full documents'**
  String get pvFullDocs;

  /// No description provided for @pvAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get pvAccount;

  /// No description provided for @pvAccountBody.
  ///
  /// In en, this message translates to:
  /// **'A user id from Apple, plus the display name and email you choose to share when signing in.'**
  String get pvAccountBody;

  /// No description provided for @pvProfile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get pvProfile;

  /// No description provided for @pvProfileBody.
  ///
  /// In en, this message translates to:
  /// **'Your display name, your photo if you add one, and your invite code.'**
  String get pvProfileBody;

  /// No description provided for @pvCalls.
  ///
  /// In en, this message translates to:
  /// **'Calls'**
  String get pvCalls;

  /// No description provided for @pvCallsBody.
  ///
  /// In en, this message translates to:
  /// **'Who you called, when, how long, and whether it was voice or video — recorded as call details, never as content.'**
  String get pvCallsBody;

  /// No description provided for @pvProgress.
  ///
  /// In en, this message translates to:
  /// **'Progress'**
  String get pvProgress;

  /// No description provided for @pvProgressBody.
  ///
  /// In en, this message translates to:
  /// **'Streaks, call totals, minutes, badges, Ember and XP.'**
  String get pvProgressBody;

  /// No description provided for @pvOnDevice.
  ///
  /// In en, this message translates to:
  /// **'On your device'**
  String get pvOnDevice;

  /// No description provided for @pvOnDeviceBody.
  ///
  /// In en, this message translates to:
  /// **'Your age confirmation, notification settings, and the photo you picked are stored locally.'**
  String get pvOnDeviceBody;

  /// No description provided for @pvNoRecording.
  ///
  /// In en, this message translates to:
  /// **'No recording'**
  String get pvNoRecording;

  /// No description provided for @pvNoRecordingBody.
  ///
  /// In en, this message translates to:
  /// **'Reachly cannot record your calls, and call audio or video is never stored.'**
  String get pvNoRecordingBody;

  /// No description provided for @pvNoContact.
  ///
  /// In en, this message translates to:
  /// **'No contact upload'**
  String get pvNoContact;

  /// No description provided for @pvNoContactBody.
  ///
  /// In en, this message translates to:
  /// **'Your address book stays on your device. Reachly never asks for it.'**
  String get pvNoContactBody;

  /// No description provided for @pvNoLocation.
  ///
  /// In en, this message translates to:
  /// **'No location'**
  String get pvNoLocation;

  /// No description provided for @pvNoLocationBody.
  ///
  /// In en, this message translates to:
  /// **'We do not collect where you are.'**
  String get pvNoLocationBody;

  /// No description provided for @pvNoTracking.
  ///
  /// In en, this message translates to:
  /// **'No tracking'**
  String get pvNoTracking;

  /// No description provided for @pvNoTrackingBody.
  ///
  /// In en, this message translates to:
  /// **'We do not follow you across other apps or websites, and we do not use your data for advertising.'**
  String get pvNoTrackingBody;

  /// No description provided for @pvNoSelling.
  ///
  /// In en, this message translates to:
  /// **'No selling data'**
  String get pvNoSelling;

  /// No description provided for @pvNoSellingBody.
  ///
  /// In en, this message translates to:
  /// **'Your personal information is never sold, and never shared for anyone else’s marketing.'**
  String get pvNoSellingBody;

  /// No description provided for @pvApple.
  ///
  /// In en, this message translates to:
  /// **'Apple'**
  String get pvApple;

  /// No description provided for @pvAppleBody.
  ///
  /// In en, this message translates to:
  /// **'Signs you in with your Apple ID.'**
  String get pvAppleBody;

  /// No description provided for @pvFirebase.
  ///
  /// In en, this message translates to:
  /// **'Google Firebase'**
  String get pvFirebase;

  /// No description provided for @pvFirebaseBody.
  ///
  /// In en, this message translates to:
  /// **'Stores your account, call details and progress (servers in the United States).'**
  String get pvFirebaseBody;

  /// No description provided for @pvAgora.
  ///
  /// In en, this message translates to:
  /// **'Agora'**
  String get pvAgora;

  /// No description provided for @pvAgoraBody.
  ///
  /// In en, this message translates to:
  /// **'Carries the live audio and video of your calls, so it handles your IP address and the call identifiers.'**
  String get pvAgoraBody;

  /// No description provided for @pvCloudinary.
  ///
  /// In en, this message translates to:
  /// **'Cloudinary'**
  String get pvCloudinary;

  /// No description provided for @pvCloudinaryBody.
  ///
  /// In en, this message translates to:
  /// **'Stores the profile photo you upload.'**
  String get pvCloudinaryBody;

  /// No description provided for @pvExport.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get pvExport;

  /// No description provided for @pvExportBody.
  ///
  /// In en, this message translates to:
  /// **'Ask us for a copy of your call history and stats at any time.'**
  String get pvExportBody;

  /// No description provided for @pvDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get pvDelete;

  /// No description provided for @pvDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'Deleting your account removes your profile, history, connections and rewards.'**
  String get pvDeleteBody;

  /// No description provided for @pvReadPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Read the Privacy Policy'**
  String get pvReadPrivacy;

  /// No description provided for @pvReadTerms.
  ///
  /// In en, this message translates to:
  /// **'Read the Terms of Service'**
  String get pvReadTerms;

  /// No description provided for @pvAgeReq.
  ///
  /// In en, this message translates to:
  /// **'Age requirement'**
  String get pvAgeReq;

  /// No description provided for @pvAgeReqBody.
  ///
  /// In en, this message translates to:
  /// **'Reachly is intended for people 13 and older. We do not knowingly collect data from children under 13.'**
  String get pvAgeReqBody;

  /// No description provided for @pvDeleteAccountTitle.
  ///
  /// In en, this message translates to:
  /// **'Deleting your account'**
  String get pvDeleteAccountTitle;

  /// No description provided for @pvDeleteAccountBody.
  ///
  /// In en, this message translates to:
  /// **'You can delete your account and everything Reachly knows about you at any time. This cannot be undone.'**
  String get pvDeleteAccountBody;

  /// No description provided for @pvDeleteCta.
  ///
  /// In en, this message translates to:
  /// **'Delete my account →'**
  String get pvDeleteCta;

  /// No description provided for @pvSummaryNote.
  ///
  /// In en, this message translates to:
  /// **'This page is the summary. The current version is v{v}, effective {date}.'**
  String pvSummaryNote(String v, String date);

  /// No description provided for @pvAgreedNote.
  ///
  /// In en, this message translates to:
  /// **'You agreed to v{agreed}. The current version is v{current} — we will ask you to accept it next time you sign in.'**
  String pvAgreedNote(String agreed, String current);

  /// No description provided for @pvTitle.
  ///
  /// In en, this message translates to:
  /// **'Privacy & Data'**
  String get pvTitle;

  /// No description provided for @judgeBothStayed.
  ///
  /// In en, this message translates to:
  /// **'Both stayed'**
  String get judgeBothStayed;

  /// No description provided for @judgeCallConnected.
  ///
  /// In en, this message translates to:
  /// **'Call connected'**
  String get judgeCallConnected;

  /// No description provided for @judgeCameraOn.
  ///
  /// In en, this message translates to:
  /// **'Camera on'**
  String get judgeCameraOn;

  /// No description provided for @judgeConnectionQuality.
  ///
  /// In en, this message translates to:
  /// **'Connection quality'**
  String get judgeConnectionQuality;

  /// No description provided for @judgeDailyLimit.
  ///
  /// In en, this message translates to:
  /// **'Daily limit'**
  String get judgeDailyLimit;

  /// No description provided for @judgeRightPerson.
  ///
  /// In en, this message translates to:
  /// **'Right person'**
  String get judgeRightPerson;

  /// No description provided for @judgeTimeAccumulated.
  ///
  /// In en, this message translates to:
  /// **'Time accumulated'**
  String get judgeTimeAccumulated;

  /// No description provided for @judgeLongEnough.
  ///
  /// In en, this message translates to:
  /// **'Long enough'**
  String get judgeLongEnough;

  /// No description provided for @judgeUnstable.
  ///
  /// In en, this message translates to:
  /// **'Connection too unstable to count'**
  String get judgeUnstable;

  /// No description provided for @slotMornings.
  ///
  /// In en, this message translates to:
  /// **'6am – 12pm'**
  String get slotMornings;

  /// No description provided for @slotAfternoons.
  ///
  /// In en, this message translates to:
  /// **'12pm – 5pm'**
  String get slotAfternoons;

  /// No description provided for @slotEvenings.
  ///
  /// In en, this message translates to:
  /// **'5pm – 10pm'**
  String get slotEvenings;

  /// No description provided for @slotWeekends.
  ///
  /// In en, this message translates to:
  /// **'All day, Saturday and Sunday'**
  String get slotWeekends;

  /// No description provided for @setupNewCall.
  ///
  /// In en, this message translates to:
  /// **'New Call'**
  String get setupNewCall;

  /// No description provided for @setupFaceToFace.
  ///
  /// In en, this message translates to:
  /// **'Face to face'**
  String get setupFaceToFace;

  /// No description provided for @summaryViewReward.
  ///
  /// In en, this message translates to:
  /// **'View reward 🎉'**
  String get summaryViewReward;

  /// No description provided for @friendMaybeRemoved.
  ///
  /// In en, this message translates to:
  /// **'They may have removed you.'**
  String get friendMaybeRemoved;

  /// No description provided for @friendStartCall.
  ///
  /// In en, this message translates to:
  /// **'Start a call'**
  String get friendStartCall;

  /// No description provided for @privacyShowMe.
  ///
  /// In en, this message translates to:
  /// **'Show me to others'**
  String get privacyShowMe;

  /// No description provided for @privacyYourProfile.
  ///
  /// In en, this message translates to:
  /// **'Your profile'**
  String get privacyYourProfile;

  /// No description provided for @authWeakPassword.
  ///
  /// In en, this message translates to:
  /// **'Use at least 6 characters for your password.'**
  String get authWeakPassword;

  /// No description provided for @authEmailTaken.
  ///
  /// In en, this message translates to:
  /// **'That email is already registered.'**
  String get authEmailTaken;

  /// No description provided for @authAlreadyHasAccount.
  ///
  /// In en, this message translates to:
  /// **'That email already has an account. Try signing in instead.'**
  String get authAlreadyHasAccount;

  /// No description provided for @authInvalidEmail.
  ///
  /// In en, this message translates to:
  /// **'That doesn\'t look like an email address.'**
  String get authInvalidEmail;

  /// No description provided for @authBadCredential.
  ///
  /// In en, this message translates to:
  /// **'Email or password is incorrect.'**
  String get authBadCredential;

  /// No description provided for @authDisabled.
  ///
  /// In en, this message translates to:
  /// **'This account has been disabled.'**
  String get authDisabled;

  /// No description provided for @authTooMany.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Wait a moment and try again.'**
  String get authTooMany;

  /// No description provided for @authNetwork.
  ///
  /// In en, this message translates to:
  /// **'No connection. Check your network and try again.'**
  String get authNetwork;

  /// No description provided for @authNotEnabled.
  ///
  /// In en, this message translates to:
  /// **'Email sign-in is not enabled for this project.'**
  String get authNotEnabled;

  /// No description provided for @authGeneric.
  ///
  /// In en, this message translates to:
  /// **'We could not sign you in just now. Please try again.'**
  String get authGeneric;

  /// No description provided for @profileXpToLevel.
  ///
  /// In en, this message translates to:
  /// **'{xp} / {need} XP to Level {level}'**
  String profileXpToLevel(int xp, int need, int level);

  /// No description provided for @profileStreakDays.
  ///
  /// In en, this message translates to:
  /// **'{n} days'**
  String profileStreakDays(int n);

  /// No description provided for @profileEmberUnit.
  ///
  /// In en, this message translates to:
  /// **'Ember'**
  String get profileEmberUnit;

  /// No description provided for @notifChannelName.
  ///
  /// In en, this message translates to:
  /// **'Daily reminders'**
  String get notifChannelName;

  /// No description provided for @notifChannelDesc.
  ///
  /// In en, this message translates to:
  /// **'Gentle nudges to call the people you care about.'**
  String get notifChannelDesc;

  /// No description provided for @notifQuestTitle.
  ///
  /// In en, this message translates to:
  /// **'Today’s quest'**
  String get notifQuestTitle;

  /// No description provided for @notifQuestBody.
  ///
  /// In en, this message translates to:
  /// **'Your daily quest is ready — one call is all it takes.'**
  String get notifQuestBody;

  /// No description provided for @notifNudgeTitle.
  ///
  /// In en, this message translates to:
  /// **'Someone is free right now'**
  String get notifNudgeTitle;

  /// No description provided for @notifNudgeBody.
  ///
  /// In en, this message translates to:
  /// **'A quick call keeps the streak alive.'**
  String get notifNudgeBody;

  /// No description provided for @notifQuestBodyNamed.
  ///
  /// In en, this message translates to:
  /// **'{title} — one call is all it takes.'**
  String notifQuestBodyNamed(String title);

  /// No description provided for @commonTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again in a moment.'**
  String get commonTryAgain;

  /// No description provided for @callMute.
  ///
  /// In en, this message translates to:
  /// **'Mute'**
  String get callMute;

  /// No description provided for @callUnmute.
  ///
  /// In en, this message translates to:
  /// **'Unmute'**
  String get callUnmute;

  /// No description provided for @callSpeaker.
  ///
  /// In en, this message translates to:
  /// **'Speaker'**
  String get callSpeaker;

  /// No description provided for @callEarpiece.
  ///
  /// In en, this message translates to:
  /// **'Earpiece'**
  String get callEarpiece;

  /// No description provided for @callFlip.
  ///
  /// In en, this message translates to:
  /// **'Flip'**
  String get callFlip;

  /// No description provided for @callEnd.
  ///
  /// In en, this message translates to:
  /// **'End'**
  String get callEnd;

  /// No description provided for @callRingAccept.
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get callRingAccept;

  /// No description provided for @callRingDecline.
  ///
  /// In en, this message translates to:
  /// **'Decline'**
  String get callRingDecline;

  /// No description provided for @callEndedTitle.
  ///
  /// In en, this message translates to:
  /// **'Call ended'**
  String get callEndedTitle;

  /// No description provided for @callEndedUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This call is no longer available.'**
  String get callEndedUnavailable;

  /// No description provided for @callEndedReturning.
  ///
  /// In en, this message translates to:
  /// **'Returning to your day.'**
  String get callEndedReturning;

  /// No description provided for @callEndedNotActive.
  ///
  /// In en, this message translates to:
  /// **'This call is no longer active.'**
  String get callEndedNotActive;

  /// No description provided for @callQuestLine.
  ///
  /// In en, this message translates to:
  /// **'{media} · {quest} quest'**
  String callQuestLine(String media, String quest);

  /// No description provided for @setupVideo.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get setupVideo;

  /// No description provided for @setupVoice.
  ///
  /// In en, this message translates to:
  /// **'Voice'**
  String get setupVoice;

  /// No description provided for @setupAudioOnly.
  ///
  /// In en, this message translates to:
  /// **'Audio only'**
  String get setupAudioOnly;

  /// No description provided for @setupNoOneTitle.
  ///
  /// In en, this message translates to:
  /// **'No one to call yet'**
  String get setupNoOneTitle;

  /// No description provided for @setupNoOneBody.
  ///
  /// In en, this message translates to:
  /// **'Add a friend first, then start a call.'**
  String get setupNoOneBody;

  /// No description provided for @friendGoneTitle.
  ///
  /// In en, this message translates to:
  /// **'This friend is no longer here'**
  String get friendGoneTitle;

  /// No description provided for @notFoundTitle.
  ///
  /// In en, this message translates to:
  /// **'This page took a walk'**
  String get notFoundTitle;

  /// No description provided for @notFoundBody.
  ///
  /// In en, this message translates to:
  /// **'The link you followed is not part of Reachly.'**
  String get notFoundBody;

  /// No description provided for @badgeUnlocked.
  ///
  /// In en, this message translates to:
  /// **'Unlocked'**
  String get badgeUnlocked;

  /// No description provided for @commonCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get commonCancel;

  /// No description provided for @callConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting…'**
  String get callConnecting;

  /// No description provided for @callCalling.
  ///
  /// In en, this message translates to:
  /// **'Calling…'**
  String get callCalling;

  /// No description provided for @callServerUnreachable.
  ///
  /// In en, this message translates to:
  /// **'Could not reach the call server. Check your connection and try again.'**
  String get callServerUnreachable;

  /// No description provided for @callConnectionFailed.
  ///
  /// In en, this message translates to:
  /// **'Connection failed — check your network'**
  String get callConnectionFailed;

  /// No description provided for @callQuestReached.
  ///
  /// In en, this message translates to:
  /// **'Quest reached — keep talking'**
  String get callQuestReached;

  /// No description provided for @callWaitingVideo.
  ///
  /// In en, this message translates to:
  /// **'Waiting for video'**
  String get callWaitingVideo;

  /// No description provided for @callVideoUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Video calling is unavailable on this device'**
  String get callVideoUnavailable;

  /// No description provided for @callStartingVideo.
  ///
  /// In en, this message translates to:
  /// **'Starting video call'**
  String get callStartingVideo;

  /// No description provided for @callStartingVoice.
  ///
  /// In en, this message translates to:
  /// **'Starting voice call'**
  String get callStartingVoice;

  /// No description provided for @callIncomingVideo.
  ///
  /// In en, this message translates to:
  /// **'Incoming video call'**
  String get callIncomingVideo;

  /// No description provided for @callIncomingVoice.
  ///
  /// In en, this message translates to:
  /// **'Incoming voice call'**
  String get callIncomingVoice;

  /// No description provided for @callDeclinedTitle.
  ///
  /// In en, this message translates to:
  /// **'Declined'**
  String get callDeclinedTitle;

  /// No description provided for @callDeclinedBody.
  ///
  /// In en, this message translates to:
  /// **'{name} can’t talk right now.'**
  String callDeclinedBody(String name);

  /// No description provided for @callEndedByPeer.
  ///
  /// In en, this message translates to:
  /// **'The call was ended.'**
  String get callEndedByPeer;

  /// No description provided for @callEndedOver.
  ///
  /// In en, this message translates to:
  /// **'The call is over.'**
  String get callEndedOver;

  /// No description provided for @setupCallFriend.
  ///
  /// In en, this message translates to:
  /// **'Call {name}'**
  String setupCallFriend(String name);

  /// No description provided for @setupSignInAgain.
  ///
  /// In en, this message translates to:
  /// **'Please sign in again to make calls.'**
  String get setupSignInAgain;

  /// No description provided for @setupCompleteQuest.
  ///
  /// In en, this message translates to:
  /// **'Complete a {minutes}-min call to earn '**
  String setupCompleteQuest(int minutes);

  /// No description provided for @friendMaxBond.
  ///
  /// In en, this message translates to:
  /// **'You have built the strongest kind of bond.'**
  String get friendMaxBond;

  /// No description provided for @friendToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get friendToday;

  /// No description provided for @friendYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get friendYesterday;

  /// No description provided for @callMinToGo.
  ///
  /// In en, this message translates to:
  /// **'{n} min to go'**
  String callMinToGo(int n);

  /// No description provided for @callNoAnswerTitle.
  ///
  /// In en, this message translates to:
  /// **'No answer'**
  String get callNoAnswerTitle;

  /// No description provided for @callNoAnswerBody.
  ///
  /// In en, this message translates to:
  /// **'{name} didn’t pick up.'**
  String callNoAnswerBody(String name);

  /// No description provided for @setupLoadErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t open call setup'**
  String get setupLoadErrorTitle;

  /// No description provided for @setupNoPeer.
  ///
  /// In en, this message translates to:
  /// **'That friend isn’t reachable yet.'**
  String get setupNoPeer;

  /// No description provided for @setupBusy.
  ///
  /// In en, this message translates to:
  /// **'{name} is on another call.'**
  String setupBusy(String name);

  /// No description provided for @setupStartFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t start the call. Check your connection and retry.'**
  String get setupStartFailed;

  /// No description provided for @setupChooseHow.
  ///
  /// In en, this message translates to:
  /// **'Choose how you’d like to connect'**
  String get setupChooseHow;

  /// No description provided for @setupOffline.
  ///
  /// In en, this message translates to:
  /// **'{name} is offline — they will see a missed call.'**
  String setupOffline(String name);

  /// No description provided for @badgeHiddenHint.
  ///
  /// In en, this message translates to:
  /// **'This is a hidden badge. Keep calling and you may unlock it without warning.'**
  String get badgeHiddenHint;

  /// No description provided for @badgeLuminescentDoubled.
  ///
  /// In en, this message translates to:
  /// **'You have doubled this badge — it glows now.'**
  String get badgeLuminescentDoubled;

  /// No description provided for @friendNextBond.
  ///
  /// In en, this message translates to:
  /// **'{n} more calls to reach the next bond level.'**
  String friendNextBond(int n);

  /// No description provided for @pvVisibleBody.
  ///
  /// In en, this message translates to:
  /// **'Your name and photo appear in the online list, so other Reachly users can see you are around.'**
  String get pvVisibleBody;

  /// No description provided for @pvHiddenBody.
  ///
  /// In en, this message translates to:
  /// **'You are hidden from the online list. Nobody can see you there.'**
  String get pvHiddenBody;

  /// No description provided for @pvAgreedSummaryDated.
  ///
  /// In en, this message translates to:
  /// **'You agreed to v{agreed} on {date}. This page is the summary — the links below are the full text.'**
  String pvAgreedSummaryDated(String agreed, String date);

  /// No description provided for @pvAgreedSummaryPlain.
  ///
  /// In en, this message translates to:
  /// **'You agreed to v{agreed}. This page is the summary — the links below are the full text.'**
  String pvAgreedSummaryPlain(String agreed);

  /// No description provided for @reportNoted.
  ///
  /// In en, this message translates to:
  /// **'Your report has been noted.'**
  String get reportNoted;

  /// No description provided for @reportWhatHappened.
  ///
  /// In en, this message translates to:
  /// **'What happened?'**
  String get reportWhatHappened;

  /// No description provided for @reportWhatHappenedWith.
  ///
  /// In en, this message translates to:
  /// **'What happened with {name}?'**
  String reportWhatHappenedWith(String name);

  /// No description provided for @editNameEmpty.
  ///
  /// In en, this message translates to:
  /// **'Your name cannot be empty.'**
  String get editNameEmpty;

  /// No description provided for @editNameHint.
  ///
  /// In en, this message translates to:
  /// **'Your name'**
  String get editNameHint;

  /// No description provided for @editNameCaption.
  ///
  /// In en, this message translates to:
  /// **'This is the name your friends see in their list.'**
  String get editNameCaption;

  /// No description provided for @inviteYourCode.
  ///
  /// In en, this message translates to:
  /// **'Your invite code'**
  String get inviteYourCode;

  /// No description provided for @inviteAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get inviteAdd;

  /// No description provided for @availNoneHint.
  ///
  /// In en, this message translates to:
  /// **'Nothing selected. Friends will only see when you last spoke — you can still be called at any time.'**
  String get availNoneHint;

  /// No description provided for @availSetHint.
  ///
  /// In en, this message translates to:
  /// **'Friends see “Usually {slots}” next to your name, or “Available now” while it is inside one of these times.'**
  String availSetHint(String slots);

  /// No description provided for @timeDaysAgo.
  ///
  /// In en, this message translates to:
  /// **'{n}d ago'**
  String timeDaysAgo(int n);

  /// No description provided for @slotNameMornings.
  ///
  /// In en, this message translates to:
  /// **'Mornings'**
  String get slotNameMornings;

  /// No description provided for @slotNameAfternoons.
  ///
  /// In en, this message translates to:
  /// **'Afternoons'**
  String get slotNameAfternoons;

  /// No description provided for @slotNameEvenings.
  ///
  /// In en, this message translates to:
  /// **'Evenings'**
  String get slotNameEvenings;

  /// No description provided for @slotNameLateNights.
  ///
  /// In en, this message translates to:
  /// **'Late nights'**
  String get slotNameLateNights;

  /// No description provided for @slotNameWeekends.
  ///
  /// In en, this message translates to:
  /// **'Weekends'**
  String get slotNameWeekends;

  /// No description provided for @slotLateNights.
  ///
  /// In en, this message translates to:
  /// **'10pm – 2am'**
  String get slotLateNights;

  /// No description provided for @statusAvailableNow.
  ///
  /// In en, this message translates to:
  /// **'Available now'**
  String get statusAvailableNow;

  /// No description provided for @statusUsually.
  ///
  /// In en, this message translates to:
  /// **'Usually {slots}'**
  String statusUsually(String slots);

  /// No description provided for @statusNoCalls.
  ///
  /// In en, this message translates to:
  /// **'No calls yet'**
  String get statusNoCalls;

  /// No description provided for @statusLastSeen.
  ///
  /// In en, this message translates to:
  /// **'Last seen {when}'**
  String statusLastSeen(String when);

  /// No description provided for @timeMinutesAgo.
  ///
  /// In en, this message translates to:
  /// **'{n}m ago'**
  String timeMinutesAgo(int n);

  /// No description provided for @timeHoursAgo.
  ///
  /// In en, this message translates to:
  /// **'{n}h ago'**
  String timeHoursAgo(int n);

  /// No description provided for @bondAcquaintance.
  ///
  /// In en, this message translates to:
  /// **'Acquaintance'**
  String get bondAcquaintance;

  /// No description provided for @bondFriend.
  ///
  /// In en, this message translates to:
  /// **'Friend'**
  String get bondFriend;

  /// No description provided for @bondCloseFriend.
  ///
  /// In en, this message translates to:
  /// **'Close friend'**
  String get bondCloseFriend;

  /// No description provided for @bondBestFriend.
  ///
  /// In en, this message translates to:
  /// **'Best friend'**
  String get bondBestFriend;

  /// No description provided for @bondSoulBond.
  ///
  /// In en, this message translates to:
  /// **'Soul bond'**
  String get bondSoulBond;

  /// No description provided for @timeWeeksAgo.
  ///
  /// In en, this message translates to:
  /// **'{n}w ago'**
  String timeWeeksAgo(int n);

  /// No description provided for @todayTopicHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Ask how the move went'**
  String get todayTopicHint;

  /// No description provided for @blockedUnblocked.
  ///
  /// In en, this message translates to:
  /// **'{name} is unblocked'**
  String blockedUnblocked(String name);

  /// No description provided for @wcTitle.
  ///
  /// In en, this message translates to:
  /// **'This week\'s challenge'**
  String get wcTitle;

  /// No description provided for @wcClaimCta.
  ///
  /// In en, this message translates to:
  /// **'Claim bonus'**
  String get wcClaimCta;

  /// No description provided for @wcClaimed.
  ///
  /// In en, this message translates to:
  /// **'Bonus claimed'**
  String get wcClaimed;

  /// No description provided for @wcDaysLeft.
  ///
  /// In en, this message translates to:
  /// **'{n} days left'**
  String wcDaysLeft(int n);

  /// No description provided for @wcThemeReconnect.
  ///
  /// In en, this message translates to:
  /// **'Reconnect'**
  String get wcThemeReconnect;

  /// No description provided for @wcThemeDeepTalk.
  ///
  /// In en, this message translates to:
  /// **'Say something real'**
  String get wcThemeDeepTalk;

  /// No description provided for @wcThemeFamily.
  ///
  /// In en, this message translates to:
  /// **'The call home'**
  String get wcThemeFamily;

  /// No description provided for @wcThemeNewPeople.
  ///
  /// In en, this message translates to:
  /// **'Meet someone new'**
  String get wcThemeNewPeople;

  /// No description provided for @shopTitle.
  ///
  /// In en, this message translates to:
  /// **'Space shop'**
  String get shopTitle;

  /// No description provided for @shopSlotTheme.
  ///
  /// In en, this message translates to:
  /// **'Themes'**
  String get shopSlotTheme;

  /// No description provided for @shopSlotCallFrame.
  ///
  /// In en, this message translates to:
  /// **'Call frames'**
  String get shopSlotCallFrame;

  /// No description provided for @shopSlotAvatarFrame.
  ///
  /// In en, this message translates to:
  /// **'Avatar frames'**
  String get shopSlotAvatarFrame;

  /// No description provided for @shopSlotNameColor.
  ///
  /// In en, this message translates to:
  /// **'Name colors'**
  String get shopSlotNameColor;

  /// No description provided for @shopBuy.
  ///
  /// In en, this message translates to:
  /// **'Buy'**
  String get shopBuy;

  /// No description provided for @shopOwned.
  ///
  /// In en, this message translates to:
  /// **'Owned'**
  String get shopOwned;

  /// No description provided for @shopEquip.
  ///
  /// In en, this message translates to:
  /// **'Equip'**
  String get shopEquip;

  /// No description provided for @shopEquipped.
  ///
  /// In en, this message translates to:
  /// **'Equipped'**
  String get shopEquipped;

  /// No description provided for @shopLevelLocked.
  ///
  /// In en, this message translates to:
  /// **'Unlocks at Lv{n}'**
  String shopLevelLocked(int n);

  /// No description provided for @shopShortfall.
  ///
  /// In en, this message translates to:
  /// **'Need {n} more'**
  String shopShortfall(int n);

  /// No description provided for @shopPurchased.
  ///
  /// In en, this message translates to:
  /// **'Purchased'**
  String get shopPurchased;

  /// No description provided for @shopEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing in the shop yet.'**
  String get shopEmpty;

  /// No description provided for @shopItemThemeMorningMist.
  ///
  /// In en, this message translates to:
  /// **'Morning Mist'**
  String get shopItemThemeMorningMist;

  /// No description provided for @shopItemThemeNightSail.
  ///
  /// In en, this message translates to:
  /// **'Night Sail'**
  String get shopItemThemeNightSail;

  /// No description provided for @shopItemThemeWarmWood.
  ///
  /// In en, this message translates to:
  /// **'Warm Wood'**
  String get shopItemThemeWarmWood;

  /// No description provided for @shopItemThemeSnowfield.
  ///
  /// In en, this message translates to:
  /// **'Snowfield'**
  String get shopItemThemeSnowfield;

  /// No description provided for @shopItemFrameEmber.
  ///
  /// In en, this message translates to:
  /// **'Ember Frame'**
  String get shopItemFrameEmber;

  /// No description provided for @shopItemFrameTide.
  ///
  /// In en, this message translates to:
  /// **'Tide Frame'**
  String get shopItemFrameTide;

  /// No description provided for @shopItemFrameMoss.
  ///
  /// In en, this message translates to:
  /// **'Moss Frame'**
  String get shopItemFrameMoss;

  /// No description provided for @shopItemFrameGold.
  ///
  /// In en, this message translates to:
  /// **'Gold Frame'**
  String get shopItemFrameGold;

  /// No description provided for @shopItemAvatarRing.
  ///
  /// In en, this message translates to:
  /// **'Plain Ring'**
  String get shopItemAvatarRing;

  /// No description provided for @shopItemAvatarGlow.
  ///
  /// In en, this message translates to:
  /// **'Glow Ring'**
  String get shopItemAvatarGlow;

  /// No description provided for @shopItemAvatarHalo.
  ///
  /// In en, this message translates to:
  /// **'Halo Ring'**
  String get shopItemAvatarHalo;

  /// No description provided for @shopItemNameColorPack.
  ///
  /// In en, this message translates to:
  /// **'Name Colors'**
  String get shopItemNameColorPack;

  /// No description provided for @appointCta.
  ///
  /// In en, this message translates to:
  /// **'Schedule a call'**
  String get appointCta;

  /// No description provided for @appointCreated.
  ///
  /// In en, this message translates to:
  /// **'Set for {time}'**
  String appointCreated(String time);

  /// No description provided for @appointErrSoon.
  ///
  /// In en, this message translates to:
  /// **'Pick a time at least 30 minutes ahead'**
  String get appointErrSoon;

  /// No description provided for @appointErrFar.
  ///
  /// In en, this message translates to:
  /// **'That is more than 30 days away'**
  String get appointErrFar;

  /// No description provided for @appointErrMany.
  ///
  /// In en, this message translates to:
  /// **'You already have 3 upcoming calls'**
  String get appointErrMany;

  /// No description provided for @appointErrSameDay.
  ///
  /// In en, this message translates to:
  /// **'You already have a call with them that day'**
  String get appointErrSameDay;

  /// No description provided for @appointUpcoming.
  ///
  /// In en, this message translates to:
  /// **'Upcoming call'**
  String get appointUpcoming;

  /// No description provided for @appointPending.
  ///
  /// In en, this message translates to:
  /// **'Waiting for them to accept'**
  String get appointPending;

  /// No description provided for @appointNotifTitle.
  ///
  /// In en, this message translates to:
  /// **'Call with {name}'**
  String appointNotifTitle(String name);

  /// No description provided for @appointNotifHour.
  ///
  /// In en, this message translates to:
  /// **'In an hour'**
  String get appointNotifHour;

  /// No description provided for @appointNotifTen.
  ///
  /// In en, this message translates to:
  /// **'In 10 minutes'**
  String get appointNotifTen;

  /// No description provided for @appointNotifNow.
  ///
  /// In en, this message translates to:
  /// **'You can start now'**
  String get appointNotifNow;

  /// No description provided for @mFirstCall.
  ///
  /// In en, this message translates to:
  /// **'First call'**
  String get mFirstCall;

  /// No description provided for @mCalls10.
  ///
  /// In en, this message translates to:
  /// **'Ten calls'**
  String get mCalls10;

  /// No description provided for @mCalls50.
  ///
  /// In en, this message translates to:
  /// **'Fifty calls'**
  String get mCalls50;

  /// No description provided for @mCalls100.
  ///
  /// In en, this message translates to:
  /// **'A hundred calls'**
  String get mCalls100;

  /// No description provided for @mHours10.
  ///
  /// In en, this message translates to:
  /// **'Ten hours'**
  String get mHours10;

  /// No description provided for @mHours50.
  ///
  /// In en, this message translates to:
  /// **'Fifty hours'**
  String get mHours50;

  /// No description provided for @mWeeks4.
  ///
  /// In en, this message translates to:
  /// **'Four weeks in a row'**
  String get mWeeks4;

  /// No description provided for @mWeeks12.
  ///
  /// In en, this message translates to:
  /// **'Twelve weeks in a row'**
  String get mWeeks12;

  /// No description provided for @mAnniversary.
  ///
  /// In en, this message translates to:
  /// **'One year'**
  String get mAnniversary;

  /// No description provided for @mSoulBond.
  ///
  /// In en, this message translates to:
  /// **'Soul bond'**
  String get mSoulBond;

  /// No description provided for @bondMilestones.
  ///
  /// In en, this message translates to:
  /// **'Milestones'**
  String get bondMilestones;

  /// No description provided for @bondMilestonesCount.
  ///
  /// In en, this message translates to:
  /// **'{done}/10 unlocked'**
  String bondMilestonesCount(int done);

  /// No description provided for @peopleSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search people'**
  String get peopleSearchHint;

  ///
  ///
  /// In en, this message translates to:
  /// **'{count} online now'**
  String peopleOnlineCount(int count);

  /// No description provided for @actionMessage.
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get actionMessage;

  /// No description provided for @actionCall.
  ///
  /// In en, this message translates to:
  /// **'Call'**
  String get actionCall;

  /// No description provided for @actionSeeAll.
  ///
  /// In en, this message translates to:
  /// **'See all'**
  String get actionSeeAll;

  ///
  ///
  /// In en, this message translates to:
  /// **'{count} new messages'**
  String inboxNewMessages(int count);

  /// No description provided for @chatInputHint.
  ///
  /// In en, this message translates to:
  /// **'Message…'**
  String get chatInputHint;

  /// No description provided for @chatDateToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get chatDateToday;

  /// No description provided for @chatEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No messages yet'**
  String get chatEmptyTitle;

  /// No description provided for @chatEmptySub.
  ///
  /// In en, this message translates to:
  /// **'Say hi — a short message is enough'**
  String get chatEmptySub;

  /// No description provided for @chatNotSent.
  ///
  /// In en, this message translates to:
  /// **'Not sent'**
  String get chatNotSent;

  /// No description provided for @chatRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get chatRetry;

  /// No description provided for @statBond.
  ///
  /// In en, this message translates to:
  /// **'Bond'**
  String get statBond;

  /// No description provided for @statDays.
  ///
  /// In en, this message translates to:
  /// **'Days'**
  String get statDays;

  /// No description provided for @friendFreeNow.
  ///
  /// In en, this message translates to:
  /// **'Free now'**
  String get friendFreeNow;

  /// No description provided for @chatImageLabel.
  ///
  /// In en, this message translates to:
  /// **'Photo'**
  String get chatImageLabel;

  /// No description provided for @chatClear.
  ///
  /// In en, this message translates to:
  /// **'Clear chat'**
  String get chatClear;

  /// No description provided for @todayMainQuestLabel.
  ///
  /// In en, this message translates to:
  /// **'Today\'s quest'**
  String get todayMainQuestLabel;

  ///
  ///
  /// In en, this message translates to:
  /// **'{done} / {total} min'**
  String todayProgressMinutes(int done, int total);

  /// No description provided for @identitySetupTitle.
  ///
  /// In en, this message translates to:
  /// **'One last thing'**
  String get identitySetupTitle;

  /// No description provided for @identitySetupBody.
  ///
  /// In en, this message translates to:
  /// **'Pick your gender — we use it to create your Reachly ID. It can\'t be changed later.'**
  String get identitySetupBody;

  /// No description provided for @identityFemale.
  ///
  /// In en, this message translates to:
  /// **'Female'**
  String get identityFemale;

  /// No description provided for @identityMale.
  ///
  /// In en, this message translates to:
  /// **'Male'**
  String get identityMale;

  /// No description provided for @identityYourId.
  ///
  /// In en, this message translates to:
  /// **'Your ID'**
  String get identityYourId;

  ///
  ///
  /// In en, this message translates to:
  /// **'Your ID is {id}'**
  String identityCreated(String id);
}

class _AppL10nDelegate extends LocalizationsDelegate<AppL10n> {
  const _AppL10nDelegate();

  @override
  Future<AppL10n> load(Locale locale) {
    return SynchronousFuture<AppL10n>(lookupAppL10n(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>[
    'de',
    'en',
    'es',
    'fr',
    'it',
    'pt',
    'zh',
  ].contains(locale.languageCode);

  @override
  bool shouldReload(_AppL10nDelegate old) => false;
}

AppL10n lookupAppL10n(Locale locale) {
  // Lookup logic when language+script codes are specified.
  switch (locale.languageCode) {
    case 'zh':
      {
        switch (locale.scriptCode) {
          case 'Hant':
            return AppL10nZhHant();
        }
        break;
      }
  }

  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de':
      return AppL10nDe();
    case 'en':
      return AppL10nEn();
    case 'es':
      return AppL10nEs();
    case 'fr':
      return AppL10nFr();
    case 'it':
      return AppL10nIt();
    case 'pt':
      return AppL10nPt();
    case 'zh':
      return AppL10nZh();
  }

  throw FlutterError(
    'AppL10n.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
