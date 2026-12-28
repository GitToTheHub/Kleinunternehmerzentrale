require "tmpdir"

class BackupDatabaseJob < ApplicationJob
  KEEP = 7

  def perform
    dir = backup_directory
    FileUtils.mkdir_p(dir)
    target = dir.join("production-#{Date.current.strftime('%Y%m%d')}.sqlite3")

    # Auf demselben Dateisystem prüfen und erst danach den Tagesstand ersetzen.
    Dir.mktmpdir(".backup-", dir) do |temporary|
      copy = File.join(temporary, "snapshot.sqlite3")
      create_snapshot(copy)
      raise "Leere Datenbanksicherung" unless File.size?(copy)

      File.chmod(0o600, copy)
      SQLite3::Database.new(copy, readonly: true) do |database|
        raise "SQLite-Integritätsprüfung fehlgeschlagen" unless database.execute("PRAGMA quick_check") == [ [ "ok" ] ]
      end
      File.rename(copy, target)
    end

    dir.glob("production-#{'[0-9]' * 8}.sqlite3").sort.reverse.drop(KEEP).each(&:delete)
  end

  private
    def backup_directory
      Rails.root.join("storage/backups")
    end

    def create_snapshot(path)
      ActiveRecord::Base.connection_pool.with_connection do |connection|
        connection.execute("VACUUM INTO #{connection.quote(path)}")
      end
    end
end
