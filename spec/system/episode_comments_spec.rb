require "rails_helper"
require_relative "shared_examples/comments"

RSpec.feature "Episode comments", type: :system, js: true do
  it_behaves_like "a record discussion in the browser", :episode do
    let(:discussion_path) { show_season_episode_path(discussed_record.season.show, discussed_record.season, discussed_record) }
  end
end
