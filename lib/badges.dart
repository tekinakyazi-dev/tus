import 'package:flutter/material.dart';

import 'theme.dart';

/// Rozet kataloğu. "server" olanları sunucu verir (kurucu, davetçi).
class BadgeInfo {
  final String id;
  final String title;
  final String desc;
  final IconData icon;
  final Color color;
  const BadgeInfo(this.id, this.title, this.desc, this.icon, this.color);
}

const badgeCatalog = <BadgeInfo>[
  BadgeInfo('kurucu', 'Kurucu üye', 'İlk 1000 kullanıcıdan biri', Icons.workspace_premium_rounded, Color(0xFFF2A900)),
  BadgeInfo('davetci', 'Davetçi', 'Bir arkadaşını davet etti', Icons.person_add_alt_1_rounded, AppColors.violet),
  BadgeInfo('davetci5', 'Topluluk kurucu', '5 arkadaşını davet etti', Icons.groups_rounded, AppColors.violet),
  BadgeInfo('davetci10', 'Elçi', '10 arkadaşını davet etti', Icons.campaign_rounded, AppColors.violet),
  BadgeInfo('seri7', '7 gün seri', 'Bir hafta hiç ara vermedi', Icons.local_fire_department_rounded, AppColors.orange),
  BadgeInfo('seri30', '30 gün seri', 'Bir ay hiç ara vermedi', Icons.local_fire_department_rounded, AppColors.red),
  BadgeInfo('seri100', '100 gün seri', 'Yüz gün aralıksız', Icons.whatshot_rounded, AppColors.red),
  BadgeInfo('tekrar100', '100 tekrar', '100 konu tekrarı yaptı', Icons.replay_rounded, AppColors.green),
  BadgeInfo('tekrar500', '500 tekrar', '500 konu tekrarı yaptı', Icons.replay_circle_filled_rounded, AppColors.teal),
  BadgeInfo('tumdersler', 'Tam tur', '11 dersin hepsinde tekrar yaptı', Icons.auto_stories_rounded, AppColors.primary),
  BadgeInfo('saat100', '100 saat', 'Toplam 100 saat çalıştı', Icons.schedule_rounded, AppColors.primary),
  BadgeInfo('saat500', '500 saat', 'Toplam 500 saat çalıştı', Icons.hourglass_full_rounded, AppColors.primaryDeep),
  BadgeInfo('kart100', 'Kart ustası', '100 bilgi kartı tekrarı', Icons.style_rounded, AppColors.pink),
  BadgeInfo('arsiv50', 'Arşivci', 'Defterine 50 fotoğraf ekledi', Icons.photo_library_rounded, AppColors.amber),
];

BadgeInfo? badgeById(String id) {
  for (final b in badgeCatalog) {
    if (b.id == id) return b;
  }
  return null;
}
