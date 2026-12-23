import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'desktop_strings_en.dart';
import 'desktop_strings_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of DesktopStrings
/// returned by `DesktopStrings.of(context)`.
///
/// Applications need to include `DesktopStrings.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/desktop_strings.dart';
///
/// return MaterialApp(
///   localizationsDelegates: DesktopStrings.localizationsDelegates,
///   supportedLocales: DesktopStrings.supportedLocales,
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
/// be consistent with the languages listed in the DesktopStrings.supportedLocales
/// property.
abstract class DesktopStrings {
  DesktopStrings(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static DesktopStrings of(BuildContext context) {
    return Localizations.of<DesktopStrings>(context, DesktopStrings)!;
  }

  static const LocalizationsDelegate<DesktopStrings> delegate =
      _DesktopStringsDelegate();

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
  ];

  /// No description provided for @actionIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Action incomplete'**
  String get actionIncomplete;

  /// No description provided for @actionUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This action is unavailable here'**
  String get actionUnavailable;

  /// No description provided for @activityUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Activity data unavailable'**
  String get activityUnavailable;

  /// No description provided for @addAlias.
  ///
  /// In en, this message translates to:
  /// **'Add alias'**
  String get addAlias;

  /// No description provided for @addTo.
  ///
  /// In en, this message translates to:
  /// **'Add to'**
  String get addTo;

  /// No description provided for @addToFolder.
  ///
  /// In en, this message translates to:
  /// **'Add to Favorites or a folder'**
  String get addToFolder;

  /// No description provided for @addWidget.
  ///
  /// In en, this message translates to:
  /// **'Add ＋'**
  String get addWidget;

  /// No description provided for @agendaDate.
  ///
  /// In en, this message translates to:
  /// **'MMM d · yyyy'**
  String get agendaDate;

  /// No description provided for @aliasLimit.
  ///
  /// In en, this message translates to:
  /// **'Up to 16 aliases allowed'**
  String get aliasLimit;

  /// No description provided for @allDay.
  ///
  /// In en, this message translates to:
  /// **'All day'**
  String get allDay;

  /// No description provided for @allowAccess.
  ///
  /// In en, this message translates to:
  /// **'Allow access'**
  String get allowAccess;

  /// No description provided for @allowCalendar.
  ///
  /// In en, this message translates to:
  /// **'Allow calendar access'**
  String get allowCalendar;

  /// No description provided for @allowCalendarHint.
  ///
  /// In en, this message translates to:
  /// **'Allow calendar access to view this day’s events.'**
  String get allowCalendarHint;

  /// No description provided for @appInfo.
  ///
  /// In en, this message translates to:
  /// **'App info'**
  String get appInfo;

  /// No description provided for @battery.
  ///
  /// In en, this message translates to:
  /// **'Battery'**
  String get battery;

  /// No description provided for @botanHint.
  ///
  /// In en, this message translates to:
  /// **'Botan Kamiina'**
  String get botanHint;

  /// No description provided for @calendar.
  ///
  /// In en, this message translates to:
  /// **'Calendar'**
  String get calendar;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @cannotUninstall.
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get cannotUninstall;

  /// No description provided for @canopyHint.
  ///
  /// In en, this message translates to:
  /// **'Leaf cover'**
  String get canopyHint;

  /// No description provided for @characterSwipeHint.
  ///
  /// In en, this message translates to:
  /// **'Swipe left for character · down for search'**
  String get characterSwipeHint;

  /// No description provided for @colorsHint.
  ///
  /// In en, this message translates to:
  /// **'Tap a swatch to edit the system theme color'**
  String get colorsHint;

  /// No description provided for @styleHint.
  ///
  /// In en, this message translates to:
  /// **'Shared by both characters'**
  String get styleHint;

  /// No description provided for @syncColorsHint.
  ///
  /// In en, this message translates to:
  /// **'Frequent switching may affect performance.'**
  String get syncColorsHint;

  /// No description provided for @colorsSent.
  ///
  /// In en, this message translates to:
  /// **'Color sent to the live wallpaper. System theme changes require permission in Manager.'**
  String get colorsSent;

  /// No description provided for @colorsPending.
  ///
  /// In en, this message translates to:
  /// **'Color saved. It will apply when the Folio live wallpaper connects.'**
  String get colorsPending;

