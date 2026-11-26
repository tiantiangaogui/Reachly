/// Reachly 的法律文本：用户协议（Terms of Service）与隐私政策（Privacy Policy）。
///
/// ## 为什么是 Dart 常量，而不是 `assets/config/*.json`
///
/// `assets/config/` 放的是**可运营的游戏数据**（任务、成就）—— 改一份 JSON
/// 就能上新内容，不用重新发版。法律文本的性质正好相反：
///
/// 1. 它必须与 [kLegalVersion] **严格同步**。版本号写在代码里、正文放在资源里，
///    两者之间就多出一条能漂移的缝：改了正文忘改版本号，等于对外声称
///    「条款没变」却悄悄改了条款。放在同一个文件里，改动天然成对。
/// 2. 它不需要运营期修改。真要改条款，本来就该走一次发版，
///    并重新取得用户同意（登录页据此判断）。
/// 3. 少一次异步读取：法律页打开即渲染，不会先闪一下加载态。
///
/// ## 版本与「重新取得同意」
///
/// [kLegalVersion] 是「用户同意的是哪一版」的唯一判据，存在本地
/// `reachly.terms_version`。改动**任何实质内容**（收集范围、数据用途、
/// 第三方服务、用户权利）都必须递增它 —— 递增后老用户的已接受版本与新版本
/// 不再相等，下次登录会被重新要求勾选。
///
/// ## 一个必须守住的纪律
///
/// **这里的每一句话都要能在代码里找到对应实现。** 写「我们不会记录通话」
/// 是因为工程里确实没有录制能力；写「我们收集通话时长」是因为
/// `call_records` 里确实有 `durationSec`。
/// 声称一类数据「不收集」而代码里其实在收，是有实质法律风险的，不是文案问题。
///
/// ## 注记放注释里，**不放正文里**
///
/// 每条关键声明旁边都有一条 `// [实现] ...` 注释指向对应代码位置，
/// 便于日后有人改了数据流时顺手核对（`grep '[实现]'` 照样能查）。
///
/// ⚠️ 这些注记**必须是注释**，不能混进字符串。曾经它们直接写在正文末尾，
/// 于是用户读到的隐私政策里长这样：
///
///     ... when you sign in with Apple. [实现] `FirebaseAuth` / `users/{uid}`
///
/// 面向美国用户的正文里出现中文内部注记，既像没写完，也泄漏实现细节；
/// 导出成 App Store 提交用的文件后更明显。用户报了之后改成注释。
library;

/// 当前生效的法律文本版本号。
///
/// 递增规则见库注释。格式用 `主版本.次版本`：措辞澄清走次版本，
/// 数据实践变化走主版本。
const String kLegalVersion = '1.0';

/// 本版生效日期（展示用）。
const String kLegalEffectiveDate = 'September 22, 2026';

/// 用户能就条款与隐私提问的地址。
///
/// 与 `features/settings/support_page.dart` 里展示的是同一个地址 ——
/// 两处必须一致，否则用户按协议上的邮箱写信会石沉大海。
const String kLegalContactEmail = 'support@reachly.app';

/// 协议主体名称。
const String kLegalEntityName = 'Reachly';

// ─────────────────────────────────────────────────────────────
// 模型
// ─────────────────────────────────────────────────────────────

/// 一个内容块：要么一段正文，要么一组项目符号。
///
/// 刻意只留这两种形态 —— 法律文本用不上更复杂的排版，而每一个多出来的
/// 形态都是一处后续要维护的渲染分支。
class LegalBlock {
  const LegalBlock.paragraph(this.text) : bullets = const <String>[];

  const LegalBlock.bullets(this.bullets) : text = '';

  final String text;
  final List<String> bullets;

  bool get isBullets => bullets.isNotEmpty;
}

/// 一章（带小标题）。
class LegalSection {
  const LegalSection({required this.heading, required this.blocks});

  final String heading;
  final List<LegalBlock> blocks;
}

/// 一份完整的法律文本。
class LegalDocument {
  const LegalDocument({
    required this.id,
    required this.title,
    required this.summary,
    required this.sections,
  });

  final String id;
  final String title;

