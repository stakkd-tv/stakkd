module Reportable
  extend ActiveSupport::Concern

  included do
    has_many :reports, as: :reportable

    # Delete reports after the target row is locked by the deletion.
    after_destroy :remove_reports
  end

  private

  def remove_reports
    Report.where(reportable: self).delete_all
  end
end
