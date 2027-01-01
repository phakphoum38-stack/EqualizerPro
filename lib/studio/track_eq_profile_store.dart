import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class TrackEqProfile {
  const TrackEqProfile({required this.presetName, required this.gains});

  final String presetName;
  final List<double> gains;

  Map<String, Object?> toJson() => {'presetName': presetName, 'gains': gains};

  static TrackEqProfile? fromJson(Object? value, {required int bandCount}) {
    if (value is! Map<String, dynamic>) return null;
    final name = value['presetName'];
    final rawGains = value['gains'];
    if (name is! String ||
        name.trim().isEmpty ||
        rawGains is! List ||
        rawGains.length != bandCount ||
        !rawGains.every((gain) => gain is num && gain.toDouble().isFinite)) {
      return null;
    }
    return TrackEqProfile(
      presetName: name,
      gains: rawGains
          .map((gain) => (gain as num).toDouble().clamp(-12, 12).toDouble())
          .toList(growable: false),
    );
  }
}

/// Persists EQ profiles by the stable ID assigned to each local library track.
class TrackEqProfileStore {
  const TrackEqProfileStore(this.preferences);

  static const storageKey = 'eq.track_profiles';

  final SharedPreferences preferences;

  Map<String, TrackEqProfile> load({required int bandCount}) {
    final encoded = preferences.getString(storageKey);
    if (encoded == null) return {};
    try {
      final decoded = jsonDecode(encoded);
      if (decoded is! Map) return {};
      final profiles = <String, TrackEqProfile>{};
      for (final entry in decoded.entries) {
        if (entry.key is! String || (entry.key as String).isEmpty) continue;
        final profile = TrackEqProfile.fromJson(
          entry.value,
          bandCount: bandCount,
        );
        if (profile != null) profiles[entry.key as String] = profile;
      }
      return profiles;
    } on FormatException {
      return {};
    }
  }

  Future<void> save(Map<String, TrackEqProfile> profiles) {
    final encoded = jsonEncode({
      for (final entry in profiles.entries) entry.key: entry.value.toJson(),
    });
    return preferences.setString(storageKey, encoded);
  }
}
