# Löscht Gast-Bereiche, die seit drei Monaten nicht benutzt wurden.
class PurgeInactiveWorkspacesJob < ApplicationJob
  queue_as :default

  def perform
    LoginSession.expired.delete_all
    Workspace.purge_expired_guests
  end
end
