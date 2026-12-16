import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models.dart';
import '../store.dart';
import 'social_models.dart';
import 'terms.dart';

/// Supabase projesi (yayınlanabilir anahtar; güvenlik veritabanı kurallarıyla sağlanır).
const supabaseUrl = 'https://hrsqzmbnuophfntcugjb.supabase.co';
const supabaseKey = 'sb_publishable_kEv020PnQD9x3tuCAqGFpw_MogsGkfD';

/// Hesap, takip, paylaşım, beğeni, yorum ve bildirim işlemleri.
class SocialService extends ChangeNotifier {
  SocialService();

  bool ready = false;
  Profile? me;
  int unread = 0;
  int pendingRequests = 0;
  StreamSubscription<AuthState>? _authSub;
  final Map<String, (String, DateTime)> _urlCache = {};

  SupabaseClient get _db => Supabase.instance.client;
  String? get uid => ready ? _db.auth.currentUser?.id : null;
  bool get signedIn => uid != null;
  bool get needsTerms => signedIn && me != null && me!.termsVersion < kTermsVersion;

  static Future<void> initialize() async {
    await Supabase.initialize(url: supabaseUrl, publishableKey: supabaseKey);
  }

  Future<void> start() async {
    try {
      _db.auth.currentSession; // erişilebilir mi?
      ready = true;
    } catch (e) {
      debugPrint('Supabase hazır değil: $e');
      return;
    }
    _authSub = _db.auth.onAuthStateChange.listen((s) async {
      if (s.event == AuthChangeEvent.signedOut) {
        me = null;
        unread = 0;
        pendingRequests = 0;
        notifyListeners();
      } else if (s.session != null && me == null) {
        await refreshMe();
      }
    });
    if (signedIn) await refreshMe();
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }

  // ------------------------------------------------------------ hesap
  Future<bool> usernameAvailable(String name) async {
    final r = await _db.rpc('username_available', params: {'name': name});
    return r == true;
  }

  /// true: oturum açıldı, false: e-posta onayı gerekiyor.
  Future<bool> signUp({
    required String email,
    required String password,
    required String username,
    required String fullName,
    String invite = '',
  }) async {
    final r = await _db.auth.signUp(
      email: email.trim(),
      password: password,
      data: {
        'username': username.toLowerCase(),
        'full_name': fullName.trim(),
        'terms_version': kTermsVersion,
        if (invite.trim().isNotEmpty) 'invite': invite.trim().toLowerCase().replaceAll('@', ''),
      },
    );
    if (r.session != null) {
      await refreshMe();
      return true;
    }
    return false;
  }

  Future<void> signIn(String email, String password) async {
    await _db.auth.signInWithPassword(email: email.trim(), password: password);
    await refreshMe();
  }

  Future<void> resetPassword(String email) => _db.auth.resetPasswordForEmail(email.trim());

  Future<void> signOut() async {
    await _db.auth.signOut();
    me = null;
    notifyListeners();
  }

  Future<void> deleteAccount() async {
    final id = uid;
    if (id == null) return;
    try {
      final rows = await _db.from('posts').select('images').eq('user_id', id);
      final paths = <String>[for (final r in rows) ...((r['images'] as List?) ?? []).cast<String>()];
      if (paths.isNotEmpty) await _db.storage.from('posts').remove(paths);
      await _db.storage.from('avatars').remove(['$id/avatar.jpg']);
    } catch (_) {}
    await _db.rpc('delete_my_account');
    await _db.auth.signOut();
    me = null;
    notifyListeners();
  }

  Future<void> acceptTerms() async {
    await _db.rpc('accept_terms', params: {'version': kTermsVersion});
    await refreshMe();
  }

  /// Paylaşımı bildir (telif, uygunsuz, spam, diğer).
  Future<void> report(String postId, String reason, {String? note}) async {
    try {
      await _db.from('reports').insert({'post_id': postId, 'reason': reason, 'note': note});
    } on PostgrestException catch (e) {
      if (e.code == '23505') return; // zaten bildirmiş
      rethrow;
    }
  }

  Future<void> refreshMe() async {
    final id = uid;
    if (id == null) return;
    try {
      final r = await _db.from('profiles').select().eq('id', id).maybeSingle();
      if (r != null) me = Profile.fromJson(r);
      await refreshCounts();
    } catch (e) {
      debugPrint('Profil alınamadı: $e');
    }
    notifyListeners();
  }

