// ============================================================
//  FLUTTER
//  lib/screens/news/news_detail_screen.dart
//  >> FILE MOI
// ============================================================

// lib/screens/news/news_detail_screen.dart
//
// Màn chi tiết 1 tin: ảnh bìa + tiêu đề + ngày + nội dung.

import 'package:flutter/material.dart';
import '../../widgets/stage.dart';

import '../../core/theme/app_theme.dart';
import '../../models/news.dart';
import '../../utils/formatters.dart';
import '../../widgets/news_image.dart';
import '../../widgets/store_actions.dart';

class NewsDetailScreen extends StatelessWidget {
  final NewsModel news;
  const NewsDetailScreen({super.key, required this.news});

  @override
  Widget build(BuildContext context) {
    return StageScaffold(
      title: news.isAbout ? 'Về Mọng Fruits' : 'Sự kiện',
      tint: news.isAbout ? const Color(0xFFE0607A) : const Color(0xFFFF8A1F),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          if (news.hasImage)
            AspectRatio(
              aspectRatio: 16 / 9,
              child: NewsImage(imageUrl: news.imageUrl),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(news.title,
                    style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        height: 1.3)),
                if (!news.isAbout) const SizedBox(height: 10),
                if (!news.isAbout) Row(
                  children: [
                    Icon(Icons.calendar_today_rounded,
                        size: 13, color: AppColors.textMuted),
                    const SizedBox(width: 6),
                    Text(Formatters.date(news.publishedAt),
                        style: TextStyle(
                            color: AppColors.textMuted, fontSize: 12.5)),
                  ],
                ),
                const SizedBox(height: 16),
                Divider(color: AppColors.border, height: 1),
                const SizedBox(height: 16),
                if (news.content.isNotEmpty)
                  Text(news.content,
                      style: TextStyle(
                          fontSize: 15,
                          height: 1.55,
                          color: AppColors.textDark))
                else if (news.summary != null)
                  Text(news.summary!,
                      style: TextStyle(
                          fontSize: 15,
                          height: 1.55,
                          color: AppColors.textDark)),
                if (news.isAbout) ...[
                  const SizedBox(height: 24),
                  const StoreActions(),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}