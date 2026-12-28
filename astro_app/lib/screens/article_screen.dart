import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../models/article.dart';
import '../widgets/home_parts.dart';

class ArticleScreen extends StatelessWidget {
  final Article article;
  const ArticleScreen(this.article, {super.key});

  @override
  Widget build(BuildContext context) {
    final c = HomeColors.of(context);
    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(backgroundColor: c.background, foregroundColor: c.text, elevation: 0),
      body: ListView(padding: EdgeInsets.fromLTRB(18.w, 4.h, 18.w, 40.h), children: [
        ClipRRect(borderRadius: BorderRadius.circular(18.r), child: Image.asset(article.image, height: 190.h, fit: BoxFit.cover, cacheWidth: 1000)),
        SizedBox(height: 18.h),
        Text(article.title, style: homeText(22, c.text, FontWeight.w800)),
        for (final p in article.paragraphs)
          Padding(padding: EdgeInsets.only(top: 14.h), child: Text(p, style: homeText(15, c.text, FontWeight.w400).copyWith(height: 1.55))),
      ]),
    );
  }
}