  /// No description provided for @colorDefault.
  ///
  /// In en, this message translates to:
  /// **'Reset color'**
  String get colorDefault;

  /// No description provided for @invalidColor.
  ///
  /// In en, this message translates to:
  /// **'Enter six hex digits, e.g. E5D8C9'**
  String get invalidColor;

  /// No description provided for @city.
  ///
  /// In en, this message translates to:
  /// **'City'**
  String get city;

  /// No description provided for @cityNotFound.
  ///
  /// In en, this message translates to:
  /// **'No match. Try another name.'**
  String get cityNotFound;

  /// No description provided for @cityQueryShort.
  ///
  /// In en, this message translates to:
  /// **'Enter at least two characters'**
  String get cityQueryShort;

  /// No description provided for @citySearch.
  ///
  /// In en, this message translates to:
  /// **'City name or pinyin'**
  String get citySearch;

  /// No description provided for @citySearching.
  ///
  /// In en, this message translates to:
  /// **'Searching…'**
  String get citySearching;

  /// No description provided for @clear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clear;

  /// No description provided for @clearPreference.
  ///
  /// In en, this message translates to:
  /// **'Clear preference'**
  String get clearPreference;

  /// No description provided for @clone.
  ///
  /// In en, this message translates to:
  /// **'Clone profile'**
  String get clone;

  /// No description provided for @configureWidget.
  ///
  /// In en, this message translates to:
  /// **'Configure widget'**
  String get configureWidget;

  /// No description provided for @connectionFailed.
  ///
  /// In en, this message translates to:
  /// **'Connection failed. Try again.'**
  String get connectionFailed;

  /// No description provided for @coverHint.
  ///
  /// In en, this message translates to:
  /// **'Clock, text and shortcuts'**
  String get coverHint;

  /// No description provided for @coverTextHint.
  ///
  /// In en, this message translates to:
  /// **'Edit titles and captions'**
  String get coverTextHint;

  /// No description provided for @createFolder.
  ///
  /// In en, this message translates to:
  /// **'＋ New'**
  String get createFolder;

  /// No description provided for @creditsHint.
  ///
  /// In en, this message translates to:
  /// **'Show publication credits'**
  String get creditsHint;

  /// No description provided for @directoryHint.
  ///
  /// In en, this message translates to:
  /// **'Index, Search and Favorites'**
  String get directoryHint;

  /// No description provided for @displayName.
  ///
  /// In en, this message translates to:
  /// **'Display name'**
  String get displayName;

  /// No description provided for @dissolve.
  ///
  /// In en, this message translates to:
  /// **'Dissolve'**
  String get dissolve;

  /// No description provided for @dissolveFolder.
  ///
  /// In en, this message translates to:
  /// **'Dissolve folder'**
  String get dissolveFolder;

  /// No description provided for @dissolveWarning.
  ///
  /// In en, this message translates to:
  /// **'Dissolving the folder keeps all its apps.'**
  String get dissolveWarning;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @doneCheck.
  ///
  /// In en, this message translates to:
  /// **'Done ✓'**
  String get doneCheck;

  /// No description provided for @duplicateTag.
  ///
  /// In en, this message translates to:
  /// **'Duplicate tag'**
  String get duplicateTag;

  /// No description provided for @edgeWidthHint.
  ///
  /// In en, this message translates to:
  /// **'Each side'**
  String get edgeWidthHint;

  /// No description provided for @editCover.
  ///
  /// In en, this message translates to:
  /// **'Cover'**
  String get editCover;

  /// No description provided for @editNames.
  ///
  /// In en, this message translates to:
  /// **'Edit name and aliases'**
  String get editNames;

  /// No description provided for @editTag.
  ///
  /// In en, this message translates to:
  /// **'Edit tag'**
  String get editTag;

  /// No description provided for @emptyFolder.
  ///
  /// In en, this message translates to:
  /// **'Empty folder'**
  String get emptyFolder;

  /// No description provided for @enableControls.
  ///
  /// In en, this message translates to:
  /// **'Enable controls ↗'**
  String get enableControls;

  /// No description provided for @enterName.
  ///
  /// In en, this message translates to:
  /// **'Enter a name'**
  String get enterName;

  /// No description provided for @favorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get favorites;

  /// No description provided for @findApp.
  ///
  /// In en, this message translates to:
  /// **'Find an app'**
  String get findApp;

