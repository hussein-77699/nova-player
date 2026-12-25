/// Manual localization: Arabic (RTL, default) + English (LTR).
class S {
  final bool ar;
  const S(this.ar);
  String t(String a, String e) => ar ? a : e;

  String get appName => 'NOVA PLAYER';
  String get tagline => t('مشغّل فيديو احترافي', 'Premium Video Player');
  String get home => t('الرئيسية', 'Home');
  String get videos => t('الفيديوهات', 'Videos');
  String get folders => t('المجلدات', 'Folders');
  String get playlists => t('قوائم التشغيل', 'Playlists');
  String get settings => t('الإعدادات', 'Settings');
  String get search => t('بحث', 'Search');
  String get searchHint => t('ابحث عن فيديو…', 'Search videos…');
  String get welcome => t('مرحباً بك في NOVA', 'Welcome to NOVA');
  String get welcomeSub => t('كل فيديوهاتك في مكان واحد، بجودة وتجربة فاخرة',
      'All your videos in one place, in a premium experience');
  String get continueWatching => t('متابعة المشاهدة', 'Continue Watching');
  String get recentlyPlayed => t('شُغّلت مؤخراً', 'Recently Played');
  String get recentlyAdded => t('أُضيفت مؤخراً', 'Recently Added');
  String get favorites => t('المفضلة', 'Favorites');
  String get history => t('سجل المشاهدة', 'Watch History');
  String get mostPlayed => t('الأكثر تشغيلاً', 'Most Played');
  String get quickActions => t('إجراءات سريعة', 'Quick Actions');
  String get openFile => t('فتح ملف', 'Open File');
  String get streamUrl => t('تشغيل رابط', 'Stream URL');
  String get librarySummary => t('مكتبتك', 'Your Library');
  String get seeAll => t('عرض الكل', 'See all');
  String get noVideos => t('لا توجد فيديوهات', 'No videos found');
  String get noVideosSub => t(
      'لم نعثر على فيديوهات على هذا الجهاز. جرّب إعادة المسح أو فتح ملف يدوياً.',
      'No videos were found on this device. Try rescanning or open a file manually.');
  String get rescan => t('إعادة المسح', 'Rescan');
  String get permissionTitle => t('الوصول إلى الفيديوهات', 'Access your videos');
  String get permissionBody => t(
      'يحتاج NOVA PLAYER إلى إذن قراءة الفيديوهات لعرض مكتبتك وتشغيلها. تبقى ملفاتك على جهازك ولا تُرفع إلى أي خادم أبداً.',
      'NOVA PLAYER needs permission to read your videos to show and play your library. Your files stay on your device and are never uploaded.');
  String get grantPermission => t('منح الإذن', 'Grant Permission');
  String get permissionDenied => t('تم رفض الإذن', 'Permission denied');
  String get permissionDeniedSub => t(
      'بدون هذا الإذن لا يمكن عرض مكتبة الفيديو. يمكنك منحه من إعدادات النظام.',
      'Without this permission the video library cannot be shown. You can grant it in system settings.');
  String get openSystemSettings => t('فتح إعدادات النظام', 'Open System Settings');
  String get tryAgain => t('حاول مجدداً', 'Try Again');
  String get getStarted => t('ابدأ الآن', 'Get Started');
  String get skip => t('تخطي', 'Skip');
  String get next => t('التالي', 'Next');
  String get onboard1T => t('مكتبة ذكية', 'Smart Library');
  String get onboard1B => t('تصفح فيديوهاتك ومجلداتك وقوائم التشغيل بتصميم فاخر وسريع.',
      'Browse your videos, folders and playlists in a fast, premium design.');
  String get onboard2T => t('تحكم كامل بالإيماءات', 'Full Gesture Control');
  String get onboard2B => t('السطوع والصوت والتقديم بلمسات بسيطة، مع ترجمة خارجية SRT و VTT.',
      'Brightness, volume and seeking with simple gestures, plus external SRT/VTT subtitles.');
  String get onboard3T => t('خصوصيتك أولاً', 'Privacy First');
  String get onboard3B => t('كل شيء يعمل محلياً على جهازك. لا رفع، لا تتبع، لا إعلانات.',
      'Everything runs locally on your device. No uploads, no tracking, no ads.');
  String get sortBy => t('الترتيب', 'Sort by');
  String get sortName => t('الاسم', 'Name');
  String get sortDate => t('التاريخ', 'Date');
  String get sortDuration => t('المدة', 'Duration');
  String get sortSize => t('الحجم', 'Size');
  String get ascending => t('تصاعدي', 'Ascending');
  String get descending => t('تنازلي', 'Descending');
  String get grid => t('شبكة', 'Grid');
  String get list => t('قائمة', 'List');
  String get allTypes => t('كل الأنواع', 'All types');
  String get selected => t('محدد', 'selected');
  String get addToPlaylist => t('إضافة إلى قائمة', 'Add to playlist');
  String get removeFromPlaylist => t('إزالة من القائمة', 'Remove from playlist');
  String get newPlaylist => t('قائمة جديدة', 'New playlist');
  String get playlistName => t('اسم القائمة', 'Playlist name');
  String get create => t('إنشاء', 'Create');
  String get rename => t('إعادة تسمية', 'Rename');
  String get delete => t('حذف', 'Delete');
  String get cancel => t('إلغاء', 'Cancel');
  String get save => t('حفظ', 'Save');
  String get confirmDelete => t('تأكيد الحذف', 'Confirm delete');
  String deleteFileQ(String n) => t('سيتم حذف «$n» نهائياً من الجهاز. هل أنت متأكد؟',
      '"$n" will be permanently deleted from the device. Are you sure?');
  String deletePlaylistQ(String n) => t('حذف قائمة «$n»؟ لن تُحذف الفيديوهات نفسها.',
      'Delete playlist "$n"? The videos themselves will not be deleted.');
  String get details => t('التفاصيل', 'Details');
  String get play => t('تشغيل', 'Play');
  String get pause => t('إيقاف مؤقت', 'Pause');
  String get path => t('المسار', 'Path');
  String get size => t('الحجم', 'Size');
  String get duration => t('المدة', 'Duration');
  String get resolution => t('الدقة', 'Resolution');
  String get dateAdded => t('تاريخ الإضافة', 'Date added');
  String get format => t('الصيغة', 'Format');
  String get folder => t('المجلد', 'Folder');
  String get addFavorite => t('إضافة للمفضلة', 'Add to favorites');
  String get removeFavorite => t('إزالة من المفضلة', 'Remove from favorites');
  String get noFavorites => t('لا توجد فيديوهات مفضلة بعد', 'No favorites yet');
  String get noHistory => t('لا يوجد سجل مشاهدة بعد', 'No watch history yet');
  String get clearHistory => t('مسح السجل', 'Clear history');
  String get noPlaylists => t('لا توجد قوائم تشغيل بعد', 'No playlists yet');
  String get noPlaylistsSub => t('أنشئ قائمتك الأولى ونظّم فيديوهاتك كما تحب.',
      'Create your first playlist and organize videos your way.');
  String get emptyPlaylist => t('هذه القائمة فارغة', 'This playlist is empty');
  String get playAll => t('تشغيل الكل', 'Play all');
  String videosCount(int n) => t('$n فيديو', '$n videos');
  String get searchHistory => t('عمليات بحث سابقة', 'Recent searches');
  String get clear => t('مسح', 'Clear');
  String get noResults => t('لا نتائج مطابقة', 'No matching results');
  // Player
  String get speed => t('سرعة التشغيل', 'Playback speed');
  String get aspectRatio => t('أبعاد العرض', 'Aspect ratio');
  String get fit => t('احتواء', 'Fit');
  String get fill => t('ملء', 'Fill');
  String get stretch => t('تمديد', 'Stretch');
  String get repeatOff => t('التكرار: إيقاف', 'Repeat: off');
  String get repeatOne => t('التكرار: واحد', 'Repeat: one');
  String get repeatAll => t('التكرار: الكل', 'Repeat: all');
  String get lock => t('قفل عناصر التحكم', 'Lock controls');
  String get unlock => t('فتح القفل', 'Unlock');
  String get subtitles => t('الترجمة', 'Subtitles');
  String get audio => t('الصوت', 'Audio');
  String get volume => t('مستوى الصوت', 'Volume');
  String get brightness => t('السطوع', 'Brightness');
  String get loadSubtitle => t('تحميل ملف ترجمة', 'Load subtitle file');
  String get subtitleOff => t('إيقاف الترجمة', 'Subtitles off');
  String get subtitleSync => t('مزامنة الترجمة', 'Subtitle sync');
  String get subtitleSize => t('حجم خط الترجمة', 'Subtitle font size');
  String get subtitleColor => t('لون الترجمة', 'Subtitle color');
  String get subtitleBg => t('شفافية خلفية الترجمة', 'Subtitle background opacity');
  String get subtitlePos => t('موضع الترجمة', 'Subtitle position');
  String get noSubtitle => t('لا توجد ترجمة محمّلة', 'No subtitles loaded');
  String get tracksUnsupported => t(
      'اختيار مسارات الصوت/الترجمة المدمجة غير مدعوم في محرك التشغيل الحالي. يمكنك تحميل ترجمة خارجية SRT/VTT.',
      'Embedded audio/subtitle track selection is not supported by the current playback engine. You can load external SRT/VTT subtitles.');
  String get playbackError => t('تعذّر تشغيل هذا الفيديو', 'Could not play this video');
  String get playbackErrorSub => t(
      'قد تكون الصيغة أو الترميز غير مدعوم على هذا الجهاز، أو الملف تالفاً.',
      'The format or codec may be unsupported on this device, or the file is damaged.');
  String get pip => t('صورة داخل صورة', 'Picture in Picture');
  String get fullscreen => t('ملء الشاشة', 'Fullscreen');
  String get rotate => t('تدوير الشاشة', 'Rotate screen');
  String get nextVideo => t('الفيديو التالي', 'Next video');
  String get previousVideo => t('الفيديو السابق', 'Previous video');
  // Stream
  String get streamTitle => t('تشغيل بث شبكي', 'Play network stream');
  String get streamHint => 'https://example.com/video.m3u8';
  String get streamHelp => t('يدعم روابط HTTP/HTTPS بما فيها HLS (.m3u8) و DASH (.mpd).',
      'Supports HTTP/HTTPS links including HLS (.m3u8) and DASH (.mpd).');
  String get headersOptional => t('ترويسات HTTP (اختياري، سطر لكل ترويسة: الاسم: القيمة)',
      'HTTP headers (optional, one per line: Name: Value)');
  String get invalidUrl => t('رابط غير صالح', 'Invalid URL');
  // Settings
  String get general => t('عام', 'General');
  String get language => t('اللغة', 'Language');
  String get arabic => 'العربية';
  String get english => 'English';
  String get theme => t('المظهر', 'Theme');
  String get dark => t('داكن', 'Dark');
  String get light => t('فاتح', 'Light');
  String get system => t('النظام', 'System');
  String get accent => t('لون التمييز', 'Accent color');
  String get startupTab => t('شاشة البدء', 'Startup screen');
  String get playback => t('التشغيل', 'Playback');
  String get defaultSpeed => t('السرعة الافتراضية', 'Default speed');
  String get autoResume => t('استئناف تلقائي', 'Auto resume');
  String get autoResumeSub => t('المتابعة من حيث توقفت', 'Continue where you left off');
  String get autoRotate => t('تدوير تلقائي عند التشغيل', 'Auto-rotate on playback');
  String get autoRotateSub => t('الوضع الأفقي عند فتح المشغّل', 'Landscape when opening the player');
  String get gestures => t('إيماءات التحكم', 'Gesture controls');
  String get gesturesSub => t('السطوع والصوت والتقديم بالسحب', 'Swipe for brightness, volume and seek');
  String get doubleTapSeconds => t('ثواني النقر المزدوج', 'Double-tap seek seconds');
  String get library => t('المكتبة', 'Library');
  String get defaultSort => t('الترتيب الافتراضي', 'Default sort');
  String get defaultLayout => t('العرض الافتراضي', 'Default layout');
  String get thumbnails => t('الصور المصغرة', 'Thumbnails');
  String get thumbnailsSub => t('إظهار صور مصغرة للفيديوهات', 'Show video thumbnails');
  String get excludedFolders => t('المجلدات المستبعدة', 'Excluded folders');
  String get excludedFoldersSub => t('لن تظهر فيديوهاتها في المكتبة',
      'Their videos will not appear in the library');
  String get noneExcluded => t('لا مجلدات مستبعدة', 'No excluded folders');
  String get storage => t('التخزين', 'Storage');
  String get cacheSize => t('حجم ذاكرة الصور المصغرة', 'Thumbnail cache size');
  String get clearCache => t('مسح الذاكرة المؤقتة', 'Clear cache');
  String get cacheCleared => t('تم مسح الذاكرة المؤقتة', 'Cache cleared');
  String get deviceStorage => t('تخزين الجهاز', 'Device storage');
  String get freeOf => t('متاح من', 'free of');
  String get about => t('حول التطبيق', 'About');
  String get version => t('الإصدار', 'Version');
  String get privacy => t('الخصوصية', 'Privacy');
  String get privacyBody => t(
      'يعمل NOVA PLAYER محلياً بالكامل. لا يجمع بياناتك ولا يرفع فيديوهاتك إلى أي خادم. تُحفظ الإعدادات والمفضلة وسجل المشاهدة على جهازك فقط. اتصالات الشبكة تحدث فقط عند تشغيل رابط بث تدخله بنفسك.',
      'NOVA PLAYER works fully locally. It does not collect your data or upload your videos anywhere. Settings, favorites and history are stored only on your device. Network connections happen only when you play a stream URL you entered.');
  String get licenses => t('تراخيص المصادر المفتوحة', 'Open-source licenses');
  String get feedback => t('إرسال ملاحظات', 'Send feedback');
  String get feedbackCopied => t('تم نسخ بريد الملاحظات', 'Feedback email copied');
  String get totalSize => t('الحجم الكلي', 'Total size');
  String get done => t('تم', 'Done');
  String get error => t('حدث خطأ', 'Something went wrong');
  String get loading => t('جارٍ التحميل…', 'Loading…');
  String get addedToFavorites => t('أُضيف إلى المفضلة', 'Added to favorites');
  String get removedFromFavorites => t('أُزيل من المفضلة', 'Removed from favorites');
  String get addedToPlaylist => t('أُضيف إلى القائمة', 'Added to playlist');
  String get deleted => t('تم الحذف', 'Deleted');
  String get deleteFailed => t('تعذّر الحذف — قد يمنع أندرويد حذف هذا الملف من التطبيق',
      'Delete failed — Android may block deleting this file from the app');
  String get renamed => t('تمت إعادة التسمية', 'Renamed');
  String get renameFailed => t('تعذّرت إعادة التسمية', 'Rename failed');
  String get newName => t('الاسم الجديد', 'New name');
  String get subtitleLoaded => t('تم تحميل الترجمة', 'Subtitles loaded');
  String get subtitleFailed => t('تعذّر قراءة ملف الترجمة', 'Could not read subtitle file');
  // Hidden / vault
  String get privacySection => t('الخصوصية', 'Privacy');
  String get hide => t('إخفاء', 'Hide');
  String get unhide => t('إظهار', 'Unhide');
  String get hideFolder => t('إخفاء المجلد', 'Hide folder');
  String get hidden => t('المخفية', 'Hidden');
  String get hiddenSub => t('فيديوهات ومجلدات مخفية محمية بالبصمة أو كلمة السر',
      'Hidden videos and folders protected by biometrics or password');
  String get hiddenVideos => t('الفيديوهات المخفية', 'Hidden videos');
  String get hiddenFolders => t('المجلدات المخفية', 'Hidden folders');
  String get noHidden => t('لا عناصر مخفية', 'Nothing hidden');
  String get noHiddenSub => t(
      'أخفِ أي فيديو أو مجلد من قائمته وسيظهر هنا فقط بعد التحقق من هويتك.',
      'Hide any video or folder from its menu and it will appear here only after you verify your identity.');
  String get itemHidden => t('تم إخفاء الفيديو', 'Video hidden');
  String get folderHidden => t('تم إخفاء المجلد', 'Folder hidden');
  String get itemUnhidden => t('تم إظهار الفيديو', 'Video unhidden');
  String get folderUnhidden => t('تم إظهار المجلد', 'Folder unhidden');
  String get vaultSetupTitle => t('حماية العناصر المخفية', 'Protect hidden items');
  String get vaultSetupBody => t(
      'عيّن كلمة سر لقسم المخفية. ستُطلب منك (أو بصمتك) في كل مرة تفتحه. احفظها جيداً: لا يمكن استرجاعها إذا نسيتها.',
      'Set a password for the Hidden section. It (or your fingerprint) will be required every time you open it. Remember it well: it cannot be recovered if forgotten.');
  String get setPassword => t('تعيين كلمة السر', 'Set password');
  String get changePassword => t('تغيير كلمة السر', 'Change password');
  String get password => t('كلمة السر', 'Password');
  String get confirmPassword => t('تأكيد كلمة السر', 'Confirm password');
  String get enterPassword => t('أدخل كلمة السر', 'Enter password');
  String get passwordTooShort => t('كلمة السر قصيرة — 4 أحرف على الأقل',
      'Password too short — at least 4 characters');
  String get passwordsDontMatch => t('كلمتا السر غير متطابقتين', 'Passwords do not match');
  String get wrongPassword => t('كلمة سر خاطئة', 'Wrong password');
  String get passwordSet => t('تم تعيين كلمة السر', 'Password set');
  String get unlockVault => t('فتح', 'Unlock');
  String get unlockWithBiometric => t('الفتح بالبصمة', 'Unlock with fingerprint');
  String get biometricTitle => t('التحقق من الهوية', 'Verify your identity');
  String get biometricSubtitle => t('لفتح قسم المخفية', 'To open the Hidden section');
  String get usePassword => t('استخدام كلمة السر', 'Use password');
  String get biometricUnavailable => t(
      'البصمة غير متاحة أو غير مفعّلة على هذا الجهاز — استخدم كلمة السر.',
      'Biometrics are unavailable or not set up on this device — use your password.');
  String get hideNeedsPassword => t(
      'عيّن كلمة سر أولاً حتى تبقى العناصر المخفية محمية.',
      'Set a password first so hidden items stay protected.');
  // Player gestures info
  String get holdSpeedInfo => t('اضغط مطوّلاً لتسريع التشغيل',
      'Press and hold to speed up');
  String get holdSpeedInfoSub => t(
      'الضغط المطوّل على الفيديو يسرّعه مؤقتاً، والنقر في المنتصف يشغّل أو يوقف مؤقتاً.',
      'Holding on the video temporarily speeds it up; tapping the center plays or pauses.');

