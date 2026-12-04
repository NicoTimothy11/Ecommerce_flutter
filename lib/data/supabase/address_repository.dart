import 'package:supabase_flutter/supabase_flutter.dart';

import '../models.dart';
import '../repositories.dart';

class SupabaseAddressRepository implements AddressRepository {
  SupabaseClient get _db => Supabase.instance.client;
  String get _uid => _db.auth.currentUser!.id;

  @override
  Future<List<Address>> mine() async {
    final rows = await _db
        .from('addresses')
        .select()
        .eq('user_id', _uid)
        .order('is_default', ascending: false)
        .order('created_at');
    return rows.map(Address.fromJson).toList();
  }

  @override
  Future<Address> save(Address address) async {
    final id = address.id;
    if (id == null) {
      // The first Address becomes the default. Afterwards only setDefault changes it.
      final existing = await _db
          .from('addresses')
          .select('id')
          .eq('user_id', _uid);
      final row = await _db
          .from('addresses')
          .insert({...address.toFields(), 'is_default': existing.isEmpty})
          .select()
          .single();
      return Address.fromJson(row);
    }
    final row = await _db
        .from('addresses')
        .update(address.toFields())
        .eq('id', id)
        .select()
        .single();
    return Address.fromJson(row);
  }

  @override
  Future<void> delete(String id) async {
    final deleted = await _db
        .from('addresses')
        .delete()
        .eq('id', id)
        .select()
        .maybeSingle();
    if (deleted == null || deleted['is_default'] != true) return;
    final rest = await _db
        .from('addresses')
        .select('id')
        .eq('user_id', _uid)
        .order('created_at', ascending: false)
        .limit(1);
    if (rest.isNotEmpty) await setDefault(rest.first['id'] as String);
  }

  @override
  Future<void> setDefault(String id) async {
    // Order matters: the unique index allows only one default at a time.
    await _db
        .from('addresses')
        .update({'is_default': false})
        .eq('user_id', _uid)
        .eq('is_default', true);
    await _db.from('addresses').update({'is_default': true}).eq('id', id);
  }
}
