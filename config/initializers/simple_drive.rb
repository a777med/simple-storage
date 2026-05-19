module SimpleDrive
  def self.build_storage(env: ENV)
    case env.fetch("SIMPLE_DRIVE_STORAGE_BACKEND", Storage::LocalAdapter::BACKEND_NAME)
    when Storage::LocalAdapter::BACKEND_NAME
      Storage::LocalAdapter.new(
        root_path: env.fetch(
          "SIMPLE_DRIVE_LOCAL_STORAGE_ROOT",
          Rails.root.join("storage/simple_drive").to_s
        )
      )
    when Storage::S3Adapter::BACKEND_NAME
      Storage::S3Adapter.new(
        endpoint: env.fetch("SIMPLE_DRIVE_S3_ENDPOINT"),
        bucket: env.fetch("SIMPLE_DRIVE_S3_BUCKET"),
        region: env.fetch("SIMPLE_DRIVE_S3_REGION", "garage"),
        access_key_id: env.fetch("AWS_ACCESS_KEY_ID"),
        secret_access_key: env.fetch("AWS_SECRET_ACCESS_KEY")
      )
    when Storage::DatabaseAdapter::BACKEND_NAME
      Storage::DatabaseAdapter.new
    when Storage::FtpAdapter::BACKEND_NAME
      Storage::FtpAdapter.new(
        host: env.fetch("SIMPLE_DRIVE_FTP_HOST"),
        port: env.fetch("SIMPLE_DRIVE_FTP_PORT", "21").to_i,
        username: env.fetch("SIMPLE_DRIVE_FTP_USERNAME"),
        password: env.fetch("SIMPLE_DRIVE_FTP_PASSWORD"),
        root: env.fetch("SIMPLE_DRIVE_FTP_ROOT", ""),
        passive: env.fetch("SIMPLE_DRIVE_FTP_PASSIVE", "true") == "true"
      )
    else
      raise ArgumentError,
        "unknown SIMPLE_DRIVE_STORAGE_BACKEND: #{env['SIMPLE_DRIVE_STORAGE_BACKEND'].inspect}"
    end
  end
end

Rails.application.config.to_prepare do
  V1::BlobsController.storage = SimpleDrive.build_storage
end

if Rails.env.production? && ENV["SIMPLE_DRIVE_API_TOKEN"].to_s.empty?
  raise "SIMPLE_DRIVE_API_TOKEN must be set in production"
end
