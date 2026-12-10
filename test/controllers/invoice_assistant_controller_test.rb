require "test_helper"

class InvoiceAssistantControllerTest < ActionDispatch::IntegrationTest
  setup do
    @workspace = Workspace.create!(email: "assistant@example.test", password: "sicheres-testpasswort")
    @customer = @workspace.customers.create!(name: "Musterfirma", city: "Bremen", country: "DE", payment_due_days: 10)
    post session_url, params: { email: @workspace.email, password: "sicheres-testpasswort" }
    @prompt = "Für Musterfirma heute IT-Support, pauschal 100 Euro"
    @token = SecureRandom.uuid
    @result = {
      "clarification" => nil, "customer_name" => "Musterfirma", "title" => "IT-Support", "service_on" => "2026-11-27",
      "lines" => [ { "description" => "IT-Support", "unit_code" => "LS", "quantity" => "1", "unit_price" => "100,00" } ]
    }
  end

  test "assistant opens directly from invoices and saves a normal draft once" do
    get invoices_url
    assert_select "a[href='#{invoice_assistant_path}']", text: "KI-Rechnungsassistent"

    with_model("test-model") do
      get invoice_assistant_url
      assert_select "textarea[name=invoice_prompt][required]"
      assert_select "option[value='#{@customer.id}']"

      with_model_response(@result) do
        assert_no_difference "Invoice.count" do
          assert_difference "InvoiceDraft.count", 1 do
            submit
            submit
          end
        end
      end
    end

    draft = @workspace.invoice_drafts.sole
    assert_redirected_to edit_draft_invoices_path(draft_id: draft.id)
    follow_redirect!
    assert_select "#invoice_buyer_name[value='Musterfirma']"
    assert_select "#invoice_title[value='IT-Support']"
    assert_select "#invoice_service_on[value='2026-11-27']"
    assert_select "input[name$='[unit_price]'][value='100,00']"
  end

  test "asks for a selection when a name is ambiguous and rejects a foreign customer id" do
    @workspace.customers.create!(name: @customer.name)
    foreign = workspaces(:one).customers.create!(name: @customer.name)
    assert_no_difference "InvoiceDraft.count" do
      with_model("test-model") do
        with_model_response(@result) do
          submit
          assert_response :unprocessable_entity
          assert_select "[role=alert]", /nicht eindeutig/
          assert_select "textarea", text: @prompt
        end

        submit(customer_id: foreign.id)
        assert_response :unprocessable_entity
        assert_select "[role=alert]", /aus deinem Bereich/
      end
    end
  end

  test "keeps the prompt when the model asks a follow-up or is unavailable" do
    with_model("test-model") do
      assert_no_difference "InvoiceDraft.count" do
        with_model_response({ "clarification" => "Wie viel kostet die Leistung?" }) do
          submit
          assert_response :unprocessable_entity
          assert_select "[role=alert]", /Wie viel kostet/
        end
        with_model_response(nil) do
          submit
          assert_response :service_unavailable
          assert_select "textarea", text: @prompt
        end
      end
    end
  end

  test "asks for a price even when the description contains a quantity and date" do
    with_model("test-model") do
      assert_no_difference "InvoiceDraft.count" do
        submit(invoice_prompt: "Für Musterfirma am 24.11.2026 3 Stunden IT-Support berechnen")
      end
      assert_response :unprocessable_entity
      assert_select "[role=alert]", /Was kostet die Leistung/
    end
  end

  test "rejects a changed price or a second line with a duplicated price" do
    line = @result.fetch("lines").sole
    with_model("test-model") do
      assert_no_difference "InvoiceDraft.count" do
        [ [ line.merge("unit_price" => "1.00") ], [ line, line ] ].each do |lines|
          with_model_response(@result.merge("lines" => lines)) do
            submit
            assert_response :unprocessable_entity
            assert_select "[role=alert]", /Einzelpreise nicht eindeutig/
          end
        end
      end
    end
  end

  test "saves both dates of a service period and rejects a missing or reversed end" do
    @prompt = "Für Musterfirma vom 24. bis 26. November 2026 IT-Support, pauschal 100 Euro"
    result = @result.merge("service_on" => "2026-11-24")
    with_model("test-model") do
      assert_no_difference "InvoiceDraft.count" do
        with_model_response(result) do
          submit
          assert_response :unprocessable_entity
          assert_select "[role=alert]", /Beginn und Ende/
        end
        with_model_response(result.merge("service_until_on" => "2026-11-23")) do
          submit
          assert_response :unprocessable_entity
          assert_select "[role=alert]", /nach dem Beginn/
        end
      end
      with_model_response(result.merge("service_until_on" => "2026-11-26")) { submit }
      assert_response :see_other
      assert_equal "2026-11-24", @workspace.invoice_drafts.sole.data["service_on"]
      assert_equal "2026-11-26", @workspace.invoice_drafts.sole.data["service_until_on"]
    end
  end

  test "asks for a date when the description contains only a price and a service" do
    with_model("test-model") do
      assert_no_difference "InvoiceDraft.count" do
        submit(invoice_prompt: "Für Musterfirma IT-Support pauschal für 89,90 €")
      end
      assert_response :unprocessable_entity
      assert_select "[role=alert]", /Wann wurde die Leistung erbracht/
    end
  end

  test "unconfigured accounts get setup help while guests cannot access the assistant" do
    with_model(nil) do
      get invoice_assistant_url
      assert_select "code", text: "INVOICE_ASSISTANT_MODEL"
      submit
      assert_response :service_unavailable
    end

    delete session_url
    get invoice_assistant_url
    assert_response :not_found
  end

  private

  def with_model(model)
    previous = ENV["INVOICE_ASSISTANT_MODEL"]
    ENV["INVOICE_ASSISTANT_MODEL"] = model
    yield
  ensure
    ENV["INVOICE_ASSISTANT_MODEL"] = previous
  end

  def with_model_response(result)
    original = Net::HTTP.method(:new)
    body = { message: { content: result.to_json } }.to_json
    http = original.call("127.0.0.1", 11434, nil)
    expected_prompt = @prompt
    test = self
    http.define_singleton_method(:request) do |request|
      raise Errno::ECONNREFUSED unless result

      test.assert_equal "/api/chat", request.path
      payload = JSON.parse(request.body)
      test.assert_equal expected_prompt, payload.fetch("messages").last.fetch("content")
      test.assert_equal "test-model", payload.fetch("model")
      response = Net::HTTPOK.new("1.1", "200", "OK")
      response.define_singleton_method(:body) { body }
      response
    end
    Net::HTTP.define_singleton_method(:new) do |host, port, *args|
      host == "127.0.0.1" && port == 11434 ? http : original.call(host, port, *args)
    end
    yield
  ensure
    Net::HTTP.define_singleton_method(:new, original)
  end

  def submit(**attributes)
    post invoice_assistant_url, params: { invoice_prompt: @prompt, request_token: @token }.merge(attributes)
  end
end
