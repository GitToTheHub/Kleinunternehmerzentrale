class PlatformPaymentsController < ApplicationController
  def providers
    render :choose, locals: { show_providers: true }
  end

  def new
    return render :choose unless params[:provider]

    @payment = PlatformPayment.new(provider: provider)
    if @payment.stripe? && params[:manual] != "1"
      return render :choose, locals: { show_providers: true, show_stripe: true } unless %w[direct csv].include?(params[:mode])

      @connection = StripeConnection.new(current_workspace)
      if params[:mode] == "direct" && !@connection.connected? && @connection.can_remember? && StripeOauth.enabled?(stripe_oauth_callback_url)
        nonce = SecureRandom.urlsafe_base64(32)
        session[:stripe_oauth] = { "nonce" => nonce, "workspace" => current_workspace.id,
          "login" => @login_session.id, "expires" => 15.minutes.from_now.to_i }
        @install_url = StripeOauth.install_url(nonce)
      end
      render :stripe
    end
  end

  def preview
    values = params.require(:platform_payment).permit(*PlatformPayment::INPUTS).to_h
    @payment = PlatformPayment.new(values.merge(provider: provider, workspace: workspace!))
    return render :new, status: :unprocessable_entity unless @payment.valid?

    @token = verifier.generate(values.merge("provider" => provider), purpose: current_workspace.id.to_s, expires_in: 30.minutes)
  end

  def create
    values = verifier.verified(params[:token], purpose: current_workspace&.id.to_s)
    unless current_workspace && values
      return redirect_to new_platform_payment_path, alert: "Die Vorschau ist ungültig oder abgelaufen. Bitte starte erneut."
    end

    @payment = PlatformPayment.new(values.merge("workspace" => current_workspace))
    return render :new if params[:edit]
    return render :new, status: :unprocessable_entity unless @payment.save

    redirect_to bookkeeping_entries_path(year: @payment.entries.first.effective_year),
      notice: "#{@payment.name}: Zahlung gespeichert. Du findest die Buchungen über die gemeinsame Belegnummer.", status: :see_other
  end

  private

  def verifier = Rails.application.message_verifier(:platform_payment)

  def provider
    raise ActiveRecord::RecordNotFound unless PlatformPayment::PROVIDERS.key?(params[:provider])

    params[:provider]
  end
end
