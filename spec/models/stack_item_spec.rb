require "rails_helper"

RSpec.describe StackItem, type: :model do
  describe "associations" do
    it { should belong_to(:stack) }
    it { should belong_to(:item) }
  end

  describe "validations" do
    subject { FactoryBot.build(:stack_item) }
    it { should validate_presence_of(:added_at) }
    it { should validate_presence_of(:position) }
    it { should validate_uniqueness_of(:stack_id).scoped_to([:item_type, :item_id]) }
  end

  describe "SORT_MAP" do
    it "should include all the required attributes" do
      StackItem::SORT_MAP.each do |key, hash|
        expect { key.constantize.table_name }.to_not raise_error
        expect(hash).to include(:title)
        expect(hash).to include(:release_date)
      end
    end
  end

  describe ".first_three_per_stack" do
    it "only returns the first 3 stack items per stack ordered by added at" do
      stack = FactoryBot.create(:stack)
      FactoryBot.create(:stack_item, stack: stack, added_at: Time.current)
      stack_item2 = FactoryBot.create(:stack_item, stack: stack, added_at: Time.current - 1.second)
      stack_item3 = FactoryBot.create(:stack_item, stack: stack, added_at: Time.current - 3.seconds)
      stack_item4 = FactoryBot.create(:stack_item, stack: stack, added_at: Time.current - 2.seconds)
      result = StackItem.first_three_per_stack
      expect(result.size).to eq 3
      expect(result.first).to eq stack_item3
      expect(result.second).to eq stack_item4
      expect(result.last).to eq stack_item2
    end

    it "scopes stack_item_rank to the stack" do
      stack1 = FactoryBot.create(:stack)
      stack_item1 = FactoryBot.create(:stack_item, stack: stack1)
      stack2 = FactoryBot.create(:stack)
      stack_item2 = FactoryBot.create(:stack_item, stack: stack2)
      result = StackItem.first_three_per_stack
      expect(result.size).to eq 2
      stack_item1_result = result.find { |item| item.id == stack_item1.id }
      expect(stack_item1_result.stack_item_rank).to eq 1
      stack_item2_result = result.find { |item| item.id == stack_item2.id }
      expect(stack_item2_result.stack_item_rank).to eq 1
    end
  end

  describe ".ordered_by_position" do
    before do
      stack = FactoryBot.create(:stack)
      @stack_item1 = FactoryBot.create(:stack_item, stack: stack, position: 2)
      @stack_item2 = FactoryBot.create(:stack_item, stack: stack, position: 1)
    end

    context "ascending" do
      it "orders by position ascending" do
        result = StackItem.ordered_by_position
        expect(result).to eq [@stack_item2, @stack_item1]
      end
    end

    context "descending" do
      it "orders by position descending" do
        result = StackItem.ordered_by_position(:desc)
        expect(result).to eq [@stack_item1, @stack_item2]
      end
    end
  end

  describe ".ordered_by_added_at" do
    before do
      stack = FactoryBot.create(:stack)
      @stack_item1 = FactoryBot.create(:stack_item, stack: stack, added_at: Time.current)
      @stack_item2 = FactoryBot.create(:stack_item, stack: stack, added_at: Time.current - 1.hour)
    end

    context "ascending" do
      it "orders by added_at ascending" do
        result = StackItem.ordered_by_added_at
        expect(result).to eq [@stack_item2, @stack_item1]
      end
    end

    context "descending" do
      it "orders by added_at descending" do
        result = StackItem.ordered_by_added_at(:desc)
        expect(result).to eq [@stack_item1, @stack_item2]
      end
    end
  end

  describe ".ordered_by_title" do
    before do
      stack = FactoryBot.create(:stack)
      movie = FactoryBot.create(:movie, translated_title: "B")
      @stack_item1 = FactoryBot.create(:stack_item, stack: stack, item: movie)
      show = FactoryBot.create(:show, translated_title: "A")
      @stack_item2 = FactoryBot.create(:stack_item, stack: stack, item: show)
      season = FactoryBot.create(:season, translated_name: "1", show: show)
      @stack_item3 = FactoryBot.create(:stack_item, stack: stack, item: season)
      episode = FactoryBot.create(:episode, translated_name: "2", season: season)
      @stack_item4 = FactoryBot.create(:stack_item, stack: stack, item: episode)
    end

    context "ascending" do
      it "orders by title ascending" do
        result = StackItem.ordered_by_title
        expect(result).to eq [@stack_item3, @stack_item4, @stack_item2, @stack_item1]
      end
    end

    context "descending" do
      it "orders by title descending" do
        result = StackItem.ordered_by_title(:desc)
        expect(result).to eq [@stack_item1, @stack_item2, @stack_item4, @stack_item3]
      end
    end
  end

  describe ".ordered_by_release_date" do
    before do
      stack = FactoryBot.create(:stack)
      movie = FactoryBot.create(:movie, :with_release_date, date_for_release: Date.new(2026, 9, 22))
      @stack_item1 = FactoryBot.create(:stack_item, stack: stack, item: movie)
      show = FactoryBot.create(:show, :with_premiere_date, date_for_premiere: Date.new(2026, 9, 21))
      @stack_item2 = FactoryBot.create(:stack_item, stack: stack, item: show)
      season = FactoryBot.create(:season, :with_premiere_date, date_for_premiere: Date.new(2026, 9, 19))
      @stack_item3 = FactoryBot.create(:stack_item, stack: stack, item: season)
      episode = FactoryBot.create(:episode, original_air_date: Date.new(2026, 9, 20))
      @stack_item4 = FactoryBot.create(:stack_item, stack: stack, item: episode)
    end

    context "ascending" do
      it "orders by release date ascending" do
        result = StackItem.ordered_by_release_date
        expect(result).to eq [@stack_item3, @stack_item4, @stack_item2, @stack_item1]
      end
    end

    context "descending" do
      it "orders by release date descending" do
        result = StackItem.ordered_by_release_date(:desc)
        expect(result).to eq [@stack_item1, @stack_item2, @stack_item4, @stack_item3]
      end
    end
  end

  describe ".ordered_by_runtime" do
    context "ascending" do
      it "orders by runtime ascending" do
        skip "TODO: Implement runtime normalization on shows and seasons"
      end
    end

    context "descending" do
      it "orders by runtime descending" do
        skip "TODO: Implement runtime normalization on shows and seasons"
      end
    end
  end

  describe ".ordered_by_popularity" do
    let(:stack) { FactoryBot.create(:stack) }
    let(:show) { FactoryBot.create(:show) }
    let(:season) { FactoryBot.create(:season, show:) }
    let(:episode) { FactoryBot.create(:episode, season:) }
    let(:movie) { FactoryBot.create(:movie) }
    let(:items) { StackItem.where(stack:) }

    before do
      FactoryBot.create(:popularity, item: show, score: 10)
      FactoryBot.create(:popularity, item: movie, score: 5)
    end

    let(:mixed_entries) do
      episode_entry = FactoryBot.create(:stack_item, stack:, item: episode)
      movie_entry = FactoryBot.create(:stack_item, stack:, item: movie)
      show_entry = FactoryBot.create(:stack_item, stack:, item: show)
      season_entry = FactoryBot.create(:stack_item, stack:, item: season)
      zero_entry = FactoryBot.create(:stack_item, stack:)
      FactoryBot.create(:stack_item, item: movie)

      [episode_entry, movie_entry, show_entry, season_entry, zero_entry]
    end

    context "ascending" do
      it "orders mixed stack items by popularity ascending" do
        episode_entry, movie_entry, show_entry, season_entry, zero_entry = mixed_entries

        expect(items.ordered_by_popularity).to eq([zero_entry, movie_entry, episode_entry, show_entry, season_entry])
      end
    end

    context "descending" do
      it "orders mixed stack items by popularity descending" do
        episode_entry, movie_entry, show_entry, season_entry, zero_entry = mixed_entries

        expect(items.ordered_by_popularity(:desc)).to eq([episode_entry, show_entry, season_entry, movie_entry, zero_entry])
      end

      it "breaks ties by stack position and then ID, treating a missing score as zero" do
        first = FactoryBot.create(:stack_item, stack:)
        missing = FactoryBot.create(:stack_item, stack:)
        earlier_position = FactoryBot.create(:stack_item, stack:)
        Popularity.find_by!(item_type: missing.item_type, item_id: missing.item_id).destroy!
        first.update_columns(position: 2)
        missing.update_columns(position: 2)
        earlier_position.update_columns(position: 1)

        expect(items.ordered_by_popularity(:desc)).to eq([earlier_position, first, missing])
      end
    end
  end

  describe ".ordered_by_average_rating" do
    let(:stack) { FactoryBot.create(:stack) }
    let(:show) { FactoryBot.create(:show) }
    let(:season) { FactoryBot.create(:season, show:) }
    let(:episode) { FactoryBot.create(:episode, season:) }
    let(:movie) { FactoryBot.create(:movie) }
    let(:items) { StackItem.where(stack:) }

    let(:mixed_entries) do
      entries = [episode, movie, show, season].map do |item|
        FactoryBot.create(:stack_item, stack:, item:)
      end
      [*entries, FactoryBot.create(:stack_item, stack:)]
    end

    before do
      FactoryBot.create(:rating, item: episode, score: 8)
      FactoryBot.create(:rating, item: movie, score: 10)
      FactoryBot.create(:rating, item: movie, score: 2)
      FactoryBot.create(:rating, item: show, score: 9)
      FactoryBot.create(:rating, item: season, score: 7)
    end

    context "ascending" do
      it "orders by each item's own average and keeps unrated items last" do
        episode_entry, movie_entry, show_entry, season_entry, unrated = mixed_entries

        expect(items.ordered_by_average_rating.to_a).to eq([movie_entry, season_entry, episode_entry, show_entry, unrated])
      end
    end

    context "descending" do
      it "returns mixed items in average rating order with their rating summaries" do
        episode_entry, movie_entry, show_entry, season_entry, unrated = mixed_entries
        ordered = items.ordered_by_average_rating(:desc).to_a

        expect(ordered).to eq([show_entry, episode_entry, season_entry, movie_entry, unrated])
        expect(ordered.map(&:average_rating)).to eq([9, 8, 7, 6, nil])
        expect(ordered.map(&:ratings_count)).to eq([1, 1, 1, 2, 0])
      end

      it "breaks ties by stack position and then ID" do
        first, second, earlier_position = FactoryBot.create_list(:stack_item, 3, stack:)
        first.update_columns(position: 2)
        second.update_columns(position: 2)
        earlier_position.update_columns(position: 1)

        expect(items.ordered_by_average_rating(:desc).to_a).to eq([earlier_position, first, second])
      end
    end
  end
end
