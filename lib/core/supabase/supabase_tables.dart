abstract final class SupabaseTables {
  static const appConfig = 'app_config';
  static const societies = 'societies';
  static const staff = 'staff';
  static const admins = 'admins';
  static const customers = 'customers';
  static const customerBalances = 'customer_balances';
  static const entries = 'entries';
  static const payments = 'payments';
  static const entryEdits = 'entry_edits';
  static const bills = 'bills';
}

abstract final class SupabaseRpc {
  static const getMyRole = 'get_my_role';
  static const requestLoginCode = 'request_login_code';
  static const ledgerReport = 'ledger_report';
  static const importResidents = 'import_residents';
  static const startBillBatch = 'start_bill_batch';
  static const retryFailedBills = 'retry_failed_bills';
}
