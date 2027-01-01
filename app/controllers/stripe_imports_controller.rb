class StripeImportsController < ApplicationController
  before_action :prevent_import_caching
  rate_limit to: 12, within: 1.minute, only: %i[retrieve assignment],
    with: -> { redirect_to stripe_path, alert: "Zu viele Abrufe. Bitte warte kurz." }

  rescue_from StripeBalanceTransactions::Error do |error|
    redirect_to stripe_path, alert: error.message
  end
  rescue_from StripeConnection::Invalid do
    redirect_to stripe_path, alert: "Der gespeicherte Zugang ist nicht mehr lesbar. Trenne die Verbindung und richte sie neu ein."
  end
  rescue_from StripeOauth::Error do
    redirect_to stripe_path, alert: "Stripe konnte die Freigabe nicht erneuern. Versuche es später erneut oder trenne die Verbindung und verbinde Stripe neu."
  end

  def retrieve
    connection = StripeConnection.new(current_workspace)
    from, to = date_param(:from), date_param(:to)
    session[:stripe_review_scope] ||= SecureRandom.hex(16)
    return redirect_to_live(from, to) if connection.connected?

    key = request.request_parameters["stripe_key"].to_s.strip
    rows = StripeBalanceTransactions.call(key: key, from: from, to: to)
    if key.start_with?("rk_test_")
      return redirect_to stripe_path, notice: "Testverbindung erfolgreich: #{rows.size} Testvorgänge. Testdaten werden nicht gebucht."
    end

    if params[:remember] == "1" && connection.can_remember?
      connection.remember!(key)
      flash[:notice] = "Stripe-Verbindung gespeichert."
      # Reuse the validation request once, not on subsequent reloads.
      return redirect_to_live(from, to, initial: review_cache.write(rows))
    end

    return redirect_to stripe_path, notice: "Keine Saldenbewegungen im gewählten Zeitraum." if rows.empty?

    id = review_cache.write(rows)
    return redirect_to stripe_path, alert: "Die Vorschau konnte nicht vorbereitet werden. Bitte versuche es erneut.", status: :see_other unless id

    redirect_to assignment_stripe_imports_path(abruf: id), status: :see_other
  end

  def assignment
    return redirect_to stripe_path unless params[:abruf] || params[:zeitraum]
    return expired unless current_workspace && session[:stripe_review_scope]

    if params[:zeitraum]
      period = review_cache.live_params(params[:zeitraum])
      connection = StripeConnection.new(current_workspace)
      return expired unless period && connection.connected?

      from, to, initial = period
      rows = review_cache.take_initial(initial) if initial
      rows ||= StripeBalanceTransactions.call(key: connection.read, from: Date.iso8601(from), to: Date.iso8601(to))
      return redirect_to stripe_path, notice: "Keine Saldenbewegungen im gewählten Zeitraum." if rows.empty?
    else
      @one_time = true
      rows = review_cache.read(params[:abruf])
      return expired unless rows
    end

    start_review(rows)
  end

  def disconnect
    session.delete(:stripe_oauth)
    session.delete(:stripe_review_scope)
    StripeConnection.new(current_workspace).disconnect!
    redirect_to stripe_path, notice: "Stripe-Zugang aus der App entfernt. Bereits erfasste Buchungen bleiben erhalten.", status: :see_other
  end

  def review
    start_review(StripeReport.read(params[:stripe_rows]))
  rescue StripeReport::Invalid
    redirect_to new_platform_payment_path(provider: "stripe", mode: "csv"), alert: "Der Bericht ist ungültig oder zu groß. Bitte prüfe die Datei."
  end

  def preview
    rows = verified(:review)
    return expired unless rows

    choices = rows.reject { |row| row["note"] }.to_h do |row|
      id = row.fetch("id")
      choice = params[:choices][id] if params[:choices].is_a?(ActionController::Parameters)
      [ id, choice.is_a?(ActionController::Parameters) ? choice.permit(:purpose, :paid_on, :fee_on).to_h : {} ]
    end
    @import = StripeImport.new(workspace: current_workspace, rows: rows, choices: choices)
    return show_review unless @import.valid?

    @token = sign({ "rows" => rows, "choices" => choices }, :confirm)
  end

  def create
    payload = verified(:confirm)
    return expired unless payload

    @import = StripeImport.new(workspace: current_workspace, rows: payload.fetch("rows"), choices: payload.fetch("choices"))
    return show_review if params[:edit]
    if params[:confirmed] != "1"
      flash.now[:alert] = "Bestätige die geprüften Beträge und die Zuordnung vor der Übernahme."
      @token = params[:token]
      return show_review unless @import.valid?
      return render :preview, status: :unprocessable_entity
    end
    return show_review unless @import.save

    redirect_to bookkeeping_entries_path(year: @import.totals.keys.last), status: :see_other,
      notice: "Stripe: #{@import.entries.size} Buchungen übernommen (#{@import.totals.keys.join(', ')})."
  end

  private

  def review_cache
    @review_cache ||= StripeReviewCache.new(workspace!, session[:stripe_review_scope])
  end

  def redirect_to_live(from, to, initial: nil)
    return redirect_to stripe_path, alert: "Prüfe den Zeitraum." unless from && to

    period = review_cache.live_request(from: from.iso8601, to: to.iso8601, initial: initial)
    redirect_to assignment_stripe_imports_path(zeitraum: period), status: :see_other
  end

  def stripe_path = new_platform_payment_path(provider: "stripe", mode: "direct")

  def date_param(key)
    value = params[key].to_s
    Date.iso8601(value) if value.match?(/\A\d{4}-\d{2}-\d{2}\z/)
  rescue Date::Error
    nil
  end

  def start_review(rows)
    @import = StripeImport.new(workspace: workspace!, rows: rows, choices: {})
    @import.flag_duplicates
    show_review
  end

  def prevent_import_caching
    response.headers["Cache-Control"] = "no-store"
  end

  def show_review
    @token = sign(@import.rows, :review)
    render :review, status: @import.errors.any? ? :unprocessable_entity : :ok
  end

  def verifier = Rails.application.message_verifier(:stripe_import)

  def sign(value, step)
    verifier.generate(value, purpose: "#{current_workspace.id}:#{step}", expires_in: 30.minutes)
  end

  def verified(step)
    return unless current_workspace && params[:token].is_a?(String)

    verifier.verified(params[:token], purpose: "#{current_workspace.id}:#{step}")
  end

  def expired
    redirect_to new_platform_payment_path(provider: "stripe"), alert: "Die Vorschau ist ungültig oder abgelaufen. Rufe die Zahlungen erneut ab oder lies den Bericht erneut ein."
  end
end
