require "base64"
require "digest"

class V1::BlobsController < ApplicationController
  def create
    permitted_params = blob_params
    blob_id = permitted_params[:id]
    encoded_data = permitted_params[:data]

    data = decode_base64(encoded_data)
    return render json: { error: "invalid_base64" }, status: :unprocessable_content if data.nil?

    return render json: { error: "blob_already_exists" }, status: :conflict if BlobEntry.exists?(blob_id: blob_id)

    blob_entry = BlobEntry.transaction do
      entry = BlobEntry.create!(
        blob_id: blob_id,
        storage_backend: SimpleDrive.storage.backend_name,
        size_bytes: data.bytesize,
        checksum: Digest::SHA256.hexdigest(data)
      )
      SimpleDrive.storage.store(id: blob_id, data: data)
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
  end

  def show
    blob_entry = BlobEntry.find_by!(blob_id: params[:id])
    data = SimpleDrive.storage.fetch(id: blob_entry.blob_id)
    return render json: { error: "blob_data_missing" }, status: :internal_server_error if data.nil?

    render json: {
      id: blob_entry.blob_id,
      data: Base64.strict_encode64(data),
      size: blob_entry.size_bytes,
      created_at: blob_entry.created_at.utc.iso8601
    }, status: :ok
  rescue ActiveRecord::RecordNotFound
    render json: { error: "blob_not_found" }, status: :not_found
  end

  private

  def decode_base64(value)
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