  /// 开头的「一句话摘要」。法律文本的第一屏如果全是术语，用户实际什么也没读到；
  /// 摘要是唯一会被真正读完的部分，所以它必须自己站得住。
  final String summary;

  final List<LegalSection> sections;
}

// ─────────────────────────────────────────────────────────────
// 用户协议
// ─────────────────────────────────────────────────────────────

const LegalDocument kTermsOfService = LegalDocument(
  id: 'terms',
  title: 'Terms of Service',
  summary: 'Reachly helps you actually call the people you keep meaning to '
      'call, and adds goals and rewards around it. This page is the agreement '
      'between you and us about using it.',
  sections: <LegalSection>[
    LegalSection(
      heading: '1. This agreement',
      blocks: <LegalBlock>[
        LegalBlock.paragraph(
          'These Terms of Service are an agreement between you and Reachly '
          'about your use of the Reachly app. By creating an account or using '
          'Reachly, you agree to these terms. If you do not agree with them, '
          'please do not use Reachly.',
        ),
        LegalBlock.paragraph(
          'You also agree to our Privacy Policy, which explains what we '
          'collect and why.',
        ),
      ],
    ),
    LegalSection(
      heading: '2. Who can use Reachly',
      blocks: <LegalBlock>[
        LegalBlock.paragraph(
          'You must be 13 or older to use Reachly. We ask you to confirm this '
          'once during setup, and we store that confirmation on your device.',
        ),
        LegalBlock.paragraph(
          'You must also be able to enter into a binding agreement with us, '
          'and not be barred from using the service under the laws that apply '
          'to you.',
        ),
        LegalBlock.paragraph(
          'Reachly is designed for personal, non-commercial use.',
        ),
      ],
    ),
    LegalSection(
      heading: '3. Your account',
      blocks: <LegalBlock>[
        LegalBlock.paragraph(
          'You sign in with Apple. We use the identifier Apple gives us to '
          'recognise your account, plus the name and email address you choose '
          'to share with us at that moment.',
        ),
        LegalBlock.paragraph(
          'Keep your account to yourself. One account per person, and do not '
          'let anyone else use yours. You are responsible for what happens '
          'through your account.',
        ),
        LegalBlock.bullets(<String>[
          'You can change your display name and photo at any time in '
              'Settings, and delete your account entirely from Settings.',
          'Your invite code is how friends add you. Anyone who has it can add '
              'you, so only share it with people you want to hear from.',
          'You can block anyone, at any time, from their profile.',
        ]),
      ],
    ),
    LegalSection(
      heading: '4. What Reachly is, and what it is not',
      blocks: <LegalBlock>[
        LegalBlock.paragraph(
          'Reachly is a way to keep in touch with friends over voice and '
          'video calls, with goals, streaks and rewards layered on top to make '
          'it easier to follow through.',
        ),
        LegalBlock.bullets(<String>[
          'Reachly is not an emergency service. You cannot use Reachly to '
              'reach the police, fire, medical or any other emergency service. '
              'If you need help in an emergency, use your phone app or your '
              'local emergency number.',
          'Reachly is not a medical, counselling or crisis service, and '
              'nothing in the app is advice of that kind.',
          'Calls need a working internet connection on both sides. We do not '
              'control your network or your friend\u2019s device, so we cannot '
              'promise a call will always connect or stay connected.',
          'Reachly does not record calls. There is no recording feature, and '
              'we do not store call audio or video.',
        ]),
      ],
    ),
    LegalSection(
      heading: '5. Your content',
      blocks: <LegalBlock>[
        LegalBlock.paragraph(
          'You keep ownership of what you put into Reachly \u2014 your display '
          'name and your profile photo. You give us permission to store, copy '
          'and display that content for the limited purpose of running the '
          'app: showing your name and photo to you and to the friends you '
          'connect with. That permission ends when you delete the content or '
          'your account.',
        ),
        LegalBlock.paragraph('Please do not upload or use:'),
        LegalBlock.bullets(<String>[
          'a photo of someone else without their permission, or any image you '
              'do not have the right to use;',
          'anything unlawful, hateful, harassing, sexually explicit, or that '
              'promotes violence;',
          'anything designed to deceive \u2014 including impersonating another '
              'person or misrepresenting who you are.',
        ]),
        LegalBlock.paragraph(
          'We may remove content that breaks these rules, and we may suspend '
          'an account that repeatedly breaks them.',
        ),
      ],
    ),
    LegalSection(
      heading: '6. How to behave',
      blocks: <LegalBlock>[
        LegalBlock.paragraph(
          'Reachly only works if the people on a call want to be there. Do not '
          'use the app to harass, threaten, or deceive anyone, and do not:',
        ),
        LegalBlock.bullets(<String>[
          'call someone repeatedly after they have asked you to stop \u2014 '
              'use blocking and reporting instead;',
          'try to break, overload, or work around the service, including its '
              'rate limits and call limits;',
          'scrape, copy, or automate access to Reachly or other people\u2019s '
              'information;',
          'reverse engineer the app, or interfere with its security features.',
        ]),
        LegalBlock.paragraph(
          'If someone is harassing you, block them. You can also report an '
          'account from Settings, and we will review it.',
        ),
      ],
    ),
    LegalSection(
      heading: '7. Quests, streaks, Ember and badges',
      blocks: <LegalBlock>[
        LegalBlock.paragraph(
          'Reachly gives you daily and weekly goals, streaks, badges and a '
          'virtual currency called Ember. These are part of the experience, '
          'not property:',
        ),
        LegalBlock.bullets(<String>[
          'They have no cash value, cannot be bought or sold, and cannot be '
              'transferred between accounts.',
          'They are not redeemable for money or anything of value outside the '
              'app.',
          'We may change how they work, adjust balances, or reset progress if '
              'we detect abuse, fraud or a technical fault.',
          'They are lost if you delete your account.',
        ]),
      ],
    ),
    LegalSection(
      heading: '8. What Reachly costs',
      blocks: <LegalBlock>[
        LegalBlock.paragraph(
          'Reachly is currently free to use. There is nothing to buy inside '
          'the app today.',
        ),
        LegalBlock.paragraph(
          'If we add paid features later, we will say so clearly before you '
          'are charged, and anything bought through the App Store will be '
          'handled under Apple\u2019s terms as well as ours.',
        ),
      ],
    ),
    LegalSection(
      heading: '9. Other services we rely on',
      blocks: <LegalBlock>[
        LegalBlock.paragraph(
          'Reachly is built on services provided by other companies. Using '
          'Reachly means those services also process data on our behalf:',
        ),
        LegalBlock.bullets(<String>[
          'Apple \u2014 for signing in with your Apple ID.',
          'Google Firebase \u2014 for accounts and for storing the data '
              'described in our Privacy Policy.',
          'Agora \u2014 for carrying the live audio and video of your calls.',
          'Cloudinary \u2014 for hosting the profile photo you upload.',
        ]),
        LegalBlock.paragraph(
          'Their own terms and privacy policies apply to the parts of the '
          'service they provide. Our Privacy Policy lists exactly what each of '
          'them can see.',
        ),
      ],
    ),
    LegalSection(
      heading: '10. Ending this agreement',
      blocks: <LegalBlock>[
        LegalBlock.paragraph(
          'You can stop using Reachly at any time. You can delete your account '
          'in Settings, under Delete my account. Deleting it removes your '
          'profile, your call history, your connections and your rewards; it '
          'cannot be undone.',
        ),
        LegalBlock.paragraph(
          'We may suspend or end your access if you break these terms, if we '
          'are required to by law, or if we need to protect other people or '
          'the service itself. Where it is reasonable to do so, we will tell '
          'you why.',
        ),
      ],
    ),
    LegalSection(
      heading: '11. Disclaimers',
      blocks: <LegalBlock>[
        LegalBlock.paragraph(
          'Reachly is provided \u201cas is\u201d. To the extent the law allows, '
          'we do not make promises that the app will be uninterrupted, '
          'error-free, or that any particular call will connect or sound good.',
        ),
        LegalBlock.paragraph(
          'We do not control, and are not responsible for, what other people '
          'say or do on a call.',
        ),
      ],
    ),
    LegalSection(
      heading: '12. Limits on our liability',
      blocks: <LegalBlock>[
        LegalBlock.paragraph(
          'To the extent the law allows, Reachly is not liable for indirect, '
          'incidental or consequential losses arising from your use of the '
          'app, including lost data or missed calls.',
        ),
        LegalBlock.paragraph(
          'Nothing in these terms limits any rights you have that cannot be '
          'limited by law.',
        ),
      ],
    ),
    LegalSection(
      heading: '13. Changes to these terms',
      blocks: <LegalBlock>[
        LegalBlock.paragraph(
          'We may update these terms. When we do, we will change the version '
          'and date shown at the top of this page.',
        ),
        LegalBlock.paragraph(
          'If a change materially affects your rights or what we do with your '
          'data, we will ask you to accept the updated terms the next time you '
          'sign in.',
        ),
      ],
    ),
    LegalSection(
      heading: '14. Contact',
      blocks: <LegalBlock>[
        LegalBlock.paragraph(
          'Questions about these terms go to $kLegalContactEmail.',
        ),
      ],
    ),
  ],
);

