module CurrentWorkspace
  extend ActiveSupport::Concern

  COOKIE = :workspace
  class GuestLimit < StandardError; end
  class LoginExpired < StandardError; end

  included do
    helper_method :current_workspace, :workspace?
    rescue_from LoginExpired do
      cookies.delete(COOKIE)
      message = "Deine Anmeldung ist abgelaufen. Melde dich erneut an, bevor du speicherst."
      respond_to do |format|
        format.html { redirect_to new_session_path, alert: message, status: :see_other }
        format.any { render json: { error: message }, status: :unauthorized }
      end
    end
    rescue_from GuestLimit do
      render plain: "Zu viele neue Gastbereiche. Bitte versuche es später erneut.", status: :too_many_requests
    end
  end

  private

  def current_workspace
    return @current_workspace if defined?(@current_workspace)

    token = cookies.signed[COOKIE]
    @current_workspace = if token.is_a?(String) && token.start_with?("login-")
      @login_session = LoginSession.lookup(token.delete_prefix("login-"))
      @login_session&.record_activity { |key| write_workspace_cookie("login-#{key}", @login_session.expires_at) }
      @login_session&.workspace
    elsif token.is_a?(String)
      Workspace.find_by(token: token, email: nil)
    end
    @current_workspace&.touch_activity
    @current_workspace
  end

  def workspace?
    current_workspace.present?
  end

  def workspace!
    return current_workspace if current_workspace

    raise LoginExpired if cookies.signed[COOKIE].to_s.start_with?("login-")

    key = "guest:#{Digest::SHA256.hexdigest(request.remote_ip.to_s)}"
    raise GuestLimit if Rails.cache.increment(key, 1, expires_in: 10.minutes).to_i > 30

    start_workspace(Workspace.create!)
  end

  def start_workspace(workspace)
    current_workspace
    @login_session&.delete
    @current_workspace = workspace
    if workspace.account?
      reset_session
      @login_session, key = LoginSession.issue!(workspace, request.user_agent)
      write_workspace_cookie("login-#{key}", @login_session.expires_at)
    else
      write_workspace_cookie(workspace.token, 1.year.from_now)
    end
    workspace
  end

  def write_workspace_cookie(value, expires)
    cookies.signed[COOKIE] = {
      value: value, expires: expires, httponly: true, same_site: :lax, secure: Rails.env.production?
    }
  end

  def end_workspace
    current_workspace
    @login_session&.delete
    reset_session
    cookies.delete(COOKIE)
    @current_workspace = nil
  end
end
