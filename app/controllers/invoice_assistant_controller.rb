class InvoiceAssistantController < ApplicationController
  before_action :require_local_account

  def show
    @request_token = SecureRandom.uuid
    load_customers
  end

  def create
    return head :service_unavailable unless InvoiceAssistant.configured?

    @invoice_prompt = params[:invoice_prompt].to_s
    @request_token = params[:request_token].to_s
    @customer_id = params[:customer_id].presence
    unless @invoice_prompt.strip.present? && @invoice_prompt.size <= InvoiceAssistant::MAX_PROMPT_LENGTH
      return show_error("Beschreibe die Rechnung in höchstens #{InvoiceAssistant::MAX_PROMPT_LENGTH} Zeichen.")
    end
    unless @request_token.match?(/\A[0-9a-f-]{36}\z/)
      @request_token = SecureRandom.uuid
      return show_error("Sende die Beschreibung bitte erneut.")
    end

    customer = current_workspace.customers.find_by(id: @customer_id) if @customer_id.to_s.match?(/\A[1-9][0-9]*\z/)
    return show_error("Wähle einen gespeicherten Kunden aus deinem Bereich.") if @customer_id && !customer

    entered_prices = InvoiceAssistant.entered_prices(@invoice_prompt)
    return show_error("Was kostet die Leistung? Gib für jede Position den Einzelpreis an, zum Beispiel 100 Euro oder 89,90 €.") if entered_prices.empty?
    unless @invoice_prompt.match?(InvoiceAssistant::SERVICE_DATE)
      return show_error("Wann wurde die Leistung erbracht? Nenne einen Tag oder Beginn und Ende des Zeitraums.")
    end

    result = InvoiceAssistant.interpret(@invoice_prompt, units: current_workspace.invoice_units, customer_selected: customer.present?)
    return show_error(result["clarification"].strip.truncate(500)) if result["clarification"].present?
    unless InvoiceAssistant.prices_match?(result["lines"], entered_prices)
      return show_error("Ich konnte die Einzelpreise nicht eindeutig zuordnen. Nenne den Preis für jede Position direkt bei der Leistung.")
    end
    if @invoice_prompt.match?(InvoiceAssistant::DATE_RANGE) && result["service_until_on"].blank?
      return show_error("Gib Beginn und Ende des Leistungszeitraums an, zum Beispiel vom 01.10.2026 bis 05.10.2026.")
    end

    customer ||= customer_by_name(result["customer_name"])
    unless customer
      return show_error("Ich konnte den Kunden nicht eindeutig zuordnen. Wähle ihn im Feld „Gespeicherter Kunde“ aus.")
    end

    draft = AssistantInvoiceDraft.create!(current_workspace, request_id: @request_token, customer_id: customer.id,
      title: result["title"].presence, service_on: result["service_on"], service_until_on: result["service_until_on"].presence, lines: result["lines"])
    redirect_to edit_draft_invoices_path(draft_id: draft.id), status: :see_other,
      notice: "Entwurf erstellt. Prüfe Kundendaten, Leistung und Betrag vor dem Festschreiben."
  rescue InvoiceAssistant::Unavailable
    show_error("Das lokale KI-Modell antwortet gerade nicht. Prüfe, ob Ollama läuft und das konfigurierte Modell installiert ist.", status: :service_unavailable)
  rescue AssistantInvoiceDraft::InvalidInput => error
    show_error(error.message)
  end

  private

  def require_local_account
    raise ActiveRecord::RecordNotFound unless Rails.env.local? && current_workspace&.account?
  end

  def load_customers
    @customers = current_workspace.customers.alphabetical
  end

  def customer_by_name(name)
    return unless name.is_a?(String) && name.strip.present?

    matches = current_workspace.customers.select { |customer| customer.name.to_s.strip.casecmp?(name.strip) }
    matches.first if matches.one?
  end

  def show_error(message, status: :unprocessable_entity)
    @assistant_message = message
    load_customers
    render :show, status: status
  end
end
