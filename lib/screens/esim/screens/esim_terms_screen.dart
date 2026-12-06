import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../presentation/resourses/theme_colors.dart';
import '../../flight/ui/flight_widgets.dart';
import '../data/esim_models.dart';
import '../esim_api.dart';
import '../esim_text.dart';
import '../ui/esim_widgets.dart';

/// Экран условий продажи eSIM — `GET /pages/esim-terms` (markdown из CMS).
class EsimTermsScreen extends StatefulWidget {
  const EsimTermsScreen({super.key, this.slug});

  final String? slug;

  @override
  State<EsimTermsScreen> createState() => _EsimTermsScreenState();
}

class _EsimTermsScreenState extends State<EsimTermsScreen> {
  final _api = EsimApi();
  bool _loading = true;
  EsimApiError? _error;
  EsimTermsPage? _page;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final slug =
          widget.slug ?? EsimConfigStore.instance.value?.termsPage ?? 'esim-terms';
      final page = await _api.termsPage(slug);
      if (!mounted) return;
      setState(() {
        _page = page;
        _loading = false;
      });
    } on EsimApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = fDark(context);
    return Scaffold(
      backgroundColor: cScreen(d),
      appBar: AppBar(
        backgroundColor: cBar(d),
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: Icon(PhosphorIconsBold.arrowLeft, color: cText(d)),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text(
          _page?.title ?? et('esim.order.terms', 'eSIM satış şərtləri'),
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: cText(d),
          ),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: EsimErrorView(error: _error!, onRetry: _load))
              : SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                  child: _markdown(d, _page!.body),
                ),
    );
  }

  /// Лёгкий разбор markdown: заголовки `#`, списки `-`, абзацы. Полноценный
  /// рендер здесь не нужен — это юридический текст из CMS.
  Widget _markdown(bool d, String body) {
    final lines = body.replaceAll('\r\n', '\n').split('\n');
    final widgets = <Widget>[];
    for (final raw in lines) {
      final line = raw.trimRight();
      if (line.trim().isEmpty) {
        widgets.add(const SizedBox(height: 10));
        continue;
      }
      if (line.startsWith('### ')) {
        widgets.add(_heading(d, line.substring(4), 14.5));
      } else if (line.startsWith('## ')) {
        widgets.add(_heading(d, line.substring(3), 16));
      } else if (line.startsWith('# ')) {
        widgets.add(_heading(d, line.substring(2), 18));
      } else if (line.trimLeft().startsWith('- ') ||
          line.trimLeft().startsWith('* ')) {
        widgets.add(_bullet(d, line.trimLeft().substring(2)));
      } else {
        widgets.add(Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text(
            _inline(line),
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
              height: 1.5,
              color: cText2(d),
            ),
          ),
        ));
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: widgets,
    );
  }

  String _inline(String s) =>
      s.replaceAll('**', '').replaceAll('__', '').replaceAll('`', '');

  Widget _heading(bool d, String text, double size) => Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 6),
        child: Text(
          _inline(text),
          style: TextStyle(
            fontSize: size,
            fontWeight: FontWeight.w700,
            height: 1.3,
            color: cText(d),
          ),
        ),
      );

  Widget _bullet(bool d, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 5, left: 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 7, right: 9),
              child: Container(
                height: 4,
                width: 4,
                decoration: BoxDecoration(
                  color: cText3(d),
                  shape: BoxShape.circle,
                ),
              ),
            ),
            Expanded(
              child: Text(
                _inline(text),
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  height: 1.5,
                  color: cText2(d),
                ),
              ),
            ),
          ],
        ),
      );
}
