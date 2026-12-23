import '../models/clothing_item.dart';

/// Rule-based mix & match suggestions. These are predefined colour and
/// clothing pairings — not AI-generated recommendations.
class MixMatchData {
  /// Catalog clothing pieces with explicit category IDs for Mix & Match swiping
  /// and auto outfit combinations alongside the user's personal wardrobe.
  static final List<ClothingItem> catalogPieces = [
    // Tops
    ClothingItem(
      id: 'catalog_top_01',
      name: 'Crisp White Cotton Shirt',
      category: 'Shirts & Tops',
      categoryId: 'cat_shirts_tops',
      primaryColor: 'White',
      season: 'All',
      occasions: const ['Casual', 'Office / Formal', 'University'],
      imagePath: 'assets/images/shirt_01.jpg',
      isDemo: true,
    ),
    ClothingItem(
      id: 'catalog_top_02',
      name: 'Relaxed Everyday Top',
      category: 'Shirts & Tops',
      categoryId: 'cat_shirts_tops',
      primaryColor: 'Beige',
      season: 'Summer',
      occasions: const ['Casual', 'University'],
      imagePath: 'assets/images/shirt_02.jpg',
      isDemo: true,
    ),
    ClothingItem(
      id: 'catalog_top_03',
      name: 'Tailored Formal Shirt',
      category: 'Shirts & Tops',
      categoryId: 'cat_shirts_tops',
      primaryColor: 'White',
      season: 'All',
      occasions: const ['Office / Formal'],
      imagePath: 'assets/images/shirt_05.jpg',
      isDemo: true,
    ),
    ClothingItem(
      id: 'catalog_top_04',
      name: 'Classic Ivory Kurta',
      category: 'Kurtas & Kameez',
      categoryId: 'cat_kurtas_kameez',
      primaryColor: 'Cream',
      season: 'Summer',
      occasions: const ['Casual', 'University', 'Family Gathering'],
      imagePath: 'assets/images/kurta_01.jpg',
      isDemo: true,
    ),
    ClothingItem(
      id: 'catalog_top_05',
      name: 'Black Embroidered Kurti',
      category: 'Kurtas & Kameez',
      categoryId: 'cat_kurtas_kameez',
      primaryColor: 'Black',
      season: 'All',
      occasions: const ['Casual', 'University', 'Party'],
      imagePath: 'assets/images/kurta_02.jpg',
      isDemo: true,
    ),
    ClothingItem(
      id: 'catalog_top_06',
      name: 'Festive Eastern Kurti',
      category: 'Kurtas & Kameez',
      categoryId: 'cat_kurtas_kameez',
      primaryColor: 'Royal Blue',
      season: 'All',
      occasions: const ['Party', 'Wedding / Festive'],
      imagePath: 'assets/images/eastern_01.jpg',
      isDemo: true,
    ),
    // Bottoms
    ClothingItem(
      id: 'catalog_bottom_01',
      name: 'Classic Blue Denim Jeans',
      category: 'Jeans',
      categoryId: 'cat_jeans',
      primaryColor: 'Navy Blue',
      season: 'All',
      occasions: const ['Casual', 'University', 'Outdoor'],
      imagePath: 'assets/images/jeans_01.jpg',
      isDemo: true,
    ),
    ClothingItem(
      id: 'catalog_bottom_02',
      name: 'Dark Wash Slim Jeans',
      category: 'Jeans',
      categoryId: 'cat_jeans',
      primaryColor: 'Black',
      season: 'All',
      occasions: const ['Casual', 'University'],
      imagePath: 'assets/images/jeans_02.jpg',
      isDemo: true,
    ),
    ClothingItem(
      id: 'catalog_bottom_03',
      name: 'Tailored Formal Trousers',
      category: 'Shalwar & Trousers',
      categoryId: 'cat_shalwar_trousers',
      primaryColor: 'Charcoal',
      season: 'All',
      occasions: const ['Office / Formal', 'Party'],
      imagePath: 'assets/images/formal_02.jpg',
      isDemo: true,
    ),
    ClothingItem(
      id: 'catalog_bottom_04',
      name: 'Straight Cream Trousers',
      category: 'Shalwar & Trousers',
      categoryId: 'cat_shalwar_trousers',
      primaryColor: 'Cream',
      season: 'Summer',
      occasions: const ['Casual', 'University', 'Family Gathering'],
      imagePath: 'assets/images/eastern_07.jpg',
      isDemo: true,
    ),
    // Shoes
    ClothingItem(
      id: 'catalog_shoes_01',
      name: 'White Everyday Sneakers',
      category: 'Shoes & Sandals',
      categoryId: 'cat_shoes_sandals',
      primaryColor: 'White',
      season: 'All',
      occasions: const ['Casual', 'University', 'Outdoor'],
      imagePath: 'assets/images/shoes_01.jpg',
      isDemo: true,
    ),
    ClothingItem(
      id: 'catalog_shoes_02',
      name: 'Nude Block Heels',
      category: 'Shoes & Sandals',
      categoryId: 'cat_shoes_sandals',
      primaryColor: 'Beige',
      season: 'All',
      occasions: const ['Party', 'Wedding / Festive', 'Office / Formal'],
      imagePath: 'assets/images/shoes_02.jpg',
      isDemo: true,
    ),
    ClothingItem(
      id: 'catalog_shoes_03',
      name: 'Classic Formal Oxford Shoes',
      category: 'Shoes & Sandals',
      categoryId: 'cat_shoes_sandals',
      primaryColor: 'Black',
      season: 'All',
      occasions: const ['Office / Formal'],
      imagePath: 'assets/images/shoes_04.jpg',
      isDemo: true,
    ),
    ClothingItem(
      id: 'catalog_shoes_04',
      name: 'Winter Ankle Boots',
      category: 'Shoes & Sandals',
      categoryId: 'cat_shoes_sandals',
      primaryColor: 'Brown',
      season: 'Winter',
      occasions: const ['Casual', 'Outdoor'],
      imagePath: 'assets/images/shoes_05.jpg',
      isDemo: true,
    ),
  ];

