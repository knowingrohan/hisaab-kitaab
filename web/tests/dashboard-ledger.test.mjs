import test from "node:test";
import assert from "node:assert/strict";
import { getCustomersWithBalances, getCustomerDetail } from "../src/app/dashboard/(app)/_lib/data.ts";
import { csvCell, todayIsoDate } from "../src/app/dashboard/(app)/_lib/format.ts";

test("business dates switch at midnight IST", () => {
  assert.equal(todayIsoDate(new Date("2026-12-13T18:29:59Z")), "2026-12-13");
  assert.equal(todayIsoDate(new Date("2026-12-13T18:30:00Z")), "2026-12-14");
});

test("CSV quotes cells and neutralizes formulas including whitespace prefixes", () => {
  for (const value of ["=A1", " +10", "\t-10", "@foo", "\r=123"]) {
    assert.equal(csvCell(value), `"'${value}"`);
  }
  assert.equal(csvCell('She said "yes", today'), '"She said ""yes"", today"');
});

function client(tables, failedTable) {
  return {
    from(table) {
      const rows = tables[table];
      return {
        select() { return this; },
        eq() { return this; },
        order() { return this; },
        maybeSingle() { return { data: rows[0] }; },
        range(start, end) {
          if (table === failedTable && start > 0) return { error: new Error("offline") };
          // A server-side cap can be lower than the requested page size.
          return { data: rows.slice(start, Math.min(start + 500, end + 1)), count: rows.length };
        },
      };
    },
  };
}

test("customer list and ledger totals include all pages and propagate later page failures", async () => {
  const customers = Array.from({length: 1001}, (_, i) => ({id: String(i), name: 'Customer ' + i}));
  const tables = {
    customers,
    customer_balances: customers.map(({id}) => ({
      customer_id: id, total_gave: 1001, total_got: 100, balance: 901,
    })),
    entries: customers.map(({id}) => ({ id, total_amount: 1, entry_date: '2026-01-01', created_at: '2026-01-01' })),
    payments: [{ id: 'p', amount: 100, payment_date: '2026-01-02', created_at: '2026-01-02' }],
  };
  const list = await getCustomersWithBalances(client(tables));
  assert.equal(list.length, 1001);
  assert.equal(list[1000].balance, 901);
  const detail = await getCustomerDetail(client(tables), '0');
  assert.equal(detail.transactions.length, 1002);
  assert.equal(detail.balance, 901);
  await assert.rejects(getCustomersWithBalances(client(tables, 'customer_balances')));
  await assert.rejects(getCustomerDetail(client(tables, 'entries'), '0'));
});

test("missing totals cannot be mistaken for a zero balance", async () => {
  const tables = { customers: [{ id: "active" }], customer_balances: [] };
  await assert.rejects(getCustomersWithBalances(client(tables)), /balance unavailable/);
});
