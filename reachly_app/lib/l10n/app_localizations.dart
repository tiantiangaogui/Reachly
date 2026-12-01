import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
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
    Locale('en'),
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
}

class _AppL10nDelegate extends LocalizationsDelegate<AppL10n> {
  const _AppL10nDelegate();

  @override
  Future<AppL10n> load(Locale locale) {
    return SynchronousFuture<AppL10n>(lookupAppL10n(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'zh'].contains(locale.languageCode);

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
    case 'en':
      return AppL10nEn();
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
