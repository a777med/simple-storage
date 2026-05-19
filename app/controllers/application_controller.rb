class ApplicationController < ActionController::API
  include ActionController::HttpAuthentication::Token::ControllerMethods

  before_action :authenticate_request!

  private

  def authenticate_request!
    authenticate_or_request_with_http_token do |token, _options|
      ActiveSupport::SecurityUtils.secure_compare(token, expected_api_token)
    end
  end

  def expected_api_token
    return ENV.fetch("SIMPLE_DRIVE_API_TOKEN") if Rails.env.production?

    ENV.fetch("SIMPLE_DRIVE_API_TOKEN", "dev-token")
  end
end
