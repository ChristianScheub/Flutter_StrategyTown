// "About & legal", opened from the start screen: privacy policy, legal notice, map data and credits, and the
// licences of the packages. One window with a page inside: "‹", Escape and the back button of a phone lead one
// level back. All words are in the translations file; privacy policy and legal notice stand there in German and
// English, whatever the language of the app, and the public page web/privacy.html says the same.
import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/app_texts.dart';
import '../../services/developer_mode.dart';
import '../../services/store/full_version.dart';
import '../../ui3d/hud/hud_style.dart';
import '../../ui3d/hud/hud_window.dart';
import '../../ui3d/hud/report_page.dart';
import '../../ui3d/hud/version_line.dart';

export '../../services/app_info.dart' show appVersion;

/// The parts of the privacy policy and of the legal notice, in the order shown.
const privacyParts = ['intro', 'controller', 'device', 'store', 'web', 'contact', 'rights', 'objection', 'changes'];
const imprintParts = ['provider', 'contact'];

/// The parts of the privacy policy that read otherwise in a build that sells the full version (section "privacyStore").
/// The public page carries these, as the stores link to it.
const storePrivacyParts = ['intro', 'store', 'changes'];
const _creditParts = ['earth', 'terrain', 'art', 'fonts'];

/// The smallest size of what one taps here.
const _touch = 48.0;

/// The fonts the app brings with it, which Flutter does not collect with the packages: name and licence file.
const _fontLicences = {
  'about:materialIcons': 'assets/licences/MaterialIcons_LICENSE.txt',
  'about:roboto': 'assets/licences/Roboto_LICENSE.txt',
};

/// What the licence page lists: what Flutter has collected from the packages, and the fonts.
Stream<LicenseEntry> appLicences() async* {
  yield* LicenseRegistry.licenses;
  for (final MapEntry(key: name, value: file) in _fontLicences.entries) {
    yield LicenseEntryWithLineBreaks([tr(name)], await rootBundle.loadString(file));
  }
}

enum _Page { start, report, privacy, imprint, credits, licences }

class AboutWindow extends StatefulWidget {
  /// Where the licences come from (null: [appLicences]).
  final Stream<LicenseEntry> Function()? licences;

  const AboutWindow({super.key, this.licences});

  static Future<void> open(BuildContext context) => HudWindow.show(context, const AboutWindow());

  @override
  State<AboutWindow> createState() => _AboutWindowState();
}

class _AboutWindowState extends State<AboutWindow> {
  final _focus = FocusNode();
  _Page _page = _Page.start;

  /// The package whose licence text is shown (null: the list of packages).
  String? _package;

  /// The language of the legal texts, kept from page to page: the device's if it is German, else English.
  late String _language = WidgetsBinding.instance.platformDispatcher.locale.languageCode == 'de' ? 'de' : 'en';

  /// Taps on "English" in the legal notice; [_developerTaps] in a row switch the developer mode.
  int _englishTaps = 0;
  static const _developerTaps = 10;

  /// Each package with the texts of its licences.
  late final Future<Map<String, List<LicenseEntry>>> _licences = _collect();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  Future<Map<String, List<LicenseEntry>>> _collect() async {
    final found = <String, List<LicenseEntry>>{};
    await for (final entry in (widget.licences ?? appLicences)()) {
      for (final package in entry.packages) {
        (found[package] ??= []).add(entry);
      }
    }
    return {for (final name in found.keys.toList()..sort()) name: found[name]!};
  }

  void _show(_Page page, [String? package]) {
    setState(() {
      _page = page;
      _package = package;
      _englishTaps = 0;
    });
    _focus.requestFocus();
  }

  void _back() => _package != null ? _show(_Page.licences) : _show(_Page.start);

