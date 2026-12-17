class ApplicationController < ActionController::API
  include AuthHelpers

  check_authorization if: :require_authorization?
  before_action :configure_permitted_parameters, if: :devise_controller?

  rate_limit to: 300, within: 5.minutes, scope: :api_global, by: :client_ip

  def index
    render json: 'Server is running'
  end

  private

  def require_authorization?
    !devise_controller? && current_user.present?
  end

  def configure_permitted_parameters
    devise_parameter_sanitizer.permit(:sign_in, keys: [ :username, :password ])
    devise_parameter_sanitizer.permit(:sign_up, keys: [ :username, :email, :password ])
  end

  def client_ip
    request.headers['Fly-Client-IP'].presence || request.remote_ip
  end
end
