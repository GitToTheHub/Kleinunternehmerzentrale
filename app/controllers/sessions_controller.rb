class SessionsController < ApplicationController
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> { redirect_to new_session_path, alert: "Zu viele Versuche. Bitte warte kurz." }

  def new
  end

  def create
    workspace = Workspace.where.not(email: nil).find_by(email: params[:email].to_s)
    if workspace&.authenticate(params[:password].to_s)
      start_workspace(workspace)
      redirect_to invoices_path, notice: "Willkommen zurück."
    else
      flash.now[:alert] = "E-Mail-Adresse oder Passwort stimmt nicht."
      render :new, status: :unprocessable_entity
    end
  end

  def show
    return redirect_to new_session_path unless current_workspace&.account?

    @logins = current_workspace.login_sessions.active.order(last_seen_at: :desc)
  end

  def others
    return redirect_to new_session_path unless current_workspace&.account?

    current_workspace.login_sessions.where.not(id: @login_session.id).delete_all
    redirect_to session_path, notice: "Alle anderen Geräte wurden abgemeldet.", status: :see_other
  end

  def destroy
    end_workspace
    redirect_to root_path, notice: "Du bist abgemeldet."
  end
end
