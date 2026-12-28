require "test_helper"

class WorkspaceIsolationTest < ActionDispatch::IntegrationTest
  test "zwei Konten behalten getrennte Geschäftsdaten, Anmeldungen und Exporte" do
    owner = workspaces(:one)
    owner.update!(email: "inhaber@example.test", password: "anderes-passwort")
    browser = open_session
    browser.post session_url, params: { email: owner.email, password: "anderes-passwort" }
    draft = owner.invoice_drafts.create!(data: { "buyer_name" => "NurInhaberEntwurf" })
    owner.customers.create!(name: "NurInhaberKunde")
    asset = owner.business_assets.create!(name: "NurInhaberLaptop", acquired_on: "2026-02-01", paid_on: "2026-02-01", cost: 1200, useful_life: 3)
    entry = owner.bookkeeping_entries.create!(paid_on: "2026-03-04", kind: "income", category: "income_small", amount: 125, description: "NurInhaberZahlung")
    data = invoices(:one).attributes.slice(*Invoice::COPIED_ATTRIBUTES).merge(
      "buyer_name" => "NurInhaberAngebot", "customer_id" => nil, "issued_on" => "2026-10-05", "service_on" => "2026-10-05",
      "invoice_lines_attributes" => { "0" => { "description" => "Arbeit", "quantity" => "1", "unit_price" => "100", "unit_code" => "HUR", "tax_rate" => "0" } })
    offer = owner.sales_documents.create!(kind: "offer", document_date: "2026-10-05", data: data)
    browser.post preview_bookkeeping_imports_url, params: { bookkeeping_import: {
      year: 2025, covered_through: "2025-03-31", source: "NurInhaberImport", amounts: { income_small: "100,00" } } }
    token = Nokogiri::HTML(browser.response.body).at_css("input[name=token]")["value"]

    post account_url, params: { email: "zweites@example.test", password: "eigenes-passwort", password_confirmation: "eigenes-passwort" }
    assert_redirected_to invoices_url
    invoice = invoices(:one)
    [ invoice_path(invoice), xrechnung_invoice_path(invoice), edit_draft_invoices_path(draft_id: draft.id),
      draft_preview_invoices_path(draft_id: draft.id), edit_bookkeeping_entry_path(entry), edit_business_asset_path(asset),
      sales_document_path(offer), new_bookkeeping_entry_path(invoice_id: invoice.id) ].each do |path|
      get path
      assert_response :not_found, path
    end
    delete business_asset_path(asset)
    assert_response :not_found
    delete bookkeeping_entry_path(entry)
    assert_response :not_found
    post accept_sales_document_path(offer)
    assert_response :not_found
    assert_no_difference "BookkeepingImport.count" do
      post bookkeeping_imports_path, params: { token: token, confirmed: "1" }
    end
    get new_invoice_path
    assert_not_includes response.body, "NurInhaber"
    get export_path
    Zip::File.open_buffer(response.body) do |zip|
      zip.each do |file|
        assert_not_includes file.get_input_stream.read, "NurInhaber"
      end
    end
    delete others_session_path
    delete account_path, params: { password: "eigenes-passwort" }
    browser.get session_path
    assert_equal 200, browser.response.status
    browser.get export_path
    Zip::File.open_buffer(browser.response.body) do |zip|
      assert_includes zip.read("buchhaltung.csv"), "NurInhaberZahlung"
      assert_includes zip.read("kunden.csv"), "NurInhaberKunde"
      assert_includes zip.read("anlagegueter.csv"), "NurInhaberLaptop"
      assert_includes zip.read("angebote-und-auftraege.json"), "NurInhaberAngebot"
      assert_includes zip.read("entwuerfe/#{draft.id}.json"), "NurInhaberEntwurf"
    end
  end
end
