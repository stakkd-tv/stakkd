require "rails_helper"
require_relative "shared_examples/comments"

RSpec.feature "Franchise comments", type: :system, js: true do
  it_behaves_like "a record discussion in the browser", :franchise do
    let(:discussion_path) { franchise_path(discussed_record) }
  end
end
