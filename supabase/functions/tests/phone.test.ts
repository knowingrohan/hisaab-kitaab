import { assertEquals } from "jsr:@std/assert@1";
import { normalizeIndianPhone } from "../_shared/phone.ts";

const cases: Array<[string, string | null]> = [
  ["+91 98765 43210", "919876543210"],
  ["09876543210", "919876543210"],
  ["9876543210", "919876543210"],
  ["919876543210", "919876543210"],
  ["12345", null],
  ["+1 4155550100", null],
  ["", null],
];
for (const [input, want] of cases) {
  Deno.test(`normalizeIndianPhone(${JSON.stringify(input)})`, () => {
    assertEquals(normalizeIndianPhone(input), want);
  });
}
