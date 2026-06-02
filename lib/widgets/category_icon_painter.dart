import 'package:flutter/material.dart';
import '../models/quiz_models.dart';
import '../data/api_service.dart';

class CategoryIconPainter {
  // Returns the brand color for a category based on its colorIndex.
  static Color categoryColor(int colorIndex) {
    return Color(CategoryColorPalette.colorValue(colorIndex));
  }

  // Maps a category name to a suitable Material icon.
  // Returns null if no match -> falls back to text label.
  static IconData? _iconForCategory(String name) {
    switch (name) {
      case 'General Knowledge':
        return Icons.lightbulb_outline;
      case 'Entertainment: Books':
        return Icons.menu_book;
      case 'Entertainment: Film':
        return Icons.movie_outlined;
      case 'Entertainment: Music':
        return Icons.music_note_outlined;
      case 'Entertainment: Musicals & Theatres':
        return Icons.theater_comedy_outlined;
      case 'Entertainment: Television':
        return Icons.tv_outlined;
      case 'Entertainment: Video Games':
        return Icons.sports_esports_outlined;
      case 'Entertainment: Board Games':
        return Icons.casino_outlined;
      case 'Science & Nature':
        return Icons.eco_outlined;
      case 'Science: Computers':
        return Icons.computer_outlined;
      case 'Science: Mathematics':
        return Icons.calculate_outlined;
      case 'Mythology':
        return Icons.auto_awesome_outlined;
      case 'Sports':
        return Icons.sports_soccer_outlined;
      case 'Geography':
        return Icons.public_outlined;
      case 'History':
        return Icons.account_balance_outlined;
      case 'Politics':
        return Icons.how_to_vote_outlined;
      case 'Art':
        return Icons.palette_outlined;
      case 'Celebrities':
        return Icons.star_outline;
      case 'Animals':
        return Icons.pets_outlined;
      case 'Vehicles':
        return Icons.directions_car_outlined;
      case 'Entertainment: Comics':
        return Icons.auto_stories_outlined;
      case 'Science: Gadgets':
        return Icons.devices_outlined;
      case 'Entertainment: Japanese Anime & Manga':
        return Icons.face_retouching_natural_outlined;
      case 'Entertainment: Cartoon & Animations':
        return Icons.animation_outlined;
      default:
        return null;
    }
  }

  // Builds the icon widget: a colored rounded box with either a Material icon
  // (for known categories) or the text abbreviation (fallback).
  static Widget buildIcon(QuizCategory category, double size) {
    final color = categoryColor(category.colorIndex);
    final iconData = _iconForCategory(category.name);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(size * 0.22),
      ),
      child: Center(
        child: iconData != null
            ? Icon(
                iconData,
                color: Colors.white,
                size: size * 0.55,
              )
            : Text(
                category.iconLabel,
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize:
                      size * (category.iconLabel.length > 1 ? 0.32 : 0.45),
                  letterSpacing: -0.5,
                ),
              ),
      ),
    );
  }
}