  Future<void> refreshCounts() async {
    final id = uid;
    if (id == null) return;
    try {
      final n = await _db.from('notifications').select('id').eq('user_id', id).eq('read', false);
      final p = await _db.from('follows').select('follower_id').eq('following_id', id).eq('status', 'pending');
      unread = n.length;
      pendingRequests = p.length;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> updateProfile(Map<String, dynamic> fields) async {
    final id = uid;
    if (id == null) return;
    await _db.from('profiles').update(fields).eq('id', id);
    await refreshMe();
  }

  Future<void> uploadAvatar(Uint8List bytes) async {
    final id = uid;
    if (id == null) return;
    final path = '$id/avatar.jpg';
    await _db.storage.from('avatars').uploadBinary(
          path,
          bytes,
          fileOptions: const FileOptions(upsert: true, contentType: 'image/jpeg'),
        );
    final url = '${_db.storage.from('avatars').getPublicUrl(path)}?v=${DateTime.now().millisecondsSinceEpoch}';
    await updateProfile({'avatar_url': url});
  }

  // ------------------------------------------------------------ kullanıcılar ve takip
  Future<List<Profile>> searchUsers(String q) async {
    final s = q.trim().toLowerCase().replaceAll(RegExp(r'[,%()*]'), '');
    if (s.isEmpty) return [];
    final rows = await _db
        .from('profiles')
        .select()
        .or('username.ilike.%$s%,full_name.ilike.%$s%')
        .order('followers_count', ascending: false)
        .limit(30);
    return rows.map(Profile.fromJson).toList();
  }

  Future<Profile?> profile(String id) async {
    final r = await _db.from('profiles').select().eq('id', id).maybeSingle();
    return r == null ? null : Profile.fromJson(r);
  }

  Future<FollowState> followState(String other) async {
    if (other == uid) return FollowState.self;
    final r = await _db
        .from('follows')
        .select('status')
        .eq('follower_id', uid!)
        .eq('following_id', other)
        .maybeSingle();
    if (r == null) return FollowState.none;
    return r['status'] == 'accepted' ? FollowState.following : FollowState.pending;
  }

  Future<FollowState> follow(String other) async {
    await _db.from('follows').insert({'following_id': other});
    final st = await followState(other);
    await refreshMe();
    return st;
  }

  Future<void> unfollow(String other) async {
    await _db.from('follows').delete().eq('follower_id', uid!).eq('following_id', other);
    await refreshMe();
  }

  Future<void> acceptRequest(String follower) async {
    await _db.from('follows').update({'status': 'accepted'}).eq('follower_id', follower).eq('following_id', uid!);
    await refreshMe();
  }

  /// İsteği reddet ya da takipçiyi çıkar.
  Future<void> removeFollower(String follower) async {
    await _db.from('follows').delete().eq('follower_id', follower).eq('following_id', uid!);
    await refreshMe();
  }

  Future<List<Profile>> requests() async {
    final rows = await _db
        .from('follows')
        .select('created_at, profiles!follows_follower_id_fkey(*)')
        .eq('following_id', uid!)
        .eq('status', 'pending')
        .order('created_at', ascending: false);
    return rows.map((r) => Profile.fromJson(r['profiles'] as Map<String, dynamic>)).toList();
  }

  Future<List<Profile>> followers(String userId) async {
    final rows = await _db
        .from('follows')
        .select('profiles!follows_follower_id_fkey(*)')
        .eq('following_id', userId)
        .eq('status', 'accepted')
        .limit(200);
    return rows.map((r) => Profile.fromJson(r['profiles'] as Map<String, dynamic>)).toList();
  }

  Future<List<Profile>> followingOf(String userId) async {
    final rows = await _db
        .from('follows')
        .select('profiles!follows_following_id_fkey(*)')
        .eq('follower_id', userId)
        .eq('status', 'accepted')
        .limit(200);
    return rows.map((r) => Profile.fromJson(r['profiles'] as Map<String, dynamic>)).toList();
  }

  // ------------------------------------------------------------ engelleme
  Future<bool> isBlockedByMe(String other) async {
    final r = await _db.from('blocks').select('blocked_id').eq('blocker_id', uid!).eq('blocked_id', other).maybeSingle();
    return r != null;
  }

  Future<void> block(String other) async {
    try {
      await _db.from('blocks').insert({'blocked_id': other});
    } on PostgrestException catch (e) {
      if (e.code != '23505') rethrow;
    }
    await refreshMe();
  }

  Future<void> unblock(String other) async {
    await _db.from('blocks').delete().eq('blocker_id', uid!).eq('blocked_id', other);
  }

  Future<List<Profile>> blockedUsers() async {
    final rows = await _db
        .from('blocks')
        .select('profiles!blocks_blocked_id_fkey(*)')
        .eq('blocker_id', uid!)
        .order('created_at', ascending: false);
    return rows.map((r) => Profile.fromJson(r['profiles'] as Map<String, dynamic>)).toList();
  }

  Future<bool> canView(String owner) async {
    final r = await _db.rpc('can_view', params: {'owner': owner});
    return r == true;
  }

  // ------------------------------------------------------------ paylaşımlar
  Future<List<Post>> feed(String mode, {DateTime? before, String? userId, int limit = 15}) async {
    final rows = await _db.rpc('feed', params: {
      'mode': mode,
      'before_ts': before?.toUtc().toIso8601String(),
      'lim': limit,
      'only_user': userId,
    });
    return (rows as List).map((e) => Post.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<Post?> post(String id) async {
    final r = await _db.from('posts').select('*, profiles(username, full_name, avatar_url)').eq('id', id).maybeSingle();
    if (r == null) return null;
    final p = r['profiles'] as Map<String, dynamic>;
    final liked = await _db.from('likes').select('post_id').eq('post_id', id).eq('user_id', uid!);
    return Post.fromJson({...r, ...p, 'liked': liked.isNotEmpty});
  }

  /// Fotoğrafları yükleyip paylaşımı oluşturur.
  Future<void> createPost({
    String? subjectId,
    required String topicTitle,
    required String body,
    required List<File> photos,
    void Function(int done, int total)? onProgress,
  }) async {
    final id = uid!;
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final paths = <String>[];
    try {
      for (var i = 0; i < photos.length; i++) {
        final f = photos[i];
        final ext = f.path.toLowerCase().endsWith('.png') ? 'png' : 'jpg';
        final path = '$id/${stamp}_$i.$ext';
        await _db.storage.from('posts').uploadBinary(
              path,
              await f.readAsBytes(),
              fileOptions: FileOptions(contentType: ext == 'png' ? 'image/png' : 'image/jpeg'),
            );
        paths.add(path);
        onProgress?.call(i + 1, photos.length);
      }
      await _db.from('posts').insert({
        'subject_id': subjectId,
        'topic_title': topicTitle,
        'body': body,
        'images': paths,
      });
    } catch (e) {
      if (paths.isNotEmpty) {
        try {
          await _db.storage.from('posts').remove(paths);
        } catch (_) {}
      }
      rethrow;
    }
    await refreshMe();
  }

  Future<void> deletePost(Post p) async {
    await _db.from('posts').delete().eq('id', p.id);
    if (p.images.isNotEmpty) {
      try {
        await _db.storage.from('posts').remove(p.images);
      } catch (_) {}
    }
    await refreshMe();
  }

  Future<void> toggleLike(Post p) async {
    final was = p.liked;
    p.liked = !was;
    p.likeCount += was ? -1 : 1;
    try {
      if (was) {
        await _db.from('likes').delete().eq('post_id', p.id).eq('user_id', uid!);
      } else {
        await _db.from('likes').insert({'post_id': p.id});
      }
    } catch (e) {
      p.liked = was;
      p.likeCount += was ? 1 : -1;
      rethrow;
    }
  }

  Future<List<Comment>> comments(String postId) async {
    final rows = await _db
        .from('comments')
        .select('id, user_id, body, created_at, profiles(username, avatar_url)')
        .eq('post_id', postId)
        .order('created_at')
        .limit(300);
    return rows.map(Comment.fromJson).toList();
  }

  Future<void> addComment(String postId, String body) =>
      _db.from('comments').insert({'post_id': postId, 'body': body.trim()});

  Future<void> deleteComment(String id) => _db.from('comments').delete().eq('id', id);

  /// Gizli depodaki fotoğraflar için geçici bağlantı (1 saat, önbellekli).
  Future<String?> imageUrl(String path) async {
    final c = _urlCache[path];
    if (c != null && c.$2.isAfter(DateTime.now())) return c.$1;
    try {
      final url = await _db.storage.from('posts').createSignedUrl(path, 3600);
      _urlCache[path] = (url, DateTime.now().add(const Duration(minutes: 55)));
      return url;
    } catch (_) {
      return null;
    }
  }

  Future<Uint8List> downloadImage(String path) => _db.storage.from('posts').download(path);

  // ------------------------------------------------------------ bildirimler
  Future<List<AppNotification>> notifications() async {
    final rows = await _db
        .from('notifications')
        .select('*, actor:profiles!notifications_actor_id_fkey(username, avatar_url)')
        .eq('user_id', uid!)
        .order('created_at', ascending: false)
        .limit(100);
    return rows.map(AppNotification.fromJson).toList();
  }

  Future<void> markAllRead() async {
    if (uid == null) return;
    await _db.from('notifications').update({'read': true}).eq('user_id', uid!).eq('read', false);
    unread = 0;
    notifyListeners();
  }

  // ------------------------------------------------------------ çalışma sıralaması
  /// Son 7 günün çalışma süresini sunucuya yazar (sıralama için).
  Future<void> syncStudy(AppStore store) async {
    if (uid == null) return;
    final now = DateTime.now();
    final rows = <Map<String, dynamic>>[];
    for (var i = 0; i < 7; i++) {
      final d = DateTime(now.year, now.month, now.day - i);
      final sec = store.secondsOn(d);
      if (sec > 0) rows.add({'day': dayKey(d), 'seconds': sec > 86400 ? 86400 : sec});
    }
    try {
      if (rows.isNotEmpty) await _db.from('study_days').upsert(rows, onConflict: 'user_id,day');
      final badges = store.earnedBadges.keys.toList()..sort();
      await _db.from('profiles').update({'badges': badges, 'streak': store.streak}).eq('id', uid!);
    } catch (e) {
      debugPrint('Çalışma süresi gönderilemedi: $e');
    }
  }

  // ------------------------------------------------------------ birlikte çalışma
  String? _studyingKey;
  DateTime? _lastBeat;

  /// Kronometre çalışırken arkadaşlara "şu an odakta" görünür (60 sn'de bir).
  Future<void> studyHeartbeat({required bool running, String? subject, DateTime? since}) async {
    if (uid == null) return;
    final key = running ? '$subject|${since?.millisecondsSinceEpoch}' : null;
    final now = DateTime.now();
    if (key == _studyingKey && (key == null || (_lastBeat != null && now.difference(_lastBeat!).inSeconds < 60))) return;
    _studyingKey = key;
    _lastBeat = now;
    try {
      await _db.from('profiles').update(running
          ? {
              'studying_subject': subject,
              'studying_since': (since ?? now).toUtc().toIso8601String(),
              'studying_seen': now.toUtc().toIso8601String(),
            }
          : {'studying_subject': null, 'studying_since': null, 'studying_seen': null}).eq('id', uid!);
    } catch (_) {}
  }

  Future<List<LivePerson>> studyingNow() async {
    final rows = await _db.rpc('studying_now');
    return (rows as List).map((e) => LivePerson.fromJson(e as Map<String, dynamic>)).toList();
  }

  // ------------------------------------------------------------ fakülte ligi
  Future<List<LeaderRow>> facultyLeaderboard() async {
    final rows = await _db.rpc('faculty_leaderboard');
    return (rows as List).map((e) => LeaderRow.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<List<FacultyRow>> facultyRanking() async {
    final rows = await _db.rpc('faculty_ranking');
    return (rows as List).map((e) => FacultyRow.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<List<String>> faculties() async {
    final rows = await _db.rpc('faculties');
    return (rows as List).map((e) => (e as Map<String, dynamic>)['faculty'] as String).toList();
  }

  /// "Defterime ekle" sayısını artırır (Öne çıkanlar için).
  Future<void> recordSave(String postId) async {
    try {
      await _db.from('saves').insert({'post_id': postId});
    } catch (_) {}
  }

  Future<List<LeaderRow>> leaderboard() async {
    final rows = await _db.rpc('weekly_leaderboard');
    return (rows as List).map((e) => LeaderRow.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<int> weeklySeconds(String userId) async {
    final since = DateTime.now().subtract(const Duration(days: 6));
    final rows = await _db.from('study_days').select('seconds').eq('user_id', userId).gte('day', dayKey(since));
    return rows.fold<int>(0, (a, r) => a + ((r['seconds'] as num?) ?? 0).toInt());
  }
}

/// Hata mesajlarını Türkçeleştirir.
String socialError(Object e) {
  if (e is AuthException) {
    return switch (e.code) {
      'invalid_credentials' => 'E-posta veya şifre hatalı',
      'user_already_exists' || 'email_exists' => 'Bu e-posta ile zaten bir hesap var',
      'email_not_confirmed' => 'E-postanı henüz onaylamadın. Gelen kutundaki bağlantıya tıkla.',
      'weak_password' => 'Şifre çok zayıf, en az 6 karakter kullan',
      'over_email_send_rate_limit' || 'over_request_rate_limit' => 'Çok fazla deneme yapıldı, biraz sonra tekrar dene',
      'validation_failed' => 'E-posta adresini kontrol et',
      _ => e.message,
    };
  }
  if (e is PostgrestException) {
    if (e.code == '23505') return 'Bu kullanıcı adı alınmış';
    if (e.code == '23514') return 'Girdiğin bilgi kurallara uymuyor';
    return 'Sunucu hatası: ${e.message}';
  }
  if (e is SocketException) return 'İnternet bağlantısı yok';
  final s = e.toString();
  if (s.contains('SocketException') || s.contains('ClientException')) return 'İnternet bağlantısı yok';
  return 'Bir şeyler ters gitti';
}
