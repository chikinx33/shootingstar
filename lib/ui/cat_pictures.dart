/// The three guardian cats' pictures (tools/pixel_art/cats.py).
abstract final class CatPictures {
  static const portraits = [
    'assets/art/cats_v11/cheese_side.webp',
    'assets/art/cats_v11/gureum_side.webp',
    'assets/art/cats_v11/kami_side.webp',
  ];

  /// The same cats' faces, cropped for the account button.
  static const faces = [
    'assets/art/cats_v11/cheese_face.webp',
    'assets/art/cats_v11/gureum_face.webp',
    'assets/art/cats_v11/kami_face.webp',
  ];

  /// The portrait of [hull] under its name in the street's pictures.
  static String townName(int hull) =>
      'cats_v11/${const ['cheese', 'gureum', 'kami'][hull]}_side';
}
