import { PDFDocument, type PDFFont, type PDFPage, rgb, StandardFonts } from "npm:pdf-lib@1.17.1";

export interface BillPdfRow {
  date: string;
  note: string | null;
  gave: number;
  got: number;
  running: number;
}

export interface BillPdfInput {
  business: string;
  society: string;
  flat: string;
  name: string;
  rows: BillPdfRow[];
  amountDue: number;
}

const PAGE: [number, number] = [595, 842]; // A4 points
const MARGIN = 40;
const LINE = 16;
const COLS = [MARGIN, 120, 330, 410, 490]; // date, note, gave, got, balance

// Standard PDF fonts are WinAnsi only: drop characters they can't draw (e.g. Hindi, ₹).
const ascii = (s: string) => s.replace(/[^\x20-\x7E]/g, "?");

function drawRow(page: PDFPage, font: PDFFont, y: number, cells: string[]): void {
  cells.forEach((text, i) => page.drawText(ascii(text), { x: COLS[i], y, size: 10, font }));
}

export async function buildBillPdf(input: BillPdfInput): Promise<Uint8Array> {
  const doc = await PDFDocument.create();
  const font = await doc.embedFont(StandardFonts.Helvetica);
  const bold = await doc.embedFont(StandardFonts.HelveticaBold);
  let page = doc.addPage(PAGE);
  let y = PAGE[1] - MARGIN;

  page.drawText(ascii(input.business || "Bill"), { x: MARGIN, y, size: 18, font: bold, color: rgb(0, 0.22, 0.53) });
  y -= LINE * 1.6;
  page.drawText(ascii(`${input.name} - ${input.flat}, ${input.society}`), { x: MARGIN, y, size: 11, font });
  y -= LINE * 2;
  drawRow(page, bold, y, ["Date", "Note", "Gave", "Got", "Balance"]);
  y -= LINE;

  for (const r of input.rows) {
    if (y < MARGIN + LINE * 3) {
      page = doc.addPage(PAGE);
      y = PAGE[1] - MARGIN;
    }
    drawRow(page, font, y, [
      r.date, (r.note ?? "").slice(0, 38), r.gave ? String(r.gave) : "", r.got ? String(r.got) : "", String(r.running),
    ]);
    y -= LINE;
  }

  y -= LINE;
  page.drawText(`Amount due: Rs ${input.amountDue}`, { x: MARGIN, y, size: 13, font: bold });
  return await doc.save();
}
