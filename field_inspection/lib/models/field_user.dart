// Phase 2 — FieldUser model (Firestore users/{uid})
import 'package:cloud_firestore/cloud_firestore.dart';

class FieldUser {
  final String uid;
  final String displayName;
  final String email;
  final bool isActive;
  final bool isAdmin;
  final String createdAt;
  final String? avatarColor; // hex colour, deterministic from name

  const FieldUser({
    required this.uid,
    required this.displayName,
    required this.email,
    required this.isActive,
    required this.isAdmin,
    required this.createdAt,
    this.avatarColor,
  });

  FieldUser copyWith({
    String? uid,
    String? displayName,
    String? email,
    bool? isActive,
    bool? isAdmin,
    String? createdAt,
    String? avatarColor,
  }) =>
      FieldUser(
        uid: uid ?? this.uid,
        displayName: displayName ?? this.displayName,
        email: email ?? this.email,
        isActive: isActive ?? this.isActive,
        isAdmin: isAdmin ?? this.isAdmin,
        createdAt: createdAt ?? this.createdAt,
        avatarColor: avatarColor ?? this.avatarColor,
      );

  Map<String, dynamic> toMap() => {
        'uid': uid,
        'displayName': displayName,
        'email': email,
        'isActive': isActive,
        'isAdmin': isAdmin,
        'createdAt': createdAt,
        if (avatarColor != null) 'avatarColor': avatarColor,
      };

  factory FieldUser.fromMap(Map<String, dynamic> m) => FieldUser(
        uid: m['uid'] as String? ?? '',
        displayName: m['displayName'] as String? ?? '',
        email: m['email'] as String? ?? '',
        isActive: m['isActive'] as bool? ?? true,
        isAdmin: m['isAdmin'] as bool? ?? false,
        createdAt:
            m['createdAt'] as String? ?? DateTime.now().toIso8601String(),
        avatarColor: m['avatarColor'] as String?,
      );

  factory FieldUser.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    return FieldUser.fromMap({...data, 'uid': doc.id});
  }

  /// Deterministic avatar colour from first character of display name
  String get resolvedAvatarColor {
    if (avatarColor != null && avatarColor!.isNotEmpty) return avatarColor!;
    const palette = [
      'C0392B', 'E67E22', 'F1C40F', '27AE60', '2980B9',
      '8E44AD', '16A085', 'D35400', '2C3E50', '1A5FA8',
    ];
    final idx = displayName.isNotEmpty
        ? displayName.codeUnitAt(0) % palette.length
        : 0;
    return '#${palette[idx]}';
  }

  String get initials {
    final parts = displayName.trim().split(' ');
    if (parts.length >= 2) {
      return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
    }
    return displayName.isNotEmpty
        ? displayName.substring(0, displayName.length >= 2 ? 2 : 1)
        : '?';
  }
}
