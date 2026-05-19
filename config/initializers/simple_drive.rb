module SimpleDrive
  def self.storage
    @storage ||= build_storage
  end

  def self.build_storage
    case ENV.fetch("SIMPLE_DRIVE_STORAGE_BACKEND", Storage::LocalAdapter::BACKEND_NAME)
    when Storage::LocalAdapter::BACKEND_NAME
      Storage::LocalAdapter.new(
        root_path: ENV.fetch(
          "SIMPLE_DRIVE_LOCAL_STORAGE_ROOT",
          Rails.root.join("storage/simple_drive").to_s
        )
      )
    when Storage::S3Adapter::BACKEND_NAME
      Storage::S3Adapter.new(
        endpoint: ENV.fetch("SIMPLE_DRIVE_S3_ENDPOINT"),
        bucket: ENV.fetch("SIMPLE_DRIVE_S3_BUCKET"),
        region: ENV.fetch("SIMPLE_DRIVE_S3_REGION", "garage"),
        access_key_id: ENV.fetch("AWS_ACCESS_KEY_ID"),
        secret_access_key: ENV.fetch("AWS_SECRET_ACCESS_KEY")
      )
    when Storage::DatabaseAdapter::BACKEND_NAME
      Storage::DatabaseAdapter.new
    when Storage::FtpAdapter::BACKEND_NAME
      Storage::FtpAdapter.new(
        host: ENV.fetch("SIMPLE_DRIVE_FTP_HOST"),
        port: ENV.fetch("SIMPLE_DRIVE_FTP_PORT", "21").to_i,
        username: ENV.fetch("SIMPLE_DRIVE_FTP_USERNAME"),
        password: ENV.fetch("SIMPLE_DRIVE_FTP_PASSWORD"),
        root: ENV.fetch("SIMPLE_DRIVE_FTP_ROOT", ""),
        passive: ENV.fetch("SIMPLE_DRIVE_FTP_PASSIVE", "true") == "true"
      )
    else
      raise ArgumentError,
        "unknown SIMPLE_DRIVE_STORAGE_BACKEND: #{ENV['SIMPLE_DRIVE_STORAGE_BACKEND'].inspect}"
    end
  end
end

# Eager-build so misconfiguration fails at boot
Rails.application.config.after_initialize do
  SimpleDrive.storage
end
