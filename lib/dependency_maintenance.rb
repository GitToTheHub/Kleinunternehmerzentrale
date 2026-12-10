require "bundler"
require "json"
require "net/http"
require "uri"
require "time"
require "pathname"
require "fileutils"

# Used only by the maintenance workflow, never by an application request.
class DependencyMaintenance
  RUBY_INDEX = "https://cache.ruby-lang.org/pub/ruby/index.txt".freeze

  def initialize(root: Dir.pwd, fetcher: nil)
    @root = Pathname.new(root)
    @fetcher = fetcher || method(:fetch)
  end

  def self.verify_versions!(before, after)
    after.each do |name, versions|
      raise "Prerelease rejected: #{name}" if versions.any? { |version| Gem::Version.new(version).prerelease? }
    end
    before.each do |name, versions|
      next unless after[name]
      after[name].each do |version|
        next if versions.include?(version)
        unless versions.any? { |previous| minor_upgrade?(previous, version) }
          raise "Major, prerelease or downgrade rejected: #{name} #{versions.join('/')} -> #{version}"
        end
      end
    end
  end

  def self.minor_upgrade?(old_value, new_value)
    old_version, new_version = [ old_value, new_value ].map { |value| Gem::Version.new(value) }
    !new_version.prerelease? && new_version >= old_version && old_version.segments.first == new_version.segments.first
  end

  def self.ruby_releases(index)
    index.scan(/\bruby-(\d+\.\d+\.\d+)\.tar\.gz\b/).flatten.uniq.map { |version| Gem::Version.new(version) }.sort
  end

  def prepare(report_path)
    current = ruby_version
    releases = self.class.ruby_releases(@fetcher.call(RUBY_INDEX))
    raise "No stable Ruby releases found in the official index" if releases.empty?
    target = releases.select { |release| self.class.minor_upgrade?(current, release.to_s) }.last&.to_s || current
    report = {
      "created_at" => Time.now.utc.iso8601, "ruby_before" => current, "ruby_target" => target,
      "ruby_latest" => releases.last.to_s, "gems_before" => locked_versions,
      "direct_dependencies" => Bundler::LockfileParser.new(@root.join("Gemfile.lock").read).dependencies.keys,
      "changes" => [], "manual_updates" => [], "warnings" => []
    }
    if target != current
      tool_versions = @root.join(".tool-versions")
      tool_versions.write(tool_versions.read.sub(/^ruby \S+$/, "ruby #{target}"))
      dockerfile = @root.join("Dockerfile")
      raise "Ruby build argument missing in Dockerfile" unless dockerfile.read.match?(/^ARG RUBY_VERSION=\S+$/)
      dockerfile.write(dockerfile.read.sub(/^ARG RUBY_VERSION=\S+$/, "ARG RUBY_VERSION=#{target}"))
    end
    write_report(report_path, report)
    target
  end

  def verify(report_path)
    report = JSON.parse(File.read(report_path))
    after = locked_versions
    self.class.verify_versions!(report.fetch("gems_before"), after)
    unless self.class.minor_upgrade?(report.fetch("ruby_before"), ruby_version)
      raise "Major, prerelease or downgrade of Ruby rejected"
    end
    raise "Ruby differs from the update plan" unless ruby_version == report.fetch("ruby_target")
    raise "Ruby differs between Dockerfile and .tool-versions" unless @root.join("Dockerfile").read[/^ARG RUBY_VERSION=(\S+)$/, 1] == ruby_version
    parser = Bundler::LockfileParser.new(@root.join("Gemfile.lock").read)
    raise "Gemfile.lock Ruby version is not current" unless parser.ruby_version.to_s[/\Aruby (\d+\.\d+\.\d+)/, 1] == ruby_version
    changes = []
    changes << "Ruby: #{report['ruby_before']} → #{ruby_version}" if report["ruby_before"] != ruby_version
    after.each do |name, versions|
      previous = report["gems_before"][name]
      next if previous == versions
      changes << "#{name}: #{previous&.join('/') || 'neu'} → #{versions.join('/')}"
    end
    report["gems_after"] = after
    report["changes"] = changes
    write_report(report_path, report)
    !changes.empty?
  end

  def report_manual_updates(report_path)
    report = JSON.parse(File.read(report_path))
    if Gem::Version.new(report.fetch("ruby_latest")) > Gem::Version.new(ruby_version) && !self.class.minor_upgrade?(ruby_version, report.fetch("ruby_latest"))
      report["manual_updates"] << "Ruby #{report['ruby_latest']} ist verfügbar; aktuell #{ruby_version}. Versionssprünge werden manuell geprüft."
    end
    after = report.fetch("gems_after", report.fetch("gems_before"))
    report.fetch("direct_dependencies").sort.each do |name|
      current = after[name]&.map { |version| Gem::Version.new(version) }&.max
      next unless current
      begin
        latest = Gem::Version.new(JSON.parse(@fetcher.call("https://rubygems.org/api/v1/versions/#{name}/latest.json")).fetch("version"))
        if latest > current
          report["manual_updates"] << "#{name}: #{current} → #{latest} (nicht automatisch übernommen)"
        end
      rescue StandardError => error
        report["warnings"] << "Versionsprüfung für #{name} fehlgeschlagen: #{error.class}"
      end
    end
    write_report(report_path, report)
    report
  end

  private

  def ruby_version
    @root.join(".tool-versions").read[/^ruby (\d+\.\d+\.\d+)$/, 1] || raise("No pinned Ruby version in .tool-versions")
  end

  def locked_versions
    Bundler::LockfileParser.new(@root.join("Gemfile.lock").read).specs.group_by(&:name)
      .transform_values { |specs| specs.map { |spec| spec.version.to_s }.uniq.sort }
  end

  def write_report(path, report)
    FileUtils.mkdir_p(File.dirname(path))
    File.write(path, JSON.pretty_generate(report) + "\n")
  end

  def fetch(address)
    uri = URI(address)
    response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 10, read_timeout: 30) do |http|
      http.get(uri.request_uri, { "User-Agent" => "Kleinunternehmerzentrale-Dependency-Maintenance/1.0" })
    end
    raise "Version source returned HTTP #{response.code}" unless response.is_a?(Net::HTTPSuccess)
    response.body
  end
end
