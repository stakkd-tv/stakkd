class ApplicationJob < ActiveJob::Base
  around_perform do |_job, perform|
    CatalogAudit::Attribution.with_actor(&perform)
  end

  # Automatically retry jobs that encountered a deadlock
  # retry_on ActiveRecord::Deadlocked

  # Most jobs are safe to ignore if the underlying records are no longer available
  # discard_on ActiveJob::DeserializationError
end
