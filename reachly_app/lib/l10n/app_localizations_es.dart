// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppL10nEs extends AppL10n {
  AppL10nEs([String locale = 'es']) : super(locale);

  @override
  String get appName => 'Reachly';

  @override
  String get welcomeHeadline => 'Quédate cerca de quien importa';

  @override
  String get welcomeGetStarted => 'Empezar';

  @override
  String get welcomeSubtitle =>
      'Hecho para conversaciones reales, no para feeds infinitos.';

  @override
  String get welcomeF1Title => 'Retos diarios';

  @override
  String get welcomeF1Body =>
      'Una llamada corta al día mantiene vivo el vínculo';

  @override
  String get welcomeF2Title => 'Llamadas en un toque';

  @override
  String get welcomeF2Body => 'Video o voz, sin coordinar horarios';

  @override
  String get welcomeF3Title => 'Gana en equipo';

  @override
  String get welcomeF3Body => 'Suma Ember, XP e insignias mientras hablan';

  @override
  String get navToday => 'Hoy';

  @override
  String get navFriends => 'Amigos';

  @override
  String get navCalls => 'Llamadas';

  @override
  String get navBadges => 'Insignias';

  @override
  String get navProfile => 'Perfil';

  @override
  String get settingsTitle => 'Ajustes';

  @override
  String get settingsProfileSection => 'Perfil';

  @override
  String get settingsEditProfile => 'Editar perfil';

  @override
  String get settingsPreferences => 'Preferencias';

  @override
  String get settingsAvailability => 'Disponibilidad';

  @override
  String get settingsAvailabilityNotSet => 'Sin definir';

  @override
  String get settingsBlocked => 'Cuentas bloqueadas';

  @override
  String get settingsPrivacy => 'Privacidad y datos';

  @override
  String get settingsPrivacyVisible => 'Visible en línea';

  @override
  String get settingsPrivacyHidden => 'Oculto';

  @override
  String get settingsCalls => 'Llamadas';

  @override
  String get settingsCallDiagnostics => 'Diagnóstico de llamadas';

  @override
  String get settingsLanguage => 'Idioma';

  @override
  String get settingsLanguageSystem => 'Seguir el sistema';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageTraditionalChinese => '繁體中文';

  @override
  String get languageSpanish => 'Español (LatAm)';

  @override
  String get languagePortuguese => 'Português (Brasil)';

  @override
  String get languageFrench => 'Français';

  @override
  String get languageGerman => 'Deutsch';

  @override
  String get languageItalian => 'Italiano';

  @override
  String get languageJapanese => '日本語';

  @override
  String get languageKorean => '한국어';

  @override
  String get languageVietnamese => 'Tiếng Việt';

  @override
  String get languageTurkish => 'Türkçe';

  @override
  String get languageHindi => 'हिन्दी';

  @override
  String get commonBack => 'Atrás';

  @override
  String get ageGateTitle => '¿Cuántos años tienes?';

  @override
  String get ageGateBody =>
      'Reachly es para personas de 13 años o más. Lo preguntamos una vez y nunca se lo mostramos a nadie más.';

  @override
  String get ageGateOver13 => 'Tengo 13 años o más';

  @override
  String get ageGateOver13Sub => 'Continuar configurando tu cuenta';

  @override
  String get ageGateUnder13 => 'Tengo menos de 13';

  @override
  String get ageGateUnder13Sub => 'Reachly aún no está disponible para ti';

  @override
  String get ageGateContinue => 'Continuar';

  @override
  String get ageGateStorageNote =>
      'Guardamos tu confirmación de edad solo en este dispositivo.';

  @override
  String get ageGatePrivacyLink => 'Leer nuestra Política de privacidad';

  @override
  String get ageGateBlockedTitle => 'Todavía no cumples los requisitos';

  @override
  String get ageGateBlockedBody =>
      'Reachly está pensado para personas de 13 años o más, así que ahora no podemos crear una cuenta para ti. Vuelve cuando seas mayor, aquí estaremos.';

  @override
  String get ageGateBackToSignIn => 'Volver a iniciar sesión';

  @override
  String get permTitle => 'Algunos permisos';

  @override
  String get permBody =>
      'Reachly solo pide lo que una llamada realmente necesita. No se graba ni se sube nada.';

  @override
  String get permCamera => 'Cámara';

  @override
  String get permCameraSub => 'Necesaria para videollamadas';

  @override
  String get permMic => 'Micrófono';

  @override
  String get permMicSub => 'Necesario para cualquier llamada';

  @override
  String get permNotifications => 'Notificaciones';

  @override
  String get permNotifSub => 'Máximo 2 recordatorios al día';

  @override
  String get permNeedBoth =>
      'Antes de tu primera llamada necesitas cámara y micrófono.';

  @override
  String get permContinue => 'Continuar';

  @override
  String get permNotNow => 'Ahora no';

  @override
  String get permRequired => 'Obligatorio';

  @override
  String get permDenied => 'Denegado: actívalo en los ajustes del sistema';

  @override
  String get permOpenSettings => 'Abrir ajustes del sistema';

  @override
  String get permAllow => 'Permitir';

  @override
  String get signInWelcome => 'Bienvenido';

  @override
  String get signInTagline =>
      'Convierte el «tenemos que hablar» en una llamada de verdad.';

  @override
  String get signInApple => 'Continuar con Apple';

  @override
  String get signInEmail => 'Iniciar sesión con correo';

  @override
  String get signInAgeNote => 'Reachly es para personas de 13 años o más.';

  @override
  String get signInAgreeError =>
      'Acepta primero los Términos del servicio y la Política de privacidad.';

  @override
  String get signInAgreeInline => 'Acepta los términos para continuar.';

  @override
  String get signInAgreeA11y =>
      'Aceptar los Términos del servicio y la Política de privacidad';

  @override
  String get consentAgreePrefix => 'Acepto los ';

  @override
  String get consentTerms => 'Términos del servicio';

  @override
  String get consentAnd => ' y la ';

  @override
  String get consentPrivacy => 'Política de privacidad';

  @override
  String get consentPeriod => '.';

  @override
  String get emailEnterAddress => 'Escribe un correo';

  @override
  String get emailWeakPassword =>
      'La contraseña necesita al menos 6 caracteres';

  @override
  String get emailCreateTestAccount => 'Crear una cuenta de prueba';

  @override
  String get emailTwoDeviceNote =>
      'Solo para pruebas en dos dispositivos. Usa un correo distinto en cada uno.';

  @override
  String get emailDisplayName => 'Nombre visible';

  @override
  String get emailNameHint => 'Alex';

  @override
  String get emailLabel => 'Correo';

  @override
  String get emailPassword => 'Contraseña';

  @override
  String get emailPasswordHint => 'Al menos 6 caracteres';

  @override
  String get emailShowPassword => 'Mostrar contraseña';

  @override
  String get emailHidePassword => 'Ocultar contraseña';

  @override
  String get emailWaiting => 'Un momento…';

  @override
  String get emailCreateAccount => 'Crear cuenta';

  @override
  String get emailSignIn => 'Iniciar sesión';

  @override
  String get emailHaveAccount => 'Ya tengo una cuenta';

  @override
  String get emailSwitchToCreate => 'Crear una cuenta nueva';

  @override
  String get todayLoadErrorTitle => 'No pudimos cargar tu día';

  @override
  String get todayLoadErrorBody => 'Revisa tu conexión e inténtalo de nuevo.';

  @override
  String get todayGreetingMorning => 'Buenos días';

  @override
  String get todayGreetingAfternoon => 'Buenas tardes';

  @override
  String get todayGreetingEvening => 'Buenas noches';

  @override
  String get todayCallNow => 'Llamar ahora';

  @override
  String get todayTalkAboutNext => 'Para la próxima';

  @override
  String get todayAdd => 'Añadir';

  @override
  String get todayFull => 'Lleno';

  @override
  String get todayJotTopic => 'Anota un tema para tu próxima llamada.';

  @override
  String get todayAddSomething =>
      'Añade algo que quieras recordar la próxima vez.';

  @override
  String get todayAFriend => 'Un amigo';

  @override
  String get todayRemove => 'Quitar';

  @override
  String get todayLimitReached => 'Puedes guardar hasta 8 temas en Hoy.';

  @override
  String get todayAddTopic => 'Añadir tema';

  @override
  String get todayEditTopic => 'Editar tema';

  @override
  String get todayTopicPrompt => '¿De qué quieres hablar la próxima vez?';

  @override
  String get todayForOptional => 'Con (opcional)';

  @override
  String get todayAnyone => 'Cualquiera';

  @override
  String get todaySave => 'Guardar';

  @override
  String get todayUpdate => 'Actualizar';

  @override
  String get todayFriendsToCall => 'Amigos para llamar';

  @override
  String get todaySeeAll => 'Ver todos';

  @override
  String get todayAddFriendEmpty =>
      'Añade un amigo para hacer tu primera llamada.';

  @override
  String get todayAllClear => 'Todo listo por hoy';

  @override
  String get todayQuestsRefresh => 'Los retos se renuevan a medianoche';

  @override
  String get todayWeeklyProgress => 'Progreso semanal';

  @override
  String get todayMonthlyChallenge => 'Reto mensual';

  @override
  String get todayMonthlyPrefix => 'Mensual';

  @override
  String get friendsTitle => 'Amigos';

  @override
  String get friendsEmptyAll => 'Aún no tienes amigos aquí';

  @override
  String get friendsEmptyFamily => 'Aún no hay familia aquí';

  @override
  String get friendsEmptySub => 'Invita a alguien a quien extrañes';

  @override
  String get friendsInviteCta => 'Invitar a un amigo';

  @override
  String get friendsTabAll => 'Todos';

  @override
  String get friendsTabClose => 'Cercanos';

  @override
  String get friendsTabFamily => 'Familia';

  @override
  String get friendsTabOnline => 'En línea';

  @override
  String get friendsConnError => 'Revisa tu conexión e inténtalo de nuevo.';

  @override
  String get friendsLoadError => 'No pudimos cargar tus amigos';

  @override
  String get settingsAccount => 'Cuenta';

  @override
  String get settingsLegal => 'Legal';

  @override
  String get settingsNotSet => 'Sin definir';

  @override
  String get settingsVisibleOnline => 'Visible en línea';

  @override
  String get settingsHidden => 'Oculto';

  @override
  String get settingsDiagnosticsSub =>
      'Se muestra sobre la pantalla de llamada. Desactivado por defecto.';

  @override
  String get settingsHelp => 'Ayuda y soporte';

  @override
  String get settingsDeleteAccount => 'Eliminar mi cuenta';

  @override
  String get settingsTerms => 'Términos del servicio';

  @override
  String get settingsPrivacyPolicy => 'Política de privacidad';

  @override
  String get settingsSignOut => 'Cerrar sesión';

  @override
  String get settingsVersion => 'Reachly 1.0.0 (MVP)';

  @override
  String get callNow => 'Llamar ahora';

  @override
  String get profileTitle => 'Perfil';

  @override
  String get profileLevel => 'Nivel';

  @override
  String get profileBronze => 'Bronce';

  @override
  String get profileEmberBalance => 'Saldo de Ember';

  @override
  String get profileRecentBadges => 'Insignias recientes';

  @override
  String get profileBadgesEmpty =>
      'Completa un reto para desbloquear tu primera insignia.';

  @override
  String get profileTotalCalls => 'Llamadas totales';

  @override
  String get profileStreak => 'Racha';

  @override
  String get profileFriends => 'Amigos';

  @override
  String get profileEditProfile => 'Editar perfil';

  @override
  String get profilePhotoName => 'Foto y nombre';

  @override
  String get profileSettings => 'Ajustes';

  @override
  String get profileSignOut => 'Cerrar sesión';

  @override
  String get profileConnError => 'Revisa tu conexión e inténtalo de nuevo.';

  @override
  String get profileFriend => 'Amigo';

  @override
  String get callsLoadError => 'No pudimos cargar las llamadas';

  @override
  String get callsTitle => 'Llamadas';

  @override
  String get callsVideo => 'Videollamada';

  @override
  String get callsVoice => 'Llamada de voz';

  @override
  String get callsRecent => 'Recientes';

  @override
  String get callsHistoryEmpty => 'Tu historial de llamadas aparecerá aquí.';

  @override
  String get rewardNothingToClaim => 'Nada que reclamar';

  @override
  String get rewardClaimHint => 'Completa un reto para ganar Ember y XP.';

  @override
  String get rewardBackToToday => 'Volver a Hoy';

  @override
  String get rewardBalance => 'Saldo';

  @override
  String get rewardNewBadge => '¡Nueva insignia desbloqueada! Toca para verla';

  @override
  String get rewardAwesome => '¡Genial! 🎉';

  @override
  String get rewardBonusApplied => 'Bono aplicado a la recompensa de hoy';

  @override
  String get rewardBonusEmber => 'Ember extra';

  @override
  String get onlineLoadError => 'No pudimos cargar quién está en línea';

  @override
  String get onlineConnHint => 'Revisa tu conexión y desliza para actualizar.';

  @override
  String get onlineNobody => 'No hay nadie más en línea ahora';

  @override
  String get onlineNobodySub =>
      'Las personas aparecen aquí mientras tienen Reachly abierto.';

  @override
  String get onlineAddFriendFirst => 'Primero añádelo como amigo para llamar.';

  @override
  String get onlineNow => 'En línea ahora';

  @override
  String get editProfileTitle => 'Editar perfil';

  @override
  String get editDisplayName => 'Nombre visible';

  @override
  String get editTapPhoto => 'Toca la foto para cambiarla';

  @override
  String get editTakePhoto => 'Tomar una foto';

  @override
  String get editChooseLibrary => 'Elegir de la galería';

  @override
  String get editRemovePhoto => 'Quitar foto';

  @override
  String get editSave => 'Guardar';

  @override
  String get editSaved => 'Guardado.';

  @override
  String get editNothingToSave => 'Aún no hay cambios que guardar.';

  @override
  String editPhotoTooLarge(int mb) {
    return 'La foto supera los $mb MB. Prueba con una más pequeña.';
  }

  @override
  String get editPhotoOpenFailed =>
      'No pudimos abrir tus fotos. Inténtalo de nuevo.';

  @override
  String get editPhotoReadFailed =>
      'No pudimos leer esa foto. Prueba con otra.';

  @override
  String get editNothingSaved => 'No se pudo guardar nada. Revisa tu conexión.';

  @override
  String get editNameSaveFailed =>
      'No se pudo guardar tu nombre. Inténtalo de nuevo.';

  @override
  String get editPhotoSaveFailed =>
      'No se pudo guardar tu foto. Inténtalo de nuevo.';

  @override
  String get blockedTitle => 'Cuentas bloqueadas';

  @override
  String get blockedEmpty => 'No hay cuentas bloqueadas';

  @override
  String get blockedUnblock => 'Desbloquear';

  @override
  String get blockedEmptyBody =>
      'Cualquiera que bloquees aparecerá aquí. No podrá llamarte.';

  @override
  String get blockedNote =>
      'Las llamadas de personas bloqueadas se rechazan antes de que suene tu teléfono y no se les avisa que las bloqueaste. Al desbloquear, pueden volver a contactarte.';

  @override
  String onlineActiveMinutes(int minutes) {
    return 'Activo hace $minutes min';
  }

  @override
  String get quest_daily_hello_title => 'Saludo diario';

  @override
  String get quest_daily_hello_desc =>
      'Haz una videollamada de 5 minutos con cualquier amigo';

  @override
  String get quest_daily_chat_title => 'Charla diaria';

  @override
  String get quest_daily_chat_desc =>
      'Ponte al día con un amigo 10 minutos por video';

  @override
  String get quest_morning_sunrise_title => 'Amanecer';

  @override
  String get quest_morning_sunrise_desc =>
      'Empieza el día con una llamada de 5 minutos entre 6 y 9';

  @override
  String get quest_night_wind_down_title => 'Bajar el ritmo';

  @override
  String get quest_night_wind_down_desc =>
      'Da las buenas noches con una llamada de 10 minutos después de las 9';

  @override
  String get quest_weekly_reconnect_title => 'Reconectar';

  @override
  String get quest_weekly_reconnect_desc =>
      'Llama 10 minutos a un amigo con el que no hablas hace 7 días o más';

  @override
  String get quest_weekly_icebreaker_title => 'Rompehielos';

  @override
  String get quest_weekly_icebreaker_desc =>
      'Haz tu primera llamada a un amigo nuevo (5 minutos)';

  @override
  String get quest_weekly_weekend_title => 'Aventura de fin de semana';

  @override
  String get quest_weekly_weekend_desc =>
      'Haz una videollamada de 20 minutos con un amigo cercano este fin de semana';

  @override
  String get quest_weekly_family_title => 'Tiempo en familia';

  @override
  String get quest_weekly_family_desc =>
      'Dedica 15 minutos a una llamada con un familiar';

  @override
  String get quest_monthly_bond_title => 'Construir vínculo';

  @override
  String get quest_monthly_bond_desc =>
      'Acumula 60 minutos de llamadas con el mismo amigo este mes';

  @override
  String get quest_monthly_network_title => 'Gente social';

  @override
  String get quest_monthly_network_desc =>
      'Completa 8 llamadas con amigos este mes';

  @override
  String get questMinUnit => 'min';

  @override
  String get questTargetAny => 'Cualquier amigo';

  @override
  String get questTargetClose => 'amigo cercano';

  @override
  String get questTargetNew => 'amigo nuevo';

  @override
  String get questTargetOld => 'amigo de 7+ días';

  @override
  String get questTargetFamily => 'familia';

  @override
  String quest_month_duration(int n) {
    return '$n min de llamadas este mes';
  }

  @override
  String quest_month_count(int n) {
    return '$n llamadas este mes';
  }

  @override
  String get deleteHeader => 'Eliminar cuenta';

  @override
  String get deleteCannotUndo => 'Esto no se puede deshacer';

  @override
  String get deleteBody =>
      'Eliminar tu cuenta borra para siempre todo lo que Reachly sabe de ti. Tus amigos dejarán de verte en su lista.';

  @override
  String get deleteWhatGetsDeleted => 'Qué se elimina';

  @override
  String get deleteUnderstand =>
      'Entiendo que mi cuenta, historial y recompensas se eliminarán de forma permanente.';

  @override
  String get deleteBusy => 'Eliminando…';

  @override
  String get deleteKeep => 'Mantener mi cuenta';

  @override
  String get deleteItemBadges => 'Insignias y Ember';

  @override
  String get deleteItemHistory => 'Historial de llamadas';

  @override
  String get deleteItemFriends => 'Amigos y vínculos';

  @override
  String get availBody =>
      '¿Cuándo sueles estar libre para hablar? Tus amigos lo ven junto a tu nombre.';

  @override
  String get availEmpty =>
      'No has elegido nada. Tus amigos solo verán si estás en línea.';

  @override
  String get achievementsTitle => 'Logros';

  @override
  String get achievementsLoadError => 'No pudimos cargar las insignias';

  @override
  String get achievementsHiddenBadge => 'Insignia oculta';

  @override
  String get badgeHowToEarn => 'Cómo conseguirlo';

  @override
  String get badgeProgress => 'Progreso';

  @override
  String get badgeReward => 'Recompensa';

  @override
  String get badgeLocked => 'Bloqueado';

  @override
  String get badgeNotFound => 'Insignia no encontrada';

  @override
  String get badgeUnavailable => 'Esta insignia ya no está disponible.';

  @override
  String get badgeLuminescent => 'Luminiscente';

  @override
  String get catAll => 'Todos';

  @override
  String get catStreak => 'Racha';

  @override
  String get catDeep => 'Profundidad';

  @override
  String get catBond => 'Vínculo';

  @override
  String get catSocial => 'Social';

  @override
  String get badge_first_call_title => 'Primera luz';

  @override
  String get badge_first_call_desc => 'Haz tu primera videollamada';

  @override
  String get badge_streak_3_title => 'Calentamiento';

  @override
  String get badge_streak_3_desc => 'Completa retos diarios 3 días seguidos';

  @override
  String get badge_streak_7_title => 'Llama de 7 días';

  @override
  String get badge_streak_7_desc => 'Completa retos diarios 7 días seguidos';

  @override
  String get badge_streak_14_title => 'Fuego de dos semanas';

  @override
  String get badge_streak_14_desc => 'Completa retos diarios 14 días seguidos';

  @override
  String get badge_streak_30_title => 'Ember del mes';

  @override
  String get badge_streak_30_desc => 'Completa retos diarios 30 días seguidos';

  @override
  String get badge_streak_60_title => 'Antorcha de dos meses';

  @override
  String get badge_streak_60_desc => 'Completa retos diarios 60 días seguidos';

  @override
  String get badge_streak_100_title => 'Vínculo de cien días';

  @override
  String get badge_streak_100_desc =>
      'Completa retos diarios 100 días seguidos';

  @override
  String get badge_deep_1h_title => 'Hablando en serio';

  @override
  String get badge_deep_1h_desc => 'Acumula 1 hora de conversaciones reales';

  @override
  String get badge_deep_10h_title => 'Conversador profundo';

  @override
  String get badge_deep_10h_desc => 'Acumula 10 horas de conversaciones reales';

  @override
  String get badge_deep_50h_title => 'Maratón de charla';

  @override
  String get badge_deep_50h_desc => 'Acumula 50 horas de conversaciones reales';

  @override
  String get badge_deep_100h_title => 'Club de las 100 horas';

  @override
  String get badge_deep_100h_desc =>
      'Acumula 100 horas de conversaciones reales';

  @override
  String get badge_deep_500h_title => 'Voz de toda la vida';

  @override
  String get badge_deep_500h_desc =>
      'Acumula 500 horas de conversaciones reales';

  @override
  String get badge_bond_10_title => 'Cada vez más cerca';

  @override
  String get badge_bond_10_desc => 'Completa 10 llamadas con el mismo amigo';

  @override
  String get badge_bond_50_title => 'Incondicional';

  @override
  String get badge_bond_50_desc => 'Completa 50 llamadas con el mismo amigo';

  @override
  String get badge_bond_100_title => 'Vínculo de alma';

  @override
  String get badge_bond_100_desc => 'Completa 100 llamadas con el mismo amigo';

  @override
  String get badge_connector_5_title => 'Primer paso social';

  @override
  String get badge_connector_5_desc => 'Llama a 5 amigos distintos';

  @override
  String get badge_connector_10_title => 'Gente social';

  @override
  String get badge_connector_10_desc => 'Llama a 10 amigos distintos';

  @override
  String get badge_connector_25_title => 'Mariposa social';

  @override
  String get badge_connector_25_desc => 'Llama a 25 amigos distintos';

  @override
  String get badge_connector_50_title => 'Conector';

  @override
  String get badge_connector_50_desc => 'Llama a 50 amigos distintos';

  @override
  String get badge_early_bird_title => 'Madrugador';

  @override
  String get badge_early_bird_desc =>
      'Haz una llamada que empiece antes de las 7';

  @override
  String get badge_night_owl_title => 'Noctámbulo';

  @override
  String get badge_night_owl_desc =>
      'Haz una llamada que empiece a las 11 o después';

  @override
  String get badge_lucky_7_title => 'Sábados de suerte';

  @override
  String get badge_lucky_7_desc =>
      'Llama al mismo amigo cada sábado durante 7 semanas seguidas';

  @override
  String achievementsUnlocked(int n, int total) {
    return '$n/$total desbloqueadas';
  }

  @override
  String badgeGlowGoal(int goal) {
    return 'Llega a $goal para que esta insignia brille.';
  }

  @override
  String get supportQuestsTitle => 'Cómo funcionan los retos';

  @override
  String get supportQuestsSub =>
      'Por qué una llamada cuenta y por qué a veces no';

  @override
  String get supportQuestsBody =>
      'Una llamada cuenta para un reto cuando ambas personas han estado al menos el tiempo requerido y en el tipo de llamada requerido. Las llamadas más cortas siguen en tu historial, pero no avanzan el reto. Cada amigo cuenta una vez al día.';

  @override
  String get supportSafetyTitle => 'Seguridad y denuncias';

  @override
  String get supportSafetySub =>
      'Bloquea, denuncia o sal de una llamada incómoda';

  @override
  String get supportSafetyBody =>
      'Puedes salir de cualquier llamada tocando el botón rojo. Para bloquear o denunciar a alguien, mantén pulsado su nombre en tu lista de amigos y elige la opción. Las personas bloqueadas no pueden llamarte y desaparecen de tu lista al instante.';

  @override
  String get supportPrivacyTitle => 'Privacidad y datos';

  @override
  String get supportPrivacySub =>
      'Qué guarda Reachly en tu dispositivo y qué nunca ve';

  @override
  String get supportBadgesTitle => 'Insignias y Ember';

  @override
  String get supportBadgesSub =>
      'Cómo desbloquear insignias y para qué sirve Ember';

  @override
  String get supportBadgesBody =>
      'Las insignias se desbloquean solas a medida que crecen tus totales: llamadas totales, rachas y cuántos amigos distintos has llamado. Ember es la puntuación que ganas con esas mismas actividades. Abre la pestaña Logros para ver a cuál estás más cerca.';

  @override
  String get supportCommon => 'Preguntas frecuentes';

  @override
  String get supportStillStuck => '¿Sigues con problemas?';

  @override
  String get supportEmailUs => 'Escríbenos';

  @override
  String get supportEmailBody =>
      'Leemos todos los mensajes y solemos responder en dos días hábiles. Incluye el modelo de tu dispositivo y la versión de la app para ayudarte más rápido.';

  @override
  String get catMoments => 'Momentos';

  @override
  String get questsTitle => 'Retos';

  @override
  String get questsToday => 'Hoy';

  @override
  String get questsThisWeek => 'Esta semana';

  @override
  String get questsMonthlyChallenge => 'Reto mensual';

  @override
  String get questsNoMonthly => 'Aún no hay reto mensual.';

  @override
  String get inviteTitle => 'Añadir un amigo';

  @override
  String get inviteAdded => 'Añadido: ya está en tu lista de amigos';

  @override
  String get inviteCodeCopied => 'Código copiado';

  @override
  String get inviteCopied => 'Copiado';

  @override
  String get inviteCopyCode => 'Copiar código';

  @override
  String get inviteCopyLink => 'Copiar enlace de invitación';

  @override
  String get inviteLinkCopied => 'Enlace copiado';

  @override
  String get inviteAddFailed => 'No pudimos añadirlo. Inténtalo de nuevo.';

  @override
  String inviteCodeLength(int n) {
    return 'Los códigos de invitación tienen $n caracteres';
  }

  @override
  String get inviteShareBody =>
      'Comparte tu código. Cuando te añada, aparecerán en la lista de amigos del otro.';

  @override
  String get invitePrivacyNote =>
      'Tu código solo muestra el nombre que elegiste. Nunca expone tu correo ni tu teléfono.';

  @override
  String get inviteSignInAgain => 'Vuelve a iniciar sesión para añadir amigos';

  @override
  String get inviteBadCode => 'Ese código no parece correcto';

  @override
  String get inviteOwnCode => 'Ese es tu propio código';

  @override
  String get inviteNoMatch => 'Nadie tiene ese código';

  @override
  String get inviteOrAddByCode => 'O añade por código';

  @override
  String get summaryNoResult =>
      'No pudimos calcular los resultados de esta llamada.';

  @override
  String get summaryAlmost => '¡Casi!';

  @override
  String get summaryCallEnded => 'Llamada terminada';

  @override
  String get summaryDone => 'Listo';

  @override
  String get summaryDuration => 'Duración';

  @override
  String get summaryGreatConnection => 'Buena conexión';

  @override
  String get summaryNoCall => 'No hay llamada para revisar';

  @override
  String get summaryQuestCheck => 'Revisión del reto';

  @override
  String get summaryQuestCompleted => '¡Reto completado!';

  @override
  String get friendLoadError => 'No pudimos cargar este amigo';

  @override
  String get friendBondProgress => 'Progreso del vínculo';

  @override
  String get friendCallsTogether => 'Llamadas juntos';

  @override
  String get friendInvite => 'Invitar a Reachly';

  @override
  String get friendLastCall => 'Última llamada';

  @override
  String get friendMaxLevel => 'Nivel máximo';

  @override
  String get friendNoCalls =>
      'Aún no hay llamadas. Sé quien dé el primer paso.';

  @override
  String get friendRecentCalls => 'Llamadas recientes';

  @override
  String get friendReport => 'Denunciar';

  @override
  String get unlockHeader => 'LOGRO DESBLOQUEADO';

  @override
  String get unlockNoBadges => 'Aún no hay insignias';

  @override
  String get unlockEmptyHint => 'Completa tu primer reto para desbloquear una.';

  @override
  String get unlockRewardEarned => 'Recompensa obtenida';

  @override
  String get reportTitle => 'Denunciar';

  @override
  String get reportAlsoBlock => 'Bloquear también a esta persona';

  @override
  String get reportAnonymousNote =>
      'Las denuncias son anónimas. Nunca le decimos a la otra persona quién la denunció.';

  @override
  String get reportSubmit => 'Enviar denuncia';

  @override
  String get reportSubmitting => 'Enviando…';

  @override
  String get reportThanks => 'Gracias por contárnoslo';

  @override
  String get reportBlockedNote =>
      'La persona ha sido bloqueada. Ya no puede llamarte y no se le avisa que la bloqueaste.';

  @override
  String get reportWillNotCall => 'No podrá llamarte';

  @override
  String get summaryWorking => 'Calculando tus resultados…';

  @override
  String get summaryUnavailable =>
      'El resumen de tu última llamada ya no está disponible.';

  @override
  String get summaryWith => 'Con';

  @override
  String get summaryType => 'Tipo';

  @override
  String get summaryBothStayed => 'Ambos se quedaron';

  @override
  String get summaryShaky => 'Conexión inestable';

  @override
  String get pvCollect => 'Qué recopilamos';

  @override
  String get pvNever => 'Lo que nunca hacemos';

  @override
  String get pvWhoHelps => 'Quién nos ayuda a operar Reachly';

  @override
  String get pvControls => 'Tus controles';

  @override
  String get pvFullDocs => 'Los documentos completos';

  @override
  String get pvAccount => 'Cuenta';

  @override
  String get pvAccountBody =>
      'Un ID de usuario de Apple, más el nombre visible y el correo que decidas compartir al iniciar sesión.';

  @override
  String get pvProfile => 'Perfil';

  @override
  String get pvProfileBody =>
      'Tu nombre visible, tu foto si añades una, y tu código de invitación.';

  @override
  String get pvCalls => 'Llamadas';

  @override
  String get pvCallsBody =>
      'A quién llamaste, cuándo, cuánto duró y si fue voz o video: se guarda como datos de la llamada, nunca el contenido.';

  @override
  String get pvProgress => 'Progreso';

  @override
  String get pvProgressBody =>
      'Rachas, totales de llamadas, minutos, insignias, Ember y XP.';

  @override
  String get pvOnDevice => 'En tu dispositivo';

  @override
  String get pvOnDeviceBody =>
      'Tu confirmación de edad, los ajustes de notificaciones y la foto que elegiste se guardan localmente.';

  @override
  String get pvNoRecording => 'Sin grabaciones';

  @override
  String get pvNoRecordingBody =>
      'Reachly no puede grabar tus llamadas y el audio o video nunca se almacena.';

  @override
  String get pvNoContact => 'Sin subir contactos';

  @override
  String get pvNoContactBody =>
      'Tu agenda se queda en tu dispositivo. Reachly nunca la pide.';

  @override
  String get pvNoLocation => 'Sin ubicación';

  @override
  String get pvNoLocationBody => 'No recopilamos dónde estás.';

  @override
  String get pvNoTracking => 'Sin rastreo';

  @override
  String get pvNoTrackingBody =>
      'No te seguimos en otras apps o sitios web y no usamos tus datos para publicidad.';

  @override
  String get pvNoSelling => 'Sin vender datos';

  @override
  String get pvNoSellingBody =>
      'Tu información personal nunca se vende ni se comparte para el marketing de terceros.';

  @override
  String get pvApple => 'Apple';

  @override
  String get pvAppleBody => 'Te permite iniciar sesión con tu Apple ID.';

  @override
  String get pvFirebase => 'Google Firebase';

  @override
  String get pvFirebaseBody =>
      'Guarda tu cuenta, los datos de llamadas y tu progreso (servidores en Estados Unidos).';

  @override
  String get pvAgora => 'Agora';

  @override
  String get pvAgoraBody =>
      'Lleva el audio y el video en vivo de tus llamadas, así que maneja tu dirección IP y los identificadores de la llamada.';

  @override
  String get pvCloudinary => 'Cloudinary';

  @override
  String get pvCloudinaryBody => 'Guarda la foto de perfil que subes.';

  @override
  String get pvExport => 'Exportar';

  @override
  String get pvExportBody =>
      'Pídenos una copia de tu historial de llamadas y estadísticas cuando quieras.';

  @override
  String get pvDelete => 'Eliminar';

  @override
  String get pvDeleteBody =>
      'Eliminar tu cuenta borra tu perfil, historial, conexiones y recompensas.';

  @override
  String get pvReadPrivacy => 'Leer la Política de privacidad';

  @override
  String get pvReadTerms => 'Leer los Términos del servicio';

  @override
  String get pvAgeReq => 'Requisito de edad';

  @override
  String get pvAgeReqBody =>
      'Reachly es para personas de 13 años o más. No recopilamos datos de menores de 13 a sabiendas.';

  @override
  String get pvDeleteAccountTitle => 'Eliminar tu cuenta';

  @override
  String get pvDeleteAccountBody =>
      'Puedes eliminar tu cuenta y todo lo que Reachly sabe de ti cuando quieras. Esto no se puede deshacer.';

  @override
  String get pvDeleteCta => 'Eliminar mi cuenta →';

  @override
  String pvSummaryNote(String v, String date) {
    return 'Esta página es el resumen. La versión actual es v$v, vigente desde $date.';
  }

  @override
  String pvAgreedNote(String agreed, String current) {
    return 'Aceptaste la v$agreed. La versión actual es v$current: te pediremos aceptarla la próxima vez que inicies sesión.';
  }

  @override
  String get pvTitle => 'Privacidad y datos';

  @override
  String get judgeBothStayed => 'Ambos se quedaron';

  @override
  String get judgeCallConnected => 'Llamada conectada';

  @override
  String get judgeCameraOn => 'Cámara activa';

  @override
  String get judgeConnectionQuality => 'Calidad de conexión';

  @override
  String get judgeDailyLimit => 'Límite diario';

  @override
  String get judgeRightPerson => 'Persona correcta';

  @override
  String get judgeTimeAccumulated => 'Tiempo acumulado';

  @override
  String get judgeLongEnough => 'Duración suficiente';

  @override
  String get judgeUnstable => 'Conexión demasiado inestable para contar';

  @override
  String get slotMornings => '6:00 – 12:00';

  @override
  String get slotAfternoons => '12:00 – 17:00';

  @override
  String get slotEvenings => '17:00 – 22:00';

  @override
  String get slotWeekends => 'Todo el día, sábado y domingo';

  @override
  String get setupNewCall => 'Nueva llamada';

  @override
  String get setupFaceToFace => 'Cara a cara';

  @override
  String get summaryViewReward => 'Ver recompensa 🎉';

  @override
  String get friendMaybeRemoved => 'Puede que te haya eliminado.';

  @override
  String get friendStartCall => 'Hacer una llamada';

  @override
  String get privacyShowMe => 'Mostrarme a los demás';

  @override
  String get privacyYourProfile => 'Tu perfil';

  @override
  String get authWeakPassword => 'Usa al menos 6 caracteres en tu contraseña.';

  @override
  String get authEmailTaken => 'Ese correo ya está registrado.';

  @override
  String get authAlreadyHasAccount =>
      'Ese correo ya tiene una cuenta. Mejor inicia sesión.';

  @override
  String get authInvalidEmail => 'Eso no parece un correo.';

  @override
  String get authBadCredential => 'El correo o la contraseña no son correctos.';

  @override
  String get authDisabled => 'Esta cuenta ha sido desactivada.';

  @override
  String get authTooMany =>
      'Demasiados intentos. Espera un momento e inténtalo de nuevo.';

  @override
  String get authNetwork => 'Sin conexión. Revisa tu red e inténtalo de nuevo.';

  @override
  String get authNotEnabled =>
      'El inicio de sesión con correo no está activado en este proyecto.';

  @override
  String get authGeneric =>
      'No pudimos iniciar sesión ahora. Inténtalo de nuevo.';

  @override
  String profileXpToLevel(int xp, int need, int level) {
    return '$xp / $need XP para el nivel $level';
  }

  @override
  String profileStreakDays(int n) {
    return '$n días';
  }

  @override
  String get profileEmberUnit => 'Ember';

  @override
  String get notifChannelName => 'Recordatorios diarios';

  @override
  String get notifChannelDesc =>
      'Avisos suaves para llamar a quienes te importan.';

  @override
  String get notifQuestTitle => 'La misión de hoy';

  @override
  String get notifQuestBody =>
      'Tu misión diaria está lista: basta una llamada.';

  @override
  String get notifNudgeTitle => 'Alguien está libre ahora';

  @override
  String get notifNudgeBody => 'Una llamada corta mantiene la racha.';

  @override
  String notifQuestBodyNamed(String title) {
    return '$title: basta una llamada.';
  }

  @override
  String get commonTryAgain => 'Vuelve a intentarlo en un momento.';

  @override
  String get callMute => 'Silencio';

  @override
  String get callUnmute => 'Sonido';

  @override
  String get callSpeaker => 'Altavoz';

  @override
  String get callEarpiece => 'Auricular';

  @override
  String get callFlip => 'Girar';

  @override
  String get callEnd => 'Colgar';

  @override
  String get callRingAccept => 'Aceptar';

  @override
  String get callRingDecline => 'Rechazar';

  @override
  String get callEndedTitle => 'Llamada finalizada';

  @override
  String get callEndedUnavailable => 'Esta llamada ya no está disponible.';

  @override
  String get callEndedReturning => 'Volviendo a tu día.';

  @override
  String get callEndedNotActive => 'Esta llamada ya no está activa.';

  @override
  String callQuestLine(String media, String quest) {
    return '$media · misión «$quest»';
  }

  @override
  String get setupVideo => 'Video';

  @override
  String get setupVoice => 'Voz';

  @override
  String get setupAudioOnly => 'Solo audio';

  @override
  String get setupNoOneTitle => 'Aún no hay nadie a quien llamar';

  @override
  String get setupNoOneBody =>
      'Agrega primero a un amigo y luego inicia la llamada.';

  @override
  String get friendGoneTitle => 'Este amigo ya no está aquí';

  @override
  String get notFoundTitle => 'Esta página se fue a caminar';

  @override
  String get notFoundBody =>
      'El enlace que seguiste no forma parte de Reachly.';

  @override
  String get badgeUnlocked => 'Desbloqueado';

  @override
  String get commonCancel => 'Cancelar';

  @override
  String get callConnecting => 'Conectando…';

  @override
  String get callCalling => 'Llamando…';

  @override
  String get callServerUnreachable =>
      'No se pudo contactar al servidor de llamadas. Revisa tu conexión e inténtalo de nuevo.';

  @override
  String get callConnectionFailed => 'Falló la conexión: revisa tu red';

  @override
  String get callQuestReached => 'Misión cumplida: sigue hablando';

  @override
  String get callWaitingVideo => 'Esperando el video';

  @override
  String get callVideoUnavailable =>
      'Las videollamadas no están disponibles en este dispositivo';

  @override
  String get callStartingVideo => 'Iniciando videollamada';

  @override
  String get callStartingVoice => 'Iniciando llamada de voz';

  @override
  String get callIncomingVideo => 'Videollamada entrante';

  @override
  String get callIncomingVoice => 'Llamada de voz entrante';

  @override
  String get callDeclinedTitle => 'Rechazada';

  @override
  String callDeclinedBody(String name) {
    return '$name no puede hablar ahora.';
  }

  @override
  String get callEndedByPeer => 'La llamada terminó.';

  @override
  String get callEndedOver => 'La llamada ya pasó.';

  @override
  String setupCallFriend(String name) {
    return 'Llamar a $name';
  }

  @override
  String get setupSignInAgain => 'Vuelve a iniciar sesión para llamar.';

  @override
  String setupCompleteQuest(int minutes) {
    return 'Haz una llamada de $minutes min para ganar ';
  }

  @override
  String get friendMaxBond => 'Han construido el vínculo más fuerte.';

  @override
  String get friendToday => 'Hoy';

  @override
  String get friendYesterday => 'Ayer';

  @override
  String callMinToGo(int n) {
    return '$n min restantes';
  }

  @override
  String get callNoAnswerTitle => 'Sin respuesta';

  @override
  String callNoAnswerBody(String name) {
    return '$name no contestó.';
  }

  @override
  String get setupLoadErrorTitle => 'No se pudo abrir la llamada';

  @override
  String get setupNoPeer => 'Ese amigo aún no está disponible.';

  @override
  String setupBusy(String name) {
    return '$name está en otra llamada.';
  }

  @override
  String get setupStartFailed =>
      'No se pudo iniciar la llamada. Revisa tu conexión e inténtalo de nuevo.';

  @override
  String get setupChooseHow => 'Elige cómo quieres conectar';

  @override
  String setupOffline(String name) {
    return '$name está desconectado: verá una llamada perdida.';
  }

  @override
  String get badgeHiddenHint =>
      'Esta es una insignia oculta. Sigue llamando y puede que la desbloquees sin avisar.';

  @override
  String get badgeLuminescentDoubled =>
      'Has duplicado esta insignia: ahora brilla.';

  @override
  String friendNextBond(int n) {
    return '$n llamadas más para el siguiente nivel de vínculo.';
  }

  @override
  String get pvVisibleBody =>
      'Tu nombre y tu foto aparecen en la lista en línea, así que otros usuarios de Reachly ven que estás por aquí.';

  @override
  String get pvHiddenBody =>
      'Estás oculto en la lista en línea. Nadie puede verte ahí.';

  @override
  String pvAgreedSummaryDated(String agreed, String date) {
    return 'Aceptaste la v$agreed el $date. Esta página es el resumen: los enlaces de abajo son el texto completo.';
  }

  @override
  String pvAgreedSummaryPlain(String agreed) {
    return 'Aceptaste la v$agreed. Esta página es el resumen: los enlaces de abajo son el texto completo.';
  }

  @override
  String get reportNoted => 'Tu reporte ha quedado registrado.';

  @override
  String get reportWhatHappened => '¿Qué pasó?';

  @override
  String reportWhatHappenedWith(String name) {
    return '¿Qué pasó con $name?';
  }

  @override
  String get editNameEmpty => 'Tu nombre no puede estar vacío.';

  @override
  String get editNameHint => 'Tu nombre';

  @override
  String get editNameCaption =>
      'Este es el nombre que tus amigos ven en su lista.';

  @override
  String get inviteYourCode => 'Tu código de invitación';

  @override
  String get inviteAdd => 'Agregar';

  @override
  String get availNoneHint =>
      'No has seleccionado nada. Tus amigos solo verán cuándo hablaste por última vez, pero pueden llamarte igual.';

  @override
  String availSetHint(String slots) {
    return 'Tus amigos ven «Normalmente $slots» junto a tu nombre, o «Disponible ahora» cuando estás dentro de uno de esos tramos.';
  }

  @override
  String timeDaysAgo(int n) {
    return 'hace $n d';
  }

  @override
  String get slotNameMornings => 'Mañanas';

  @override
  String get slotNameAfternoons => 'Tardes';

  @override
  String get slotNameEvenings => 'Noches';

  @override
  String get slotNameLateNights => 'Madrugada';

  @override
  String get slotNameWeekends => 'Fines de semana';

  @override
  String get slotLateNights => '22:00 – 2:00';

  @override
  String get statusAvailableNow => 'Disponible ahora';

  @override
  String statusUsually(String slots) {
    return 'Normalmente $slots';
  }

  @override
  String get statusNoCalls => 'Aún sin llamadas';

  @override
  String statusLastSeen(String when) {
    return 'Visto $when';
  }

  @override
  String timeMinutesAgo(int n) {
    return 'hace $n min';
  }

  @override
  String timeHoursAgo(int n) {
    return 'hace $n h';
  }

  @override
  String get bondAcquaintance => 'Conocido';

  @override
  String get bondFriend => 'Amigo';

  @override
  String get bondCloseFriend => 'Amigo cercano';

  @override
  String get bondBestFriend => 'Mejor amigo';

  @override
  String get bondSoulBond => 'Vínculo de alma';

  @override
  String timeWeeksAgo(int n) {
    return 'hace $n sem.';
  }

  @override
  String get todayTopicHint => 'p. ej. Pregunta cómo le fue con la mudanza';

  @override
  String blockedUnblocked(String name) {
    return '$name ya no está bloqueado';
  }

  @override
  String get wcTitle => 'Reto de la semana';

  @override
  String get wcClaimCta => 'Reclamar bono';

  @override
  String get wcClaimed => 'Bono reclamado';

  @override
  String wcDaysLeft(int n) {
    return 'Quedan $n días';
  }

  @override
  String get wcThemeReconnect => 'Reconectar';

  @override
  String get wcThemeDeepTalk => 'Hablar en serio';

  @override
  String get wcThemeFamily => 'La llamada de casa';

  @override
  String get wcThemeNewPeople => 'Gente nueva';

  @override
  String get shopTitle => 'Tienda del espacio';

  @override
  String get shopSlotTheme => 'Temas';

  @override
  String get shopSlotCallFrame => 'Marcos de llamada';

  @override
  String get shopSlotAvatarFrame => 'Marcos de perfil';

  @override
  String get shopSlotNameColor => 'Colores de nombre';

  @override
  String get shopBuy => 'Comprar';

  @override
  String get shopOwned => 'En tu colección';

  @override
  String get shopEquip => 'Usar';

  @override
  String get shopEquipped => 'En uso';

  @override
  String shopLevelLocked(int n) {
    return 'Se abre en el nivel $n';
  }

  @override
  String shopShortfall(int n) {
    return 'Faltan $n';
  }

  @override
  String get shopPurchased => 'Comprado';

  @override
  String get shopEmpty => 'Aún no hay nada en la tienda.';

  @override
  String get shopItemThemeMorningMist => 'Bruma matinal';

  @override
  String get shopItemThemeNightSail => 'Navegación nocturna';

  @override
  String get shopItemThemeWarmWood => 'Madera cálida';

  @override
  String get shopItemThemeSnowfield => 'Campo nevado';

  @override
  String get shopItemFrameEmber => 'Marco de brasa';

  @override
  String get shopItemFrameTide => 'Marco de marea';

  @override
  String get shopItemFrameMoss => 'Marco de musgo';

  @override
  String get shopItemFrameGold => 'Marco dorado';

  @override
  String get shopItemAvatarRing => 'Anillo simple';

  @override
  String get shopItemAvatarGlow => 'Anillo de luz';

  @override
  String get shopItemAvatarHalo => 'Anillo de halo';

  @override
  String get shopItemNameColorPack => 'Colores de nombre';

  @override
  String get appointCta => 'Agendar una llamada';

  @override
  String appointCreated(String time) {
    return 'Acordado para $time';
  }

  @override
  String get appointErrSoon => 'Elige una hora con 30 minutos de margen';

  @override
  String get appointErrFar => 'Falta más de 30 días';

  @override
  String get appointErrMany => 'Ya tienes 3 llamadas pendientes';

  @override
  String get appointErrSameDay => 'Ese día ya tienen una llamada';

  @override
  String get appointUpcoming => 'Próxima llamada';

  @override
  String get appointPending => 'Esperando su respuesta';

  @override
  String appointNotifTitle(String name) {
    return 'Llamada con $name';
  }

  @override
  String get appointNotifHour => 'En una hora';

  @override
  String get appointNotifTen => 'En 10 minutos';

  @override
  String get appointNotifNow => 'Ya puedes empezar';

  @override
  String get mFirstCall => 'Primera llamada';

  @override
  String get mCalls10 => 'Diez llamadas';

  @override
  String get mCalls50 => 'Cincuenta llamadas';

  @override
  String get mCalls100 => 'Cien llamadas';

  @override
  String get mHours10 => 'Diez horas';

  @override
  String get mHours50 => 'Cincuenta horas';

  @override
  String get mWeeks4 => 'Cuatro semanas seguidas';

  @override
  String get mWeeks12 => 'Doce semanas seguidas';

  @override
  String get mAnniversary => 'Un año';

  @override
  String get mSoulBond => 'Vínculo de alma';

  @override
  String get bondMilestones => 'Hitos';

  @override
  String bondMilestonesCount(int done) {
    return '$done/10 desbloqueados';
  }

  @override
  String get peopleSearchHint => 'Buscar personas';

  @override
  String peopleOnlineCount(int count) {
    return '$count en línea';
  }

  @override
  String get actionMessage => 'Mensaje';

  @override
  String get actionCall => 'Llamar';

  @override
  String get actionSeeAll => 'Ver todo';

  @override
  String inboxNewMessages(int count) {
    return '$count mensajes nuevos';
  }

  @override
  String get chatInputHint => 'Escribe un mensaje…';

  @override
  String get chatDateToday => 'Hoy';

  @override
  String get chatEmptyTitle => 'Aún no hay mensajes';

  @override
  String get chatEmptySub => 'Saluda: un mensaje corto basta';

  @override
  String get chatNotSent => 'No enviado';

  @override
  String get chatRetry => 'Reintentar';

  @override
  String get statBond => 'Vínculo';

  @override
  String get statDays => 'Días';

  @override
  String get friendFreeNow => 'Libre ahora';

  @override
  String get chatImageLabel => 'Foto';

  @override
  String get chatClear => 'Borrar chat';

  @override
  String get todayMainQuestLabel => 'Misión de hoy';

  @override
  String todayProgressMinutes(int done, int total) {
    return '$done / $total min';
  }

  @override
  String get identitySetupTitle => 'Una última cosa';

  @override
  String get identitySetupBody =>
      'Elige tu género: lo usamos para crear tu ID de Reachly. No se puede cambiar después.';

  @override
  String get identityFemale => 'Mujer';

  @override
  String get identityMale => 'Hombre';

  @override
  String get identityYourId => 'Tu ID';

  @override
  String identityCreated(String id) {
    return 'Tu ID es $id';
  }
}
