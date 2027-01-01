class StripeOauthController < ApplicationController
  def callback
    response.headers["Referrer-Policy"] = "no-referrer"
    response.headers["Cache-Control"] = "no-store"
    state = session.delete(:stripe_oauth)
    connection = StripeConnection.new(current_workspace)
    unless StripeOauth.enabled?(stripe_oauth_callback_url) && connection.can_remember? && !connection.connected? &&
        state && state["workspace"] == current_workspace.id && state["login"] == @login_session&.id &&
        state["expires"] > Time.current.to_i && ActiveSupport::SecurityUtils.secure_compare(state["nonce"], params[:state].to_s)
      return redirect_to stripe_path, alert: "Die Freigabe passt nicht zu deiner Anmeldung oder ist abgelaufen. Starte die Verbindung erneut."
    end

    if params[:error].present?
      return redirect_to stripe_path, notice: "Die Verbindung wurde nicht hergestellt. Du kannst weiterhin eine Datei verwenden."
    end

    connection.connect!(StripeOauth.exchange(params[:code]))
    redirect_to stripe_path, notice: "Stripe ist verbunden. Wähle jetzt den Zeitraum für den Abruf."
  rescue StripeOauth::Error, StripeConnection::Invalid
    redirect_to stripe_path, alert: "Die Stripe-Freigabe konnte nicht bestätigt werden. Bitte starte die Verbindung erneut."
  end

  private

  def stripe_path = new_platform_payment_path(provider: "stripe", mode: "direct")
end
