/// Sunucudan gelen sosyal verilerin modelleri.
class Profile {
  final String id;
  final String username;
  final String fullName;
  final String bio;
  final String school;
  final String? avatarUrl;
  final bool isPrivate;
  final bool showStats;
  final int followers;
  final int following;
  final int posts;
  final int termsVersion;

  const Profile({
    required this.id,
    required this.username,
    this.fullName = '',
    this.bio = '',
    this.school = '',
    this.avatarUrl,
    this.isPrivate = true,
    this.showStats = true,
    this.followers = 0,
    this.following = 0,
    this.posts = 0,
    this.termsVersion = 0,
  });

  String get displayName => fullName.isEmpty ? username : fullName;

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
        id: j['id'] as String,
        username: (j['username'] as String?) ?? '',
        fullName: (j['full_name'] as String?) ?? '',
        bio: (j['bio'] as String?) ?? '',
        school: (j['school'] as String?) ?? '',
        avatarUrl: j['avatar_url'] as String?,
        isPrivate: (j['is_private'] as bool?) ?? true,
        showStats: (j['show_stats'] as bool?) ?? true,
        followers: (j['followers_count'] as int?) ?? 0,
        following: (j['following_count'] as int?) ?? 0,
        posts: (j['posts_count'] as int?) ?? 0,
        termsVersion: (j['terms_version'] as int?) ?? 0,
      );
}

/// Kullanıcı ile benim aramdaki takip durumu.
enum FollowState { none, pending, following, self }

class Post {
  final String id;
  final String userId;
  final String username;
  final String fullName;
  final String? avatarUrl;
  final String? subjectId;
  final String topicTitle;
  final String body;
  final List<String> images;
  int likeCount;
  int commentCount;
  final DateTime createdAt;
  bool liked;
  final bool hidden;

  Post({
    required this.id,
    required this.userId,
    required this.username,
    required this.fullName,
    this.avatarUrl,
    this.subjectId,
    required this.topicTitle,
    required this.body,
    required this.images,
    required this.likeCount,
    required this.commentCount,
    required this.createdAt,
    required this.liked,
    this.hidden = false,
  });

  String get displayName => fullName.isEmpty ? username : fullName;

  factory Post.fromJson(Map<String, dynamic> j) => Post(
        id: j['id'] as String,
        userId: j['user_id'] as String,
        username: (j['username'] as String?) ?? '',
        fullName: (j['full_name'] as String?) ?? '',
        avatarUrl: j['avatar_url'] as String?,
        subjectId: j['subject_id'] as String?,
        topicTitle: (j['topic_title'] as String?) ?? '',
        body: (j['body'] as String?) ?? '',
        images: ((j['images'] as List?) ?? []).map((e) => e as String).toList(),
        likeCount: (j['like_count'] as int?) ?? 0,
        commentCount: (j['comment_count'] as int?) ?? 0,
        createdAt: DateTime.parse(j['created_at'] as String).toLocal(),
        liked: (j['liked'] as bool?) ?? false,
        hidden: (j['hidden'] as bool?) ?? false,
      );
}

class Comment {
  final String id;
  final String userId;
  final String username;
  final String? avatarUrl;
  final String body;
  final DateTime createdAt;

  const Comment({
    required this.id,
    required this.userId,
    required this.username,
    this.avatarUrl,
    required this.body,
    required this.createdAt,
  });

  factory Comment.fromJson(Map<String, dynamic> j) {
    final p = (j['profiles'] as Map<String, dynamic>?) ?? const {};
    return Comment(
      id: j['id'] as String,
      userId: j['user_id'] as String,
      username: (p['username'] as String?) ?? '',
      avatarUrl: p['avatar_url'] as String?,
      body: j['body'] as String,
      createdAt: DateTime.parse(j['created_at'] as String).toLocal(),
    );
  }
}

class AppNotification {
  final int id;
  final String type;
  final String actorId;
  final String actorUsername;
  final String? actorAvatar;
  final String? postId;
  final String? preview;
  final bool read;
  final DateTime createdAt;

  const AppNotification({
    required this.id,
    required this.type,
    required this.actorId,
    required this.actorUsername,
    this.actorAvatar,
    this.postId,
    this.preview,
    required this.read,
    required this.createdAt,
  });

  factory AppNotification.fromJson(Map<String, dynamic> j) {
    final p = (j['actor'] as Map<String, dynamic>?) ?? const {};
    return AppNotification(
      id: j['id'] as int,
      type: j['type'] as String,
      actorId: j['actor_id'] as String,
      actorUsername: (p['username'] as String?) ?? '',
      actorAvatar: p['avatar_url'] as String?,
      postId: j['post_id'] as String?,
      preview: j['preview'] as String?,
      read: (j['read'] as bool?) ?? false,
      createdAt: DateTime.parse(j['created_at'] as String).toLocal(),
    );
  }

  String get text => switch (type) {
        'follow_request' => 'seni takip etmek istiyor',
        'follow' => 'seni takip etmeye başladı',
        'follow_accepted' => 'takip isteğini kabul etti',
        'like' => 'paylaşımını beğendi',
        'comment' => 'yorum yaptı: ${preview ?? ''}',
        _ => '',
      };
}

class LeaderRow {
  final String userId;
  final String username;
  final String fullName;
  final String? avatarUrl;
  final int seconds;

  const LeaderRow({
    required this.userId,
    required this.username,
    required this.fullName,
    this.avatarUrl,
    required this.seconds,
  });

  factory LeaderRow.fromJson(Map<String, dynamic> j) => LeaderRow(
        userId: j['user_id'] as String,
        username: (j['username'] as String?) ?? '',
        fullName: (j['full_name'] as String?) ?? '',
        avatarUrl: j['avatar_url'] as String?,
        seconds: ((j['seconds'] as num?) ?? 0).toInt(),
      );
}

String timeAgo(DateTime t) {
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return 'şimdi';
  if (d.inMinutes < 60) return '${d.inMinutes} dk';
  if (d.inHours < 24) return '${d.inHours} sa';
  if (d.inDays < 7) return '${d.inDays} g';
  if (d.inDays < 365) return '${d.inDays ~/ 7} hf';
  return '${d.inDays ~/ 365} y';
}
