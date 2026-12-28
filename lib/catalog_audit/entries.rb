module CatalogAudit
  class Entries
    Entry = Data.define(:id, :contributor, :timestamp, :action, :subject, :summary, :changes) do
      def icon
        case action
        when "Created", "Added" then "plus"
        when "Deleted", "Removed" then "minus"
        else "pencil-simple"
        end
      end
    end

    def self.for(record, page: 1, per_page: Timeline::PER_PAGE)
      versions = Timeline.for(record, page:, per_page:)
      new(record).build_page(versions)
    end

    def initialize(record)
      @record_type = record.class.polymorphic_name
      @record_id = record.id
    end

    def build_page(versions)
      contributors = Contributors.new(versions)
      entries = versions.map { |version| build_entry(version, contributors) }

      WillPaginate::Collection.create(versions.current_page, versions.per_page, versions.total_entries) do |page|
        page.replace(entries)
      end
    end

    private

    def build_entry(version, contributors)
      changes = FieldChanges.for(version)
      action = action_for(version)
      subject = subject_for(version)
      Entry.new(id: version.id, contributor: contributors.name_for(version), timestamp: version.created_at,
        action:, subject:, summary: summary_for(version, action, subject, changes), changes:)
    end

    def action_for(version)
      main_record = version.item_type == @record_type && version.item_id == @record_id

      case version.event
      when "create" then main_record ? "Created" : "Added"
      when "destroy" then main_record ? "Deleted" : "Removed"
      else "Updated"
      end
    end

    def subject_for(version)
      case version.item_type
      when "ActsAsTaggableOn::Tagging" then "keyword"
      when "FranchiseItem" then "franchise membership"
      when "CastMember"
        case version.catalog_record_type
        when "Show", "Season" then "season regular"
        when "Episode" then "guest star"
        else "cast member"
        end
      else version.item_type.demodulize.underscore.humanize.downcase
      end
    end

    def summary_for(version, action, subject, changes)
      removed = version.event == "destroy"
      case version.item_type
      when "ActsAsTaggableOn::Tagging"
        label = changed_label(changes, "tag_id", removed:)
        label ? "#{action} keyword #{label}" : "#{action} keyword"
      when "FranchiseItem"
        return "#{action} #{subject}" unless version.event.in?(%w[create destroy])

        direction = removed ? "from" : "to"
        if @record_type == "Franchise"
          title = changed_label(changes, "record_id", removed:) || "a title"
          "#{action} #{title} #{direction} this franchise"
        else
          franchise = changed_label(changes, "franchise_id", removed:) || "a franchise"
          "#{action} this #{@record_type.downcase} #{direction} #{franchise}"
        end
      else "#{action} #{subject}"
      end
    end

    def changed_label(changes, field, removed:)
      change = changes.find { |entry| entry.field == field }
      value = removed ? change&.before : change&.after
      "“#{value}”" if value.is_a?(String) && value.present?
    end
  end
end
