import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../ui.dart';
import 'social_models.dart';
import 'social_service.dart';
import 'social_widgets.dart';

/// Kullanıcı adına ya da isme göre kişi arama.
class UserSearchScreen extends StatefulWidget {
  const UserSearchScreen({super.key});

  @override
  State<UserSearchScreen> createState() => _UserSearchScreenState();
}

class _UserSearchScreenState extends State<UserSearchScreen> {
  Timer? _t;
  String _q = '';
  List<Profile> _results = [];
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  void _changed(String v) {
    _q = v;
    _t?.cancel();
    if (v.trim().length < 2) {
      setState(() {
        _results = [];
        _loading = false;
      });
      return;
    }
    setState(() => _loading = true);
    _t = Timer(const Duration(milliseconds: 350), () async {
      try {
        final r = await context.read<SocialService>().searchUsers(v);
        if (mounted && _q == v) {
          setState(() {
            _results = r;
            _loading = false;
            _error = null;
          });
        }
      } catch (e) {
        if (mounted) {
          setState(() {
            _loading = false;
            _error = socialError(e);
          });
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final me = context.read<SocialService>().uid;
    final list = _results.where((p) => p.id != me).toList();
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsets.only(right: 16),
          child: TextField(
            autofocus: true,
            autocorrect: false,
            onChanged: _changed,
            decoration: const InputDecoration(
              hintText: 'Kullanıcı adı ya da isim',
              prefixIcon: Icon(Icons.person_search_rounded),
              contentPadding: EdgeInsets.symmetric(vertical: 12),
            ),
          ),
        ),
      ),
      body: _q.trim().length < 2
          ? const EmptyState(
              icon: Icons.group_add_rounded,
              title: 'Arkadaşlarını bul',
              text: 'Kullanıcı adını ya da ismini yaz, profiline girip takip isteği gönder.',
            )
          : _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? EmptyState(icon: Icons.cloud_off_rounded, title: _error!)
                  : list.isEmpty
                      ? const EmptyState(icon: Icons.search_off_rounded, title: 'Kimse bulunamadı')
                      : ListView.builder(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          itemCount: list.length,
                          itemBuilder: (_, i) => UserTile(profile: list[i]),
                        ),
    );
  }
}
