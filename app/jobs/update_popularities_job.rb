class UpdatePopularitiesJob < ApplicationJob
  queue_as :default

  BATCH_SIZE = 100

  def perform(item_model, publisher: Popularities::PublishTitleScore, refresh_due: true)
    due_at = Time.current
    items = Popularity.where(item_type: item_model.polymorphic_name)

    # Walk each index in order. Leave failed pending items for the next run.
    publish_batches(items.pending, item_model:, publisher:, cursor: [:item_type, :item_id])
    return unless refresh_due

    due = items.where(next_refresh_at: ..due_at).where("requested_revision = processed_revision")
    publish_batches(due, item_model:, publisher:, cursor: [:next_refresh_at, :item_type, :item_id])
  end

  private

  def publish_batches(scope, item_model:, publisher:, cursor:)
    scope.find_in_batches(batch_size: BATCH_SIZE, cursor:) do |batch|
      item_model.where(id: batch.map(&:item_id)).each do |item|
        # Report the failed item's type and ID so it can be retried on the next run.
        Rails.error.handle(context: {item_type: item_model.polymorphic_name, item_id: item.id}) do
          publisher.new(item).call
        end
      end
    end
  end
end
