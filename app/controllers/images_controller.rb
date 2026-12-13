class ImagesController < ApplicationController
  class InvalidRecordType < StandardError; end

  RECORD_TYPES = %w[Movie Show Season Episode Person Company Franchise].freeze

  before_action :require_authentication
  before_action :validate_record_id
  before_action :set_record
  before_action :validate_type
  before_action :validate_image

  VALID_CONTENT_TYPES = [
    "image/jpg",
    "image/jpeg",
    "image/png"
  ]

  rescue_from InvalidRecordType, with: :rescue_model

  def upload
    validator = Uploads::Validators::Base.for(klass: model, field: type)
    upload = Uploads::Upload.new(record: @record, field: type, image:, validator_class: validator, uploaded_by: current_user)
    unless upload.validate_and_save!
      render json: {message: upload.errors.full_messages.join(", ")}, status: 422
      return
    end
    attachment = @record.public_send(type).attachments.find_by!(blob_id: upload.blob.id)
    summary = Manage::Reactions.new(current_user).summaries_for([attachment]).fetch(attachment)
    html = render_to_string(partial: "shared/image_card", formats: [:html], locals: {
      attachment:, field: type, summary:, can_vote: current_user.active?
    })
    render json: {image: upload.url, html:}
  end

  private

  def model
    raise InvalidRecordType unless RECORD_TYPES.include?(params[:record_type])

    params[:record_type].constantize
  end

  def rescue_model
    render json: {message: "Invalid record type"}, status: 400
  end

  def set_record
    associations_to_load = model.respond_to?(:associations_to_load) ? model.associations_to_load : []
    @record = model.includes(associations_to_load).find(params[:record_id])
  end

  def validate_record_id
    return if params[:record_id].present?
    render json: {message: "Record ID is not present"}, status: 400
  end

  def validate_type
    type_valid = model.available_galleries.include?(type) && model.attachment_reflections.key?(type.to_s)
    return if type_valid
    render json: {message: "Invalid type"}, status: 400
  end

  def image = params[:image]

  def type = params[:type].to_s.to_sym

  def validate_image
    return render json: {message: "No image supplied"}, status: 400 unless image
    return render json: {message: "Not a valid file"}, status: 400 unless image.respond_to?(:content_type)
    render json: {message: "Invalid content type"}, status: 400 unless VALID_CONTENT_TYPES.include?(image.content_type)
  end
end