  /// No description provided for @findAppOrFolder.
  ///
  /// In en, this message translates to:
  /// **'Find an app or folder'**
  String get findAppOrFolder;

  /// No description provided for @focusHint.
  ///
  /// In en, this message translates to:
  /// **'Focus on the foreground'**
  String get focusHint;

  /// No description provided for @botanFocusHint.
  ///
  /// In en, this message translates to:
  /// **'Blur the background behind Botan'**
  String get botanFocusHint;

  /// No description provided for @tapFocusHint.
  ///
  /// In en, this message translates to:
  /// **'Tap the artwork to toggle depth of field'**
  String get tapFocusHint;

  /// No description provided for @folder.
  ///
  /// In en, this message translates to:
  /// **'Folder'**
  String get folder;

  /// No description provided for @folderName.
  ///
  /// In en, this message translates to:
  /// **'Folder name'**
  String get folderName;

  /// No description provided for @folders.
  ///
  /// In en, this message translates to:
  /// **'Folders'**
  String get folders;

  /// No description provided for @foldersHint.
  ///
  /// In en, this message translates to:
  /// **'Tap to manage apps. Hold for folder options.'**
  String get foldersHint;

  /// No description provided for @foldersSettingsHint.
  ///
  /// In en, this message translates to:
  /// **'Favorites and hidden apps'**
  String get foldersSettingsHint;

  /// No description provided for @health.
  ///
  /// In en, this message translates to:
  /// **'Health'**
  String get health;

  /// No description provided for @hiddenApps.
  ///
  /// In en, this message translates to:
  /// **'Hidden'**
  String get hiddenApps;

  /// No description provided for @hiddenNotice.
  ///
  /// In en, this message translates to:
  /// **'Hidden. Restore in Edition → Directory → Folders.'**
  String get hiddenNotice;

  /// No description provided for @hideApp.
  ///
  /// In en, this message translates to:
  /// **'Hide app'**
  String get hideApp;

  /// No description provided for @ibukiHint.
  ///
  /// In en, this message translates to:
  /// **'Ibuki Tonami'**
  String get ibukiHint;

  /// No description provided for @iconsHint.
  ///
  /// In en, this message translates to:
  /// **'Show app icons'**
  String get iconsHint;

  /// No description provided for @index.
  ///
  /// In en, this message translates to:
  /// **'Index'**
  String get index;

  /// No description provided for @indexUpHint.
  ///
  /// In en, this message translates to:
  /// **'↑ Index · → Today'**
  String get indexUpHint;

  /// No description provided for @indexWidthHint.
  ///
  /// In en, this message translates to:
  /// **'List width'**
  String get indexWidthHint;

  /// No description provided for @installProvider.
  ///
  /// In en, this message translates to:
  /// **'Install the provider or turn on its work profile'**
  String get installProvider;

  /// No description provided for @invalidTags.
  ///
  /// In en, this message translates to:
  /// **'Keep a display name and limit each alias to 64 characters'**
  String get invalidTags;

  /// No description provided for @issue.
  ///
  /// In en, this message translates to:
  /// **'Issue'**
  String get issue;

  /// No description provided for @languageHint.
  ///
  /// In en, this message translates to:
  /// **'Notes and menus'**
  String get languageHint;

  /// No description provided for @languageName.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageName;

  /// No description provided for @desktopPaperHint.
  ///
  /// In en, this message translates to:
  /// **'Paper texture and pink wash'**
  String get desktopPaperHint;

  /// No description provided for @paperTextureHint.
  ///
  /// In en, this message translates to:
  /// **'Home and lock screen'**
  String get paperTextureHint;

  /// No description provided for @paperFoil.
  ///
  /// In en, this message translates to:
  /// **'Foil'**
  String get paperFoil;

  /// No description provided for @paperCotton.
  ///
  /// In en, this message translates to:
  /// **'Cotton'**
  String get paperCotton;

  /// No description provided for @desktopBubblesHint.
  ///
  /// In en, this message translates to:
  /// **'Let existing bubbles drift away'**
  String get desktopBubblesHint;

  /// No description provided for @liveWallpaperHint.
  ///
  /// In en, this message translates to:
  /// **'System wallpaper preview'**
  String get liveWallpaperHint;

  /// No description provided for @loadEventsFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load events'**
  String get loadEventsFailed;

