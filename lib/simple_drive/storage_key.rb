require "digest"

module SimpleDrive
  module StorageKey
    module_function

    def for(id)
      digest = Digest::SHA256.hexdigest(id)
      "#{digest[0..1]}/#{digest}"
    end
  end
end
