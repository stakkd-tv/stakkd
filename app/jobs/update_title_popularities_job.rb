class UpdateTitlePopularitiesJob < ApplicationJob
  queue_as :default

  BATCH_SIZE = 100

  def perform(title_model)
    due_at = Time.current
    titles = Popularity.where(item_type: title_model.polymorphic_name)

    # Walk each index in order. Leave failed pending titles for the next run.
    publish_batches(titles.pending, title_model:, cursor: [:item_type, :item_id])
    due = titles.where(next_refresh_at: ..due_at).where("requested_revision = processed_revision")
    publish_batches(due, title_model:, cursor: [:next_refresh_at, :item_type, :item_id])
  end

  private

  def publish_batches(scope, title_model:, cursor:)
    scope.find_in_batches(batch_size: BATCH_SIZE, cursor:) do |batch|
      title_model.where(id: batch.map(&:item_id)).each do |title|
        # Report the failed title's type and ID and continue. The next run can try that title again.
        Rails.error.handle(context: {item_type: title_model.polymorphic_name, item_id: title.id}) do
          Popularities::PublishTitleScore.new(title).call
        end
      end
    end
  end
end
