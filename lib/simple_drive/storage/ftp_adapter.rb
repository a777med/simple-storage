# frozen_string_literal: true

require "net/ftp"
require "stringio"

module SimpleDrive
  module Storage
    class FtpAdapter
      BACKEND_NAME = "ftp"

      NETWORK_ERRORS = [
        SocketError,
        IOError,
        Errno::ECONNREFUSED,
        Errno::ECONNRESET,
        Errno::EHOSTUNREACH,
        Errno::ENETUNREACH,
        Errno::ETIMEDOUT,
        Net::OpenTimeout,
        Net::ReadTimeout
      ].freeze

      def initialize(host:, username:, password:, root: "", port: 21, passive: true)
        @host = host
        @port = port
        @username = username
        @password = password
        @root = root.to_s.sub(%r{/+\z}, "")
        @passive = passive
      end

      def backend_name
        BACKEND_NAME
      end

      def store(id:, data:)
        path = object_path(id)

        with_ftp do |ftp|
          mkdir_p(ftp, File.dirname(path))
          ftp.storbinary("STOR #{path}", StringIO.new(data), 1024)
        end

        true
      rescue Net::FTPError, *NETWORK_ERRORS => error
        raise Error, "FTP store failed for id=#{id.inspect}: #{error.class}: #{error.message}"
      end

      def fetch(id:)
        path = object_path(id)

        with_ftp do |ftp|
          io = StringIO.new(String.new(encoding: Encoding::BINARY))
          ftp.retrbinary("RETR #{path}", 1024) { |chunk| io.write(chunk) }
          io.string
        end
      rescue Net::FTPPermError
        nil
      rescue Net::FTPError, *NETWORK_ERRORS => error
        raise Error, "FTP fetch failed for id=#{id.inspect}: #{error.class}: #{error.message}"
      end

      private

      def object_path(id)
        key = StorageKey.for(id)
        return key if @root.empty?

        "#{@root}/#{key}"
      end

      def with_ftp
        ftp = Net::FTP.new
        ftp.connect(@host, @port)
        ftp.passive = @passive
        ftp.login(@username, @password)
        ftp.binary = true

        yield ftp
      ensure
        ftp&.close
      end

      def mkdir_p(ftp, path)
        return if path == "." || path.empty?

        current = ""

        path.split("/").reject(&:empty?).each do |part|
          current = current.empty? ? part : "#{current}/#{part}"
          begin
            ftp.mkdir(current)
          rescue Net::FTPPermError
            # Directory probably exists.
          end
        end
      end
    end
  end
end