  String get _title => switch (_page) {
        _Page.start => context.t('about:title'),
        _Page.report => context.t('report:title'),
        _Page.privacy => context.t('privacy:$_language.title'),
        _Page.imprint => context.t('imprint:$_language.title'),
        _Page.credits => context.t('about:credits'),
        _Page.licences => _package ?? context.t('about:licences'),
      };

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: _page == _Page.start,
        onPopInvokedWithResult: (popped, _) {
          if (!popped) _back();
        },
        child: HudWindow(
          title: _title,
          icon: Icons.info_outline,
          buttonSize: _touch,
          focusNode: _focus,
          onBack: _page == _Page.start ? null : _back,
          child: switch (_page) {
            _Page.start => _start(),
            _Page.report => const ReportProblemPage(),
            _Page.privacy => _legal('privacy', privacyParts),
            _Page.imprint => _legal('imprint', imprintParts),
            _Page.credits => _text([for (final id in _creditParts) ('credits:$id.title', 'credits:$id.text')]),
            _Page.licences => _licencePage(),
          },
        ),
      );

  Widget _start() => ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 12), children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            // The name of the game, as on the start screen.
            Text(context.t('start:title').replaceAll('\n', ' '),
                style: const TextStyle(color: HudStyle.text, fontSize: 16, fontWeight: FontWeight.w800)),
            Text(versionLine(context),
                style: const TextStyle(color: HudStyle.muted, fontSize: 14)),
          ]),
        ),
        _Row(key: const ValueKey('about-report'), title: context.t('report:title'), onTap: () => _show(_Page.report)),
        for (final page in const [_Page.privacy, _Page.imprint, _Page.credits, _Page.licences])
          _Row(key: ValueKey('about-${page.name}'), title: context.t('about:${page.name}'), onTap: () => _show(page)),
      ]);

  static String _sectionOf(String section, String id) =>
      section == 'privacy' && FullVersion.instance.value.sells && storePrivacyParts.contains(id) ? 'privacyStore' : section;

  /// A legal text with the choice of its language over it.
  Widget _legal(String section, List<String> parts) => _text(
        [
          for (final id in parts)
            (
              '${_sectionOf(section, id)}:$_language.$id.title',
              '${_sectionOf(section, id)}:$_language.$id.text'
            )
        ],
        key: ValueKey('about-$section-$_language'),
        top: Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: HudSegments<String>(
            values: const ['de', 'en'],
            selected: _language,
            label: (v) => context.t(v == 'de' ? 'about:german' : 'about:english'),
            keyOf: (v) => ValueKey('about-language-$v'),
            onChanged: (v) {
              setState(() => _language = v);
              if (section == 'imprint') _countTap(v);
            },
          ),
        ),
      );

  void _countTap(String language) {
    _englishTaps = language == 'en' ? _englishTaps + 1 : 0;
    if (_englishTaps < _developerTaps) return;
    _englishTaps = 0;
    DeveloperMode.instance.toggle();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          content: Text(context.t(DeveloperMode.instance.value ? 'about:developerOn' : 'about:developerOff'))));
  }

  Widget _text(List<(String, String)> parts, {Key? key, Widget? top}) => SingleChildScrollView(
        key: key,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ?top,
          // Selectable, so that addresses and links can be copied.
          SelectionArea(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final (title, text) in parts) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 14, bottom: 4),
                  child: Text(context.t(title),
                      style: const TextStyle(color: HudStyle.gold, fontSize: 15, fontWeight: FontWeight.w800)),
                ),
                Text(context.t(text), style: const TextStyle(color: HudStyle.text, fontSize: 14, height: 1.4)),
              ],
            ]),
          ),
        ]),
      );

  Widget _licencePage() => FutureBuilder<Map<String, List<LicenseEntry>>>(
        future: _licences,
        builder: (context, found) {
          if (found.hasError) {
            return Padding(
              padding: const EdgeInsets.all(20),
              child: Text(context.t('about:licencesFailed'), style: const TextStyle(color: HudStyle.text, fontSize: 14)),
            );
          }
          final licences = found.data;
          if (licences == null) return const Center(child: CircularProgressIndicator());
          final package = _package;
          if (package != null) {
            final paragraphs = [for (final entry in licences[package]!) ...[...entry.paragraphs, null]];
            return SelectionArea(
              child: ListView.builder(
                key: ValueKey('about-licence-$package'),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                itemCount: paragraphs.length,
                itemBuilder: (context, i) {
                  final p = paragraphs[i];
                  if (p == null) return const Divider(height: 28, color: HudStyle.rim);
                  final centred = p.indent == LicenseParagraph.centeredIndent;
                  return Padding(
                    padding: EdgeInsets.only(left: centred ? 0 : 12.0 * p.indent, bottom: 8),
                    child: Text(p.text,
                        textAlign: centred ? TextAlign.center : TextAlign.start,
                        style: const TextStyle(color: HudStyle.text, fontSize: 14, height: 1.35)),
                  );
                },
              ),
            );
          }
          final names = licences.keys.toList();
          return ListView.builder(
            // Keeps its place while the text of one licence is shown.
            key: const PageStorageKey('about-licence-list'),
            padding: const EdgeInsets.all(12),
            itemCount: names.length,
            itemBuilder: (context, i) => _Row(
              key: ValueKey('about-package-${names[i]}'),
              title: names[i],
              subtitle: context.t('about:licenceCount', count: licences[names[i]]!.length),
              onTap: () => _show(_Page.licences, names[i]),
            ),
          );
        },
      );
}

class _Row extends StatelessWidget {
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  const _Row({super.key, required this.title, this.subtitle, required this.onTap});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Material(
          color: const Color(0x0DFFFFFF),
          borderRadius: BorderRadius.circular(HudStyle.radius),
          child: InkWell(
            borderRadius: BorderRadius.circular(HudStyle.radius),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: _touch),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(title, style: const TextStyle(color: HudStyle.text, fontSize: 15, fontWeight: FontWeight.w700)),
                      if (subtitle != null) Text(subtitle!, style: const TextStyle(color: HudStyle.muted, fontSize: 14)),
                    ]),
                  ),
                  const Icon(Icons.chevron_right, color: HudStyle.gold, size: 22),
                ]),
              ),
            ),
          ),
        ),
      );
}
