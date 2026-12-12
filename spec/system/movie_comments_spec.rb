require "rails_helper"
require_relative "shared_examples/comments"

RSpec.feature "Movie comments", type: :system, js: true do
  it_behaves_like "a record discussion in the browser", :movie do
    let(:discussion_path) { movie_path(discussed_record) }
  end
end
