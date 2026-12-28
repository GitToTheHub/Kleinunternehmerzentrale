require "test_helper"
require "open3"
require "tmpdir"

class VereinsUiTest < ActiveSupport::TestCase
  test "der Abgleich erkennt neue Oberflächen und lässt lokale Änderungen bei Konflikten stehen" do
    Dir.mktmpdir do |directory|
      root = Pathname.new(directory)
      source = root.join("organisation_management")
      project = root.join("rechnung")
      [ source, project ].each { |base| base.join("app/javascript").mkpath }
      project.join("config").mkpath
      project.join("bin").mkpath
      script = project.join("bin/vereins-ui")
      script.write(Rails.root.join("bin/vereins-ui").read)
      git = lambda do |*args|
        output, status = Open3.capture2e("git", "-C", source.to_s, "-c", "user.name=Test", "-c", "user.email=test@example.org", *args)
        assert status.success?, output
        output.strip
      end
      run_sync = ->(*args) { Open3.capture2e(RbConfig.ruby, script.to_s, *args) }
      git.call("init", "--quiet")
      files = %w[app/javascript/dialog.js app/javascript/focus.js]
      files.each do |file|
        source.join(file).write("alt\n")
        project.join(file).write("alt\n")
      end
      git.call("add", ".")
      git.call("commit", "--no-gpg-sign", "-m", "Teststand")
      lock = project.join("config/vereins-ui.lock")
      base = git.call("rev-parse", "HEAD")
      lock.write([ base, *files ].join("\n") + "\n")
      output, status = run_sync.call("--compare")
      assert status.success?, output
      assert_includes output, "identisch"

      source.join("app/javascript/neu.js").write("neu\n")
      files.each { |file| source.join(file).write("neu\n") }
      git.call("add", ".")
      git.call("commit", "--no-gpg-sign", "-m", "Aktualisiere Teststand")
      project.join(files.last).write("lokal\n")
      output, status = run_sync.call("--update")
      assert_not status.success?
      assert_includes output, "neu.js"
      assert_includes output, "Konflikt"
      assert_equal "alt\n", project.join(files.first).read
      assert_equal "lokal\n", project.join(files.last).read
      assert_equal base, lock.readlines.first.chomp

      project.join(files.last).write("alt\n")
      output, status = run_sync.call("--update")
      assert status.success?, output
      assert_equal "neu\n", project.join(files.first).read
      assert_equal git.call("rev-parse", "HEAD"), lock.readlines.first.chomp
    end
  end
end
