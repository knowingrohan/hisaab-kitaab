import 'package:hisaab_kitaab/core/models/report_row.dart';

({int gave, int got, int net}) summarizeReport(List<ReportRow> rows) {
  var gave = 0;
  var got = 0;
  for (final row in rows) {
    if (row.isEntry) {
      gave += row.amount;
    } else {
      got += row.amount;
    }
  }
  return (gave: gave, got: got, net: gave - got);
}
