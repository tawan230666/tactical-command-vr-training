import 'dart:async';

import 'package:firebase_database/firebase_database.dart';

class MemberProfileData {
  const MemberProfileData({
    required this.memberId,
    required this.name,
    required this.role,
    required this.position,
    required this.specialty,
    required this.baselineHeartRate,
    required this.age,
    required this.activity,
    required this.notes,
  });

  final String memberId;
  final String name;
  final String role;
  final String position;
  final String specialty;
  final int baselineHeartRate;
  final int age;
  final String activity;
  final String notes;

  Map<String, Object?> toJson() => {
    'memberId': memberId,
    'name': name,
    'role': role,
    'position': position,
    'specialty': specialty,
    'baselineHeartRate': baselineHeartRate,
    'age': age,
    'activity': activity,
    'notes': notes,
    'updatedAt': ServerValue.timestamp,
  };

  factory MemberProfileData.fromJson(
    String memberId,
    Map<Object?, Object?> json,
  ) {
    int number(String key, int fallback) =>
        json[key] is num ? (json[key] as num).toInt() : fallback;
    String text(String key, String fallback) {
      final value = '${json[key] ?? ''}'.trim();
      return value.isEmpty ? fallback : value;
    }

    return MemberProfileData(
      memberId: memberId,
      name: text('name', memberId),
      role: text('role', 'ผู้ฝึก'),
      position: text('position', 'ผู้ฝึก'),
      specialty: text('specialty', '-'),
      baselineHeartRate: number('baselineHeartRate', 65).clamp(35, 140),
      age: number('age', 25).clamp(15, 80),
      activity: text('activity', 'rest'),
      notes: '${json['notes'] ?? ''}'.trim(),
    );
  }
}

abstract class MemberProfileRepository {
  Stream<Map<String, MemberProfileData>> watchProfiles();
  Future<void> saveProfile(MemberProfileData profile);
  Future<void> dispose();
}

class FirebaseMemberProfileRepository implements MemberProfileRepository {
  FirebaseMemberProfileRepository(this._database);

  final FirebaseDatabase _database;

  @override
  Stream<Map<String, MemberProfileData>> watchProfiles() =>
      _database.ref('members').onValue.map((event) {
        final value = event.snapshot.value;
        if (value is! Map) return <String, MemberProfileData>{};
        return {
          for (final entry in value.entries)
            if (entry.value is Map)
              '${entry.key}': MemberProfileData.fromJson(
                '${entry.key}',
                Map<Object?, Object?>.from(entry.value as Map),
              ),
        };
      });

  @override
  Future<void> saveProfile(MemberProfileData profile) =>
      _database.ref('members/${profile.memberId}').set(profile.toJson());

  @override
  Future<void> dispose() async {}
}
