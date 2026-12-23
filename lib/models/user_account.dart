class UserAccount {
  final String id;
  final String fullName;
  final String email;
  final String passwordHash;
  final String salt;
  final DateTime createdAt;

  UserAccount({
    required this.id,
    required this.fullName,
    required this.email,
    required this.passwordHash,
    required this.salt,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toMap() => {
        'id': id,
        'fullName': fullName,
        'email': email,
        'passwordHash': passwordHash,
        'salt': salt,
        'createdAt': createdAt.toIso8601String(),
      };

  factory UserAccount.fromMap(Map<String, dynamic> map) {
    return UserAccount(
      id: map['id'] as String,
      fullName: map['fullName'] as String? ?? '',
      email: map['email'] as String,
      passwordHash: map['passwordHash'] as String,
      salt: map['salt'] as String,
      createdAt: DateTime.tryParse(map['createdAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}

class UserProfile {
  final String userId;
  final String fullName;
  final String email;
  final String city;
  final String preferredStyle;
  final List<String> favoriteColors;
  final String photoPath;
  final DateTime updatedAt;

  UserProfile({
    required this.userId,
    required this.fullName,
    required this.email,
    this.city = '',
    this.preferredStyle = 'Eastern',
    this.favoriteColors = const [],
    this.photoPath = '',
    DateTime? updatedAt,
  }) : updatedAt = updatedAt ?? DateTime.now().toUtc();

  UserProfile copyWith({
    String? fullName,
    String? email,
    String? city,
    String? preferredStyle,
    List<String>? favoriteColors,
    String? photoPath,
    DateTime? updatedAt,
  }) {
    return UserProfile(
      userId: userId,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      city: city ?? this.city,
      preferredStyle: preferredStyle ?? this.preferredStyle,
      favoriteColors: favoriteColors ?? this.favoriteColors,
      photoPath: photoPath ?? this.photoPath,
      updatedAt: updatedAt ?? DateTime.now().toUtc(),
    );
  }

  Map<String, dynamic> toMap() => {
        'userId': userId,
        'fullName': fullName,
        'email': email,
        'city': city,
        'preferredStyle': preferredStyle,
        'favoriteColors': favoriteColors,
        'photoPath': photoPath,
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory UserProfile.fromMap(Map<String, dynamic> map) {
    return UserProfile(
      userId: map['userId'] as String,
      fullName: map['fullName'] as String? ?? '',
      email: map['email'] as String? ?? '',
      city: map['city'] as String? ?? '',
      preferredStyle: map['preferredStyle'] as String? ?? 'Eastern',
      favoriteColors: _parseStringList(map['favoriteColors']),
      photoPath: map['photoPath'] as String? ?? '',
      updatedAt: DateTime.tryParse(map['updatedAt']?.toString() ?? '') ??
          DateTime.now().toUtc(),
    );
  }
}

class WearRecord {
  final String id;
  final String userId;
  final String title;
  final String imagePath;
  final String source; // catalog, combo, wardrobe
  final String sourceId;
  final DateTime wornAt;

  WearRecord({
    required this.id,
    required this.userId,
    required this.title,
    this.imagePath = '',
    this.source = 'catalog',
    this.sourceId = '',
    DateTime? wornAt,
  }) : wornAt = wornAt ?? DateTime.now();

  Map<String, dynamic> toMap() => {
        'id': id,
        'userId': userId,
        'title': title,
        'imagePath': imagePath,
        'source': source,
        'sourceId': sourceId,
        'wornAt': wornAt.toIso8601String(),
      };

  factory WearRecord.fromMap(Map<String, dynamic> map) {
    return WearRecord(
      id: map['id'] as String,
      userId: map['userId'] as String,
      title: map['title'] as String? ?? 'Outfit',
      imagePath: map['imagePath'] as String? ?? '',
      source: map['source'] as String? ?? 'catalog',
      sourceId: map['sourceId'] as String? ?? '',
      wornAt:
          DateTime.tryParse(map['wornAt'] as String? ?? '') ?? DateTime.now(),
    );
  }
}

class SavedCombo {
  final String id;
  final String userId;
  final String name;
  final String occasion;
  final String season;
  final List<String> clothingItemIds;
  final List<String> imagePaths;
  final String notes;
  final bool isFavorite;
  final DateTime createdAt;
  final DateTime updatedAt;

  SavedCombo({
    required this.id,
    required this.userId,
    required this.name,
    this.occasion = '',
    this.season = 'All',
    this.clothingItemIds = const [],
    this.imagePaths = const [],
    this.notes = '',
    this.isFavorite = false,
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : createdAt = createdAt ?? DateTime.now().toUtc(),
        updatedAt = updatedAt ?? createdAt ?? DateTime.now().toUtc();

  Map<String, dynamic> toMap() => {
        'id': id,
        'userId': userId,
        'name': name,
        'occasion': occasion,
        'season': season,
        'clothingItemIds': clothingItemIds,
        'imagePaths': imagePaths,
        'notes': notes,
        'isFavorite': isFavorite,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory SavedCombo.fromMap(Map<String, dynamic> map) {
    final created = DateTime.tryParse(map['createdAt'] as String? ?? '') ??
        DateTime.now().toUtc();
    return SavedCombo(
      id: map['id'] as String,
      userId: map['userId'] as String,
      name: map['name'] as String? ?? 'My Combination',
      occasion: map['occasion'] as String? ?? '',
      season: map['season'] as String? ?? 'All',
      clothingItemIds: _parseStringList(map['clothingItemIds']),
      imagePaths: _parseStringList(map['imagePaths']),
      notes: map['notes'] as String? ?? '',
      isFavorite: map['isFavorite'] == true || map['isFavorite'] == 1,
      createdAt: created,
      updatedAt:
          DateTime.tryParse(map['updatedAt'] as String? ?? '') ?? created,
    );
  }
}

List<String> _parseStringList(dynamic raw) {
  if (raw is List) {
    return raw.map((e) => e.toString()).where((s) => s.isNotEmpty).toList();
  }
  if (raw is String && raw.isNotEmpty) {
    return raw
        .split(',')
        .map((e) => e.trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }
  return [];
}
