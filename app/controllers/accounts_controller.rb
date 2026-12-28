class AccountsController < ApplicationController
  rate_limit to: 5, within: 10.minutes, only: :create, name: "registration", with: -> { redirect_to new_account_path, alert: "Zu viele Anmeldungen. Bitte warte kurz." }
  rate_limit to: 5, within: 10.minutes, only: :destroy, with: -> { redirect_to invoices_path, alert: "Zu viele Versuche. Bitte warte kurz." }

  def new
    redirect_to invoices_path if current_workspace&.account?
  end

  # Aus dem Gast-Bereich wird ein Konto. Alle bisherigen Daten bleiben erhalten.
  def create
    return redirect_to invoices_path if current_workspace&.account?

    workspace = Workspace.find(workspace!.id)
    if workspace.register(email: params[:email], password: params[:password], password_confirmation: params[:password_confirmation])
      start_workspace(workspace)
      ConfirmationMailer.confirm(workspace).deliver_later
      redirect_to invoices_path, notice: "Dein Konto ist angelegt. Wir haben dir eine E-Mail geschickt. Bitte klicke auf den Link darin, damit deine Daten dauerhaft gespeichert bleiben."
    else
      @workspace = workspace
      render :new, status: :unprocessable_entity
    end
  end

  def destroy
    if current_workspace&.account? && !current_workspace.authenticate(params[:password].to_s)
      return redirect_to invoices_path, alert: "Das Passwort stimmt nicht. Deine Daten bleiben erhalten."
    end

    current_workspace&.erase!
    end_workspace
    redirect_to root_path, notice: "Alle deine Daten wurden gelöscht."
  end
end