  /// No description provided for @loadShortcutsFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load shortcuts'**
  String get loadShortcutsFailed;

  /// No description provided for @loopHint.
  ///
  /// In en, this message translates to:
  /// **'Wrap between first and last'**
  String get loopHint;

  /// No description provided for @mainTitle.
  ///
  /// In en, this message translates to:
  /// **'Main title'**
  String get mainTitle;

  /// No description provided for @manage.
  ///
  /// In en, this message translates to:
  /// **'Manage {name}'**
  String manage(String name);

  /// No description provided for @manageApps.
  ///
  /// In en, this message translates to:
  /// **'Manage apps'**
  String get manageApps;

  /// No description provided for @mediaUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Media app unavailable'**
  String get mediaUnavailable;

  /// No description provided for @menusHint.
  ///
  /// In en, this message translates to:
  /// **'Actions and editors'**
  String get menusHint;

  /// No description provided for @motionHint.
  ///
  /// In en, this message translates to:
  /// **'Navigation and animations'**
  String get motionHint;

  /// No description provided for @rateHint.
  ///
  /// In en, this message translates to:
  /// **'Higher rates use more power'**
  String get rateHint;

  /// No description provided for @rateUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Display mode unavailable. Try again on the home screen.'**
  String get rateUnavailable;

  /// No description provided for @moveDown.
  ///
  /// In en, this message translates to:
  /// **'Move down'**
  String get moveDown;

  /// No description provided for @moveUp.
  ///
  /// In en, this message translates to:
  /// **'Move up'**
  String get moveUp;

  /// No description provided for @music.
  ///
  /// In en, this message translates to:
  /// **'Music'**
  String get music;

  /// No description provided for @musicPlayer.
  ///
  /// In en, this message translates to:
  /// **'Music player'**
  String get musicPlayer;

  /// No description provided for @musicPlayerHint.
  ///
  /// In en, this message translates to:
  /// **'When no media is active'**
  String get musicPlayerHint;

  /// No description provided for @names.
  ///
  /// In en, this message translates to:
  /// **'Names'**
  String get names;

  /// No description provided for @nameTagsHint.
  ///
  /// In en, this message translates to:
  /// **'The first tag is the display name. The others are aliases. Tap to edit or hold to reorder.'**
  String get nameTagsHint;

  /// No description provided for @nameTaken.
  ///
  /// In en, this message translates to:
  /// **'Name already in use'**
  String get nameTaken;

  /// No description provided for @navigationHint.
  ///
  /// In en, this message translates to:
  /// **'Auto navigation'**
  String get navigationHint;

  /// No description provided for @newFolder.
  ///
  /// In en, this message translates to:
  /// **'＋  New folder'**
  String get newFolder;

  /// No description provided for @noActivity.
  ///
  /// In en, this message translates to:
  /// **'No activity recorded today'**
  String get noActivity;

  /// No description provided for @noAppsToAdd.
  ///
  /// In en, this message translates to:
  /// **'No apps to add'**
  String get noAppsToAdd;

  /// No description provided for @noCalendars.
  ///
  /// In en, this message translates to:
  /// **'No calendars available'**
  String get noCalendars;

  /// No description provided for @noEvents.
  ///
  /// In en, this message translates to:
  /// **'No events for this day'**
  String get noEvents;

  /// No description provided for @noMusicPlayers.
  ///
  /// In en, this message translates to:
  /// **'No music players found'**
  String get noMusicPlayers;

  /// No description provided for @noPublishedShortcuts.
  ///
  /// In en, this message translates to:
  /// **'This app has no shortcuts'**
  String get noPublishedShortcuts;

  /// No description provided for @noShortcuts.
  ///
  /// In en, this message translates to:
  /// **'No shortcuts available'**
  String get noShortcuts;

  /// No description provided for @notesHint.
  ///
  /// In en, this message translates to:
  /// **'Explanatory text'**
  String get notesHint;

  /// No description provided for @noWidgetMatches.
  ///
  /// In en, this message translates to:
  /// **'No matching widgets'**
  String get noWidgetMatches;

  /// No description provided for @ongoing.
  ///
  /// In en, this message translates to:
  /// **'Ongoing'**
  String get ongoing;

  /// No description provided for @openFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open {name}'**
  String openFailed(String name);

