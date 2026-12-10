import 'package:hisaab_kitaab/core/utils/text_helpers.dart';

class Customer {
  const Customer({
    required this.id,
    required this.name,
    required this.flatNumber,
    required this.societyId,
    required this.societyName,
    this.phone,
    this.email,
    this.userId,
    required this.isActive,
    required this.createdAt,
  });

  final String id;
  final String name;
  final String flatNumber;
  final String societyId;
  final String societyName;
  final String? phone;
  final String? email;
  final String? userId;
  final bool isActive;
  final DateTime createdAt;

  factory Customer.fromJson(Map<String, dynamic> json) {
    final society = json['societies'] as Map<String, dynamic>?;
    return Customer(
      id: json['id'] as String,
      name: json['name'] as String,
      flatNumber: json['flat_number'] as String,
      societyId: json['society_id'] as String,
      societyName: society?['name'] as String? ?? '',
      phone: json['phone'] as String?,
      email: json['email'] as String?,
      userId: json['user_id'] as String?,
      isActive: json['is_active'] as bool? ?? true,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}

class CustomerWithBalance {
  const CustomerWithBalance({
    required this.customer,
    required this.balance,
    required this.totalGave,
    required this.totalGot,
    this.lastActivity,
    this.createdByName,
  });

  final Customer customer;

  /// Positive = customer owes money. Negative = customer paid in advance.
  final int balance;
  final int totalGave;
  final int totalGot;
  final DateTime? lastActivity;
  final String? createdByName;

  factory CustomerWithBalance.fromBalanceRow(Map<String, dynamic> row) {
    final activity = row['last_activity'] as String?;
    return CustomerWithBalance(
      customer: Customer(
        id: row['customer_id'] as String,
        name: row['name'] as String,
        flatNumber: row['flat_number'] as String,
        societyId: row['society_id'] as String,
        societyName: row['society_name'] as String,
        phone: row['phone'] as String?,
        isActive: true,
        createdAt: DateTime.parse(row['created_at'] as String),
      ),
      balance: row['balance'] as int,
      totalGave: row['total_gave'] as int,
      totalGot: row['total_got'] as int,
      lastActivity: activity == null ? null : DateTime.parse(activity),
      createdByName: row['created_by_name'] as String?,
    );
  }

  String get id => customer.id;
  String get name => customer.name;
  String get flatNumber => customer.flatNumber;
  String get societyId => customer.societyId;
  String get societyName => customer.societyName;
  String? get phone => customer.phone;
  String? get email => customer.email;

  String get initials => initialsFor(name);
}
