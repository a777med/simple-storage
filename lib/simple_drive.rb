require Rails.root.join("lib/simple_drive/storage/local_adapter")

module SimpleDrive
  def self.storage
    @storage ||= Storage::LocalAdapter.new(
      root_path: ENV.fetch(
        "SIMPLE_DRIVE_LOCAL_STORAGE_ROOT",
        Rails.root.join("storage/simple_drive").to_s
      )
    )
  end

  def self.reset_storage!
    @storage = nil
  end
end
