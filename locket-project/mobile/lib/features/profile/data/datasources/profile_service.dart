import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../shared/models/public_profile.dart';

class ProfileService {
  ProfileService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  // Giới hạn whereIn của Firestore
  static const _chunkSize = 30;

  Future<Map<String, PublicProfile>> fetchProfiles(
    Iterable<String> uids,
  ) async {
    final ids = uids.where((id) => id.isNotEmpty).toSet().toList();
    final result = <String, PublicProfile>{};
    if (ids.isEmpty) return result;

    final col = _firestore.collection('public_profiles');
    final snapshots = await Future.wait([
      for (var i = 0; i < ids.length; i += _chunkSize)
        col
            .where(
              FieldPath.documentId,
              whereIn: ids.sublist(i, min(i + _chunkSize, ids.length)),
            )
            .get(),
    ]);

    for (final snap in snapshots) {
      for (final doc in snap.docs) {
        final profile = PublicProfile.fromDoc(doc);
        result[profile.uid] = profile;
      }
    }
    return result;
  }

  /// Chỉ cập nhật đúng cờ allowSearch, không đụng các trường khác.
  Future<void> setAllowSearch(String uid, bool value) {
    return _firestore.collection('public_profiles').doc(uid).update({
      'allowSearch': value,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
