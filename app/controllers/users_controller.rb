class UsersController < ApplicationController
  before_action :set_user, only: %i[show edit update]

  SORT_OPTIONS = [
    [ "Near to far", "distance_asc" ],
    [ "Far to near", "distance_desc" ],
    [ "White to black belt", "belt_asc" ],
    [ "Black to white belt", "belt_desc" ],
    [ "High to low rating", "rating_desc" ],
    [ "Low to high rating", "rating_asc" ]
  ].freeze

  def index
    users = policy_scope(User).filter_by(params)

    if params[:query].present?
      coordinates = search_coordinates
      users = coordinates ? users.near(coordinates, 5) : users.none
    else
      users = users.where.not(latitude: nil)
    end

    @users = users.with_average_rating.includes(photo_attachment: :blob)

    if params[:query].blank? && current_user.latitude.present?
      @users = @users.sort_by { |user| user.distance_to([ current_user.latitude, current_user.longitude ]).round(1) }
    end

    @users = apply_sort(@users)
  end

  def show
    authorize @user
    set_partner
    @single_chatroom = Chatroom.between(current_user, @user)
    @average_rating = @user.reviews.average(:rating).round(2) if @user.reviews.exists?
    mark_notification_as_read(params[:notification_id])
  end

  def edit
    authorize @user
    @message = "Edit your profile"
  end

  def update
    authorize @user
    @user.update(user_params)
    redirect_to user_path(@user)
  end

  private

  # Reorder the already-filtered partners by the chosen sort. The index query
  # already orders ascending by distance, so "distance" only has to honor the
  # direction; belt and rating re-sort in Ruby (rating comes preloaded from
  # with_average_rating), unranked/unreviewed users last.
  def apply_sort(users)
    @sort_options = SORT_OPTIONS
    field, direction = parse_sort(params[:sort], %w[distance belt rating])
    @sort = "#{field}_#{direction}"

    case field
    when "belt"   then sort_nils_last(users, direction, &:belt_rank)
    when "rating" then sort_nils_last(users, direction, &:average_rating)
    else               direction == "desc" ? users.to_a.reverse : users
    end
  end

  def set_user
    @user = User.find(params[:id])
  end

  def set_partner
    set_user
    @partner = Partner.between(current_user, @user).first
  end

  def user_params
    params.require(:user).permit(:first_name, :last_name, :weight, :height, :belt,
                                 :years_of_experience, :address, :latitude, :longitude,
                                 :description, :gender, :photo)
  end
end
