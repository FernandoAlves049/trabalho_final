import 'package:flutter/material.dart';

const ink = Color(0xff17191d);
const panel = Color(0xff22252b);
const line = Color(0xff3a414a);
const muted = Color(0xffb4bdc8);
const paper = Color(0xffedf0f4);
const lime = Color(0xffa9cdf8);
const violet = Color(0xffbacde3);

TextStyle headline(double size, [Color color = paper]) => TextStyle(
  fontFamily: 'Barlow Condensed',
  fontSize: size,
  height: 1.04,
  fontWeight: FontWeight.w700,
  color: color,
);

ThemeData appTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: lime,
    brightness: Brightness.dark,
  ).copyWith(surface: ink, primary: lime, onPrimary: ink, outline: line);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: ink,
    fontFamily: 'Roboto',
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: panel,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: line),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
      prefixIconColor: muted,
      suffixIconColor: muted,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: lime,
        foregroundColor: ink,
        minimumSize: const Size(0, 48),
        textStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}

class BrandBar extends StatelessWidget {
  const BrandBar({super.key, this.trailing, this.back = false});
  final Widget? trailing;
  final bool back;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 60,
    child: Row(
      children: [
        if (back)
          IconButton(
            tooltip: 'Voltar',
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () => Navigator.pop(context),
          ),

        Text('Pixel Radar', style: headline(24)),
        const Spacer(),
        ?trailing,
      ],
    ),
  );
}

void message(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}
