import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../theme.dart';
import '../ui.dart';
import '../widgets.dart';
import 'social_service.dart';
import 'terms.dart';

/// Kullanım koşulları / aydınlatma metni okuma ekranı.
class TermsScreen extends StatelessWidget {
  const TermsScreen({super.key, this.privacy = false});
  final bool privacy;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final sections = privacy ? privacySections : termsSections;
    return Scaffold(
      appBar: AppBar(),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
        children: [
          Text(privacy ? privacyTitle : termsTitle, style: tt.headlineSmall),
          const SizedBox(height: 4),
          Text('Sürüm $kTermsVersion', style: tt.bodySmall),
          const SizedBox(height: 12),
          for (final s in sections) ...[
            const SizedBox(height: 14),
            Text(s.title, style: tt.titleMedium),
            const SizedBox(height: 6),
            Text(s.body, style: tt.bodyMedium?.copyWith(height: 1.6)),
          ],
        ],
      ),
    );
  }
}

/// İki onay kutusu: koşullar + aydınlatma metni. Kayıtta ve eski hesaplarda kullanılır.
class TermsChecks extends StatelessWidget {
  const TermsChecks({super.key, required this.terms, required this.privacy, required this.onTerms, required this.onPrivacy});
  final bool terms, privacy;
  final ValueChanged<bool> onTerms, onPrivacy;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final link = tt.titleSmall?.copyWith(color: AppColors.primary, fontSize: 13.5, decoration: TextDecoration.underline);
    final plain = tt.bodyMedium?.copyWith(fontSize: 13.5, height: 1.45);

    Widget row(bool v, ValueChanged<bool> on, List<InlineSpan> spans) => InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => on(!v),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CheckCircle(done: v, size: 24, onTap: () => on(!v)),
                const SizedBox(width: 12),
                Expanded(child: Text.rich(TextSpan(children: spans))),
              ],
            ),
          ),
        );

    return Column(
      children: [
        row(terms, onTerms, [
          WidgetSpan(
            child: GestureDetector(
              onTap: () => push(context, const TermsScreen()),
              child: Text('Kullanım Koşulları ve Telif Sorumluluğu Beyanı', style: link),
            ),
          ),
          TextSpan(
            text: '\'nı okudum ve kabul ediyorum. Paylaştığım içeriklerin telif ve hukuki sorumluluğunun '
                'tamamen bana ait olduğunu, TUS kitapları gibi telifli materyalleri izinsiz paylaşmayacağımı biliyorum.',
            style: plain,
          ),
        ]),
        row(privacy, onPrivacy, [
          WidgetSpan(
            child: GestureDetector(
              onTap: () => push(context, const TermsScreen(privacy: true)),
              child: Text('Aydınlatma Metni', style: link),
            ),
          ),
          TextSpan(text: '\'ni okudum; verilerimin bu metinde belirtildiği şekilde işlenmesini kabul ediyorum.', style: plain),
        ]),
      ],
    );
  }
}

/// Koşulları henüz onaylamamış (eski) hesaplar için kart.
class TermsGate extends StatefulWidget {
  const TermsGate({super.key});

  @override
  State<TermsGate> createState() => _TermsGateState();
}

class _TermsGateState extends State<TermsGate> {
  bool _t = false, _p = false, _busy = false;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Center(child: IconBadge(Icons.gavel_rounded, color: AppColors.primary, size: 60)),
          const SizedBox(height: 14),
          Text('Devam etmeden önce', style: tt.titleLarge, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text('Paylaşım özelliklerini kullanmak için koşulları onaylaman gerekiyor.',
              style: tt.bodySmall, textAlign: TextAlign.center),
          const SizedBox(height: 14),
          TermsChecks(
            terms: _t,
            privacy: _p,
            onTerms: (v) => setState(() => _t = v),
            onPrivacy: (v) => setState(() => _p = v),
          ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: !_t || !_p || _busy
                ? null
                : () async {
                    setState(() => _busy = true);
                    try {
                      await context.read<SocialService>().acceptTerms();
                    } catch (e) {
                      if (context.mounted) snack(context, socialError(e));
                    }
                    if (mounted) setState(() => _busy = false);
                  },
            child: const Text('Onaylıyorum'),
          ),
        ],
      ),
    );
  }
}