  static const List<MixCombo> catalog = [
    MixCombo(
      id: 'mix_01',
      name: 'White Shirt + Blue Jeans',
      description: 'Classic casual: white shirt, medium jeans, white sneakers.',
      pieces: ['White cotton shirt', 'Blue jeans', 'White sneakers'],
      colors: ['White', 'Blue'],
      image: 'assets/images/jeans_02.jpg',
      extraImages: [
        'assets/images/shirt_01.jpg',
        'assets/images/jeans_01.jpg',
        'assets/images/shoes_01.jpg',
      ],
    ),
    MixCombo(
      id: 'mix_02',
      name: 'Black Kurti + Straight Trousers',
      description: 'Eastern everyday: black kurti, straight trousers, dupatta.',
      pieces: ['Black kurti', 'Straight trousers', 'Light dupatta'],
      colors: ['Black', 'White'],
      image: 'assets/images/eastern_07.jpg',
      extraImages: [
        'assets/images/kurta_02.jpg',
        'assets/images/formal_02.jpg',
        'assets/images/scarf_01.jpg',
      ],
    ),
    MixCombo(
      id: 'mix_03',
      name: 'Pastel Dress + Matching Bag',
      description: 'Soft pastel dress with matching shoes and a handbag.',
      pieces: ['Pastel dress', 'Nude heels', 'Structured bag'],
      colors: ['Pink', 'Beige'],
      image: 'assets/images/dress_03.jpg',
      extraImages: [
        'assets/images/dress_04.jpg',
        'assets/images/shoes_02.jpg',
        'assets/images/bag_03.jpg',
      ],
    ),
    MixCombo(
      id: 'mix_04',
      name: 'Formal Shirt + Trousers',
      description: 'Office pairing: crisp shirt, tailored trousers, formal shoes.',
      pieces: ['Formal shirt', 'Tailored trousers', 'Oxford shoes'],
      colors: ['White', 'Charcoal'],
      image: 'assets/images/formal_01.jpg',
      extraImages: [
        'assets/images/shirt_05.jpg',
        'assets/images/formal_02.jpg',
        'assets/images/shoes_04.jpg',
      ],
    ),
    MixCombo(
      id: 'mix_05',
      name: 'Casual Top + Jeans',
      description: 'Relaxed weekend look with a casual top, jeans and accessories.',
      pieces: ['Casual top', 'Jeans', 'Sneakers', 'Watch'],
      colors: ['Beige', 'Blue'],
      image: 'assets/images/casual_01.jpg',
      extraImages: [
        'assets/images/shirt_02.jpg',
        'assets/images/jeans_01.jpg',
        'assets/images/acc_01.jpg',
      ],
    ),
    MixCombo(
      id: 'mix_06',
      name: 'Knit Sweater + Dark Jeans',
      description: 'Winter casual: cream knit, dark jeans, ankle boots.',
      pieces: ['Cream sweater', 'Dark jeans', 'Ankle boots'],
      colors: ['Cream', 'Black'],
      image: 'assets/images/winter_02.jpg',
      extraImages: [
        'assets/images/sweater_01.jpg',
        'assets/images/jeans_02.jpg',
        'assets/images/shoes_05.jpg',
      ],
    ),
    MixCombo(
      id: 'mix_07',
      name: 'Navy Blazer Business',
      description: 'Navy blazer over a light shirt with grey trousers.',
      pieces: ['Navy blazer', 'Light shirt', 'Grey trousers'],
      colors: ['Navy', 'Grey'],
      image: 'assets/images/office_01.jpg',
      extraImages: [
        'assets/images/formal_05.jpg',
        'assets/images/shirt_01.jpg',
        'assets/images/bag_01.jpg',
      ],
    ),
    MixCombo(
      id: 'mix_08',
      name: 'Festive Sharara Evening',
      description: 'Party eastern set with embroidered kurti and gold extras.',
      pieces: ['Embroidered kurti', 'Flared trousers', 'Gold jewellery'],
      colors: ['Royal Blue', 'Gold'],
      image: 'assets/images/outfit_011.jpg',
      extraImages: [
        'assets/images/eastern_01.jpg',
        'assets/images/acc_02.jpg',
        'assets/images/bag_03.jpg',
      ],
    ),
  ];

