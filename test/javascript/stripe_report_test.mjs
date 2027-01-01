import { readFileSync } from "node:fs"
import test from "node:test"
import assert from "node:assert/strict"

const source = readFileSync(new URL("../../app/javascript/stripe_report.js", import.meta.url), "utf8")
const { readStripeReport } = await import(`data:text/javascript;base64,${Buffer.from(source).toString("base64")}`)
const csv = readFileSync(new URL("../fixtures/files/stripe-example.csv", import.meta.url), "utf8")

test("CSV bleibt lokal, nur zulässige Felder werden weitergereicht", () => {
  const rows = readStripeReport("\uFEFF" + csv.replace("Warenverkauf, vertraulich", 'Test,\n""vertraulich""').replaceAll("\n", "\r\n"))
  assert.equal(rows.length, 4)
  assert.equal(rows[1].radar, true)
  assert.equal(rows[0].fee, "-0.70")
  assert.doesNotMatch(JSON.stringify(rows), /vertraulich|tester@|customer_email|description/)
})

test("Semikolon und deutsche Dezimalwerte bleiben unverändert", () => {
  const rows = readStripeReport(csv.replaceAll(",", ";").replace("9.30", "9,30"))
  assert.equal(rows[0].gross, "9,30")
})

test("Zahlungsgründe werden lokal erkannt, Beschreibung und E-Mail bleiben im Browser", () => {
  const rules = { support: "donation", invoice: "invoice" }
  const rows = readStripeReport(csv.replace("Warenverkauf, vertraulich", "Donation, vertraulich"), rules)
  assert.equal(rows[0].hint, "support")
  assert.doesNotMatch(JSON.stringify(rows), /vertraulich|tester@|Donation/)
  assert.equal(readStripeReport(csv.replace("Warenverkauf, vertraulich", "Donation, Invoice"), rules)[0].hint, "unclear")
})

test("fehlende Spalten, leere Berichte, defekte Zeilen und übergroße Berichte werden abgewiesen", () => {
  const [header, row] = csv.split("\n")
  for (const bad of [header, "", header + "\n" + row + ",extra", csv.replace("gross","falsch"), csv + '"', csv.replace("description","gross"), header + "\n" + (row + "\n").repeat(201)]) {
    assert.throws(() => readStripeReport(bad))
  }
})
