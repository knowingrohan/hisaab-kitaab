class ReportRow {
  const ReportRow({
    required this.kind,
    required this.name,
    required this.flatNumber,
    required this.societyName,
    required this.amount,
    required this.onDate,
    this.note,
  });

  final String kind;
  final String name;
  final String flatNumber;
  final String societyName;
  final int amount;
  final DateTime onDate;
  final String? note;

  bool get isEntry => kind == 'entry';
  String get typeLabel => isEntry ? 'You Gave' : 'You Got';

  factory ReportRow.fromJson(Map<String, dynamic> row) {
    return ReportRow(
      kind: row['kind'] as String,
      name: row['name'] as String,
      flatNumber: row['flat_number'] as String,
      societyName: row['society_name'] as String,
      amount: row['amount'] as int,
      onDate: DateTime.parse(row['on_date'] as String),
      note: row['note'] as String?,
    );
  }
}
