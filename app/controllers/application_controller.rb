class ApplicationController < ActionController::API
  include ActionController::HttpAuthentication::Token::ControllerMethods

  before_action :authenticate_request!

  private

  def authenticate_request!
    authenticate_or_request_with_http_token do |token, _options|
      expected_token = ENV.fetch("SIMPLE_DRIVE_API_TOKEN", "dev-token")

      ActiveSupport::SecurityUtils.secure_compare(token, expected_token)
    end
  end
end