// ─────────────────────────────────────────────────────────────
// 隐私政策
// ─────────────────────────────────────────────────────────────

const LegalDocument kPrivacyPolicy = LegalDocument(
  id: 'privacy-policy',
  title: 'Privacy Policy',
  summary: 'Reachly is a calling app. To connect two people it needs to know '
      'who you are calling and for how long \u2014 and very little else. '
      'We never record your calls, never read your contacts, and never sell '
      'your data.',
  sections: <LegalSection>[
    LegalSection(
      heading: '1. The short version',
      blocks: <LegalBlock>[
        LegalBlock.bullets(<String>[
          'We collect what we need to run calls and rewards, and nothing more.',
          'We never record or store your calls \u2014 no audio, no video.',
          'We do not read your contacts, and we do not collect your location.',
          'We do not track you across other apps or websites, and we do not '
              'use your data for advertising.',
          'We never sell your personal information.',
          'You can delete your account and your data from inside the app at '
              'any time.',
        ]),
        LegalBlock.paragraph(
          'The rest of this page explains each of those in detail.',
        ),
      ],
    ),
    LegalSection(
      heading: '2. Who we are',
      blocks: <LegalBlock>[
        LegalBlock.paragraph(
          'Reachly is the app that this policy is about. In this policy, '
          '\u201cwe\u201d and \u201cus\u201d mean the team that makes Reachly.',
        ),
        LegalBlock.paragraph(
          'You can reach us about anything on this page at '
          '$kLegalContactEmail.',
        ),
      ],
    ),
    LegalSection(
      heading: '3. What we collect',
      blocks: <LegalBlock>[
        LegalBlock.paragraph('Account information'),
        LegalBlock.bullets(<String>[
          // [实现] `FirebaseAuth` / `users/{uid}`
          'A user identifier for your account. This comes from Apple when you '
              'sign in with Apple.',
          'Your display name, and your email address if you choose to share '
              'one with us when signing in.',
          'A profile photo, if you add one. You can add one, change it, or '
              'remove it at any time in Settings.',
          'An invite code, so friends can find and add you, and the record of '
              'who you have connected with.',
        ]),
        LegalBlock.paragraph('Your calls and your activity'),
        // [实现] `call_records` 的 `friendId` / `startedAt` /
        // `durationSec` / `mediaType`
        LegalBlock.bullets(<String>[
          'Call details: who you called, when the call started, how long it '
              'lasted, and whether it was a voice or video call.',
          // [实现] `call_records` 的 `passed` / `questId`
          'Whether a call counted toward a goal, and which goal.',
          // [实现] `user_stats`
          'Your progress and rewards: streaks, total calls and minutes, the '
              'number of different friends you have reached, badges you have '
              'unlocked, and your Ember and XP balances.',
          // [实现] `reachly.age_verified`（SharedPreferences）
          'The age confirmation you give during setup. This one is stored on '
              'your device only.',
          'Your settings, such as whether reminders are on and whether Do Not '
              'Disturb is enabled. These are also stored on your device.',
        ]),
        LegalBlock.paragraph('Permissions you grant'),
        LegalBlock.bullets(<String>[
          'Camera and microphone \u2014 only so you can see and hear the person '
              'you are calling. They are used while a call is happening.',
          'Photo library \u2014 only when you pick a profile picture.',
          'Notifications \u2014 only if you turn daily reminders on. These '
              'reminders are scheduled by your own device, not sent by us.',
        ]),
        LegalBlock.paragraph(
          'We also handle technical information that any internet service '
          'receives when an app connects to it, including your IP address and '
          'basic device and app details. We use it to deliver the service, '
          'keep it working, and prevent abuse.',
        ),
      ],
    ),
    LegalSection(
      heading: '4. What we never collect',
      blocks: <LegalBlock>[
        LegalBlock.bullets(<String>[
          // [实现] 工程内不存在任何 Agora 录制/落盘调用
          'Your calls are never recorded and never stored. There is no audio '
              'or video recording feature in Reachly, and neither party can '
              'turn one on. Call data travels in real time between you, your '
              'friend and our calling provider, and is not saved.',
          // [实现] 未申请通讯录权限，`Info.plist` 中无
          // `NSContactsUsageDescription`
          'We do not read or upload your contacts. Nothing in your phone book '
              'leaves your device.',
          'We do not collect your location.',
          // [实现] 未接入 IDFA / 归因 SDK，**没有**申请 ATT ——
          // 不申请即代表不追踪；`Info.plist` 里也就不需要
          // `NSUserTrackingUsageDescription`（多写一个未使用的键，
          // 审核反而会追问"你到底追踪了什么"）。
          'We do not track you across other apps or websites, and we do not '
              'use advertising identifiers.',
          'We do not sell your personal information, and we do not share it '
              'for advertising or for anyone else\u2019s marketing.',
        ]),
      ],
    ),
    LegalSection(
      heading: '5. How we use what we collect',
      blocks: <LegalBlock>[
        LegalBlock.bullets(<String>[
          'To create your account, sign you in, and show your name and photo '
              'to the friends you connect with.',
          'To connect your call to the right person, and to show your call '
              'history and the rewards you have earned.',
          'To send you the reminders you have asked for.',
          'To keep the service working and safe \u2014 for example limiting '
              'how often an account can call, and reviewing reported accounts.',
          'To answer you when you contact support.',
          'To meet our legal obligations.',
        ]),
        LegalBlock.paragraph(
          'We do not use your data to build advertising profiles, and we do '
          'not make automated decisions about you that have a legal effect.',
        ),
      ],
    ),
    LegalSection(
      heading: '6. Who we share it with',
      blocks: <LegalBlock>[
        LegalBlock.paragraph(
          'Your display name and profile photo are visible to other Reachly '
          'users in the online list, so they can see that you are around. You '
          'can hide yourself at any time (see "Your choices and rights"). '
          'Beyond that, we share data only with the companies that help us run '
          'Reachly, only what each of them needs, and only for that purpose:',
        ),
        LegalBlock.bullets(<String>[
          'Apple \u2014 to sign you in with your Apple ID. Apple handles your '
              'Apple ID under its own privacy policy.',
          'Google Firebase (Google LLC, United States) \u2014 authentication '
              'and the database where your account, call details and rewards '
              'are stored.',
          'Agora \u2014 carries the live audio and video of your calls. Because '
              'it carries the media, it necessarily handles your IP address '
              'and the technical identifiers for the call. It does not receive '
              'your name, your email or your call history.',
          'Cloudinary \u2014 stores and serves the profile photo you upload.',
          // [实现] `sign_in_page.dart` 的 `_ConnectionIllustration` 引用
          // `images.unsplash.com`
          'Unsplash \u2014 the sign-in screen shows two sample profile photos '
              'loaded from Unsplash\u2019s image service. That request happens '
              'before you sign in, and it reveals your IP address to Unsplash. '
              'No information about you is sent with it.',
        ]),
        LegalBlock.paragraph(
          'One thing worth being explicit about: your name and profile photo '
          'are shared with the friends you connect with, and your call history '
          'details are stored so that both sides see the same record. Do not '
          'add someone you do not want to see that information.',
        ),
        LegalBlock.paragraph(
          'We may also disclose information if the law requires it, or where '
          'it is necessary to protect someone\u2019s safety or to investigate '
          'abuse of the service.',
        ),
      ],
    ),
    LegalSection(
      heading: '7. Where your data lives, and for how long',
      blocks: <LegalBlock>[
        LegalBlock.paragraph(
          'Your account and activity data are stored using Google Firebase, '
          'on servers in the United States.',
        ),
        LegalBlock.paragraph(
          'We keep it while your account exists. Some settings and your age '
          'confirmation stay on your own device.',
        ),
        LegalBlock.paragraph(
          'When you delete your account, we delete your profile, your call '
          'history, your connections and your rewards from the live database. '
          'Backups are overwritten on their normal cycle, which takes a short '
          'period of time; we do not use backups to restore deleted accounts.',
        ),
      ],
    ),
    LegalSection(
      heading: '8. Your choices and rights',
      blocks: <LegalBlock>[
        LegalBlock.bullets(<String>[
          'Delete everything \u2014 Settings, then Delete my account. This '
              'removes your profile, call history, connections and rewards, '
              'and cannot be undone.',
          'Control your profile \u2014 change your display name or remove your '
              'profile photo at any time in Settings.',
          'Control who reaches you \u2014 block any account from their profile, '
              'and manage your blocked list in Settings.',
          'Choose who sees you \u2014 your display name and photo appear in the '
              'online list where other users can see you. Turn off '
              '"Show me to others" in Settings to disappear from it immediately.',
          'Control permissions \u2014 you can withdraw camera, microphone, '
              'photo and notification access at any time in your device '
              'settings. Calls need the camera and microphone, so withdrawing '
              'those will stop calls from working.',
          'Ask us anything \u2014 including for a copy of the information we '
              'hold about you. Write to $kLegalContactEmail.',
        ]),
        LegalBlock.paragraph(
          'Depending on where you live, you may have additional rights \u2014 '
          'for example to access, correct or delete your data, or to object to '
          'certain processing. Contact us and we will help.',
        ),
      ],
    ),
    LegalSection(
      heading: '9. Children',
      blocks: <LegalBlock>[
        LegalBlock.paragraph(
          'Reachly is for people 13 and older. We do not knowingly collect '
          'information from children under 13.',
        ),
        LegalBlock.paragraph(
          'If we learn that someone under 13 has an account, we will delete '
          'the account and its data. If you are a parent or guardian and '
          'believe your child has one, write to $kLegalContactEmail and we '
          'will take care of it.',
        ),
      ],
    ),
    LegalSection(
      heading: '10. How we protect your data',
      blocks: <LegalBlock>[
        LegalBlock.bullets(<String>[
          'Data is encrypted in transit between the app and our services.',
          'Access to the database is restricted, and the calling tokens issued '
              'for your calls are short-lived and generated per call.',
          'Calls are carried over an encrypted connection by our calling '
              'provider.',
        ]),
        LegalBlock.paragraph(
          'No system is perfectly secure, but we do not hold more than we '
          'need to \u2014 starting with the fact that we never hold your call '
          'content at all.',
        ),
      ],
    ),
    LegalSection(
      heading: '11. Transfers between countries',
      blocks: <LegalBlock>[
        LegalBlock.paragraph(
          'Our service providers store and process data in the United States '
          'and other countries. Wherever your data goes, it stays protected by '
          'this policy and by the agreements we have with those providers.',
        ),
      ],
    ),
    LegalSection(
      heading: '12. Changes to this policy',
      blocks: <LegalBlock>[
        LegalBlock.paragraph(
          'If we change how we handle your data, we will update this page and '
          'change the version and date at the top.',
        ),
        LegalBlock.paragraph(
          'If a change materially affects what we collect or how we use it, we '
          'will ask you to accept the updated policy the next time you sign '
          'in.',
        ),
      ],
    ),
    LegalSection(
      heading: '13. Contact us',
      blocks: <LegalBlock>[
        LegalBlock.paragraph(
          'If you have a question about this policy, or want to exercise any '
          'of the rights described above, write to $kLegalContactEmail.',
        ),
      ],
    ),
  ],
);

/// 按路由 / 存储用的 id 取文档。
LegalDocument? legalDocumentById(String id) {
  if (id == kTermsOfService.id) return kTermsOfService;
  if (id == kPrivacyPolicy.id) return kPrivacyPolicy;
  return null;
}
