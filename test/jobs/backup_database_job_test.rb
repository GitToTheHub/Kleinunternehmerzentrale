require "test_helper"
require "tmpdir"

class BackupDatabaseJobTest < ActiveJob::TestCase
  self.use_transactional_tests = false

  setup do
    travel_to Time.zone.local(2026, 1, 8, 3)
    @dir = Pathname.new(Dir.mktmpdir)
    @job = BackupDatabaseJob.new
    dir = @dir
    @job.define_singleton_method(:backup_directory) { dir }
    @today = @dir.join("production-20260108.sqlite3")
    1.upto(7) { |day| FileUtils.touch(@dir.join("production-2026010#{day}.sqlite3")) }
  end

  teardown do
    FileUtils.remove_entry(@dir) if @dir
  end

  test "prüft die neue Datenbank und behält die sieben neuesten Tagesstände" do
    other = @dir.join("production-manuell.sqlite3")
    FileUtils.touch(other)
    @job.perform

    expected = (2..8).map { |day| @dir.join("production-2026010#{day}.sqlite3") }
    assert_equal expected, @dir.children.sort - [ other ]
    assert other.exist?
    assert_equal 0o600, @today.stat.mode & 0o777
    SQLite3::Database.new(@today.to_s, readonly: true) do |database|
      assert_equal Workspace.count, database.get_first_value("SELECT COUNT(*) FROM workspaces")
    end
  end

  test "eine leere Datei wird nicht als gültige SQLite-Datenbank übernommen" do
    @job.define_singleton_method(:create_snapshot) { |path| FileUtils.touch(path) }

    assert_raises(RuntimeError, "Leere Datenbanksicherung") { @job.perform }
    assert_not @today.exist?
  end

  test "eine beschädigte Kopie lässt den bisherigen Tagesstand und ältere Sicherungen unverändert" do
    @today.write("vorheriger Tagesstand")
    before = @dir.children.sort
    @job.define_singleton_method(:create_snapshot) { |path| File.write(path, "defekte SQLite-Datei") }

    assert_raises(SQLite3::NotADatabaseException) { @job.perform }
    assert_equal "vorheriger Tagesstand", @today.read
    assert_equal before, @dir.children.sort
  end
end
