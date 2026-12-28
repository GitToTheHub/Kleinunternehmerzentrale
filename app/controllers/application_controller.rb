class ApplicationController < ActionController::Base
  include CurrentWorkspace
  after_action :prevent_private_caching

  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  private

  def prevent_private_caching
    response.headers["Cache-Control"] = "no-store" if cookies[:workspace].present? || @current_workspace || params[:token].present?
  end
end
