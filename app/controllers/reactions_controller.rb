class ReactionsController < ApplicationController
  before_action :require_active_user, only: [:update, :destroy]
  before_action :set_target

  rescue_from ActiveRecord::RecordNotFound, with: -> { head :not_found }
  rescue_from Manage::Reactions::InactiveUser, with: -> { head :forbidden }

  def show
    render_summary
  end

  def update
    manager.set!(@target, kind: params.expect(:kind))
    render_summary
  rescue ActiveRecord::RecordInvalid => error
    render json: {errors: error.record.errors.full_messages}, status: :unprocessable_content
  end

  def destroy
    manager.clear!(@target)
    render_summary
  end

  private

  def set_target
    type, id = request.path_parameters.values_at(:target_type, :target_id)
    model_name = Reaction::TARGETS[type]
    raise ActiveRecord::RecordNotFound unless model_name

    @target = model_name.constantize.find(id)

    raise ActiveRecord::RecordNotFound unless Reaction.eligible_target?(@target)
  end

  def manager = @manager ||= Manage::Reactions.new(current_user)

  def render_summary
    no_store
    render json: manager.summaries_for([@target]).fetch(@target)
  end
end
