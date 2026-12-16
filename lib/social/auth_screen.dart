import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../theme.dart';
import '../ui.dart';
import '../widgets.dart';
import 'social_service.dart';
import 'terms_screen.dart';

/// Giriş yap / hesap oluştur.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, this.startWithSignUp = false});
  final bool startWithSignUp;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  late bool _signUp = widget.startWithSignUp;
  final _email = TextEditingController();
  final _pass = TextEditingController();
  final _user = TextEditingController();
  final _name = TextEditingController();
  final _invite = TextEditingController();
  bool _busy = false;
  bool _showPass = false;
  bool _terms = false;
  bool _privacy = false;
  String? _error;
  String? _userHint;
  bool? _userOk;
  Timer? _debounce;

  static final _userRe = RegExp(r'^[a-z0-9_.]{3,20}$');

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    _user.dispose();
    _name.dispose();
    _invite.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _onUsername(String v) {
    final lower = v.toLowerCase();
    if (lower != v) {
      _user.value = _user.value.copyWith(text: lower, selection: TextSelection.collapsed(offset: lower.length));
    }
    _debounce?.cancel();
    if (!_userRe.hasMatch(lower)) {
      setState(() {
        _userOk = null;
        _userHint = lower.isEmpty ? null : '3-20 karakter: küçük harf, rakam, _ ve . (Türkçe karakter yok)';
      });
      return;
    }
    setState(() {
      _userOk = null;
      _userHint = 'Kontrol ediliyor…';
    });
    _debounce = Timer(const Duration(milliseconds: 400), () async {
      try {
        final ok = await context.read<SocialService>().usernameAvailable(lower);
        if (!mounted || _user.text != lower) return;
        setState(() {
          _userOk = ok;
          _userHint = ok ? 'Bu kullanıcı adı boşta' : 'Bu kullanıcı adı alınmış';
        });
      } catch (_) {
        if (mounted) setState(() => _userHint = null);
      }
    });
  }

  Future<void> _submit() async {
    final svc = context.read<SocialService>();
    final email = _email.text.trim();
    final pass = _pass.text;
    setState(() => _error = null);
    if (!email.contains('@')) return setState(() => _error = 'Geçerli bir e-posta yaz');
    if (pass.length < 6) return setState(() => _error = 'Şifre en az 6 karakter olmalı');
    if (_signUp && !_userRe.hasMatch(_user.text)) return setState(() => _error = 'Kullanıcı adını kontrol et');
    if (_signUp && _userOk == false) return setState(() => _error = 'Bu kullanıcı adı alınmış');
    if (_signUp && (!_terms || !_privacy)) {
      return setState(() => _error = 'Devam etmek için Kullanım Koşulları ve Aydınlatma Metni\'ni onayla');
    }

    setState(() => _busy = true);
    try {
      if (_signUp) {
        final logged = await svc.signUp(
            email: email, password: pass, username: _user.text, fullName: _name.text, invite: _invite.text);
        if (!mounted) return;
        if (!logged) {
          await showDialog<void>(
            context: context,
            builder: (c) => AlertDialog(
              title: const Text('E-postanı onayla'),
              content: Text('$email adresine bir onay bağlantısı gönderdik. Bağlantıya tıkladıktan sonra buradan giriş yap.'),
              actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Tamam'))],
            ),
          );
          if (mounted) setState(() => _signUp = false);
          return;
        }
      } else {
        await svc.signIn(email, pass);
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => _error = socialError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _forgot() async {
    final email = _email.text.trim();
    if (!email.contains('@')) {
      setState(() => _error = 'Önce e-posta adresini yaz');
      return;
    }
    try {
      await context.read<SocialService>().resetPassword(email);
      if (mounted) snack(context, 'Şifre sıfırlama bağlantısı gönderildi');
    } catch (e) {
      if (mounted) setState(() => _error = socialError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final p = context.pal;
    return Scaffold(
      appBar: AppBar(),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
        children: [
          const Center(child: IconBadge(Icons.auto_stories_rounded, color: AppColors.primary, size: 72, filled: true)),
          const SizedBox(height: 20),
          Text(_signUp ? 'TUS topluluğuna katıl' : 'Tekrar hoş geldin',
              style: tt.headlineMedium, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(
            _signUp
                ? 'Notlarını paylaş, arkadaşlarını takip et, birlikte çalış.'
                : 'Hesabına giriş yap, akışını gör.',
            style: tt.bodySmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 26),
          PillToggle<bool>(
            options: const [(true, 'Hesap oluştur', null), (false, 'Giriş yap', null)],
            value: _signUp,
            onChanged: _busy ? null : (v) => setState(() {
                  _signUp = v;
                  _error = null;
                }),
          ),
          const SizedBox(height: 20),
          if (_signUp) ...[
            TextField(
              controller: _user,
              autocorrect: false,
              onChanged: _onUsername,
              decoration: InputDecoration(
                hintText: 'kullanıcı adı',
                prefixIcon: const Icon(Icons.alternate_email_rounded),
                suffixIcon: _userOk == null
                    ? null
                    : Icon(_userOk! ? Icons.check_circle_rounded : Icons.cancel_rounded,
                        color: _userOk! ? AppColors.green : AppColors.red),
              ),
            ),
            if (_userHint != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
                child: Text(_userHint!,
                    style: tt.bodySmall?.copyWith(
                        color: _userOk == true ? AppColors.green : (_userOk == false ? AppColors.red : p.muted))),
              ),
            const SizedBox(height: 12),
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(hintText: 'Ad soyad (isteğe bağlı)', prefixIcon: Icon(Icons.badge_outlined)),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _invite,
              autocorrect: false,
              decoration: const InputDecoration(
                hintText: 'Davet kodu (arkadaşının kullanıcı adı, isteğe bağlı)',
                prefixIcon: Icon(Icons.card_giftcard_rounded),
              ),
            ),
            const SizedBox(height: 12),
          ],
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            decoration: const InputDecoration(hintText: 'E-posta', prefixIcon: Icon(Icons.mail_outline_rounded)),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _pass,
            obscureText: !_showPass,
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              hintText: 'Şifre (en az 6 karakter)',
              prefixIcon: const Icon(Icons.lock_outline_rounded),
              suffixIcon: IconButton(
                icon: Icon(_showPass ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                onPressed: () => setState(() => _showPass = !_showPass),
              ),
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: AppCard(
                color: AppColors.red.withAlpha(p.isDark ? 45 : 22),
                border: false,
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline_rounded, color: AppColors.red, size: 20),
                    const SizedBox(width: 8),
                    Expanded(child: Text(_error!, style: tt.titleSmall?.copyWith(color: AppColors.red))),
                  ],
                ),
              ),
            ),
          if (_signUp) ...[
            const SizedBox(height: 14),
            TermsChecks(
              terms: _terms,
              privacy: _privacy,
              onTerms: (v) => setState(() => _terms = v),
              onPrivacy: (v) => setState(() => _privacy = v),
            ),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _busy || (_signUp && (!_terms || !_privacy)) ? null : _submit,
            child: _busy
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                : Text(_signUp ? 'Hesap oluştur' : 'Giriş yap'),
          ),
          if (!_signUp)
            TextButton(onPressed: _busy ? null : _forgot, child: const Text('Şifremi unuttum')),
          const SizedBox(height: 16),
          Text(
            'Defterindeki notlar telefonunda kalır. Sadece "Paylaş" dediklerin sunucuya gider ve '
            'yalnızca takip isteğini kabul ettiğin kişiler görür.',
            style: tt.bodySmall?.copyWith(height: 1.5),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
