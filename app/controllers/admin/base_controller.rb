module Admin
  class BaseController < ApplicationController
    layout "admin/application"

    before_action :require_authentication
    before_action :require_active_user
    before_action :require_admin

    private

    def require_admin
      head :forbidden unless current_user.admin?
    end
  end
end
