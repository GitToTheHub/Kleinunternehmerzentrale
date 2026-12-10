require "test_helper"
require Rails.root.join("lib/dependency_maintenance")
require "tmpdir"

class DependencyMaintenanceTest < ActiveSupport::TestCase
  test "Ruby und Gems erlauben stabile Patch- und Minorversionen" do
    assert DependencyMaintenance.minor_upgrade?("4.0.9", "4.0.10")
    assert DependencyMaintenance.minor_upgrade?("4.0.9", "4.1.0")
    assert DependencyMaintenance.minor_upgrade?("8.1.4", "8.1.4")
    %w[4.0.8 5.0.0 4.0.10.pre].each do |value|
      assert_not DependencyMaintenance.minor_upgrade?("4.0.9", value)
    end
    assert DependencyMaintenance.minor_upgrade?("8.0.3", "8.1.1")
    assert DependencyMaintenance.minor_upgrade?("8.0.3", "8.0.4")
    assert DependencyMaintenance.minor_upgrade?("8.1.1", "8.1.1")
    %w[8.0.2 9.0.0 8.1.1.pre].each do |version|
      assert_not DependencyMaintenance.minor_upgrade?("8.0.3", version)
      assert_raises(RuntimeError) { DependencyMaintenance.verify_versions!({ "puma" => [ "8.0.3" ] }, { "puma" => [ version ] }) }
    end
    DependencyMaintenance.verify_versions!({ "rails" => [ "8.1.4" ], "puma" => [ "8.0.3" ] }, { "rails" => [ "8.2.0" ], "puma" => [ "8.1.1" ] })
    assert_raises(RuntimeError) do
      DependencyMaintenance.verify_versions!({}, { "new_dependency" => [ "1.0.0.pre" ] })
    end
  end

  test "Ruby-Aktualisierung hält Versionsdatei und Docker- sowie Paketangaben synchron" do
    Dir.mktmpdir do |directory|
      root = Pathname.new(directory)
      root.join(".tool-versions").write("ruby 4.0.9\n")
      root.join("Dockerfile").write("ARG RUBY_VERSION=4.0.9\nFROM ruby:$RUBY_VERSION\n")
      root.join("Gemfile.lock").write(Rails.root.join("Gemfile.lock").read.sub(/RUBY VERSION\n +ruby \S+/, "RUBY VERSION\n   ruby 4.0.9p0"))
      source = "ruby-4.0.8.tar.gz ruby-4.0.10.tar.gz ruby-4.1.0.tar.gz ruby-4.2.0-preview1.tar.gz ruby-5.0.0.tar.gz"
      maintenance = DependencyMaintenance.new(root: root, fetcher: ->(_) { source })
      report = root.join("tmp/report.json")
      assert_equal "4.1.0", maintenance.prepare(report)
      assert_equal "ruby 4.1.0\n", root.join(".tool-versions").read
      assert_includes root.join("Dockerfile").read, "RUBY_VERSION=4.1.0"
      assert_raises(RuntimeError) { maintenance.verify(report) }
      root.join("Gemfile.lock").write(root.join("Gemfile.lock").read.sub(/ruby 4\.0\.9/, "ruby 4.1.0"))
      assert maintenance.verify(report)
      assert_includes JSON.parse(report.read)["changes"], "Ruby: 4.0.9 → 4.1.0"
    end
  end

  test "Nicht erreichbare Ruby-Quelle führt zu einem Fehler ohne Versionsdateien zu verändern" do
    Dir.mktmpdir do |directory|
      root = Pathname.new(directory)
      root.join(".tool-versions").write("ruby 4.0.9\n")
      maintenance = DependencyMaintenance.new(root: root, fetcher: ->(_) { "invalid response" })
      assert_raises(RuntimeError) { maintenance.prepare(root.join("report.json")) }
      assert_equal "ruby 4.0.9\n", root.join(".tool-versions").read
    end
  end

  test "Versionsbericht meldet blockierte Upgrades und fehlgeschlagene Abfragen" do
    Dir.mktmpdir do |directory|
      root = Pathname.new(directory)
      root.join(".tool-versions").write("ruby 4.0.9\n")
      report = root.join("report.json")
      report.write(JSON.generate({
        ruby_latest: "5.0.0", gems_before: { "rails" => [ "8.1.4.1" ], "puma" => [ "8.0.2" ] },
        direct_dependencies: [ "rails", "puma" ], manual_updates: [], warnings: []
      }))
      fetcher = lambda do |address|
        raise IOError, "offline" if address.include?("/puma/")
        JSON.generate(version: "9.0.0")
      end
      result = DependencyMaintenance.new(root: root, fetcher: fetcher).report_manual_updates(report)
      assert_equal 2, result.fetch("manual_updates").size
      assert_match "Ruby 5.0.0", result.fetch("manual_updates").first
      assert_match "rails: 8.1.4.1 → 9.0.0", result.fetch("manual_updates").last
      assert_equal [ "Versionsprüfung für puma fehlgeschlagen: IOError" ], result.fetch("warnings")
    end
  end
end
