require "rails_helper"
require_relative "shared_examples/comments"

RSpec.feature "Season comments", type: :system, js: true do
  it_behaves_like "a record discussion in the browser", :season do
    let(:discussion_path) { show_season_path(discussed_record.show, discussed_record) }
  end
end