  static List<String> matchingColors(String color) {
    const map = {
      'White': ['Black', 'Navy Blue', 'Royal Blue', 'Beige', 'Gold'],
      'Black': ['White', 'Gold', 'Silver', 'Red', 'Grey'],
      'Navy Blue': ['White', 'Beige', 'Gold', 'Sky Blue'],
      'Royal Blue': ['White', 'Gold', 'Beige'],
      'Sky Blue': ['White', 'Navy Blue', 'Beige'],
      'Red': ['Black', 'White', 'Gold'],
      'Maroon': ['Gold', 'Beige', 'Cream'],
      'Pink': ['White', 'Beige', 'Gold'],
      'Dusty Pink': ['Cream', 'White', 'Gold'],
      'Peach': ['White', 'Gold', 'Beige'],
      'Yellow': ['White', 'Green', 'Navy Blue'],
      'Green': ['White', 'Beige', 'Gold'],
      'Olive': ['Beige', 'Brown', 'White'],
      'Mint': ['White', 'Beige', 'Gold'],
      'Brown': ['Cream', 'White', 'Beige'],
      'Beige': ['White', 'Brown', 'Navy Blue'],
      'Cream': ['Brown', 'Black', 'Camel'],
      'Camel': ['Cream', 'White', 'Brown'],
      'Grey': ['White', 'Black', 'Navy Blue'],
      'Charcoal': ['White', 'Black', 'Silver'],
      'Gold': ['Black', 'Maroon', 'White'],
    };
    return map[color] ?? ['White', 'Black', 'Beige'];
  }
}

class MixCombo {
  final String id;
  final String name;
  final String description;
  final List<String> pieces;
  final List<String> colors;
  final String image;
  final List<String> extraImages;

  const MixCombo({
    required this.id,
    required this.name,
    required this.description,
    required this.pieces,
    required this.colors,
    required this.image,
    this.extraImages = const [],
  });
}
