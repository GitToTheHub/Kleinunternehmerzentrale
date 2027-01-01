require "fileutils"
require "open3"
require "openssl"
require "tmpdir"

module LocalMkcert
  def self.files
    root, status = Open3.capture2("mkcert", "-CAROOT")
    ca = File.join(root.chomp, "rootCA.pem")
    return unless status.success? && File.file?(ca)

    directory = File.expand_path("../tmp/ssl", __dir__)
    paths = %w[mkcert.crt mkcert.key].map { |name| File.join(directory, name) }
    return paths if valid?(paths, ca)

    FileUtils.mkdir_p(directory, mode: 0o700)
    Dir.mktmpdir("localhost-", directory) do |tmp|
      cert, key = paths.map { |path| File.join(tmp, File.basename(path)) }
      return unless system("mkcert", "-cert-file", cert, "-key-file", key, "localhost", "127.0.0.1", "::1")
      return unless valid?([ cert, key ], ca)

      File.chmod(0o600, key)
      File.rename(key, paths.last)
      File.rename(cert, paths.first)
    end
    paths
  rescue Errno::ENOENT
    nil
  end

  def self.valid?(paths, ca)
    cert, key = paths
    return false unless File.file?(cert) && File.file?(key)

    store = OpenSSL::X509::Store.new
    store.add_file(ca)
    certificate = OpenSSL::X509::Certificate.new(File.read(cert))
    store.verify(certificate) && OpenSSL::SSL.verify_certificate_identity(certificate, "localhost") &&
      certificate.check_private_key(OpenSSL::PKey.read(File.read(key)))
  rescue OpenSSL::OpenSSLError
    false
  end
end
