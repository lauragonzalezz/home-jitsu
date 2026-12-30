class EventsController < ApplicationController
  before_action :set_user, only: %i[create my_events]
  before_action :set_event, only: %i[edit update destroy show]

  SORT_OPTIONS = [
    [ "Near to far", "distance_asc" ],
    [ "Far to near", "distance_desc" ],
    [ "Soonest first", "date_asc" ],
    [ "Latest first", "date_desc" ]
  ].freeze

  def index
    @events = Event.all
    policy_scope(@events)

    if params[:query].present?
      coordinates = search_coordinates
      if coordinates
        @events = @events.near(coordinates, 5)
      else
        @events = []
      end
    else
      @events = @events.where.not(latitude: nil)
      unless current_user.latitude.nil?
        @events = @events.sort_by { |event| event.distance_to([ current_user.latitude, current_user.longitude ]).round(1) }
      end
    end

    if params[:name].present?
      @events = @events.select { |event| event.host.first_name.downcase == params[:name].downcase || event.host.last_name.downcase == params[:name].downcase }
    end

    if params[:date].present?
      date = DateTime.parse(params[:date]).to_i + 18_000
      @events = @events.select { |event| date <= event.date.to_i && event.date.to_i <= (date + (60 * 60 * 24)) }
    end

    # Only upcoming events belong on the index: past ones can't be joined. The
    # card list already hid them; filter here so the map markers match instead
    # of still plotting past events.
    @events = @events.select { |event| event.date.future? }

    @events = apply_sort(@events)

    @markers = @events.map do |event|
      {
        lat: event.latitude,
        lng: event.longitude,
        title: event.title,
        info_window: render_to_string(partial: "info_window", locals: { event: event })
      }
    end
  end

  def show
    authorize @event
    guests = @event.guests.includes(guest: { photo_attachment: :blob }).order(:id).to_a
    @confirmed_guests = guests.select { |guest| guest.status == "Accept" }
    @pending_guests = guests.select { |guest| guest.status == "Pending" }
    # The current user's RSVP decides which action they see. A user can hold
    # several (a rejected request, then a new one), and the latest is current.
    @current_guest = guests.select { |guest| guest.guest_id == current_user.id }.last
    @markers = [
      {
        lat: @event.latitude,
        lng: @event.longitude,
        title: @event.title,
        info_window: render_to_string(partial: "info_window", locals: { event: @event })
      }
    ]
    mark_notification_as_read(params[:notification_id])
  end

  def my_events
    authorize @user
    @joined_events = current_user.events.accepted.includes(:event)
    @invited_events = current_user.events.invited.includes(:event)
    upcoming, past = current_user.hosted_events.order(:date).partition { |event| event.date.future? }
    @sorted = [ [ *upcoming ], [ *past.reverse ] ]
  end

  def new
    @event = Event.new
    authorize @event
  end

  def create
    @event = Event.new(event_params)
    authorize @event
    @event.host = current_user
    @event.status = "Open"
    if @event.save
      redirect_to event_path(@event)
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
    authorize @event
  end

  def update
    authorize @event
    if @event.update(event_params)
      redirect_to event_path(@event)
    else
      render :new, :unprocessable_entity
    end
  end

  def destroy
    authorize @event
    @event.destroy
    redirect_to events_path
  end

  private

  # Reorder the already-filtered events by the chosen sort. The index query
  # already orders ascending by distance, so "distance" only has to honor the
  # direction; "date" re-sorts in Ruby (every event has a date).
  def apply_sort(events)
    @sort_options = SORT_OPTIONS
    field, direction = parse_sort(params[:sort], %w[distance date])
    @sort = "#{field}_#{direction}"

    case field
    when "date" then sort_nils_last(events, direction, &:date)
    else             direction == "desc" ? events.to_a.reverse : events
    end
  end

  def set_user
    @user = current_user
  end

  def set_event
    @event = Event.find(params[:id])
  end

  def event_params
    params.require(:event).permit(:date, :title, :address, :latitude, :longitude, :description, :photo)
  end
end
