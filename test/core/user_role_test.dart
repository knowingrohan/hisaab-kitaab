import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab_kitaab/core/auth/user_role.dart';

void main() {
  test('developer maps to AdminRole with isDeveloper', () {
    final role = roleFromRpc('developer');
    expect(role, isA<AdminRole>());
    expect((role as AdminRole).isDeveloper, isTrue);
    expect(role.displayName, 'Developer');
  });

  test('admin maps to AdminRole that is not a developer', () {
    final role = roleFromRpc('admin') as AdminRole;
    expect(role.isDeveloper, isFalse);
    expect(role.displayName, 'Admin');
  });

  test('staff maps to StaffRole with permissions and society', () {
    final role =
        roleFromRpc(
              'staff',
              staffRow: {
                'permissions': {'send_bills': true, 'add_customers': false},
                'society_id': 's1',
              },
            )
            as StaffRole;
    expect(role.can('send_bills'), isTrue);
    expect(role.can('add_customers'), isFalse);
    expect(role.societyId, 's1');
  });

  test('staff without a row maps to UnknownRole', () {
    expect(roleFromRpc('staff'), isA<UnknownRole>());
  });

  test('customer and unknown map to UnknownRole', () {
    expect(roleFromRpc('customer'), isA<UnknownRole>());
    expect(roleFromRpc('unknown'), isA<UnknownRole>());
  });
}