  /// No description provided for @orderHint.
  ///
  /// In en, this message translates to:
  /// **'Check to show. Drag the handles to reorder.'**
  String get orderHint;

  /// No description provided for @outsideIndex.
  ///
  /// In en, this message translates to:
  /// **'Outside Index'**
  String get outsideIndex;

  /// No description provided for @parallaxHint.
  ///
  /// In en, this message translates to:
  /// **'Depth of movement'**
  String get parallaxHint;

  /// No description provided for @pause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get pause;

  /// No description provided for @pickPlayer.
  ///
  /// In en, this message translates to:
  /// **'Choose player  ↗'**
  String get pickPlayer;

  /// No description provided for @pickWidget.
  ///
  /// In en, this message translates to:
  /// **'Choose a system widget'**
  String get pickWidget;

  /// No description provided for @pinSearch.
  ///
  /// In en, this message translates to:
  /// **'Name, pinyin or alias'**
  String get pinSearch;

  /// No description provided for @play.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get play;

  /// No description provided for @playerSourceHint.
  ///
  /// In en, this message translates to:
  /// **'Current media opens in its own app.'**
  String get playerSourceHint;

  /// No description provided for @privateSpace.
  ///
  /// In en, this message translates to:
  /// **'Private space'**
  String get privateSpace;

  /// No description provided for @profile.
  ///
  /// In en, this message translates to:
  /// **'Profile {name}'**
  String profile(String name);

  /// No description provided for @rebindWidget.
  ///
  /// In en, this message translates to:
  /// **'Bind widget again'**
  String get rebindWidget;

  /// No description provided for @refresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get refresh;

  /// No description provided for @removeShortcut.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get removeShortcut;

  /// No description provided for @removeWidget.
  ///
  /// In en, this message translates to:
  /// **'Remove widget'**
  String get removeWidget;

  /// No description provided for @rename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get rename;

  /// No description provided for @resize.
  ///
  /// In en, this message translates to:
  /// **'Resize height'**
  String get resize;

  /// No description provided for @restore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get restore;

  /// No description provided for @restoreName.
  ///
  /// In en, this message translates to:
  /// **'Restore original name'**
  String get restoreName;

  /// No description provided for @restoreText.
  ///
  /// In en, this message translates to:
  /// **'Restore text'**
  String get restoreText;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'{name} · Retry'**
  String retry(String name);

  /// No description provided for @retryAction.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retryAction;

  /// No description provided for @samplingHint.
  ///
  /// In en, this message translates to:
  /// **'Higher rates use more power'**
  String get samplingHint;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @saveCheck.
  ///
  /// In en, this message translates to:
  /// **'Save ✓'**
  String get saveCheck;

  /// No description provided for @saveNameFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the name'**
  String get saveNameFailed;

  /// No description provided for @saving.
  ///
  /// In en, this message translates to:
  /// **'Saving…'**
  String get saving;

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// No description provided for @searchProvider.
  ///
  /// In en, this message translates to:
  /// **'Search by name or package'**
  String get searchProvider;

  /// No description provided for @searchWidthHint.
  ///
  /// In en, this message translates to:
  /// **'List width'**
  String get searchWidthHint;

  /// No description provided for @season.
  ///
  /// In en, this message translates to:
  /// **'Season'**
  String get season;

  /// No description provided for @sensitivityHint.
  ///
  /// In en, this message translates to:
  /// **'Edge swipe'**
  String get sensitivityHint;

  /// No description provided for @shadowsHint.
  ///
  /// In en, this message translates to:
  /// **'Show branch shadows'**
  String get shadowsHint;

  /// No description provided for @shortcutGone.
  ///
  /// In en, this message translates to:
  /// **'Shortcut no longer available'**
  String get shortcutGone;

  /// No description provided for @shortcutLayoutHint.
  ///
  /// In en, this message translates to:
  /// **'Arrange home shortcuts'**
  String get shortcutLayoutHint;

  /// No description provided for @shortcuts.
  ///
  /// In en, this message translates to:
  /// **'Shortcuts'**
  String get shortcuts;

  /// No description provided for @shortcutsDefaultRequired.
  ///
  /// In en, this message translates to:
  /// **'Set this launcher as your default home to view app shortcuts.'**
  String get shortcutsDefaultRequired;

  /// No description provided for @shortcutsHint.
  ///
  /// In en, this message translates to:
  /// **'Tap a shortcut to replace it'**
  String get shortcutsHint;

