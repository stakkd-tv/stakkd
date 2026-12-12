require "rails_helper"
require_relative "shared_examples/comments"

RSpec.feature "Company comments", type: :system, js: true do
  it_behaves_like "a record discussion in the browser", :company do
    let(:discussion_path) { company_path(discussed_record) }
  end
end