  // Notifications (v1.2.0)
  String get notifications => t('الإشعارات', 'Notifications');
  String get notificationsSub => t('تنبيهك عند إضافة فيديوهات جديدة إلى جهازك',
      'Alert you when new videos are added to your device');
  String get notifEnable => t('تفعيل الإشعارات', 'Enable notifications');
  String get notifNewVideos => t('إشعارات الفيديوهات الجديدة',
      'New video alerts');
  String get notifNewVideosSub => t(
      'إشعار عند إضافة فيديو واحد أو أكثر، بعدد الفيديوهات المضافة وأسمائها',
      'A notification when one or more videos are added, with their count and names');
  String get notifPermission => t('إذن الإشعارات', 'Notification permission');
  String get notifPermissionGranted => t('ممنوح', 'Granted');
  String get notifPermissionDenied => t(
      'غير ممنوح — لن تظهر الإشعارات حتى تمنح الإذن',
      'Not granted — notifications will not appear until you allow them');
  String get notifGrant => t('منح إذن الإشعارات', 'Allow notifications');
  String get notifFrequency => t('تكرار الفحص في الخلفية',
      'Background check frequency');
  String get notifFreq15 => t('كل 15 دقيقة', 'Every 15 minutes');
  String get notifFreq60 => t('كل ساعة', 'Every hour');
  String get notifFreq360 => t('كل 6 ساعات', 'Every 6 hours');
  String get notifFreq1440 => t('يوميًا', 'Daily');
  String get notifFreqManual => t('عند فتح التطبيق فقط',
      'Only when the app opens');
  String get notifOnlyClosed => t('الإشعار فقط عند إغلاق التطبيق',
      'Notify only when the app is closed');
  String get notifOnlyClosedSub => t(
      'إذا كان التطبيق مفتوحًا تُحدّث المكتبة بصمت دون إشعار',
      'While the app is open the library refreshes silently');
  String get quietHours => t('ساعات الهدوء', 'Quiet hours');
  String get quietHoursSub => t(
      'تأجيل الإشعارات خلال هذه الساعات وإرسالها بعد انتهائها',
      'Defer notifications during these hours and send them afterwards');
  String get quietFrom => t('من', 'From');
  String get quietTo => t('إلى', 'To');
  String get notifTest => t('إرسال إشعار تجريبي', 'Send a test notification');
  String get notifTestSent => t('تم إرسال الإشعار التجريبي',
      'Test notification sent');
  String get notifCheckNow => t('فحص الآن', 'Check now');
  String notifCheckResult(int n) => n == 0
      ? t('لا فيديوهات جديدة', 'No new videos')
      : t('وُجد $n فيديو جديد', 'Found $n new video(s)');
  String get notifLastCheck => t('آخر فحص', 'Last check');
  String get notifNever => t('لم يتم بعد', 'Not yet');
  String get notifKnown => t('فيديوهات معروفة', 'Known videos');
  String get notifResetBaseline => t('إعادة تعيين قائمة المعروفة',
      'Reset known-videos list');
  String get notifResetBaselineSub => t(
      'اعتبار كل الفيديوهات الحالية معروفة، فلا يُشعَر إلا بما يُضاف بعد الآن',
      'Treat all current videos as known; only future additions will notify');
  String get notifBaselineDone => t('تمت إعادة التعيين', 'Reset done');
  String get notifChannelSettings => t('إعدادات قناة الإشعارات (الصوت والاهتزاز)',
      'Notification channel settings (sound & vibration)');
  String get notifBattery => t('إعدادات البطارية', 'Battery settings');
  String get notifBatteryNote => t(
      'قد يؤخّر أندرويد الفحص في الخلفية لتوفير البطارية، فالإشعارات تصل بسرعة لكن ليست فورية دائمًا عند إغلاق التطبيق تمامًا. إذا تأخرت الإشعارات، اسمح للتطبيق بالعمل دون قيود البطارية.',
      'Android may delay background checks to save battery, so alerts arrive quickly but not always instantly when the app is fully closed. If alerts are delayed, allow the app to run without battery restrictions.');
  String get notifMediaPermissionOff => t(
      'إذن قراءة الفيديوهات غير ممنوح، فلا يمكن اكتشاف الفيديوهات الجديدة.',
      'Video access permission is not granted, so new videos cannot be detected.');
  String get notifPromptTitle => t('تنبيهات الفيديوهات الجديدة',
      'New video alerts');
  String get notifPromptBody => t(
      'هل تريد أن يُشعرك NOVA PLAYER عند إضافة فيديو جديد إلى جهازك؟ يمكنك تغيير ذلك لاحقًا من الإعدادات ← الإشعارات.',
      'Would you like NOVA PLAYER to notify you when a new video is added to your device? You can change this later in Settings → Notifications.');
  String get notifPromptYes => t('نعم، فعّلها', 'Yes, enable');
  String get notifPromptLater => t('ليس الآن', 'Not now');
  String get notifVideoGone => t('هذا الفيديو لم يعد موجودًا',
      'This video no longer exists');
}
