/// A short guide shown in the home screen's blog section.
class Article {
  final String title;
  final String image;
  final List<String> paragraphs;

  const Article(this.title, this.image, this.paragraphs);

  static const List<Article> all = [
    Article('How to read your Kundli: a beginner\'s guide', 'assets/images/tarot/tarot_horoscope_2026.jpg', [
      'A Kundli is a map of the sky at the moment and place of your birth. It has twelve houses, and each house stands for a part of life, such as self, family, work and marriage.',
      'Start with the Lagna, or ascendant. It is the sign that was rising in the east when you were born, and it marks the first house. The other houses are counted from it.',
      'Next, look at the Moon sign. Vedic astrology uses it, along with the Moon\'s Nakshatra, to describe the mind and to work out your Dasha periods.',
      'Then see which planets sit in which houses. A planet carries its own themes into the house it occupies. For example, Jupiter is linked with learning and growth.',
      'An accurate birth time matters. The Lagna changes about every two hours, so even a small error can move it to another sign.',
    ]),
    Article('What is Rahu Kaal, and how is it worked out?', 'assets/images/tarot/tarot_cosmic_bg.jpg', [
      'Rahu Kaal is a part of each day, about ninety minutes long, that is traditionally avoided when starting something new.',
      'The time from sunrise to sunset is divided into eight equal parts. One of these parts belongs to Rahu, and which one it is depends on the day of the week.',
      'Because it depends on sunrise and sunset, Rahu Kaal is different in every city and changes through the year. The Muhurat section shows today\'s time for your place.',
      'By tradition, work that is already under way can carry on during Rahu Kaal. Only new beginnings are postponed.',
    ]),
    Article('Vimshottari Dasha: the timeline of a chart', 'assets/images/tarot/tarot_dreams_purpose.jpg', [
      'Vimshottari Dasha is a cycle of 120 years divided between nine planets. Each planet rules for a fixed number of years, from 6 for the Sun to 20 for Venus.',
      'The Nakshatra of your Moon at birth decides which planet\'s period you start with, and how much of it is left.',
      'Every main period, or Mahadasha, is split into nine smaller ones called Antardashas. Astrologers read the two together to see which themes stand out at a given time.',
      'You can find your own periods in the Horoscope section, under Dasha.',
    ]),
    Article('Gun Milan: what the 36 points mean', 'assets/images/tarot/tarot_dreams_travel.jpg', [
      'Gun Milan, also called Ashtakoota, compares the Moon Nakshatras of two people. It checks eight factors that add up to 36 points.',
      'Nadi carries the most weight with 8 points, followed by Bhakoot with 7 and Gana with 6. The rest are Graha Maitri, Yoni, Tara, Vashya and Varna.',
      'A score of 18 or more is traditionally seen as acceptable.',
      'The score is only one part of matching. Astrologers also compare the full charts, including Mangal Dosha, before giving a view.',
    ]),
  ];
}
