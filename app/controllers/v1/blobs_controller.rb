require "base64"
require "digest"

class V1::BlobsController < ApplicationController
  class_attribute :storage

  def create
    permitted_params = blob_params
    blob_id = permitted_params[:id]
    encoded_data = permitted_params[:data]

    return render json: { error: "invalid_id" }, status: :unprocessable_content unless blob_id.is_a?(String)

    data = decode_base64(encoded_data)
    return render json: { error: "invalid_base64" }, status: :unprocessable_content if data.nil?

    blob_entry = BlobEntry.transaction do
      entry = BlobEntry.create!(
        blob_id: blob_id,
        storage_backend: storage.backend_name,
        size_bytes: data.bytesize,
        checksum: Digest::SHA256.hexdigest(data)
      )
      storage.store(id: blob_id, data: data)
      entry
    end

    render json: {
      id: blob_entry.blob_id,
      size: blob_entry.size_bytes,
      created_at: blob_entry.created_at.utc.iso8601
    }, status: :created
  rescue ActiveRecord::RecordInvalid => error
    if error.record.errors.of_kind?(:blob_id, :taken)
      render json: { error: "blob_already_exists" }, status: :conflict
    else
      render json: { error: "invalid_record" }, status: :unprocessable_content
    end
  rescue ActionController::ParameterMissing => error
    render json: { error: "#{error.param}_required" }, status: :unprocessable_content
  rescue SimpleDrive::Storage::Error => error
    Rails.logger.error("storage_error: action=store backend=#{storage.backend_name} message=#{error.message}")
    render json: { error: "storage_unavailable" }, status: :service_unavailable
  end

  def show
    blob_entry = BlobEntry.find_by!(blob_id: params[:id])
    data = storage.fetch(id: blob_entry.blob_id)
    return render json: { error: "blob_data_missing" }, status: :internal_server_error if data.nil?

    actual_checksum = Digest::SHA256.hexdigest(data)
    if actual_checksum != blob_entry.checksum
      Rails.logger.error(
        "blob_corrupted: id=#{blob_entry.blob_id} backend=#{blob_entry.storage_backend} " \
        "expected=#{blob_entry.checksum} actual=#{actual_checksum}"
      )
      return render json: { error: "blob_corrupted" }, status: :internal_server_error
    end

    render json: {
      id: blob_entry.blob_id,
      data: Base64.strict_encode64(data),
      size: blob_entry.size_bytes,
      created_at: blob_entry.created_at.utc.iso8601
    }, status: :ok
  rescue ActiveRecord::RecordNotFound
    render json: { error: "blob_not_found" }, status: :not_found
  rescue SimpleDrive::Storage::Error => error
    Rails.logger.error("storage_error: action=fetch backend=#{storage.backend_name} message=#{error.message}")
    render json: { error: "storage_unavailable" }, status: :service_unavailable
  end

  private

  def decode_base64(value)
    return nil unless value.is_a?(String)

    Base64.strict_decode64(value)
  rescue ArgumentError
    nil
  end

  def blob_params
    params.require(:id)
    params.require(:data)
    params.permit(:id, :data)
  end
end