  /// No description provided for @shortcutsUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Shortcuts unavailable here'**
  String get shortcutsUnsupported;

  /// No description provided for @stepsSinceBoot.
  ///
  /// In en, this message translates to:
  /// **'Steps since boot'**
  String get stepsSinceBoot;

  /// No description provided for @stepsToday.
  ///
  /// In en, this message translates to:
  /// **'Steps today'**
  String get stepsToday;

  /// No description provided for @sunHint.
  ///
  /// In en, this message translates to:
  /// **'Shadow direction'**
  String get sunHint;

  /// No description provided for @switchHint.
  ///
  /// In en, this message translates to:
  /// **'Go straight between Index and Search'**
  String get switchHint;

  /// No description provided for @systemWidget.
  ///
  /// In en, this message translates to:
  /// **'System widget'**
  String get systemWidget;

  /// No description provided for @tagTooLong.
  ///
  /// In en, this message translates to:
  /// **'Tag too long'**
  String get tagTooLong;

  /// No description provided for @timeFormatHint.
  ///
  /// In en, this message translates to:
  /// **'Time format'**
  String get timeFormatHint;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @todayHint.
  ///
  /// In en, this message translates to:
  /// **'Built-in widgets'**
  String get todayHint;

  /// No description provided for @todayUpHint.
  ///
  /// In en, this message translates to:
  /// **'↑ Today · → Index'**
  String get todayUpHint;

  /// No description provided for @tokyo.
  ///
  /// In en, this message translates to:
  /// **'Tokyo'**
  String get tokyo;

  /// No description provided for @unavailable.
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get unavailable;

  /// No description provided for @uninstallApp.
  ///
  /// In en, this message translates to:
  /// **'Uninstall app'**
  String get uninstallApp;

  /// No description provided for @unknownTitle.
  ///
  /// In en, this message translates to:
  /// **'Unknown title'**
  String get unknownTitle;

  /// No description provided for @unsupportedActivity.
  ///
  /// In en, this message translates to:
  /// **'Activity tracking is unsupported'**
  String get unsupportedActivity;

  /// No description provided for @untitledEvent.
  ///
  /// In en, this message translates to:
  /// **'Untitled event'**
  String get untitledEvent;

  /// No description provided for @useLocation.
  ///
  /// In en, this message translates to:
  /// **'Use current location'**
  String get useLocation;

  /// No description provided for @verticalCaption.
  ///
  /// In en, this message translates to:
  /// **'Vertical caption'**
  String get verticalCaption;

  /// No description provided for @wallpaperHint.
  ///
  /// In en, this message translates to:
  /// **'Depth, light and shadows'**
  String get wallpaperHint;

  /// No description provided for @weather.
  ///
  /// In en, this message translates to:
  /// **'Weather'**
  String get weather;

  /// No description provided for @widgetHeight.
  ///
  /// In en, this message translates to:
  /// **'Widget height'**
  String get widgetHeight;

  /// No description provided for @widgetOrderHint.
  ///
  /// In en, this message translates to:
  /// **'Arrange desktop and system widgets'**
  String get widgetOrderHint;

  /// No description provided for @workProfile.
  ///
  /// In en, this message translates to:
  /// **'Work profile'**
  String get workProfile;

  /// No description provided for @healthAccess.
  ///
  /// In en, this message translates to:
  /// **'Use Health Connect to view today’s steps and distance.'**
  String get healthAccess;

  /// No description provided for @counterAccess.
  ///
  /// In en, this message translates to:
  /// **'Use the step counter to see steps since boot.'**
  String get counterAccess;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get loading;

  /// No description provided for @stepCounter.
  ///
  /// In en, this message translates to:
  /// **'Step counter ↗'**
  String get stepCounter;
}

class _DesktopStringsDelegate extends LocalizationsDelegate<DesktopStrings> {
  const _DesktopStringsDelegate();

  @override
  Future<DesktopStrings> load(Locale locale) {
    return SynchronousFuture<DesktopStrings>(lookupDesktopStrings(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_DesktopStringsDelegate old) => false;
}

DesktopStrings lookupDesktopStrings(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return DesktopStringsEn();
    case 'zh':
      return DesktopStringsZh();
  }

  throw FlutterError(
    'DesktopStrings.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
